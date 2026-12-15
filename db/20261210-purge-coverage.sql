-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- A live test on 2026-12-10 (one test install, one test tourist, purged through the same two calls the
-- app and the owner's panel make) showed the promise on the delete screen was wider than the purge:
-- four rows went (booking, complaint, place request, consent) and two stayed behind, the install row in
-- app_installs and a community post written by that tourist. A person who asked for deletion and had
-- posted kept their words on the wall with their name on them.
--
-- This closes both holes and restores the receipt. Nothing is deleted here: only two functions are
-- replaced, two columns are added to the receipt table, and the receipt is written again by the purge.
--
-- What the purge removes now, for the install named in the request:
--   bookings, complaints, place requests (by tourist_key), posts (by author_key = tourist_key),
--   consent rows and the app_installs row (by install_id); for a guide request, the guide profile,
--   its posts, its references (cascade) and the links and words on the tourist's bookings.
-- What stays, by design: a booking a guide never accepted is cancelled, a completed trip stays with
-- the tourist but loses the guide link, the rating and the review. The request row keeps no identifier.
-- The receipt keeps a hash of the install id and the counts, so the owner can say later that a request
-- was carried out and when, without keeping anything that points back to a person.

alter table public.deletion_receipts add column if not exists posts int not null default 0;
alter table public.deletion_receipts add column if not exists installs int not null default 0;
alter table public.deletion_receipts add column if not exists guide_deleted boolean not null default false;

create or replace function public.admin_purge_install(p_key text, p_id uuid)
returns json language plpgsql security definer set search_path to 'public' as $$
declare v_install text; v_tourist text; v_guide uuid; v_hash text;
        nb int := 0; nc int := 0; np int := 0; ncons int := 0; npost int := 0; ninst int := 0;
        g json := null;
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  select install_id, tourist_key, guide_id into v_install, v_tourist, v_guide
    from public.deletion_requests where id = p_id;
  if v_install is null then raise exception 'not found'; end if;
  v_hash := encode(sha256(convert_to(v_install, 'UTF8')), 'hex');
  if v_guide is not null and exists (select 1 from public.guides where id = v_guide) then
    g := public.purge_guide_rows(v_guide);
  end if;
  if v_tourist is not null then
    delete from public.bookings where tourist_key = v_tourist; get diagnostics nb = row_count;
    delete from public.complaints where from_key = v_tourist; get diagnostics nc = row_count;
    delete from public.place_requests where from_key = v_tourist; get diagnostics np = row_count;
    -- the wall too: a post carries the writer's name, and replies under it go with the foreign key
    delete from public.posts where author_key = v_tourist; get diagnostics npost = row_count;
  end if;
  delete from public.consents where install_id = v_install; get diagnostics ncons = row_count;
  delete from public.app_installs where install_id = v_install; get diagnostics ninst = row_count;
  insert into public.deletion_receipts (install_hash, bookings, complaints, place_requests, consents, posts, installs, guide_deleted)
  values (v_hash, nb, nc, np, ncons, npost, ninst, (g is not null));
  -- the request itself loses every identifier: the hash on the receipt is the only trace left
  update public.deletion_requests
     set status = 'done', done_at = now(), install_id = 'deleted', tourist_key = null, guide_id = null, note = null
   where id = p_id;
  return json_build_object('bookings', nb, 'complaints', nc, 'place_requests', np, 'consents', ncons,
                           'posts', npost, 'installs', ninst, 'guide', g, 'receipt', v_hash);
end $$;
grant execute on function public.admin_purge_install(text, uuid) to anon, authenticated;
