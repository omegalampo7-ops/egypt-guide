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
