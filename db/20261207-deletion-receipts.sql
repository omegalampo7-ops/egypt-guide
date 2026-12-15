-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Proof that a deletion request was carried out, with nothing personal left in it: the install id is
-- hashed, and the request row keeps only that hash, the date and the counts.
create table if not exists public.deletion_receipts (
  id uuid primary key default gen_random_uuid(),
  install_hash text not null,
  bookings int not null default 0,
  complaints int not null default 0,
  place_requests int not null default 0,
  consents int not null default 0,
  created_at timestamptz not null default now()
);
alter table public.deletion_receipts enable row level security;
revoke all on table public.deletion_receipts from anon, authenticated;

create or replace function public.admin_purge_install(p_key text, p_id uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_install text; v_tourist text; v_hash text; nb int := 0; nc int := 0; np int := 0; ncons int := 0;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  select install_id, tourist_key into v_install, v_tourist from public.deletion_requests where id = p_id;
  if v_install is null then raise exception 'not found'; end if;
  v_hash := encode(sha256(convert_to(v_install, 'UTF8')), 'hex');
  if v_tourist is not null then
    delete from public.bookings where tourist_key = v_tourist; get diagnostics nb = row_count;
    delete from public.complaints where from_key = v_tourist; get diagnostics nc = row_count;
    delete from public.place_requests where from_key = v_tourist; get diagnostics np = row_count;
  end if;
  delete from public.consents where install_id = v_install; get diagnostics ncons = row_count;
  insert into public.deletion_receipts (install_hash, bookings, complaints, place_requests, consents)
  values (v_hash, nb, nc, np, ncons);
  -- the request itself loses every identifier: the hash above is the only trace left
  update public.deletion_requests
     set status = 'done', done_at = now(), install_id = v_hash, tourist_key = null, note = null
   where id = p_id;
  return json_build_object('bookings', nb, 'complaints', nc, 'place_requests', np, 'consents', ncons, 'receipt', v_hash);
end $$;
grant execute on function public.admin_purge_install(text, uuid) to anon, authenticated;
