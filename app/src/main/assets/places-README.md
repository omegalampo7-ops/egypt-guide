# places.json — the map data

One line, `{"places":[[lat,lon,name_en,name_ar,category,desc_en,desc_ar,governorate,derived]]}`.
Generated from an OpenStreetMap extract and trimmed to Egypt's border. The app loads it in
`MapScreen.kt:loadMapPlaces` and draws it under the 17 hand-written places in `PLACES`.

Row 8 (index 7) is the governorate, taken from Egypt's ADM1 boundaries by point-in-polygon.
Row 9 (index 8) is `1` when the point fell outside every polygon and the governorate is the
*nearest* one instead of a match. There are 105 such rows.

## Do not delete these six

`Jackson Reef dive` (x2), `Jackson reef`, `Thomas reef`, `Kormoran`, `Lara` — 27.99–28.02N,
34.46–34.49E. These are the Tiran strait reefs, dived out of Sharm El Sheikh, in Egyptian
water. A reverse geocode returns **Saudi Arabia** for them because Tiran Island is the nearest
land, not because the points are Saudi. They belong in the app.

## Border check, run 2026-12-10

Every one of the 105 nearest-boundary rows was reverse-geocoded (Nominatim, 1 req/s).
Result: 95 in Egypt, 4 genuinely abroad, 6 the Tiran reefs above.

Removed, because they are not in Egypt:
- `Lighthouse Beach` 29.4985,34.9125 — Eilat, Israel
- `Coral Beach Nature Reserve` 29.5098,34.9225 — Eilat, Israel
- `Yatouche` 29.5121,34.9270 — Eilat, Israel
- `فوهة كبيرة` 24.6640,24.9662 — Libya, Kufra, about 4 km past the 25°E border

Governorate corrected: `Yolanda Reef` and `White island`, both at Ras Mohammed, from
`البحر الأحمر` to `جنوب سيناء`.

Also removed: three rows named `Poke Stop` (الشرقية) — Pokémon Go points from OSM — and
`Aussichtsrestaurant` (أسوان), a German name for a view restaurant.

Rows after cleanup: 2423, in all 27 governorates.

A sample of 20 polygon-matched rows was also reverse-geocoded: 20 of 20 Egypt. The gap is
confined to the 105 nearest-boundary rows, so re-run this check on those when the asset is
regenerated, not on the whole file.
