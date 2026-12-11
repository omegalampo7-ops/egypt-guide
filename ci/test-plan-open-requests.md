# Test plan: open-request pickup (writes nothing to the live DB)

The pickup flow is tested against a dedicated **staging** Supabase project (free tier), never production.

## Setup (one time)
1. Create Supabase project `egypt-guide-staging` (free). Apply db/schema*.sql, migration-20261203-verification-community.sql, migration-20261203-open-requests.sql, migration-20261203-security-fix.sql, migration-20261203-open-request-pickup.sql, in that order.
2. Seed ONLY in staging: one approved guide row (license_no 'STAGE-0001', guide_key 'stagekey0001') and two open requests via create_booking with p_guide null.

## API tests (curl script, runs anywhere, staging only)
1. `open_requests` with a wrong key -> error 'not an approved guide'.
2. `open_requests` with the valid key -> 2 rows; assert the JSON has NO tourist_name, tourist_contact, tourist_key or notes keys (notes may carry contact details; they appear only after accept); city/dates/days/people present.
3. Direct table reads stay closed: GET /rest/v1/bookings -> permission denied; GET guides selecting guide_key/phone/license_no/license_photo -> permission denied.
4. `accept_open_request` with price 0 -> error 'price required'.
5. `accept_open_request` with a valid price -> returns tourist_name + tourist_contact (reveal works exactly here).
6. Second `accept_open_request` on the same booking (same or another guide) -> error 'request already taken or unavailable' (contact revealed once).
7. `tourist_bookings` with the request's tourist_key -> the booking now shows the guide's name instead of 'Open request - waiting for a guide', status accepted, agreed_price set.
8. `open_requests` again -> the accepted request is gone from the list.

## UI test (staging build)
CI job variant: build the debug APK with the Supabase URL/anon key of the STAGING project (BuildConfig override), run the emulator tour on the branch, then: register nothing, sign in as the staged guide (id + key injected via shared_prefs), open "Open trip requests", accept one with a price, screenshot the revealed contact dialog and the request disappearing from the list. Assertions on the staging DB afterwards via the curl tests above.

## What is NOT tested here
Production data: nothing in this plan writes to or seeds the live database.
