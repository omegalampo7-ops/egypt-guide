-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Complaints. A tourist or a guide can raise one from inside the app; nothing here is visible to the
-- public and nothing here is visible to the guide a complaint is about. The only doors are the three
-- functions at the bottom, and each one checks who is asking.
create table if not exists public.complaints (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('guide','tourist','app','content','other')),
  body text not null check (char_length(body) between 10 and 2000),
  from_kind text not null check (from_kind in ('tourist','guide')),
  from_name text,
  from_key text not null,
  about_guide uuid references public.guides(id) on delete set null,
  status text not null default 'new' check (status in ('new','read','resolved')),
  created_at timestamptz not null default now()
);
create index if not exists complaints_status_idx on public.complaints (status, created_at desc);
alter table public.complaints enable row level security;
-- Deliberately no policies: with RLS on and nothing granted, the public API cannot read or write this
-- table at all. Every read below goes through a function that first proves the caller holds the key.

create or replace function public.create_complaint(p_kind text, p_body text, p_from_kind text, p_name text, p_key text, p_guide uuid default null)
returns uuid language plpgsql security definer set search_path to 'public' as $$
declare cid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if p_kind not in ('guide','tourist','app','content','other') then raise exception 'bad kind'; end if;
  if p_from_kind not in ('tourist','guide') then raise exception 'bad sender'; end if;
  if length(coalesce(p_body,'')) < 10 or length(p_body) > 2000 then raise exception 'body must be 10-2000 chars'; end if;
  if (select count(*) from public.complaints where from_key = p_key and created_at > now() - interval '1 hour') >= 5 then
    raise exception 'too many complaints - wait a bit'; end if;
  insert into public.complaints(kind, body, from_kind, from_name, from_key, about_guide)
  values (p_kind, p_body, p_from_kind, left(coalesce(p_name,''),80), p_key, p_guide) returning id into cid;
  return cid;
end $$;

create or replace function public.admin_complaints(p_key text)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by case x.status when 'new' then 0 when 'read' then 1 else 2 end, x.created_at desc)
    from (
      select c.id, c.kind, c.body, c.from_kind, c.from_name, c.status, c.created_at, g.name as guide_name
      from public.complaints c left join public.guides g on g.id = c.about_guide
    ) x), '[]'::json);
end $$;

create or replace function public.admin_set_complaint_status(p_key text, p_id uuid, p_status text)
returns text language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  if p_status not in ('new','read','resolved') then raise exception 'bad status'; end if;
  update public.complaints set status = p_status where id = p_id;
  if not found then raise exception 'no complaint'; end if;
  return p_status;
end $$;

-- The owner's view of the bookings: who asked for whom, when, and where it stands.
create or replace function public.admin_bookings(p_key text, p_limit integer default 100)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by x.created_at desc)
    from (
      select b.id, b.tourist_name, b.tourist_contact, b.status, b.start_date, b.days, b.people,
             b.agreed_price, b.rating, b.created_at, b.city, g.name as guide_name
      from public.bookings b left join public.guides g on g.id = b.guide_id
      order by b.created_at desc
      limit greatest(1, least(coalesce(p_limit,100), 300))
    ) x), '[]'::json);
end $$;
