-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Egypt Guide public schema, captured live on 2026-12-05 immediately before the moderation migration.
-- Server: PostgreSQL 17.12 on aarch64-unknown-linu. Connection: Supavisor pooler aws-1-eu-west-1 (the direct db host is IPv6-only).
-- This file is the rollback reference: the read policy and the two list functions can be put back verbatim.

=== read policy on public.posts, as it was ===
alter policy read_posts on public.posts using (((NOT blocked) AND (reports < 3)));

=== row counts at capture ===
-- posts: 6
-- guides: 6
-- bookings: 0
-- admin_keys: 1
-- app_installs: 16
-- guide_references: 0

=== columns ===
admin_keys.k text not null
app_installs.install_id text not null
app_installs.first_seen timestamp with time zone not null default now()
app_installs.last_seen timestamp with time zone not null default now()
app_installs.opens integer not null default 1
app_installs.platform text
bookings.id uuid not null default gen_random_uuid()
bookings.guide_id uuid
bookings.tourist_name text not null
bookings.tourist_contact text not null
bookings.tourist_key text not null
bookings.start_date date not null
bookings.days integer not null
bookings.people integer not null default 1
bookings.notes text
bookings.status text not null default 'requested'::text
bookings.pay_method text not null default 'cash'::text
bookings.agreed_price integer not null
bookings.rating integer
bookings.review text
bookings.created_at timestamp with time zone not null default now()
bookings.responded_at timestamp with time zone
bookings.city text
guide_references.id uuid not null default gen_random_uuid()
guide_references.guide_id uuid not null
guide_references.tourist_name text not null
guide_references.contact text
guide_references.note text
guide_references.created_at timestamp with time zone not null default now()
guides.id uuid not null default gen_random_uuid()
guides.name text not null
guides.city text not null
guides.bio text
guides.languages text
guides.price_per_day integer not null
guides.license_no text not null
guides.phone text not null
guides.photo text
guides.guide_key text not null
guides.status text not null default 'pending'::text
guides.rating_sum integer not null default 0
guides.rating_count integer not null default 0
guides.trips_count integer not null default 0
guides.created_at timestamp with time zone not null default now()
guides.license_photo text
guides.intro_video text
guides.license_checked boolean not null default false
guides.identity_checked boolean not null default false
posts.id uuid not null default gen_random_uuid()
posts.parent_id uuid
posts.author_kind text not null
posts.author_name text not null
posts.author_key text not null
posts.guide_id uuid
posts.city text
posts.body text not null default ''::text
posts.photo text
posts.reports integer not null default 0
posts.blocked boolean not null default false
posts.created_at timestamp with time zone not null default now()

