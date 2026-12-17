-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Proves one thing: deleting a guide profile keeps the replies other people wrote under that
-- guide's posts. Run it before db/20261217-soft-delete-posts.sql and it fails; run it after and it
-- passes. Everything happens inside a transaction that is rolled back, so nothing test-shaped stays.
--
--   psql "$DB" -f db/verify-20261217-soft-delete.sql
--
-- Expect on failure: ERROR: FAIL: the tourist reply was deleted with the guide profile

begin;

-- A guide with one post, and a tourist who replied to that post.
insert into public.guides (name, city, bio, languages, price_per_day, license_no, phone, photo, guide_key, status)
values ('TEST soft delete','Cairo','x','ar',100,'TEST-SOFTDEL-1','00000000000','x','testkey-softdel-guide','approved');

insert into public.posts (author_kind, author_name, author_key, guide_id, body, city)
select 'guide', 'TEST soft delete', 'testkey-softdel-guide', id, 'TEST guide post', 'Cairo'
  from public.guides where license_no = 'TEST-SOFTDEL-1';

insert into public.posts (parent_id, author_kind, author_name, author_key, body)
select id, 'tourist', 'TEST tourist', 'testkey-softdel-tourist', 'TEST reply by someone else'
  from public.posts where author_key = 'testkey-softdel-guide';

-- The guide deletes their profile.
select public.purge_guide_rows((select id from public.guides where license_no = 'TEST-SOFTDEL-1')) as purge_result;

do $$
declare
  v_post uuid;
  v_reply uuid;
  v_guide_rows int;
  v_body text;
  v_visible int;
begin
  select id into v_post from public.posts where author_key = 'testkey-softdel-guide';
  select id into v_reply from public.posts where author_key = 'testkey-softdel-tourist';

  if v_reply is null then
    raise exception 'FAIL: the tourist reply was deleted with the guide profile';
  end if;
  if v_post is null then
    raise exception 'FAIL: the guide post row is gone instead of being kept as a tombstone';
  end if;
  select body into v_body from public.posts where id = v_post;
  if coalesce(v_body, '') <> '' then
    raise exception 'FAIL: the guide post body survived the delete';
  end if;
  select count(*) into v_visible from public.list_replies(v_post, null, null);
  if v_visible < 1 then
    raise exception 'FAIL: the tourist reply exists but list_replies does not return it';
  end if;
  select count(*) into v_guide_rows from public.guides where license_no = 'TEST-SOFTDEL-1';
  if v_guide_rows <> 0 then
    raise exception 'FAIL: the guide row survived the delete';
  end if;
  raise notice 'PASS: guide gone, guide post tombstoned, other people''s reply kept and visible';
end $$;

-- One row that says what happened, so the result panel shows it without reading the log.
select 'PASS' as result,
       (select count(*) from public.posts where author_key = 'testkey-softdel-tourist') as replies_kept,
       (select count(*) from public.posts where author_key = 'testkey-softdel-guide') as guide_post_rows,
       (select coalesce(body, '') = '' from public.posts where author_key = 'testkey-softdel-guide') as guide_post_emptied,
       (select count(*) from public.guides where license_no = 'TEST-SOFTDEL-1') as guide_rows;

rollback;
