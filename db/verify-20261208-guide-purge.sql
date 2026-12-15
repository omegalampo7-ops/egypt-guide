-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Checks after db/20261208-guide-purge.sql is applied. Read-only except the last block, which builds
-- two test rows, calls purge_guide_rows once, prints what happened to each row, and rolls everything
-- back so nothing test-shaped stays in the database.

-- 1. the column
select 'column' as check, column_name, data_type
  from information_schema.columns
 where table_schema = 'public' and table_name = 'deletion_requests' and column_name = 'guide_id';

-- 2. the four functions
select p.proname as fn, pg_get_function_identity_arguments(p.oid) as args
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.proname in ('purge_guide_rows','delete_own_guide','create_guide_deletion_request','admin_purge_install')
 order by 1;

-- 3. behaviour on one test guide with one requested and one completed booking, and one post
begin;

with g as (
  insert into public.guides (name, city, bio, languages, price_per_day, license_no, phone, photo, guide_key, status)
  values ('TEST purge','Cairo','x','ar',100,'TEST-PURGE-1','00000000000','x','testkey-purge-1','approved')
  returning id
), b as (
  insert into public.bookings (guide_id, tourist_name, tourist_contact, tourist_key, start_date, days, people, status, agreed_price)
  select id, 'TEST tourist 1', '01000000000', 'testkey-tourist-1', current_date + 1, 1, 1, 'requested', 0 from g
  union all
  select id, 'TEST tourist 2', '01000000001', 'testkey-tourist-2', current_date - 5, 1, 1, 'completed', 100 from g
  returning id
), p as (
  insert into public.posts (author_kind, author_name, author_key, body, city)
  select 'guide', 'TEST purge', 'testkey-purge-1', 'TEST post', 'Cairo' from g returning id
)
update public.bookings set rating = 5, review = 'TEST review'
 where tourist_key = 'testkey-tourist-2';

select public.purge_guide_rows((select id from public.guides where license_no = 'TEST-PURGE-1')) as purge_result;

select tourist_key, status, (guide_id is null) as guide_unlinked, rating, review
  from public.bookings
 where tourist_key in ('testkey-tourist-1','testkey-tourist-2')
 order by tourist_key;

select count(*) as guide_rows_left from public.guides where license_no = 'TEST-PURGE-1';
select count(*) as posts_left from public.posts where author_key = 'testkey-purge-1';

rollback;