=== functions before the migration (public) ===
CREATE OR REPLACE FUNCTION public.accept_open_request(p_guide uuid, p_key text, p_booking uuid, p_price integer)
 RETURNS TABLE(tourist_name text, tourist_contact text, notes text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
end $function$
;
CREATE OR REPLACE FUNCTION public.add_guide_reference(p_key text, p_tourist_name text, p_contact text, p_note text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ declare g uuid; rid uuid; begin select id into g from guides where guide_key = p_key; if g is null then raise exception 'bad key'; end if; insert into guide_references(guide_id, tourist_name, contact, note) values (g, left(p_tourist_name, 60), p_contact, p_note) returning id into rid; return rid; end $function$
;
CREATE OR REPLACE FUNCTION public.admin_pending_guides(p_key text)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not exists (select 1 from admin_keys where k = p_key) then
    raise exception 'not authorized';
  end if;
  return coalesce((
    select json_agg(json_build_object(
      'id', g.id, 'name', g.name, 'city', g.city, 'license_no', g.license_no,
      'photo', g.photo, 'status', g.status, 'created_at', g.created_at) order by g.created_at)
    from guides g where g.status = 'pending'), '[]'::json);
end $function$
;
CREATE OR REPLACE FUNCTION public.admin_set_guide_status(p_key text, p_guide text, p_status text)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
end $function$
;
CREATE OR REPLACE FUNCTION public.app_ping(p_install text, p_platform text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_install is null or length(p_install) < 8 or length(p_install) > 64 then
    raise exception 'bad install id';
  end if;
  insert into public.app_installs(install_id, platform) values (p_install, p_platform)
  on conflict (install_id) do update set last_seen = now(), opens = public.app_installs.opens + 1;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.bookings_response_stamp()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$ begin if old.status = 'requested' and new.status <> 'requested' and new.responded_at is null then new.responded_at := now(); end if; return new; end $function$
;
CREATE OR REPLACE FUNCTION public.cancel_booking(p_booking uuid, p_key text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ begin update bookings set status = 'cancelled' where id = p_booking and tourist_key = p_key and status in ('requested','accepted'); end $function$
;
CREATE OR REPLACE FUNCTION public.create_booking(p_guide uuid, p_name text, p_contact text, p_key text, p_start date, p_days integer, p_people integer, p_notes text, p_city text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare g public.guides; bid uuid;
begin
  if length(coalesce(p_key,'')) < 8 then raise exception 'bad key'; end if;
  if length(coalesce(p_name,'')) < 2 or length(p_name) > 80 then raise exception 'name must be 2-80 chars'; end if;
  if length(coalesce(p_contact,'')) < 5 or length(p_contact) > 60 then raise exception 'contact must be 5-60 chars'; end if;
  if p_days is null or p_days < 1 or p_days > 60 then raise exception 'days must be 1-60'; end if;
  if p_people is not null and (p_people < 1 or p_people > 30) then raise exception 'people must be 1-30'; end if;
  if coalesce(p_notes,'') <> '' and length(p_notes) > 500 then raise exception 'notes too long'; end if;
  if p_city is not null and length(p_city) > 40 then raise exception 'city too long'; end if;
  if p_start is null or p_start < current_date - 1 then raise exception 'bad date'; end if;
  if (select count(*) from bookings where tourist_key = p_key and created_at > now() - interval '1 hour') >= 5 then
    raise exception 'too many requests - wait a bit'; end if;
  if p_guide is null then
    if (select count(*) from bookings where tourist_key = p_key and guide_id is null and status = 'requested') >= 3 then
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
end $function$
;
CREATE OR REPLACE FUNCTION public.create_post(p_parent uuid, p_kind text, p_name text, p_key text, p_city text, p_body text, p_photo text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare g uuid; pid uuid;
begin
  if length(coalesce(p_key,'')) < 6 then raise exception 'bad key'; end if;
  if length(trim(coalesce(p_name,''))) < 1 then raise exception 'name required'; end if;
  if length(trim(coalesce(p_body,''))) < 1 or length(p_body) > 2000 then raise exception 'post must be 1-2000 chars'; end if;
  if coalesce(p_kind,'') not in ('tourist','guide') then raise exception 'bad kind'; end if;
  if p_city is not null and length(p_city) > 40 then raise exception 'city too long'; end if;
  if p_photo is not null and length(p_photo) > 400000 then raise exception 'photo too large'; end if;
  if p_kind = 'guide' then
    select id into g from guides where guide_key = p_key and status = 'approved';
    if g is null then raise exception 'not an approved guide'; end if;
  end if;
  if p_parent is null then
    if (select count(*) from posts where author_key = p_key and parent_id is null and created_at > now() - interval '1 hour') >= 5 then
      raise exception 'too many posts - wait a bit'; end if;
  else
    if (select count(*) from posts where author_key = p_key and parent_id is not null and created_at > now() - interval '1 hour') >= 10 then
      raise exception 'too many replies - wait a bit'; end if;
  end if;
  insert into posts(parent_id, author_kind, author_name, author_key, guide_id, city, body, photo)
  values (p_parent, p_kind, left(p_name, 60), p_key, g, p_city, p_body, p_photo) returning id into pid;
  return pid;
end $function$
;
CREATE OR REPLACE FUNCTION public.delete_own_guide(p_guide uuid, p_key text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if length(coalesce(p_key,'')) < 6 or not exists (select 1 from public.guides where id = p_guide and guide_key = p_key) then
    raise exception 'not your profile'; end if;
  if exists (select 1 from public.bookings where guide_id = p_guide and status = 'accepted') then
    raise exception 'you have an accepted trip - finish or cancel it first'; end if;
  update public.bookings set status = 'cancelled' where guide_id = p_guide and status = 'requested';
  update public.bookings set guide_id = null where guide_id = p_guide;
  delete from public.posts where author_key = p_key;
  delete from public.guides where id = p_guide;
  return true;
end $function$
;
CREATE OR REPLACE FUNCTION public.delete_own_post(p_post uuid, p_key text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ begin delete from posts where id = p_post and author_key = p_key; end $function$
;
CREATE OR REPLACE FUNCTION public.guide_add_media(p_key text, p_license_photo text, p_intro_video text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ begin update guides set license_photo = coalesce(p_license_photo, license_photo), intro_video = coalesce(p_intro_video, intro_video) where guide_key = p_key; end $function$
;
CREATE OR REPLACE FUNCTION public.guide_badges(p_guide uuid)
 RETURNS json
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ select json_build_object( 'license_checked', g.license_checked, 'identity_checked', g.identity_checked, 'has_license_photo', g.license_photo is not null, 'has_intro_video', g.intro_video is not null, 'intro_video', g.intro_video, 'trips', g.trips_count, 'avg_response_minutes', (select round(avg(extract(epoch from (responded_at - created_at)) / 60)) from bookings where guide_id = g.id and responded_at is not null), 'cancellation_rate', (select round(100.0 * count(*) filter (where status = 'cancelled') / nullif(count(*), 0)) from bookings where guide_id = g.id), 'references', (select count(*) from guide_references r where r.guide_id = g.id) ) from guides g where g.id = p_guide; $function$
;
CREATE OR REPLACE FUNCTION public.guide_references_list(p_guide uuid)
 RETURNS TABLE(tourist_name text, note text, created_at timestamp with time zone)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select r.tourist_name, r.note, r.created_at from guide_references r where r.guide_id = p_guide order by r.created_at desc limit 20;
$function$
;
CREATE OR REPLACE FUNCTION public.guide_requests(p_guide uuid, p_key text)
 RETURNS TABLE(id uuid, tourist_name text, tourist_contact text, status text, start_date date, days integer, people integer, notes text, agreed_price integer, rating integer, review text, created_at timestamp with time zone)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select b.id, b.tourist_name, b.tourist_contact, b.status, b.start_date, b.days, b.people, b.notes, b.agreed_price, b.rating, b.review, b.created_at
 from public.bookings b join public.guides g on g.id = b.guide_id
 where g.id = p_guide and g.guide_key = p_key and g.status = 'approved' order by b.created_at desc;
$function$
;
CREATE OR REPLACE FUNCTION public.guide_set_status(p_guide uuid, p_key text, p_booking uuid, p_status text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare b public.bookings;
begin
 perform 1 from public.guides where id = p_guide and guide_key = p_key and status = 'approved';
 if not found then raise exception 'not allowed'; end if;
 select * into b from public.bookings where id = p_booking and guide_id = p_guide;
 if not found then raise exception 'no booking'; end if;
 if b.status = 'requested' and p_status in ('accepted','declined') then
   update public.bookings set status = p_status where id = p_booking;
 elsif b.status = 'accepted' and p_status = 'completed' then
   update public.bookings set status = 'completed' where id = p_booking;
   update public.guides set trips_count = trips_count + 1 where id = p_guide;
 else raise exception 'bad transition'; end if;
 return p_status;
end $function$
;
CREATE OR REPLACE FUNCTION public.guide_state(p_guide uuid, p_key text)
 RETURNS TABLE(status text, rating_sum integer, rating_count integer, trips_count integer)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
 select g.status, g.rating_sum, g.rating_count, g.trips_count from public.guides g where g.id = p_guide and g.guide_key = p_key;
$function$
;
CREATE OR REPLACE FUNCTION public.list_posts(p_key text DEFAULT NULL::text, p_key2 text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text, body text, photo text, created_at timestamp with time zone, is_mine boolean)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id is null and not p.blocked and p.reports < 3 order by p.created_at desc limit 100;
$function$
;
CREATE OR REPLACE FUNCTION public.list_replies(p_post uuid, p_key text DEFAULT NULL::text, p_key2 text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text, body text, photo text, created_at timestamp with time zone, is_mine boolean)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id = p_post and not p.blocked and p.reports < 3 order by p.created_at asc limit 200;
$function$
;
CREATE OR REPLACE FUNCTION public.open_requests(p_guide uuid, p_key text)
 RETURNS TABLE(id uuid, city text, start_date date, days integer, people integer, created_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not exists (select 1 from public.guides gg where gg.id = p_guide and gg.guide_key = p_key and gg.status = 'approved') then
    raise exception 'not an approved guide';
  end if;
  return query
    select b.id, b.city, b.start_date, b.days, b.people, b.created_at
    from public.bookings b
    where b.guide_id is null and b.status = 'requested'
    order by b.created_at desc limit 50;
end $function$
;
CREATE OR REPLACE FUNCTION public.rate_booking(p_booking uuid, p_key text, p_stars integer, p_review text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare b public.bookings;
begin
 select * into b from public.bookings where id = p_booking and tourist_key = p_key;
 if not found then raise exception 'not allowed'; end if;
 if b.status <> 'completed' or b.rating is not null then raise exception 'cannot rate'; end if;
 if p_stars < 1 or p_stars > 5 then raise exception 'bad stars'; end if;
 update public.bookings set rating = p_stars, review = left(p_review, 500) where id = p_booking;
 update public.guides set rating_sum = rating_sum + p_stars, rating_count = rating_count + 1 where id = b.guide_id;
end $function$
;
CREATE OR REPLACE FUNCTION public.register_guide(p_name text, p_city text, p_bio text, p_languages text, p_price integer, p_license text, p_phone text, p_photo text, p_key text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare gid uuid;
begin
  if length(coalesce(p_key,'')) < 6 then raise exception 'bad key'; end if;
  if exists (select 1 from public.guides where guide_key = p_key) then raise exception 'you already have a guide profile'; end if;
  if (select count(*) from public.guides where created_at > now() - interval '1 hour') >= 20 then
    raise exception 'too many sign-ups right now - try later'; end if;
  insert into public.guides(name,city,bio,languages,price_per_day,license_no,phone,photo,guide_key)
  values (p_name,p_city,p_bio,p_languages,p_price,p_license,p_phone,p_photo,p_key) returning id into gid;
  return gid;
end $function$
;
CREATE OR REPLACE FUNCTION public.report_post(p_post uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$ begin update posts set reports = reports + 1 where id = p_post; end $function$
;
CREATE OR REPLACE FUNCTION public.tourist_bookings(p_key text)
 RETURNS TABLE(id uuid, guide_id uuid, guide_name text, guide_phone text, status text, start_date date, days integer, people integer, notes text, agreed_price integer, rating integer, review text, created_at timestamp with time zone)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select b.id, b.guide_id, coalesce(g.name, 'Open request - waiting for a guide'),
   case when b.status in ('accepted','completed') then g.phone else null end,
   b.status, b.start_date, b.days, b.people, b.notes, b.agreed_price, b.rating, b.review, b.created_at
  from public.bookings b left join public.guides g on g.id = b.guide_id
  where length(coalesce(p_key,'')) >= 8 and b.tourist_key = p_key order by b.created_at desc;
$function$
;
