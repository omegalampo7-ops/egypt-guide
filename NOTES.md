# ملاحظات عن إصدار 0.4.2 المضغوط

## إيه اللى اتغيّر

النسخة المضغوطة من 0.4.2 هى **نفس الكود بالحرف**، والفرق تغليف بس: المكتبات الأصلية
(`libmaplibre.so`، `libtranslate_jni.so`، `libandroidx.graphics.path.so`) بقت مضغوطة
جوه الـAPK بدل ما تكون مخزّنة، و`extractNativeLibs = true` فى المانيفست، فـAndroid
بيفكها وقت التنصيب.

- المنشور القديم (`store-apk`): 60,227,217 بايت، المكتبات Stored.
- المضغوط (`store-apk-compressed`): 32,186,517 بايت، المكتبات Deflated 44-68%.
- الفرق: 28,040,700 بايت أقل (46.6%)، والمعماريتين (arm64-v8a وarmeabi-v7a) لسه موجودين.

## إيه اللى اتأكد

- `classes.dex` sha256 = `4ec4616201d866ee5d206bc4d753f7f4e529a258871ef6b6b3d2c891ba4bf892`
  فى النسختين — مطابق حرف بحرف، يعنى مفيش كود اتحرك.
- الشهادة: `13f246687f223605312db6106ef6c701dbac6b3bf31d0b55c832e76989db89a1` (نفس شهادة 0.4.2)، مش debug.
- `aapt2 dump badging`: versionCode 213 / versionName 0.4.2، و`native-code` فيه المعماريتين.
- `unzip -v`: كل المكتبات الستة `Defl` مش Stored.
- `extractNativeLibs = true` فى المانيفست.
- sha256 للـAPK: `535833daca318cce5a3391583e0cf388be91dd0f83380c8eec617309fde0a657`.
- صفر `omegasong9` جوه الـAPK.

## إيه اللى **مش** متأكد

**التنصيب والتشغيل مش متأكدين.** مفيش جهاز ولا إيموليتور arm64 فى بيئة الشغل،
والتطبيق فيه مكتبات أصلية لـarm64 وv7a بس — مفيش x86_64، فالإيموليتور العادى
مش قادر يشغّله أصلاً. الدليل المتاح هو تطابق الـdex + وجود المعماريتين +
`extractNativeLibs` + إن المكتبات مضغوطة صح. اللى عايز يتأكد من التشغيل لازم
ينصّبه على جهاز حقيقى.

## فين الملفات

- المضغوط: `releases/download/store-apk-compressed/egypt-guide-release-compressed.apk`
- القديم زى ما هو (نسخة احتياطية): `releases/download/store-apk/egypt-guide-release.apk`
- صفحة itch بتودّى على المضغوط من ٢٢ ديسمبر ٢٠٢٦.

## تحقق صفحة itch (٢٢ ديسمبر ٢٠٢٦)

- الصفحة العامة بتعرض **تحميل واحد بس**: «Egypt Guide 0.4.2 (Android APK)» وهو ملف خارجى.
- الـupload الزايد اللى اترفع بالغلط على قناة `android` (ملف `eg-compressed.apk`، 31 ميجا) **اتمسح**، وقبل الحذف كانت الصفحة بتعرض التحميل الخارجى بس.
- **بعد الحذف** اتراجعت الصفحة: أصل واحد باقى، واللينك فيه لسه المضغوط.
- **بعد تحديث الوصف** اتراجعت الصفحة تانى: السطر بيقول 0.4.2 و32,186,517 بايت والـsha الصح.
- **زرار التحميل** بيرجّع من itch نفسها:
  `{"url":"https://github.com/omegalampo7-ops/egypt-guide/releases/download/store-apk-compressed/egypt-guide-release-compressed.apk","external":true}`
- سطر «الجديد في 0.4.1» فى الوصف **سِيب زى ما هو**: وصف حقيقى لتغيير فى 0.4.1، و0.4.2 تغليف مش نسخة جديدة.
