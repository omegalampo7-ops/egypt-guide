-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Open requests: a tourist can leave a trip request before any guide is listed.
-- Also removes the two TEST guide rows and everything attached to them.

-- 1. guide_id becomes nullable (null = open request waiting for a guide)
alter table public.bookings alter column guide_id drop not null;

-- 2. create_booking accepts p_guide = null (open request, agreed_price 0)
create or replace function public.create_booking(p_guide uuid, p_name text, p_contact text, p_key text, p_start date, p_days integer, p_people integer, p_notes text)
returns uuid language plpgsql security definer set search_path = 'public' as $f$
declare g public.guides; bid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if p_guide is not null then
    select * into g from public.guides where id = p_guide and status = 'approved';
    if not found then raise exception 'guide not available'; end if;
  end if;
  insert into public.bookings(guide_id,tourist_name,tourist_contact,tourist_key,start_date,days,people,notes,agreed_price)
  values (p_guide,p_name,p_contact,p_key,p_start,p_days,coalesce(p_people,1),p_notes,
          case when p_guide is null then 0 else g.price_per_day * p_days end) returning id into bid;
  return bid;
end $f$;

-- 3. tourist_bookings works with open requests (left join, clear label)
drop function if exists public.tourist_bookings(text);
create or replace function public.tourist_bookings(p_key text)
returns table(id uuid, guide_id uuid, guide_name text, guide_phone text, status text, start_date date, days integer, people integer, notes text, agreed_price integer, rating integer, review text, created_at timestamptz)
language sql security definer set search_path = 'public' as $f$
  select b.id, b.guide_id, coalesce(g.name, 'Open request - waiting for a guide'),
   case when b.status in ('accepted','completed') then g.phone else null end,
   b.status, b.start_date, b.days, b.people, b.notes, b.agreed_price, b.rating, b.review, b.created_at
  from public.bookings b left join public.guides g on g.id = b.guide_id
  where length(coalesce(p_key,'')) >= 8 and b.tourist_key = p_key order by b.created_at desc;
$f$;

-- 4. remove the TEST guides and everything attached to them
delete from public.bookings where guide_id in (select id from public.guides where license_no in ('TEST-0000','TEST-0001'));
delete from public.guide_references where guide_id in (select id from public.guides where license_no in ('TEST-0000','TEST-0001'));
delete from public.posts where guide_id in (select id from public.guides where license_no in ('TEST-0000','TEST-0001'));
delete from public.guides where license_no in ('TEST-0000','TEST-0001');
-- live-check row inserted while verifying the open-request path
delete from public.bookings where tourist_key = 'opencheck1234';
