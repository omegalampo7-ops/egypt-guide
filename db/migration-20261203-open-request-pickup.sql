-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

begin;
-- Open-request pickup (Dec 3). Run once as postgres, AFTER migration-20261203-security-fix.sql.
-- Lets approved guides read open trip requests (no tourist contact) and accept them.
-- The tourist's name and contact are returned only by the accept call, only to the accepting guide.
-- No table-wide grants anywhere: all access goes through these security-definer functions.

-- 1. City on bookings. The request form collects it and guides filter by it.
alter table public.bookings add column if not exists city text;

-- 2. create_booking learns an optional p_city (9th param, defaulted, so the existing 8-param
--    client call still resolves here). A direct guide booking defaults to the guide's city.
drop function if exists public.create_booking(uuid, text, text, text, date, integer, integer, text);
drop function if exists public.open_requests(uuid, text);
drop function if exists public.accept_open_request(uuid, text, uuid, integer);
create or replace function public.create_booking(p_guide uuid, p_name text, p_contact text, p_key text, p_start date, p_days integer, p_people integer, p_notes text, p_city text default null)
returns uuid language plpgsql security definer set search_path = 'public' as $f$
declare g public.guides; bid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if p_guide is not null then
    select * into g from public.guides where id = p_guide and status = 'approved';
    if not found then raise exception 'guide not available'; end if;
  end if;
  insert into public.bookings(guide_id,tourist_name,tourist_contact,tourist_key,start_date,days,people,notes,agreed_price,city)
  values (p_guide,p_name,p_contact,p_key,p_start,p_days,coalesce(p_people,1),p_notes,
          case when p_guide is null then 0 else g.price_per_day * p_days end,
          case when p_guide is null then p_city else coalesce(p_city, g.city) end) returning id into bid;
  return bid;
end $f$;
grant execute on function public.create_booking(uuid,text,text,text,date,integer,integer,text,text) to anon;

-- 3. open_requests: an approved guide (proven by id + guide_key) reads open requests.
--    Returns no tourist_name, no tourist_contact, no tourist_key and no notes (free text can hold a contact).
--    Only city, dates, days, people. Notes come back from accept_open_request.
create or replace function public.open_requests(p_guide uuid, p_key text)
returns table(id uuid, city text, start_date date, days integer, people integer, created_at timestamptz)
language plpgsql security definer set search_path = 'public' as $f$
begin
  if not exists (select 1 from public.guides gg where gg.id = p_guide and gg.guide_key = p_key and gg.status = 'approved') then
    raise exception 'not an approved guide';
  end if;
  return query
    select b.id, b.city, b.start_date, b.days, b.people, b.created_at
    from public.bookings b
    where b.guide_id is null and b.status = 'requested'
    order by b.created_at desc limit 50;
end $f$;
grant execute on function public.open_requests(uuid, text) to anon;

-- 4. accept_open_request: the only path that reveals the tourist's name and contact,
--    and only to the guide who takes the request. Atomic: the second accept of the
--    same request fails ('already taken'), so contact can never be revealed twice.
create or replace function public.accept_open_request(p_guide uuid, p_key text, p_booking uuid, p_price int)
returns table(tourist_name text, tourist_contact text, notes text)
language plpgsql security definer set search_path = 'public' as $f$
declare g public.guides; n int;
begin
  select * into g from public.guides gg where gg.id = p_guide and gg.guide_key = p_key and gg.status = 'approved';
  if not found then raise exception 'not an approved guide'; end if;
  if coalesce(p_price,0) <= 0 then raise exception 'price required'; end if;
  update public.bookings b set guide_id = p_guide, status = 'accepted', agreed_price = p_price
   where b.id = p_booking and b.guide_id is null and b.status = 'requested';
  get diagnostics n = row_count;
  if n = 0 then raise exception 'request already taken or unavailable'; end if;
  return query select b2.tourist_name, b2.tourist_contact, b2.notes from public.bookings b2 where b2.id = p_booking;
end $f$;
grant execute on function public.accept_open_request(uuid, text, uuid, integer) to anon;

notify pgrst, 'reload schema';
commit;

-- Verification (read-only):
-- select proname, pronargs from pg_proc where proname in ('create_booking','open_requests','accept_open_request') order by 1,2;
-- as anon: open_requests with a wrong key must error 'not an approved guide';
-- as anon: open_requests with a valid approved guide key must return rows WITHOUT tourist_name/tourist_contact/tourist_key columns;
-- as anon: accept_open_request on the same booking twice must fail the second time.
