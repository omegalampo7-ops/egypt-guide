-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- The guide's licence number is a government identifier tied to a real person.
-- The Dec 7 fix closed guide_key and phone, but license_no stayed inside the anon
-- column grant, so anyone who unzipped the APK could still read every approved
-- guide's licence number. The public guide card does not draw it: the admin screens
-- read it through the admin functions, which are security definer and do not depend
-- on this grant. So the column can be closed without changing any screen.
--
-- Run once as postgres. Not applied from the repo: the app has no service-role key.

revoke select on table public.guides from anon, authenticated;
grant select (id, name, city, bio, languages, price_per_day, photo, status,
              rating_sum, rating_count, trips_count, verified_at, verify_expires_at)
  on public.guides to anon, authenticated;

-- Note: returning the licence to a tourist after a booking is accepted needs a change
-- to tourist_bookings() plus an app release, so it is deliberately NOT done here.
-- The phone already works that way through tourist_bookings (accepted/completed only).
