-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Two leaks closed, both found from the same test row that survived its own deletion.
--
-- 1. register_guide inserted a new row on every send with a fresh random guide_key. Nothing stopped
--    a second profile for the same person, so a guide could hold two rows at once, and the app can
--    only delete the row whose key it still holds. The row left behind stays on the server with no
--    way for its owner to reach it. One phone, one licence, one profile.
-- 2. create_guide_deletion_request demanded the guide_key. A guide who lost the app (new phone,
--    cleared data) therefore could not ask for their profile to be deleted at all, which is the
--    same leak from the other side. The request is now accepted without the key, is marked for
--    review, and is still carried out by the owner from the panel - it never runs by itself.
--
-- Nothing here deletes data by itself. Apply with the service role, then run the checks at the
-- bottom of db/verify-20261209-guide-one-profile.sql.

-- ---------------------------------------------------------------- one profile per person

create or replace function public.register_guide(p_name text, p_city text, p_bio text, p_languages text, p_price integer, p_license text, p_phone text, p_photo text, p_key text)
returns uuid language plpgsql security definer set search_path to 'public' as $$
declare gid uuid; v_phone text := btrim(coalesce(p_phone, '')); v_lic text := btrim(coalesce(p_license, ''));
begin
  if length(coalesce(p_key, '')) < 6 then raise exception 'bad key'; end if;
  if exists (select 1 from public.guides where guide_key = p_key) then
    raise exception 'you already have a guide profile'; end if;
  if v_lic !~ '^[0-9]{5,12}$' then
    raise exception 'licence number must be 5 to 12 digits'; end if;
  -- The phone is how the owner reaches the guide, and the licence is the one the ministry issued:
  -- either of them already on a profile means this is the same person, not a new one.
  if v_phone <> '' and exists (select 1 from public.guides where btrim(coalesce(phone, '')) = v_phone) then
    raise exception 'فيه ملف مرشد مسجّل بنفس رقم التليفون ده. لو ده ملفك ومش عارف تدخله، ابعت طلب حذف من شاشة «حذف بياناتي».';
  end if;
  if exists (select 1 from public.guides where btrim(coalesce(license_no, '')) = v_lic) then
    raise exception 'فيه ملف مرشد مسجّل بنفس رقم الرخصة ده. لو ده ملفك ومش عارف تدخله، ابعت طلب حذف من شاشة «حذف بياناتي».';
  end if;
  if (select count(*) from public.guides where created_at > now() - interval '1 hour') >= 20 then
    raise exception 'too many sign-ups right now - try later'; end if;
  insert into public.guides(name, city, bio, languages, price_per_day, license_no, phone, photo, guide_key)
  values (p_name, p_city, p_bio, p_languages, p_price, v_lic, v_phone, p_photo, p_key)
  returning id into gid;
  return gid;
end $$;

-- ---------------------------------------------------------------- a request without the key

-- A separate name, not a new version of the old function: 0.3.4 is on phones and still calls
-- create_guide_deletion_request with five arguments, and replacing that function would break the
-- build people already have. The old five-argument function stays exactly as it is; the new path
-- has its own name and its own seven arguments, and nothing calls it by accident.
create or replace function public.create_guide_deletion_request_v2(
  p_install text, p_guide uuid, p_key text, p_tourist text, p_note text, p_phone text, p_license text)
returns void language plpgsql security definer set search_path to 'public' as $$
declare v_guide uuid := p_guide; v_note text; v_verified boolean := false;
begin
  if coalesce(length(btrim(p_install)), 0) < 8 then raise exception 'install id required'; end if;
  if v_guide is not null and length(coalesce(p_key, '')) >= 6
     and exists (select 1 from public.guides where id = v_guide and guide_key = p_key) then
    v_verified := true;
  end if;
  if v_guide is null then
    if btrim(coalesce(p_phone, '')) <> '' then
      select id into v_guide from public.guides where btrim(coalesce(phone, '')) = btrim(p_phone) limit 1;
    elsif btrim(coalesce(p_license, '')) <> '' then
      select id into v_guide from public.guides where btrim(coalesce(license_no, '')) = btrim(p_license) limit 1;
    end if;
    if v_guide is null then
      raise exception 'مفيش ملف مرشد بالبيانات دي. اكتب نفس رقم التليفون أو رقم الرخصة اللي سجّلت بيه.';
    end if;
  end if;
  v_note := nullif(btrim(coalesce(p_note, '')), '');
  if not v_verified then
    v_note := concat_ws(' | ', v_note, 'طلب من غير مفتاح المرشد - اتأكد من صاحب الملف قبل التنفيذ');
  end if;
  insert into public.deletion_requests (install_id, tourist_key, guide_id, note)
  values (btrim(p_install), nullif(btrim(coalesce(p_tourist, '')), ''), v_guide, v_note);
end $$;

grant execute on function public.create_guide_deletion_request_v2(text, uuid, text, text, text, text, text) to anon, authenticated;
