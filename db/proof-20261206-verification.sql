-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

\set ON_ERROR_STOP on
insert into public.admin_keys(k) values ('proof-verify-key-1234');
select id as gid from public.guides where status='pending' limit 1 \gset
\echo '-- approve with no evidence must fail'
do $$ declare gid uuid; begin
  select id into gid from public.guides where status='pending' limit 1;
  begin perform public.admin_review_guide('proof-verify-key-1234', gid::text, 'approved', null, null);
    raise notice 'FAILED: approved with no evidence';
  exception when others then raise notice 'refused: %', sqlerrm; end;
end $$;
\echo '-- approve with evidence'
select public.admin_review_guide('proof-verify-key-1234', :'gid', 'approved', 'registry', 'Ministry of Tourism and Antiquities registry, entry checked 2026-12-06') as result;
select status, verified_by, evidence_kind, left(evidence_ref,40) as evidence, verify_expires_at::date from public.guides where id = :'gid';
\echo '-- suspend clears the verification'
select public.admin_review_guide('proof-verify-key-1234', :'gid', 'suspended', null, null) as result;
select status, verified_at, evidence_kind from public.guides where id = :'gid';
rollback;
