# Guide verification and the store-facing checklist

Working notes for item 5 of the owner's scope: "terms and privacy and guide verification".
Written 6 December 2026. Everything here separates what is true today from what is planned, because a
verification claim is the one kind of sentence that gets a listing pulled.

## 1. What "verified" can mean, level by level

| Level | What it means | What it proves | What it does not prove |
| --- | --- | --- | --- |
| 0 | Nothing is collected | Nothing | Nothing |
| 1 | A licence number is stored with the profile | The guide typed something | That the number exists or is theirs |
| 2 | A person read the number before approving | A human looked at it | That it matches the official registry |
| 3 | The number was checked against the official registry, and the check is recorded | The licence exists and is current, as of that date | That the person holding the phone is the licence holder |
| 4 | Identity document matched to the licence holder | The person is the licence holder | Nothing more |

## 2. Where the app stands today

Level 2, unrecorded.

- `register_guide` stores the typed licence number.
- The owner panel shows it on the approval card.
- `admin_set_guide_status(key, guide, status)` sets `status` to approved or rejected. It records no
  reviewer, no date, and no evidence, and there is no field to write one in.
- Nothing expires: an approved guide stays approved whatever happens to the licence afterwards.

The register screen used to say "We check every guide (license and details) before tourists can see
you". That was a level-3 claim on a level-2 flow, so it now says: "A person reads every registration
before it is listed. Enter your own current licence number; that is what we look at."

## 3. The design to reach level 3

Additive, no rewrite of existing rows:

1. Columns on `guides`: `verified_at timestamptz`, `verified_by text`, `evidence_kind text`
   (`registry` / `licence_photo` / `none`), `evidence_ref text` (the registry entry or file
   reference), `verify_expires_at timestamptz`.
2. `admin_set_guide_status` gains a required `p_evidence` argument when the status is `approved`, and
   writes the reviewer and the time. An approval without evidence is refused by the database, not by
   the screen.
3. A badge computed from the data, not from the status word:
   - `verified_at` set and not expired: "Licence checked on <date>".
   - approved with no `verified_at`: "Licence number on file, not checked".
   The second wording is deliberately unflattering. It is what a tourist is actually getting.
4. An expiry: `verify_expires_at` at one year, and a query the owner can run to list guides whose
   check has lapsed. They are not hidden automatically; a person looks at the list.

What it costs: no money, and a few minutes per guide by hand against the registry. That is the real
cost of the word "verified", and there is no way around it without lying to tourists.

## 4. What is not being claimed

- No identity check is planned. The app does not ask for a national ID, and should not.
- No background check, no insurance, no guarantee of the tour.
- A verified licence means the licence exists. It does not mean the trip will be good.

## 5. Store-facing checklist

Verified in this project so far:

- [x] Privacy policy at a public URL: https://omegalampo7-ops.github.io/egypt-guide/privacy.html
- [x] Terms of use at a public URL: https://omegalampo7-ops.github.io/egypt-guide/terms.html
- [x] Both linked from inside the app, not only from a store listing.
- [x] A way to request deletion of data, stated in the policy with a contact address.
- [x] Ads declared: the app shows AdMob ads, and the policy says so.
- [x] An update manifest the app reads (version.json), so an installed copy can be told a new version exists.

Still to check on each store's own form before submitting, because the requirements differ and are
not guessed here:

- [ ] Data safety / data collection declaration wording.
- [ ] Content rating questionnaire.
- [ ] Target audience and "not for children" declaration.
- [ ] Screenshot set and icon sizes the store asks for (APKPure was blocked on screenshots earlier).
- [ ] Whether the store requires an account-deletion path inside the app in addition to the email.
- [ ] Whether the store accepts an individual developer in Egypt without a company or a fee (this is
      what stopped Play; the free stores are the route the owner chose).

The AdMob constraint stays as recorded: real ads only fill once the app has a listing on one of
Google's approved stores (Amazon, OPPO, Samsung, VIVO, Xiaomi GetApps, Play). Until then the test
units prove the code path and nothing more.
