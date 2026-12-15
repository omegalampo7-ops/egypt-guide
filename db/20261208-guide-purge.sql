-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- One deletion path for a guide. Both buttons end in the same rows: the in-app "delete my guide
-- profile" (delete_own_guide) and the "delete my data" request the owner actions from the panel
-- (admin_purge_install). A guide's ratings and reviews are written on the booking rows about them,
-- so removing the guide clears those columns on the booking without touching the tourist's record.
--
-- A tourist keeps their own record of the trip. Removing a guide does NOT delete the tourist's
-- booking: it unlinks it (guide_id = null) and clears the rating and the review, which are words
-- about the guide. A booking the guide never accepted is cancelled.
--
-- What this deletes when it runs: the guide's community posts, the guides row, and for the install
-- that asked: its own bookings, complaints, place requests and consent rows. The deletion request
-- row stays, emptied of content, as the record that the request was carried out.

alter table public.deletion_requests add column if not exists guide_id uuid;

create or replace function public.purge_guide_rows(p_guide uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_key text; nb int := 0; ncancel int := 0; np int := 0; ng int := 0;
begin
  select guide_key into v_key from public.guides where id = p_guide;
  if v_key is null then raise exception 'guide not found'; end if;
  -- A trip already accepted is a live agreement between two people: close it before deleting.
  if exists (select 1 from public.bookings where guide_id = p_guide and status = 'accepted') then
    raise exception 'you have an accepted trip - finish or cancel it first'; end if;
  -- A request the guide never accepted is closed, so the tourist is not left waiting on nobody.
  update public.bookings set status = 'cancelled' where guide_id = p_guide and status = 'requested';
  get diagnostics ncancel = row_count;
  -- The booking stays with the tourist. Only the link to the guide and the words about the guide go.
  update public.bookings set guide_id = null, rating = null, review = null where guide_id = p_guide;
  get diagnostics nb = row_count;
  delete from public.posts where author_key = v_key; get diagnostics np = row_count;
  delete from public.guides where id = p_guide; get diagnostics ng = row_count;
  return json_build_object('bookings_unlinked', nb, 'requests_cancelled', ncancel, 'posts', np, 'guide', ng);
end $$;
revoke all on function public.purge_guide_rows(uuid) from anon, authenticated;

-- The guide's own button in the guide area. Same result as the request path below.
create or replace function public.delete_own_guide(p_guide uuid, p_key text)
returns boolean language plpgsql security definer set search_path to 'public' as $$
begin
  if length(coalesce(p_key,'')) < 6 or not exists (select 1 from public.guides where id = p_guide and guide_key = p_key) then
    raise exception 'not your profile'; end if;
  if exists (select 1 from public.bookings where guide_id = p_guide and status = 'accepted') then
    raise exception 'you have an accepted trip - finish or cancel it first'; end if;
  perform public.purge_guide_rows(p_guide);
  return true;
end $$;

-- A guide asking from the "delete my data" screen. The guide key proves the profile is theirs.
create or replace function public.create_guide_deletion_request(p_install text, p_guide uuid, p_key text, p_tourist text default null, p_note text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(length(btrim(p_install)), 0) < 8 then raise exception 'install id required'; end if;
  if not exists (select 1 from public.guides where id = p_guide and guide_key = p_key) then
    raise exception 'not your profile'; end if;
  insert into public.deletion_requests (install_id, tourist_key, guide_id, note)
  values (btrim(p_install), nullif(btrim(coalesce(p_tourist, '')), ''), p_guide, nullif(btrim(coalesce(p_note, '')), ''));
end $$;
grant execute on function public.create_guide_deletion_request(text, uuid, text, text, text) to anon, authenticated;

-- The owner's button. It now carries out a guide request too, and empties the request row after.
create or replace function public.admin_purge_install(p_key text, p_id uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_install text; v_tourist text; v_guide uuid; nb int := 0; nc int := 0; np int := 0; ncons int := 0; g json := null;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  select install_id, tourist_key, guide_id into v_install, v_tourist, v_guide from public.deletion_requests where id = p_id;
  if v_install is null then raise exception 'not found'; end if;
  if v_guide is not null and exists (select 1 from public.guides where id = v_guide) then
    g := public.purge_guide_rows(v_guide);
  end if;
  if v_tourist is not null then
    delete from public.bookings where tourist_key = v_tourist; get diagnostics nb = row_count;
    delete from public.complaints where from_key = v_tourist; get diagnostics nc = row_count;
    delete from public.place_requests where from_key = v_tourist; get diagnostics np = row_count;
  end if;
  delete from public.consents where install_id = v_install; get diagnostics ncons = row_count;
  update public.deletion_requests
     set status = 'done', done_at = now(), install_id = 'deleted', tourist_key = null, guide_id = null, note = null
   where id = p_id;
  return json_build_object('bookings', nb, 'complaints', nc, 'place_requests', np, 'consents', ncons, 'guide', g);
end $$;
grant execute on function public.admin_purge_install(text, uuid) to anon, authenticated;
