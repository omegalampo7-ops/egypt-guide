# Privacy paragraph for Monetag — draft, publish only with the flag on

Ready to paste into `docs/privacy.html` (English section after the AdMob paragraph, Arabic section
after its AdMob paragraph) on the same day the `MONETAG_ENABLED` build ships. Not published yet.

## English (insert after the AdMob paragraph)

<p>The app also shows a full-screen ad from Monetag at two points only: after you open a guide's page, and after a booking request is accepted. Monetag may collect device information and an advertising identifier to serve and measure that ad, as described in Monetag's privacy policy at <a href="https://monetag.com/privacy-policy/">monetag.com/privacy-policy</a>. Monetag receives no profile, request, booking, post, rating or contact detail.</p>

Then change this sentence in the same section:

- now: "Google AdMob processes ad requests. No other third party receives your data."
- becomes: "Google AdMob and Monetag process ad requests. No other third party receives your data."

## Arabic (insert after the Arabic AdMob paragraph)

<p>التطبيق كمان بيعرض إعلان ملء الشاشة من Monetag في حالتين بس: بعد ما تفتح صفحة مرشد، وبعد ما يتم قبول طلب الحجز. ممكن Monetag تجمع معلومات عن الجهاز ومعرّف إعلاني لعرض وقياس الإعلان ده، حسب سياسة الخصوصية بتاعة Monetag على <a href="https://monetag.com/privacy-policy/">monetag.com/privacy-policy</a>. Monetag مش بتوصلها ملفات ولا طلبات ولا حجوزات ولا بوستات ولا تقييمات ولا بيانات تواصل.</p>

وتتغيّر الجملة دي في نفس القسم:

- دلوقتي: "الإعلانات بتتعامل مع Google AdMob. مفيش طرف تالت تاني بيوصل للبيانات."
- تبقى: "الإعلانات بتتعامل مع Google AdMob وMonetag. مفيش طرف تالت تاني بيوصل للبيانات."

## What the flag needs

`MONETAG_ENABLED=1`, `MONETAG_ZONE_ID=<zone id>`, and the Monetag Android SDK dependency bound in
`Monetag.show()` — one function, one call. Without the binding the flag only logs.
