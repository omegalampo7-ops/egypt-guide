-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

select json_build_object(
  'test_guides', (select count(*) from public.guides where license_no = 'TEST-PURGE-1'),
  'test_bookings', (select count(*) from public.bookings where tourist_key like 'testkey-%'),
  'test_posts', (select count(*) from public.posts where author_key = 'testkey-purge-1')
) as leftovers;
