-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Deletion has to cover a guide, not only a tourist. A guide's profile lives in public.guides and the
-- previous admin_purge_install never touched it: it deleted bookings, complaints and place_requests for
-- a tourist key, then wiped the consents and the request row, and left the guide row standing with the
-- name, photo, intro video, phone, guide key and licence fields still in the table.
-- This replaces the function so the guide row goes with the rest. Dependent rows that point at the
-- guide by id are removed first, so nothing is left orphaned, and the count is returned as "guides".
create or replace function public.admin_purge_install(p_key text, p_id uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_install text; v_tourist text; v_hash text; v_guide uuid;
        nb int := 0; nc int := 0; np int := 0; ncons int := 0; ng int := 0;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  select install_id, tourist_key into v_install, v_tourist from public.deletion_requests where id = p_id;
  if v_install is null then raise exception 'not found'; end if;
  v_hash := encode(sha256(convert_to(v_install, 'UTF8')), 'hex');
  if v_tourist is not null then
    delete from public.bookings where tourist_key = v_tourist; get diagnostics nb = row_count;
    delete from public.complaints where from_key = v_tourist; get diagnostics nc = row_count;
    delete from public.place_requests where from_key = v_tourist; get diagnostics np = row_count;
    select id into v_guide from public.guides where guide_key = v_tourist limit 1;
    if v_guide is not null then
      delete from public.bookings where guide_id = v_guide;
      delete from public.guide_references where guide_id = v_guide;
      delete from public.posts where guide_id = v_guide;
      delete from public.guides where id = v_guide; get diagnostics ng = row_count;
    end if;
  end if;
  delete from public.consents where install_id = v_install; get diagnostics ncons = row_count;
  insert into public.deletion_receipts (install_hash, bookings, complaints, place_requests, consents)
  values (v_hash, nb, nc, np, ncons);
  update public.deletion_requests
     set status = 'done', done_at = now(), install_id = v_hash, tourist_key = null, note = null
   where id = p_id;
  return json_build_object('bookings', nb, 'complaints', nc, 'place_requests', np, 'consents', ncons, 'guides', ng, 'receipt', v_hash);
end $$;
grant execute on function public.admin_purge_install(text, uuid) to anon, authenticated;
