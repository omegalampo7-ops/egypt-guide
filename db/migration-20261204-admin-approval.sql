-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Guide approval without a database console.
-- The key lives in a table nobody can read through the API; the functions check it themselves.
create table if not exists public.admin_keys (k text primary key);
alter table public.admin_keys enable row level security;
-- No policies on purpose: RLS on with none means PostgREST cannot read or write it at all.

create or replace function public.admin_pending_guides(p_key text)
returns json language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from admin_keys where k = p_key) then
    raise exception 'not authorized';
  end if;
  return coalesce((
    select json_agg(json_build_object(
      'id', g.id, 'name', g.name, 'city', g.city, 'license_no', g.license_no,
      'photo', g.photo, 'status', g.status, 'created_at', g.created_at) order by g.created_at)
    from guides g where g.status = 'pending'), '[]'::json);
end $$;

create or replace function public.admin_set_guide_status(p_key text, p_guide text, p_status text)
returns json language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from admin_keys where k = p_key) then
    raise exception 'not authorized';
  end if;
  if p_status not in ('approved', 'rejected', 'pending') then
    raise exception 'bad status';
  end if;
  if p_guide !~ '^[0-9a-fA-F-]{36}$' then
    raise exception 'guide not found';
  end if;
  update guides set status = p_status where id = p_guide::uuid;
  if not found then
    raise exception 'guide not found';
  end if;
  return json_build_object('ok', true, 'id', p_guide, 'status', p_status);
end $$;

revoke all on function public.admin_pending_guides(text) from public;
revoke all on function public.admin_set_guide_status(text, text, text) from public;
grant execute on function public.admin_pending_guides(text) to anon;
grant execute on function public.admin_set_guide_status(text, text, text) to anon;
