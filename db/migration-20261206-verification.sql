-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Recording a review: who approved a guide, when, and on what evidence.
-- Additive: five new columns, one new function. Nothing is dropped, no column type changes, no row is
-- rewritten at apply time. The existing three-argument admin_set_guide_status keeps working so a copy
-- already installed does not break; it simply cannot record evidence, and a guide it approves shows as
-- "licence number on file, not checked".

alter table public.guides add column if not exists verified_at timestamptz;
alter table public.guides add column if not exists verified_by text;
alter table public.guides add column if not exists evidence_kind text;
alter table public.guides add column if not exists evidence_ref text;
alter table public.guides add column if not exists verify_expires_at timestamptz;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'guides_evidence_kind_check') then
    alter table public.guides add constraint guides_evidence_kind_check
      check (evidence_kind is null or evidence_kind in ('registry', 'licence_photo'));
  end if;
end $$;

-- The review itself. An approval without evidence is refused by the database, not by the screen, so a
-- future client cannot approve on a glance and call it verified.
create or replace function public.admin_review_guide(p_key text, p_guide text, p_status text, p_kind text, p_ref text)
returns json language plpgsql security definer set search_path = public as $f$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  if p_status not in ('approved', 'rejected', 'suspended') then raise exception 'bad status'; end if;
  if p_guide !~ '^[0-9a-fA-F-]{36}$' or not exists (select 1 from public.guides where id = p_guide::uuid) then
    raise exception 'guide not found';
  end if;
  if p_status = 'approved' then
    if p_kind is null or p_kind not in ('registry', 'licence_photo') then
      raise exception 'evidence required to approve a guide';
    end if;
    if coalesce(trim(p_ref), '') = '' then raise exception 'say what evidence was seen'; end if;
    update public.guides
       set status = 'approved', verified_at = now(), verified_by = 'owner', evidence_kind = p_kind,
           evidence_ref = left(p_ref, 200), verify_expires_at = now() + interval '1 year'
     where id = p_guide::uuid;
  else
    -- Rejecting or suspending clears any earlier verification: the badge must not outlive the approval.
    update public.guides
       set status = p_status, verified_at = null, verified_by = null, evidence_kind = null,
           evidence_ref = null, verify_expires_at = null
     where id = p_guide::uuid;
  end if;
  return json_build_object('ok', true, 'id', p_guide, 'status', p_status, 'evidence', p_kind);
end $f$;

revoke all on function public.admin_review_guide(text, text, text, text, text) from public;
grant execute on function public.admin_review_guide(text, text, text, text, text) to anon;
