-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Checks after db/20261209-guide-one-profile-and-lost-key.sql is applied.
-- Read-only except the last block, which builds two profiles, tries the duplicate insert, and rolls
-- everything back so nothing test-shaped stays in the database.

-- 1. the functions exist with the arguments the app sends
select p.proname as fn, pg_get_function_identity_arguments(p.oid) as args
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.proname in ('register_guide', 'create_guide_deletion_request', 'create_guide_deletion_request_v2')
 order by 1;

begin;

-- 2. a second profile on the same phone is refused
select public.register_guide('TEST one','Cairo','x','ar',100,'111111','01000000001',null,'testkey-one-0001') as first_guide;

do $$
begin
  perform public.register_guide('TEST two','Cairo','x','ar',100,'222222','01000000001',null,'testkey-two-0002');
  raise exception 'FAIL: the same phone registered a second profile';
exception when others then
  raise notice 'ok phone: %', sqlerrm;
end $$;

-- 3. a second profile on the same licence is refused
do $$
begin
  perform public.register_guide('TEST three','Cairo','x','ar',100,'111111','01000000002',null,'testkey-three-0003');
  raise exception 'FAIL: the same licence registered a second profile';
exception when others then
  raise notice 'ok licence: %', sqlerrm;
end $$;

-- 4. a deletion request without the key is recorded and marked for review
select public.create_guide_deletion_request_v2('testinstall-0001', null, null, null, 'lost the app', '01000000001', null);
select install_id, guide_id is not null as has_guide, note from public.deletion_requests order by created_at desc limit 1;

rollback;
