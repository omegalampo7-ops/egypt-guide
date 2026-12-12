# Galaxy Store submission: the exact sequence

Written 6 December 2026 from Samsung's own Seller Portal documentation
(developer.samsung.com/galaxy-store/launch.html) and from the portal itself, which is signed in on the
saved browser. Every field below says where its value already lives, so the run that submits does not
hunt for anything.

## Before the first click

- Browser: acquire the **saving** browser (`--save-cookies`) on `seller.samsungapps.com`. The seller
  session is already live; the vault entry is "Samsung account (Galaxy Store Seller)" if a sign-in is
  ever needed. Never sign in on a browser that saves nothing.
- Binary to upload: the release APK built by the release workflow, signed with the Egypt Guide key.
  Galaxy Store takes an APK or an AAB; **use the APK**, because an AAB makes Galaxy Store manage the
  signing key, and the app's key must stay ours.
- Nothing is submitted without a human check of the last screen: the review tab is the commit.

## The click path

Seller Portal home -> **Add New App** (top right). Then the tabs, in this order. Samsung's own rule:
**click Save before moving to the next tab**, or the current tab's input is lost.

### 1. App Information

| Field | Value | Source |
| --- | --- | --- |
| App title (en) | `Egypt Guide` | `/downloads/store-assets/amazon/title-en.txt` |
| App title (ar) | `مرشد مصر` | `/downloads/store-assets/amazon/title-ar.txt` |
| Short description (en/ar) | see file | `/downloads/store-assets/descriptions/en-short.txt`, `ar-short.txt` |
| Long description (en/ar) | see file | `/downloads/store-assets/descriptions/en-long.txt`, `ar-long.txt` |
| Category | Travel (general category only; no exclusives category) | - |
| Age rating | questionnaire, answers: no user-generated content shown to minors, no violence, no purchases, location used for the map | `/downloads/store-assets/amazon/content-rating.md` |
| Icon | 512x512 PNG | `/downloads/store-assets/icon-512.png` |
| Screenshots | phone screenshots, 1080x2400 captures from the CI tour | branch `shots-out`, files `01-guides-ar.png` onward |
| Feature graphic | 1024x500 | `/downloads/store-assets/apkpure/feature-1024x500-ar.png` |
| Privacy policy URL | https://omegalampo7-ops.github.io/egypt-guide/privacy.html | published page |
| Support email | omegalampo7@gmail.com | his operator identity |
| Support URL | https://omegalampo7-ops.github.io/egypt-guide/ | published page |

### 2. Binary

- Binary type: Android APK.
- Upload the signed release APK. The version the store sees is versionCode 8 / versionName 0.2.6.
- Supported devices: leave the default set; the APK carries arm64-v8a and armeabi-v7a, minSdk 24.

### 3. Country/Region & Price

- Price: free, in every country Galaxy Store serves.
- No paid items, no in-app purchase.

### 4. Publication

- Start publication: **manual**, so the listing goes live only when he decides.
- Staged rollout: off for the first submission.
- Acknowledge the US export-law statement.

### 5. In App Purchase

- Skip. It cannot be used until a binary with the Samsung IAP SDK is uploaded, and we have none.

### 6. Data Safety

Answer from what the app actually does: name and phone number are collected for trip requests and
shown only to the guide who accepts; location is used for the map; photos only when the user adds one
to a post or a guide profile; no data sold, no third-party analytics. The terms and privacy pages are
the reference for the wording.

### 7. Review

- Comment for the validation team: what the app is, that guides are independent people, and that the
  map uses OpenStreetMap data with the required credit (ODbL) shown on the map.
- The app has no tourist login, so no test account is needed for the tourist flow. If the reviewer
  asks for one for the guide side, that is the one place we stop and ask him.

### 8. App Promotion

- Skip.

## After submitting

- The Applications list then shows the app with a **Registration (Draft) / Review / Sale** status per
  row. Screenshot that row; it is the evidence the submission landed.
- Report the review timeline Samsung quotes on that page.
- When the listing resolves at `https://galaxystore.samsung.com/detail/com.egyptguide.app`, that is the
  URL AdMob needs to clear the limited-ads flag.

## Where it stands today

Applications shows **Total Count : 0** and "There is No Data." The seller account is active and signed
in; no app has ever been created under it.
