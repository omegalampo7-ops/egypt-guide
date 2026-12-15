-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- The owner adds a real guide from his phone and the card is live when he saves.
-- Additive: one new function. No column changes, no row rewritten at apply time, nothing dropped.
-- It keeps the same rule as admin_review_guide: an approval carries the evidence it was made on, and
-- the database refuses an approval with none. It does NOT claim an identity check: licence_checked is
-- set because the owner says he saw the licence, identity_checked stays false until an ID is looked at.
create or replace function public.admin_add_guide(
  p_key text, p_name text, p_city text, p_bio text, p_languages text, p_price integer,
  p_license text, p_phone text, p_photo text, p_kind text, p_ref text)
returns json language plpgsql security definer set search_path = public as $f$
declare gid uuid; gkey text;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'name required'; end if;
  if coalesce(trim(p_license), '') = '' then raise exception 'licence number required'; end if;
  if coalesce(trim(p_phone), '') = '' then raise exception 'phone required'; end if;
  if p_price is null or p_price < 100 then raise exception 'price per day must be at least 100'; end if;
  if p_kind is null or p_kind not in ('registry', 'licence_photo') then raise exception 'evidence required to approve a guide'; end if;
  if coalesce(trim(p_ref), '') = '' then raise exception 'say what evidence was seen'; end if;
  gkey := 'owner-' || replace(gen_random_uuid()::text, '-', '');
  insert into public.guides(name, city, bio, languages, price_per_day, license_no, phone, photo, guide_key,
                            status, license_checked, identity_checked, verified_at, verified_by,
                            evidence_kind, evidence_ref, verify_expires_at)
  values (trim(p_name), p_city, coalesce(p_bio, ''), coalesce(p_languages, ''), p_price, trim(p_license), trim(p_phone),
          p_photo, gkey, 'approved', true, false, now(), 'owner', p_kind, left(p_ref, 200), now() + interval '1 year')
  returning id into gid;
  return json_build_object('ok', true, 'id', gid, 'status', 'approved', 'evidence', p_kind, 'guide_key', gkey);
end $f$;

revoke all on function public.admin_add_guide(text, text, text, text, text, integer, text, text, text, text, text) from public;
grant execute on function public.admin_add_guide(text, text, text, text, text, integer, text, text, text, text, text) to anon;
