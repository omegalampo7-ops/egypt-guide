-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Security fix (Dec 3). Run once as postgres.

-- 1. Posts: never return author_key (it is the delete password). Return is_mine instead.
drop function if exists public.list_posts();
drop function if exists public.list_replies(uuid);
create or replace function public.list_posts(p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text, body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id is null and not p.blocked and p.reports < 3 order by p.created_at desc limit 100;
$f$;
create or replace function public.list_replies(p_post uuid, p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text, body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id = p_post and not p.blocked and p.reports < 3 order by p.created_at asc limit 200;
$f$;
grant execute on function public.list_posts(text, text) to anon;
grant execute on function public.list_replies(uuid, text, text) to anon;

-- 2. References: never return the tourist contact.
drop function if exists public.guide_references_list(uuid);
create or replace function public.guide_references_list(p_guide uuid)
returns table(tourist_name text, note text, created_at timestamptz)
language sql security definer set search_path = public as $f$
  select r.tourist_name, r.note, r.created_at from guide_references r where r.guide_id = p_guide order by r.created_at desc limit 20;
$f$;
grant execute on function public.guide_references_list(uuid) to anon;

-- 4. Media bucket is unused by the app: make it private and remove anon policies.
update storage.buckets set public = false where id = 'media';
drop policy if exists media_read on storage.objects;
drop policy if exists media_write on storage.objects;

-- 3. guides: replace any table-wide select with column grants on public fields only.
revoke select on public.guides from anon;
revoke select on public.guides from public;
grant select (id, name, city, bio, languages, price_per_day, photo, rating_sum, rating_count, trips_count)
  on public.guides to anon;
-- Closed to anon: guide_key, phone, license_no, license_photo, intro_video.
-- Public views of those go through security definer functions (guide_badges etc).

notify pgrst, 'reload schema';

-- Report resulting state.
select grantee, column_name, privilege_type from information_schema.column_privileges
  where table_schema='public' and table_name='guides' and grantee in ('anon','public') order by column_name;
select grantee, privilege_type from information_schema.table_privileges
  where table_schema='public' and table_name in ('guides','posts','bookings','guide_references') and grantee='anon';
select count(*) as guides from public.guides;
select count(*) as posts, count(*) filter (where parent_id is null) as top_level from public.posts;
select count(*) as bookings from public.bookings;
select count(*) as refs from public.guide_references;
select id, public from storage.buckets;
select policyname, tablename from pg_policies where schemaname in ('public','storage') order by 2,1;
