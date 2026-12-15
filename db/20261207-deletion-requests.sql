-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- A person can ask for their data to be deleted from inside the app. The ask lands here and shows up
-- in the owner's panel. Nothing is deleted by asking; the owner decides, and the purge function below
-- is the only thing that removes rows.
create table if not exists public.deletion_requests (
  id uuid primary key default gen_random_uuid(),
  install_id text not null,
  tourist_key text,
  note text,
  status text not null default 'new',
  created_at timestamptz not null default now(),
  done_at timestamptz
);
alter table public.deletion_requests enable row level security;
revoke all on table public.deletion_requests from anon, authenticated;

create or replace function public.create_deletion_request(p_install text, p_tourist text default null, p_note text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(length(btrim(p_install)), 0) < 8 then raise exception 'install id required'; end if;
  insert into public.deletion_requests (install_id, tourist_key, note)
  values (btrim(p_install), nullif(btrim(coalesce(p_tourist, '')), ''), nullif(btrim(coalesce(p_note, '')), ''));
end $$;
grant execute on function public.create_deletion_request(text, text, text) to anon, authenticated;

create or replace function public.admin_deletion_requests(p_key text)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by case x.status when 'new' then 0 else 1 end, x.created_at desc)
    from (
      select d.id, d.install_id, d.tourist_key, d.note, d.status, d.created_at, d.done_at
      from public.deletion_requests d order by d.created_at desc limit 500
    ) x), '[]'::json);
end $$;
grant execute on function public.admin_deletion_requests(text) to anon, authenticated;

-- Deletes, for the one install named in the request: its bookings, its complaints, its place requests,
-- its consent rows, then marks the request done. Called only from the owner's panel, with his key.
create or replace function public.admin_purge_install(p_key text, p_id uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_install text; v_tourist text; nb int := 0; nc int := 0; np int := 0; ncons int := 0;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  select install_id, tourist_key into v_install, v_tourist from public.deletion_requests where id = p_id;
  if v_install is null then raise exception 'not found'; end if;
  if v_tourist is not null then
    delete from public.bookings where tourist_key = v_tourist; get diagnostics nb = row_count;
    delete from public.complaints where from_key = v_tourist; get diagnostics nc = row_count;
    delete from public.place_requests where from_key = v_tourist; get diagnostics np = row_count;
  end if;
  delete from public.consents where install_id = v_install; get diagnostics ncons = row_count;
  update public.deletion_requests set status = 'done', done_at = now() where id = p_id;
  return json_build_object('bookings', nb, 'complaints', nc, 'place_requests', np, 'consents', ncons);
end $$;
grant execute on function public.admin_purge_install(text, uuid) to anon, authenticated;
