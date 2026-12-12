# Where the app stands for a store

Written 6 December 2026. Each line says what a listing needs, whether we have it, and what is missing.
Nothing here is marked done on the strength of a plan; the last column is what an outsider would see.

## The app itself

| What a listing needs | State | Evidence / what is missing |
| --- | --- | --- |
| A release build that installs | Yes | `egypt-guide-release.apk` built by the release workflow, signed with the Egypt Guide key, not the debug key. The workflow refuses to publish a debug-signed APK. |
| A stable package name | Yes | `com.egyptguide.app`. It has never changed and must not. |
| A version number that only goes up | Yes | versionCode 5 and versionName 0.2.3 were the last published ones. This build raises them to 6 and 0.2.4. |
| Target SDK the store accepts | Yes | targetSdk 36, minSdk 24, both ABIs (arm64-v8a and armeabi-v7a) so a 32-bit phone installs too. |
| No debug leftovers | Yes, but not minified | The release APK has no debuggable or testOnly flag, allowBackup is off, and the workflow refuses a debug-signed build. Minify and shrink are NOT on: the release build type does not enable them, so the APK carries unshrunk code and is 57 MB. Turning R8 on needs its own test pass against ML Kit, MapLibre and AdMob before a store gets it. |
| An in-app way to update | Yes | The app reads `version.json` from the project's Pages site and offers the new APK. This matters for stores we distribute by direct download. |

## The listing paperwork

| What a listing needs | State | Evidence / what is missing |
| --- | --- | --- |
| Privacy policy at a public URL | Yes | https://omegalampo7-ops.github.io/egypt-guide/privacy.html |
| Terms of use at a public URL | Yes | https://omegalampo7-ops.github.io/egypt-guide/terms.html |
| Both reachable from inside the app | Yes (in the build on the branch) | Footer links on the guides screen. Not yet on a screen I have photographed. |
| A support contact | Yes | omegalampo7@gmail.com on both pages. A separate support address can replace it later on Play, where the listing carries its own contact email; the free stores' forms are unverified. |
| Data safety / data collection form | Missing | Not filled anywhere. Needs to list: name, contact, city, text, photos, licence number, install identifier, and AdMob's ad identifiers. |
| Content rating questionnaire | Missing | Not filled anywhere. The app has a community feed with reporting, so the answers matter. |
| 18+ declaration | Missing as a form field | The terms and the privacy policy both say 18+. The store form itself has not been answered. |
| Ads declaration | Missing as a form field | The app shows AdMob ads. The policy says so. The store form has not been answered. |
| Screenshots in the sizes each store wants | Partly | The emulator tour produces phone screenshots in both languages. APKPure was blocked on screenshots earlier, so at least one store's set is not right yet. Icon and feature-graphic sizes are per store and unverified. |
| Short and long description | Partly | Written for the app's own page; not yet cut to each store's character limits. |
| Category and tags | Missing | Not chosen. |

## The accounts

| What a listing needs | State | What is missing |
| --- | --- | --- |
| A developer account on a store that accepts an individual in Egypt with no fee | No | Play needs a company or a fee; that is settled and out. Uptodown review is pending. OPPO is waiting on a decision the owner has not taken. Samsung is not registered. APKPure is blocked on screenshots. |
| A listing that AdMob accepts as an approved store | No | Real ads only fill once the app is listed on Amazon, OPPO, Samsung, VIVO, Xiaomi GetApps or Play. Until then AdMob keeps the account limited and the test units prove the code path only. |
| A payment account for guides to be paid | No | Payments are switched off in the app (`PAYMENTS_ENABLED = false`). Cash only, and the terms say so. |

## What is true about earning right now

- The app can be installed and used today by direct download.
- It cannot earn from ads until a listing exists on an approved store.
- It cannot take a commission until a payment account exists and payments are switched on.
- The honest sentence for the owner: built, installable, no revenue path open yet, and the next unlock is
  one accepted store listing, not more code.

## The three things that would change this fastest

1. Finish one store submission end to end, whichever store accepts him. That unblocks AdMob, which
   unblocks real ads, which is the first money.
2. Fill the data safety and content rating forms for that store. They are paperwork, not code, and they
   are what a reviewer actually reads.
3. Get one real licensed guide listed. An app that connects tourists to guides with no guides in it has
   nothing to sell, whatever the store says.
