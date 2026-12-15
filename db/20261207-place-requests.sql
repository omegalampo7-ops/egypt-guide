-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- "I cannot find this place": a tourist drops a point on the map, names it, and sends it. It stays off
-- the map until the owner approves it, and approving it is what puts it on the map for everyone.
create table if not exists public.place_requests (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 80),
  kind text not null default 'other' check (kind in ('ancient','attraction','museum','historic','fort','viewpoint','nature','beach','worship','family','gallery','other')),
  details text check (details is null or char_length(details) <= 500),
  lat double precision not null check (lat between 22 and 32),
  lon double precision not null check (lon between 24 and 37),
  from_key text not null,
  from_name text,
  status text not null default 'new' check (status in ('new','approved','rejected')),
  created_at timestamptz not null default now(),
  decided_at timestamptz
);
create index if not exists place_requests_status_idx on public.place_requests (status, created_at desc);
alter table public.place_requests enable row level security;
-- No policies: the public API cannot read or write this table. The functions below are the only doors,
-- and the one that reads is limited to approved rows and to the four fields a map pin needs.

create or replace function public.create_place_request(p_name text, p_kind text, p_details text, p_lat double precision, p_lon double precision, p_key text, p_from_name text)
returns uuid language plpgsql security definer set search_path to 'public' as $$
declare rid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if length(coalesce(p_name,'')) < 2 or length(p_name) > 80 then raise exception 'name must be 2-80 chars'; end if;
  if p_kind not in ('ancient','attraction','museum','historic','fort','viewpoint','nature','beach','worship','family','gallery','other') then raise exception 'bad kind'; end if;
  if p_lat is null or p_lon is null or p_lat < 22 or p_lat > 32 or p_lon < 24 or p_lon > 37 then raise exception 'the point must be inside Egypt'; end if;
  if (select count(*) from public.place_requests where from_key = p_key and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'too many requests - wait a bit'; end if;
  insert into public.place_requests(name, kind, details, lat, lon, from_key, from_name)
  values (left(p_name,80), p_kind, left(coalesce(p_details,''),500), p_lat, p_lon, p_key, left(coalesce(p_from_name,''),80))
  returning id into rid;
  return rid;
end $$;

-- What the map is allowed to draw: approved requests only, and only what a pin needs.
create or replace function public.approved_places()
returns json language sql security definer set search_path to 'public' as $$
  select coalesce(json_agg(json_build_object('id', id, 'name', name, 'kind', kind, 'lat', lat, 'lon', lon) order by created_at), '[]'::json)
  from public.place_requests where status = 'approved';
$$;

create or replace function public.admin_place_requests(p_key text)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by case x.status when 'new' then 0 else 1 end, x.created_at desc)
    from (
      select id, name, kind, details, lat, lon, from_name, status, created_at, decided_at
      from public.place_requests
    ) x), '[]'::json);
end $$;

create or replace function public.admin_decide_place(p_key text, p_id uuid, p_status text)
returns text language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  if p_status not in ('approved','rejected','new') then raise exception 'bad status'; end if;
  update public.place_requests set status = p_status, decided_at = now() where id = p_id;
  if not found then raise exception 'no request'; end if;
  return p_status;
end $$;
