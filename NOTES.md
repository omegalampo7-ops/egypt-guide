# Egypt Guide: state and roadmap (agent notes)

Backend: Supabase project egypt-guide (ref wzntzpqnxgckuoortmze), free plan, owned by GitHub login omegalampo7-ops. Schema in schema notes: tables guides, bookings; RPCs register_guide, create_booking, tourist_bookings, guide_state, guide_requests, guide_set_status, rate_booking. Anon key is in Api.kt (public by design). Guides are approved by SQL in the Supabase SQL editor: update public.guides set status='approved' where id='...'.
CI: .github/workflows/build-apk.yml (APK to release latest-apk), shots.yml (emulator tour, pushes PNGs to branch shots-out). GitHub token has no workflow scope: workflow files must be created through the web UI (browser logged in as omegalampo7-ops on config-b).
Demo row: guide "Demo Guide (test only)", license TEST-0000. Delete before real launch: delete from public.guides where license_no='TEST-0000'.

Roadmap (his mandate Dec 3 10:19): all languages, online check, ads, distinctive style, easy use, map; then self-test as a new tourist and report numbered screenshots + what was fixed.
1. i18n: string table, hand-written en/ar/fr/de/es/it/ru/zh/ja/ko/tr/pt; others via ML Kit on-device translate (free) cached; RTL for ar/he/fa/ur.
2. Map: MapLibre + OpenFreeMap style (https://tiles.openfreemap.org/styles/liberty, no key). Cities and landmarks; meeting point on booking.
3. Ads: AdMob, Google test IDs until real units are created in his AdMob account (Lampo Note already uses account ca-app-pub-9364958832360252). Banner on list, rewarded not needed.
4. Style: Egyptian gold theme, hero, onboarding language pick, WhatsApp button, reviews list.
5. Self-test run as tourist via CI emulator; fix what breaks; report.


Dec 3 late morning state:
- Map verified working (circle-layer pins, tap -> place card -> Find guides). AdMob test banner live. Hero + WhatsApp button live. First-launch language pick added.
- Community + trust: app side DONE (Community.kt tab, badges in GuideDetail via guide_badges RPC, cancel trip, GuideTrustDialog for licence photo/intro video/references). DB side NOT applied: db/migration-20261203-verification-community.sql pending. Supabase Monaco editor corrupts pasted SQL (duplicates); use psql with vault "Supabase DB password (Egypt Guide)" once user approves sandbox access (approval request_K4CZAIFGG6PG7T6XTB6UTCEY4BWJYXAS sent to parent 11:26).
- psql: psql "host=db.wzntzpqnxgckuoortmze.supabase.co user=postgres dbname=postgres sslmode=require" -f db/migration-....sql
- guides cols: id,name,city,bio,languages,price_per_day,license_no,phone,photo,guide_key,status,rating_sum,rating_count,trips_count,created_at. bookings cols: id,guide_id,tourist_name,tourist_contact,tourist_key,start_date,days,people,notes,status(requested/accepted/declined/completed),pay_method,agreed_price,rating,review,created_at.
- After migration: dispatch shots.yml (community shot 13 added), then full self-test walkthrough, then delete demo row, then style pass if time.

Dec 3 13:26: verification+community migration APPLIED via Supabase SQL editor, one statement group at a time (bulk fill corrupts >~470B: first chars eaten; big functions typed via form-input keystrokes in ~100-char chunks; DDL confirm modal "Run query" and "Run and enable RLS" must be clicked). guide_badges and list_posts verified through PostgREST with the anon key. Vault approval no longer needed for this.

## Owner approval step (2026-12-04)

Getting a guide into the app used to mean hand-editing a row in Supabase. Now:

- `db/migration-20261204-admin-approval.sql` - table `public.admin_keys` (RLS on, no policies, no anon
  grant) plus two SECURITY DEFINER functions granted to anon:
  - `admin_pending_guides(p_key text)` returns id, name, city, license_no, photo, status, created_at
    for every guide with status 'pending'. Raises 'not authorized' if the key is not in admin_keys.
  - `admin_set_guide_status(p_key text, p_guide text, p_status text)` sets approved/rejected/pending.
    Same key check, same 'not authorized' error. Bad uuid or unknown id raises 'guide not found'.
- `db/migration-20261204-public-guides-read.sql` - THE reason the catalogue was always empty:
  anon had no SELECT grant on public.guides and RLS was on with no policy, so the app's
  GET /rest/v1/guides failed with 42501 permission denied no matter how many guides existed.
  Now anon can select, and policy `guides_public_read` shows only rows with status = 'approved'.
- App: long-press the top bar title opens the hidden admin screen (`Admin.kt`). It asks for the admin
  key once, keeps it in SharedPreferences ("adminkey"), lists pending guides with photo, name, city,
  license number and application date, and has Approve / Reject per row. The key is not in the APK
  and not in the repo; the server refuses everything without it.
- The admin key itself lives in the vault as "Egypt Guide admin key" and in public.admin_keys.

## SQL editor rule (2026-12-08, from main)

The old rule "never put SQL in the Supabase SQL editor" exists because Monaco corrupts pasted SQL
over roughly 470 bytes. It is now a gated rule, not an absolute one:

- psql is the first route. The database password is a write-only vault secret, so psql only works
  when the password can be supplied out of band.
- The SQL editor is allowed ONLY when the text actually inside the editor hashes to the exact file
  that was reviewed. Read the editor's own content, sha256 it, compare. Not equal: clear, paste
  again, retry. Still not equal after three attempts: stop and report.
- Record the matched hash before every execution, and the numbers that came back.

## 0.3.2 and the guide deletion path (2026-12-08)

- db/20261208-guide-purge.sql is APPLIED on the live database. It adds
  deletion_requests.guide_id and four functions: purge_guide_rows, delete_own_guide (rewritten to call
  it), create_guide_deletion_request, admin_purge_install (rewritten to run a guide request too).
- purge_guide_rows does NOT delete the tourist's booking: it sets guide_id = null, rating = null and
  review = null, cancels a booking still 'requested', and refuses when an 'accepted' trip exists.
  It deletes the guide's posts and the guides row.
- Verified on the live database with db/verify2-20261208-guide-purge.sql (one result row, rolled back):
  guide_id column 1, functions 4, purge_result {bookings_unlinked 2, requests_cancelled 1, posts 1,
  guide 1}, requested booking -> cancelled, completed booking kept with rating and review cleared,
  0 guide rows left, 0 posts left. db/check-20261208-no-test-rows.sql then returned
  {test_guides 0, test_bookings 0, test_posts 0}.
- Terms: article 14 (ar/en) states what a deletion removes, what stays, and that the owner carries it out after review (no promised number of days: nothing runs the purge on a schedule). Privacy
  article 7 says a deletion request overrides the retention period. Privacy article 8 says a guide's
  deletion covers the profile, its bookings' ratings and reviews, and its posts.
- PUBLIC_TERMS_URL now points at https://omegalampo7-ops.github.io/egypt-guide/terms.html.
- VERSION 0.3.2 202, built by the Release APK (store) workflow (run 48080448584), pushed to itch
  (build #2639626), display name "Egypt Guide 0.3.2 (Android APK)". Public download verified at
  60,185,836 bytes, sha256 554256028feee859126ca72af835e38a6e803c26e61123a57aa5fcc0dfc6728c,
  versionCode 202 / versionName 0.3.2.


---

**© 2026 OMEGA Song (أوميجا سونج). All rights reserved.** Egypt Guide (مرشد مصر) is proprietary software. The
code, design, written content and name in this repository belong to OMEGA Song (أوميجا سونج);
copying, modification or redistribution without written permission is
prohibited. See [LICENSE](LICENSE) and [COPYRIGHT.md](COPYRIGHT.md). Contact:
omegasong9@gmail.com.

كل الحقوق محفوظة. الكود والتصميم والنصوص واسم التطبيق ملك OMEGA Song (أوميجا سونج)، وممنوع
نسخها أو تعديلها أو إعادة نشرها بدون إذن كتابي.
