-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- Tourists must be able to read the guide catalogue, and only approved guides.
-- Before this: anon had no SELECT grant on public.guides and RLS was on with no
-- policy, so the app's GET /rest/v1/guides returned 42501 permission denied and
-- the catalogue was always empty no matter how many guides existed.
grant select on public.guides to anon;

drop policy if exists guides_public_read on public.guides;
create policy guides_public_read on public.guides
  for select to anon, authenticated
  using (status = 'approved');
