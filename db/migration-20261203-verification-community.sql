-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Egypt Guide: verification layers + community (Dec 3)
alter table public.guides
  add column if not exists license_photo text,
  add column if not exists intro_video text,
  add column if not exists license_checked boolean not null default false,
  add column if not exists identity_checked boolean not null default false;

alter table public.bookings
  add column if not exists responded_at timestamptz;

create or replace function public.bookings_response_stamp() returns trigger
language plpgsql as $f$
begin
  if old.status = 'requested' and new.status <> 'requested' and new.responded_at is null then
    new.responded_at := now();
  end if;
  return new;
end $f$;
drop trigger if exists trg_responded on public.bookings;
create trigger trg_responded before update on public.bookings
for each row execute function public.bookings_response_stamp();

create or replace function public.enforce_completed_review() returns trigger
language plpgsql as $f$
begin
  if new.rating is not null and old.rating is null and new.status <> 'completed' then
    raise exception 'Reviews are only for completed trips';
  end if;
  return new;
end $f$;
drop trigger if exists trg_review on public.bookings;
create trigger trg_review before update on public.bookings
for each row execute function public.enforce_completed_review();

create or replace function public.cancel_booking(p_booking uuid, p_key text) returns void
language plpgsql security definer set search_path = public as $f$
begin
  update bookings set status = 'cancelled'
  where id = p_booking and tourist_key = p_key and status in ('requested','accepted');
end $f$;

create table if not exists public.guide_references (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null references public.guides(id) on delete cascade,
  tourist_name text not null,
  contact text,
  note text,
  created_at timestamptz not null default now()
);
alter table public.guide_references enable row level security;
drop policy if exists read_refs on public.guide_references;
create policy read_refs on public.guide_references for select using (true);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid references public.posts(id) on delete cascade,
  author_kind text not null check (author_kind in ('tourist','guide')),
  author_name text not null,
  author_key text not null,
  guide_id uuid references public.guides(id) on delete set null,
  city text,
  body text not null,
  photo text,
  reports integer not null default 0,
  blocked boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.posts enable row level security;
drop policy if exists read_posts on public.posts;
create policy read_posts on public.posts for select using (not blocked and reports < 3);

create or replace function public.create_post(p_parent uuid, p_kind text, p_name text, p_key text, p_city text, p_body text, p_photo text)
returns uuid language plpgsql security definer set search_path = public as $f$
declare g uuid; pid uuid;
begin
  if p_kind = 'guide' then
    select id into g from guides where guide_key = p_key and status = 'approved';
    if g is null then raise exception 'not an approved guide'; end if;
  end if;
  insert into posts(parent_id, author_kind, author_name, author_key, guide_id, city, body, photo)
  values (p_parent, p_kind, left(p_name, 60), p_key, g, p_city, p_body, p_photo) returning id into pid;
  return pid;
end $f$;

create or replace function public.list_posts() returns setof posts
language sql security definer set search_path = public as $f$
  select * from posts where parent_id is null and not blocked and reports < 3 order by created_at desc limit 100;
$f$;

create or replace function public.list_replies(p_post uuid) returns setof posts
language sql security definer set search_path = public as $f$
  select * from posts where parent_id = p_post and not blocked and reports < 3 order by created_at asc limit 200;
$f$;

create or replace function public.report_post(p_post uuid) returns void
language plpgsql security definer set search_path = public as $f$
begin update posts set reports = reports + 1 where id = p_post; end $f$;

create or replace function public.delete_own_post(p_post uuid, p_key text) returns void
language plpgsql security definer set search_path = public as $f$
begin delete from posts where id = p_post and author_key = p_key; end $f$;

create or replace function public.add_guide_reference(p_key text, p_tourist_name text, p_contact text, p_note text)
returns uuid language plpgsql security definer set search_path = public as $f$
declare g uuid; rid uuid;
begin
  select id into g from guides where guide_key = p_key;
  if g is null then raise exception 'bad key'; end if;
  insert into guide_references(guide_id, tourist_name, contact, note)
  values (g, left(p_tourist_name, 60), p_contact, p_note) returning id into rid;
  return rid;
end $f$;

create or replace function public.guide_references_list(p_guide uuid) returns setof guide_references
language sql security definer set search_path = public as $f$
  select * from guide_references where guide_id = p_guide order by created_at desc limit 20;
$f$;

create or replace function public.guide_add_media(p_key text, p_license_photo text, p_intro_video text) returns void
language plpgsql security definer set search_path = public as $f$
begin
  update guides set
    license_photo = coalesce(p_license_photo, license_photo),
    intro_video = coalesce(p_intro_video, intro_video)
  where guide_key = p_key;
end $f$;

create or replace function public.guide_badges(p_guide uuid) returns json
language sql security definer set search_path = public as $f$
  select json_build_object(
    'license_checked', g.license_checked,
    'identity_checked', g.identity_checked,
    'has_license_photo', g.license_photo is not null,
    'has_intro_video', g.intro_video is not null,
    'intro_video', g.intro_video,
    'trips', g.trips_count,
    'avg_response_minutes', (select round(avg(extract(epoch from (responded_at - created_at)) / 60)) from bookings where guide_id = g.id and responded_at is not null),
    'cancellation_rate', (select round(100.0 * count(*) filter (where status = 'cancelled') / nullif(count(*), 0)) from bookings where guide_id = g.id),
    'references', (select count(*) from guide_references r where r.guide_id = g.id)
  ) from guides g where g.id = p_guide;
$f$;

grant execute on function public.cancel_booking(uuid, text) to anon;
grant execute on function public.create_post(uuid, text, text, text, text, text, text) to anon;
grant execute on function public.list_posts() to anon;
grant execute on function public.list_replies(uuid) to anon;
grant execute on function public.report_post(uuid) to anon;
grant execute on function public.delete_own_post(uuid, text) to anon;
grant execute on function public.add_guide_reference(text, text, text, text) to anon;
grant execute on function public.guide_references_list(uuid) to anon;
grant execute on function public.guide_add_media(text, text, text) to anon;
grant execute on function public.guide_badges(uuid) to anon;

insert into storage.buckets (id, name, public) values ('media', 'media', true) on conflict (id) do nothing;
drop policy if exists media_read on storage.objects;
create policy media_read on storage.objects for select to anon using (bucket_id = 'media');
drop policy if exists media_write on storage.objects;
create policy media_write on storage.objects for insert to anon with check (bucket_id = 'media');

notify pgrst, 'reload schema';
