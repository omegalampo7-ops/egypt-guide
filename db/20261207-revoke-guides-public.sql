-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- The anon key ships inside the app, so anything anon can read is public. Until now anon held SELECT
-- on every column of guides, which included guide_key (the string that acts as a guide's login) and
-- the guide's phone number. Anyone who unzipped the APK could read every approved guide's key and
-- act as that guide. Only the columns the public list actually draws stay readable; the key, the
-- phone, the licence photo and the review bookkeeping are closed. Everything that needs them reads
-- through a function that checks the key first.
revoke select on table public.guides from anon, authenticated;
grant select (id, name, city, bio, languages, price_per_day, license_no, photo, status,
              rating_sum, rating_count, trips_count, verified_at, verify_expires_at)
  on public.guides to anon, authenticated;
