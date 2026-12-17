-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Deleting a profile or a post must not take other people's replies with it.
--
-- The defect: posts.parent_id references posts(id) on delete cascade
-- (db/migration-20261203-verification-community.sql:61), and both deletion paths ran a hard
-- delete on the author's posts (db/20261208-guide-purge.sql:38 for a guide profile,
-- db/migration-20261203-verification-community.sql:106 for a single post). So removing a guide
-- profile erased every reply other people had written under that guide's posts.
--
-- The fix: a post is soft-deleted. Its body and photo go, the row stays, and the replies under it
-- stay readable. A post with no replies left is dropped from the feed. Every delete is scoped to
-- the author's own key, as before.

alter table public.posts add column if not exists deleted_at timestamptz;
-- The words and the photo are removed from the row itself, not only hidden by a filter: a deleted
-- post keeps no content. body was NOT NULL, so it has to allow null before it can be emptied that way.
alter table public.posts alter column body drop not null;
create index if not exists posts_deleted_idx on public.posts(deleted_at) where deleted_at is not null;

-- Direct table reads never see a deleted post; the list functions below decide what to show.
alter policy read_posts on public.posts using (not blocked and review_state <> 'hidden' and deleted_at is null);

-- A post with replies stays in the feed as a tombstone (empty body), so the replies under it can
-- still be opened. A deleted post with no live reply is not listed at all.
create or replace function public.list_posts(p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text,
              body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind,
         case when p.deleted_at is null then p.author_name else '' end,
         p.guide_id, p.city,
         case when p.deleted_at is null then p.body else '' end,
         case when p.deleted_at is null then p.photo else null end,
         p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p
  where p.parent_id is null
    and not p.blocked and p.review_state <> 'hidden'
    and (p.deleted_at is null
         or exists (select 1 from posts r
                    where r.parent_id = p.id and r.deleted_at is null
                      and not r.blocked and r.review_state <> 'hidden'))
  order by p.created_at desc limit 100;
$f$;

create or replace function public.list_replies(p_post uuid, p_key text default null, p_key2 text default null)
returns table(id uuid, parent_id uuid, author_kind text, author_name text, guide_id uuid, city text,
              body text, photo text, created_at timestamptz, is_mine boolean)
language sql security definer set search_path = public as $f$
  select p.id, p.parent_id, p.author_kind, p.author_name, p.guide_id, p.city, p.body, p.photo, p.created_at,
         (p.author_key = p_key or (p_key2 is not null and p.author_key = p_key2))
  from posts p where p.parent_id = p_post and p.deleted_at is null
    and not p.blocked and p.review_state <> 'hidden'
  order by p.created_at asc limit 200;
$f$;

-- One post: soft delete, and only the author's own row.
create or replace function public.delete_own_post(p_post uuid, p_key text) returns void
language plpgsql security definer set search_path = public as $f$
begin
  update public.posts set deleted_at = now(), body = null, photo = null
  where id = p_post and author_key = p_key and deleted_at is null;
end $f$;

-- A guide profile: the guide's own posts become tombstones; other people's replies stay.
-- Same rules as before for everything else (accepted trips block the delete, unaccepted requests
-- are cancelled, the tourist keeps the booking without the guide's words).
create or replace function public.purge_guide_rows(p_guide uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_key text; nb int := 0; ncancel int := 0; np int := 0; ng int := 0;
begin
  select guide_key into v_key from public.guides where id = p_guide;
  if v_key is null then raise exception 'guide not found'; end if;
  if exists (select 1 from public.bookings where guide_id = p_guide and status = 'accepted') then
    raise exception 'you have an accepted trip - finish or cancel it first'; end if;
  update public.bookings set status = 'cancelled' where guide_id = p_guide and status = 'requested';
  get diagnostics ncancel = row_count;
  update public.bookings set guide_id = null, rating = null, review = null where guide_id = p_guide;
  get diagnostics nb = row_count;
  update public.posts set deleted_at = now(), body = null, photo = null
    where author_key = v_key and deleted_at is null;
  get diagnostics np = row_count;
  delete from public.guides where id = p_guide; get diagnostics ng = row_count;
  return json_build_object('bookings_unlinked', nb, 'requests_cancelled', ncancel,
                           'posts_deleted', np, 'guide', ng);
end $$;
revoke all on function public.purge_guide_rows(uuid) from anon, authenticated;

grant execute on function public.list_posts(text, text) to anon;
grant execute on function public.list_replies(uuid, text, text) to anon;
grant execute on function public.delete_own_post(uuid, text) to anon;
