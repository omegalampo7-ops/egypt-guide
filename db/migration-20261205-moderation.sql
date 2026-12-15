-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Moderation: a report count never hides anything. Reports queue a post for an admin, and only an
-- admin key can hide it, with a written reason. Three separate reports move a post to
-- 'under_review' (still visible); it takes a person to take it down.
--
-- Why: the old rule was `reports < 3` inside the read policy, so three taps from anyone made a post
-- vanish with no review and no record. That is a griefing tool, not moderation.

-- 1. State on the post itself.
alter table public.posts add column if not exists review_state text not null default 'visible';
alter table public.posts add constraint posts_review_state_check
  check (review_state in ('visible','under_review','hidden'));
alter table public.posts add column if not exists reviewed_at timestamptz;
alter table public.posts add column if not exists review_note text;

-- 2. Visibility: blocked or admin-hidden only. The report count no longer appears here at all.
-- ALTER POLICY, not drop-and-create: the rule changes in place, so there is no moment where the
-- table has no select policy at all.
alter policy read_posts on public.posts using (not blocked and review_state <> 'hidden');

-- The list functions are SECURITY DEFINER, so they bypass the policy above: the same rule has to
-- live in their bodies, with the same signatures the app already calls. `reports < 3` is removed.
create or replace function public.list_posts(p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text,
              body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id is null and not p.blocked and p.review_state <> 'hidden'
  order by p.created_at desc limit 100;
$f$;

create or replace function public.list_replies(p_post uuid, p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text,
              body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id = p_post and not p.blocked and p.review_state <> 'hidden'
  order by p.created_at asc limit 200;
$f$;

-- 3. One row per report: who, why, when. The API cannot read this table (RLS on, no policies).
create table if not exists public.post_reports (
  id bigserial primary key,
  post_id uuid not null references public.posts(id) on delete cascade,
  reporter_key text not null,
  reason text not null,
  note text,
  created_at timestamptz not null default now(),
  constraint post_reports_reason_check check (reason in ('spam','abuse','fake','contact','other')),
  constraint post_reports_once unique (post_id, reporter_key)
);
alter table public.post_reports enable row level security;
create index if not exists post_reports_post_idx on public.post_reports(post_id);
create index if not exists post_reports_reporter_idx on public.post_reports(reporter_key, created_at desc);
create index if not exists post_reports_recent_idx on public.post_reports(post_id, created_at desc);

-- 4. Every admin decision is a row, kept after the post is gone.
create table if not exists public.moderation_actions (
  id bigserial primary key,
  post_id uuid not null,
  action text not null,
  reason text not null,
  created_at timestamptz not null default now(),
  constraint moderation_actions_action_check check (action in ('hide','keep','unhide'))
);
alter table public.moderation_actions enable row level security;

-- 5. Blocked words, checked on the server so an old client cannot skip the check.
create table if not exists public.banned_words (w text primary key);
alter table public.banned_words enable row level security;
insert into public.banned_words(w) values
  ('قرض'), ('قروض'), ('ربح سريع'), ('كسب فلوس'), ('كازينو'), ('مراهنات'),
  ('casino'), ('viagra'), ('porn'), ('loan offer'), ('crypto giveaway')
on conflict do nothing;

create or replace function public.banned_hit(p_text text) returns text
language sql stable set search_path = public as $f$
  select w from banned_words
  where length(w) >= 3
    and regexp_replace(lower(coalesce(p_text,'')), '(.)\1{2,}', '\1', 'g') ~ ('\m' || lower(w) || '\M')
  limit 1;
$f$;

-- 6. create_post: same signature, plus the blocked-word check.
create or replace function public.create_post(p_parent uuid, p_kind text, p_name text, p_key text, p_city text, p_body text, p_photo text)
returns uuid language plpgsql security definer set search_path = public as $f$
declare g uuid; pid uuid; hit text;
begin
  if p_kind = 'guide' then
    select id into g from guides where guide_key = p_key and status = 'approved';
    if g is null then raise exception 'not an approved guide'; end if;
  end if;
  if p_body is null or length(trim(p_body)) = 0 then raise exception 'empty message'; end if;
  if length(p_body) > 2000 then raise exception 'message too long'; end if;
  hit := banned_hit(p_body);
  if hit is not null then raise exception 'message contains a blocked word'; end if;
  insert into posts(parent_id, author_kind, author_name, author_key, guide_id, city, body, photo)
  values (p_parent, p_kind, left(p_name, 60), p_key, g, p_city, p_body, p_photo) returning id into pid;
  return pid;
end $f$;

-- 7. report_post with a reason, one report per person per post, rate limited.
--    It never hides anything: it records the report and, at three distinct reporters, marks the post
--    'under_review' for the admin queue.
create or replace function public.report_post(p_post uuid, p_reporter text, p_reason text, p_note text default null)
returns json language plpgsql security definer set search_path = public as $f$
declare p record; n int; distinct_reporters int;
begin
  if p_reason not in ('spam','abuse','fake','contact','other') then raise exception 'bad reason'; end if;
  if p_reporter is null or length(p_reporter) < 8 then raise exception 'bad reporter'; end if;
  select id, author_key, review_state, blocked into p from posts where id = p_post;
  if p.id is null then raise exception 'post not found'; end if;
  if p.author_key = p_reporter then raise exception 'you cannot report your own post'; end if;
  if p.blocked or p.review_state = 'hidden' then raise exception 'post not found'; end if;
  select count(*) into n from post_reports where reporter_key = p_reporter and created_at > now() - interval '1 hour';
  if n >= 20 then raise exception 'too many reports, try later'; end if;
  select count(*) into n from post_reports where post_id = p_post and created_at > now() - interval '1 hour';
  if n >= 10 then return json_build_object('ok', true, 'recorded', false, 'state', p.review_state); end if;
  insert into post_reports(post_id, reporter_key, reason, note)
  values (p_post, p_reporter, p_reason, left(coalesce(p_note,''),300))
  on conflict (post_id, reporter_key) do nothing;
  if not found then
    return json_build_object('ok', true, 'recorded', false, 'state', p.review_state);
  end if;
  update posts set reports = reports + 1 where id = p_post;
  select count(distinct reporter_key) into distinct_reporters from post_reports where post_id = p_post;
  if distinct_reporters >= 3 and p.review_state = 'visible' then
    update posts set review_state = 'under_review' where id = p_post;
    return json_build_object('ok', true, 'recorded', true, 'state', 'under_review');
  end if;
  return json_build_object('ok', true, 'recorded', true, 'state', p.review_state);
end $f$;

-- The old one-argument call stays, so a 0.2.3 install's Report button does not error. It records a
-- single anonymous report per post and nothing else.
create or replace function public.report_post(p_post uuid) returns void
language plpgsql security definer set search_path = public as $f$
begin
  insert into post_reports(post_id, reporter_key, reason)
  values (p_post, 'legacy-anon', 'other')
  on conflict (post_id, reporter_key) do nothing;
  if found then update posts set reports = reports + 1 where id = p_post; end if;
end $f$;

-- 8. The admin queue: what is waiting, why, and from how many different people.
create or replace function public.admin_reports(p_key text)
returns json language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by x.reporters desc, x.created_at)
    from (
      select p.id, p.body, p.author_name, p.author_kind, p.city, p.created_at,
             p.reports, p.review_state, p.blocked, p.review_note,
             (select count(distinct r.reporter_key) from post_reports r where r.post_id = p.id) as reporters,
             (select json_agg(json_build_object('reason', r.reason, 'note', r.note, 'at', r.created_at)
                              order by r.created_at desc)
                from (select * from post_reports where post_id = p.id order by created_at desc limit 5) r) as last_reports
      from posts p
      where p.reports > 0 and p.review_state <> 'hidden'
    ) x), '[]'::json);
