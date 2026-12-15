-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- A guide's licence number is what the owner reads at review time, so an obvious junk value should never
-- reach the queue: digits only, 5 to 12 of them, after trimming. The review by a person stays the real
-- gate; this only stops "abc" from registering a guide.
CREATE OR REPLACE FUNCTION public.register_guide(p_name text, p_city text, p_bio text, p_languages text, p_price integer, p_license text, p_phone text, p_photo text, p_key text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare gid uuid;
begin
  if length(coalesce(p_key,'')) < 6 then raise exception 'bad key'; end if;
  if exists (select 1 from public.guides where guide_key = p_key) then raise exception 'you already have a guide profile'; end if;
  if btrim(coalesce(p_license,'')) !~ '^[0-9]{5,12}$' then
    raise exception 'licence number must be 5 to 12 digits';
  end if;
  if (select count(*) from public.guides where created_at > now() - interval '1 hour') >= 20 then
    raise exception 'too many sign-ups right now - try later'; end if;
  insert into public.guides(name,city,bio,languages,price_per_day,license_no,phone,photo,guide_key)
  values (p_name,p_city,p_bio,p_languages,p_price,btrim(p_license),p_phone,p_photo,p_key) returning id into gid;
  return gid;
end $function$;
