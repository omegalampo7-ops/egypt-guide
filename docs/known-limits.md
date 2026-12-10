# Known limits

Deliberate limits, with the reason. A limit here is not a bug to be fixed quietly: it was looked at
and decided.

## Map place names have no Arabic for 935 of the 2,434 places

`app/src/main/assets/places.json` is the OSM extract the map draws. 1,499 of its rows carry an Arabic
name; 935 do not, because OpenStreetMap itself has none for them (one node is named, in OSM, just
"Temple"). Checked with a reverse lookup on Nominatim at 25.76593, 32.6088: name "Temple", no name:ar.

What the app does: the place card heads with the Arabic name when OSM has one, and with the Arabic
category ("آثار", "أماكن جذب") when it does not, keeping the OSM name small and grey underneath. The
map pin label does the same. No name is translated or invented.

Decided 2026-12-07: no external Arabic-names layer. A Wikidata join by nearest item inside 120 m
covers 195 of 240 no-Arabic places around Luxor but names the wrong monument ("Bab el-Hosan" became
"الدير البحري", "KV-12" became "مقبرة 48"); a strict name-plus-coordinate join covers only 64 of 240
and still needs a digit check. A wrong Arabic name shown to a tourist is worse than a correct Latin
one. Arabic Wikipedia geosearch returned nothing at that point.

## Deletion is carried out by hand, not on a schedule

The database has no scheduler. `pg_cron` is not installed (the extensions on the project are
pg_stat_statements, pgcrypto, plpgsql, supabase_vault and uuid-ossp), so nothing deletes a request on
a timer. A request lands in `deletion_requests`, shows in the owner's panel with its age, is marked
overdue past 30 days, and the owner runs it with his key. The delete screen and the terms no longer
print a number of days for that reason.

Measured on 2026-12-10 against the production database: one test install carrying a booking, a
complaint, a place request, a consent row, an `app_installs` row and a community post was purged
through the same two calls the app and the panel make. Before the fix 4 of the 6 rows went and the
install row and the post stayed. After `db/20261210-purge-coverage.sql`, 6 of 6 went, the reply under
the post went with it, and a receipt row was written with the hashed install id and the counts. The
test rows and the temporary admin key were removed in the same run.