end $f$;

-- 9. The decision. Hide, keep, or put back. A reason is required and recorded.
create or replace function public.admin_moderate(p_key text, p_post text, p_action text, p_reason text)
returns json language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  if p_action not in ('hide','keep','unhide') then raise exception 'bad action'; end if;
  if p_reason is null or length(trim(p_reason)) < 3 then raise exception 'reason required'; end if;
  if p_post !~ '^[0-9a-fA-F-]{36}$' then raise exception 'post not found'; end if;
  if not exists (select 1 from posts where id = p_post::uuid) then raise exception 'post not found'; end if;
  if p_action = 'hide' then
    update posts set review_state = 'hidden', reviewed_at = now(), review_note = left(p_reason, 300) where id = p_post::uuid;
  else
    update posts set review_state = 'visible', reviewed_at = now(), review_note = left(p_reason, 300),
                     reports = 0 where id = p_post::uuid;
    delete from post_reports where post_id = p_post::uuid;
  end if;
  insert into moderation_actions(post_id, action, reason) values (p_post::uuid, p_action, left(p_reason, 300));
  return json_build_object('ok', true, 'id', p_post, 'action', p_action);
end $f$;

revoke all on function public.report_post(uuid, text, text, text) from public;
revoke all on function public.admin_reports(text) from public;
revoke all on function public.admin_moderate(text, text, text, text) from public;
grant execute on function public.report_post(uuid, text, text, text) to anon;
grant execute on function public.report_post(uuid) to anon;
grant execute on function public.admin_reports(text) to anon;
grant execute on function public.admin_moderate(text, text, text, text) to anon;
