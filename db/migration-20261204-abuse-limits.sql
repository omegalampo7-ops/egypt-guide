-- Abuse/spam limits (Dec 4). Run once as postgres. Reviewed by app agent; store agent applies.
-- Adds length caps and per-key hourly rate limits to the public write functions,
-- plus delete_own_guide so a guide can remove their own profile from the app.

-- 1. create_post: caps + rate limits (5 posts/hour, 10 replies/hour per key).
create or replace function public.create_post(p_parent uuid, p_kind text, p_name text, p_key text, p_city text, p_body text, p_photo text)
returns uuid language plpgsql security definer set search_path = 'public' as $f$
declare pid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if length(coalesce(p_name,'')) < 1 or length(p_name) > 60 then raise exception 'name must be 1-60 chars'; end if;
  if length(coalesce(p_body,'')) < 1 or length(p_body) > 2000 then raise exception 'post must be 1-2000 chars'; end if;
  if coalesce(p_kind,'') not in ('tourist','guide') then raise exception 'bad kind'; end if;
  if p_city is not null and length(p_city) > 40 then raise exception 'city too long'; end if;
  if p_photo is not null and length(p_photo) > 400000 then raise exception 'photo too large'; end if;
  if p_parent is null then
    if (select count(*) from public.posts where author_key = p_key and parent_id is null and created_at > now() - interval '1 hour') >= 5 then
      raise exception 'too many posts - wait a bit'; end if;
  else
    if (select count(*) from public.posts where author_key = p_key and parent_id is not null and created_at > now() - interval '1 hour') >= 10 then
      raise exception 'too many replies - wait a bit'; end if;
  end if;
  insert into public.posts(parent_id, kind, author_name, author_key, city, body, photo)
  values (p_parent, p_kind, p_name, p_key, p_city, p_body, p_photo) returning id into pid;
  return pid;
end $f$;

-- 2. create_booking: caps + at most 3 open requests per tourist + 5 bookings/hour.
create or replace function public.create_booking(p_guide uuid, p_name text, p_contact text, p_key text, p_start date, p_days integer, p_people integer, p_notes text, p_city text default null)
returns uuid language plpgsql security definer set search_path = 'public' as $f$
declare g public.guides; bid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if length(coalesce(p_name,'')) < 2 or length(p_name) > 60 then raise exception 'name must be 2-60 chars'; end if;
  if length(coalesce(p_contact,'')) < 5 or length(p_contact) > 60 then raise exception 'contact must be 5-60 chars'; end if;
  if p_days is null or p_days < 1 or p_days > 30 then raise exception 'days must be 1-30'; end if;
  if p_people is not null and (p_people < 1 or p_people > 30) then raise exception 'people must be 1-30'; end if;
  if coalesce(p_notes,'') <> '' and length(p_notes) > 1000 then raise exception 'notes too long'; end if;
  if p_start is null or p_start < current_date - 1 then raise exception 'bad date'; end if;
  if (select count(*) from public.bookings where tourist_key = p_key and created_at > now() - interval '1 hour') >= 5 then
    raise exception 'too many requests - wait a bit'; end if;
  if p_guide is null then
    if (select count(*) from public.bookings where tourist_key = p_key and guide_id is null and status = 'requested') >= 3 then
      raise exception 'you already have 3 open requests'; end if;
  else
    select * into g from public.guides where id = p_guide and status = 'approved';
    if not found then raise exception 'guide not available'; end if;
  end if;
  insert into public.bookings(guide_id,tourist_name,tourist_contact,tourist_key,start_date,days,people,notes,agreed_price,city)
  values (p_guide,p_name,p_contact,p_key,p_start,p_days,coalesce(p_people,1),p_notes,
          case when p_guide is null then 0 else g.price_per_day * p_days end,
          case when p_guide is null then p_city else coalesce(p_city, g.city) end) returning id into bid;
  return bid;
end $f$;

-- 3. register_guide: caps + one profile per key.
create or replace function public.register_guide(p_name text, p_city text, p_bio text, p_languages text, p_price int, p_license text, p_phone text, p_photo text, p_key text)
returns uuid language plpgsql security definer set search_path = 'public' as $f$
declare gid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if length(coalesce(p_name,'')) < 2 or length(p_name) > 60 then raise exception 'name must be 2-60 chars'; end if;
  if length(coalesce(p_bio,'')) > 2000 then raise exception 'bio too long'; end if;
  if length(coalesce(p_license,'')) < 3 or length(p_license) > 40 then raise exception 'bad license number'; end if;
  if length(coalesce(p_phone,'')) < 7 or length(p_phone) > 20 then raise exception 'bad phone'; end if;
  if coalesce(p_price,0) < 100 or p_price > 100000 then raise exception 'price out of range'; end if;
  if p_photo is not null and length(p_photo) > 400000 then raise exception 'photo too large'; end if;
  if exists (select 1 from public.guides where guide_key = p_key) then raise exception 'you already have a guide profile'; end if;
  insert into public.guides(name,city,bio,languages,price_per_day,license_no,phone,photo,guide_key,status)
  values (p_name,p_city,p_bio,p_languages,p_price,p_license,p_phone,p_photo,p_key,'pending') returning id into gid;
  return gid;
end $f$;

-- 4. delete_own_guide: a guide deletes their own profile (proven by id + key).
--    References go with the profile; bookings keep their rows (tourist side stays intact,
--    the tourist_bookings view left-joins so a missing guide shows no name).
create or replace function public.delete_own_guide(p_guide uuid, p_key text)
returns boolean language plpgsql security definer set search_path = 'public' as $f$
begin
  if not exists (select 1 from public.guides where id = p_guide and guide_key = p_key) then
    raise exception 'not your profile'; end if;
  delete from public.guide_references where guide_id = p_guide;
  delete from public.guides where id = p_guide;
  return true;
end $f$;
grant execute on function public.delete_own_guide(uuid, text) to anon;

notify pgrst, 'reload schema';

-- NOTE FOR REVIEWER: sections 1-3 are create or replace of EXISTING functions.
-- The bodies above were written from the current client call shapes (register_guide params
-- p_name..p_key; create_post p_parent..p_photo; create_booking 9 params with p_city default).
-- Before applying, diff against the live definitions (pg_get_functiondef) to make sure no
-- existing logic (badges, verification fields, media columns) is dropped: if the live version
-- has more columns/logic, merge the new checks into it instead of replacing blindly.
-- Verification after apply (as anon):
--   create_post with a 3000-char body must fail 'post must be 1-2000 chars';
--   6th top-level post within an hour must fail 'too many posts';
--   4th open request with the same key must fail 'you already have 3 open requests';
--   delete_own_guide with a wrong key must fail 'not your profile'.
