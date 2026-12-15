-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

\set ON_ERROR_STOP on
\echo '== 1. create_post as a tourist (random key)'
select public.create_post(null,'tourist','Test Tourist','proof-key-aaaa1111','Cairo','proof post, please ignore',null) as post_id \gset
\echo post_id = :post_id
\echo '== 2. blocked word is refused'
do $$ begin
  begin
    perform public.create_post(null,'tourist','Test Tourist','proof-key-aaaa1111','Cairo','كازينو ربح سريع',null);
    raise notice 'BLOCKED-WORD TEST FAILED: post was accepted';
  exception when others then raise notice 'blocked word refused: %', sqlerrm;
  end;
end $$;
\echo '== 3. three distinct reporters'
select public.report_post(:'post_id','reporter-1111','spam','first');
select public.report_post(:'post_id','reporter-2222','fake','second');
select public.report_post(:'post_id','reporter-3333','abuse','third');
\echo '== 4. the post row after three reports'
select reports, review_state, blocked from public.posts where id = :'post_id';
\echo '== 5. is it still in the feed? (list_posts)'
select count(*) as in_feed from public.list_posts('proof-key-aaaa1111') where id = :'post_id';
\echo '== 6. one reporter cannot report twice'
select public.report_post(:'post_id','reporter-1111','spam','again');
select reports from public.posts where id = :'post_id';
\echo '== 7. admin queue (temp admin key inserted for the test)'
insert into public.admin_keys(k) values ('proof-admin-key-9999');
select jsonb_pretty(public.admin_reports('proof-admin-key-9999')::jsonb) as queue;
\echo '== 8. admin hides it, with a reason'
select public.admin_moderate('proof-admin-key-9999', :'post_id', 'hide', 'proof: test hide');
select count(*) as in_feed_after_hide from public.list_posts('proof-key-aaaa1111') where id = :'post_id';
select review_state, review_note, reviewed_at is not null as stamped from public.posts where id = :'post_id';
\echo '== 9. admin keeps it: back to visible, reports cleared'
select public.admin_moderate('proof-admin-key-9999', :'post_id', 'keep', 'proof: test keep');
select count(*) as in_feed_after_keep from public.list_posts('proof-key-aaaa1111') where id = :'post_id';
select reports, review_state from public.posts where id = :'post_id';
\echo '== 10. audit trail'
select action, reason from public.moderation_actions where post_id = :'post_id' order by id;
\echo '== 11. nothing is kept: rollback'
rollback;
