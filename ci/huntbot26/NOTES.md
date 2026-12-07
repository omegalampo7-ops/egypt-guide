# حالة الشغل — 5 ديسمبر 2026

## اتسلّم
- /downloads/HuntBot-demo.mp4 + /downloads/demo-shots/ (7 صور + demo-notes.txt) — ديمو على التسجيل القديم.
- /downloads/v1-design.md — تصميم v1 + بحث + بند قبول المقاسات (قسم ٧).
- v0.6 مبنيّة وواقفة على /downloads/HuntBot-v0.6.apk (متبعتتش لحد).

## الخطوة الجاية
1. اختبار المقاسات الإجباري: نسخ من video-c68c7668.mp4 بنسب 16:9 / 18:9 / 19.5:9 / 20:9 + مقاسات 360x640 → 1440x3200،
   وتشغيل template matching لكل عنصر (دخول/تحدي/موافق/تأكيد) على كل نسخة، وتقرير جدول.
2. مقارنة: قوالب من نفس الجهاز مقابل قوالب من جهاز تاني، وإذا كان التطبيع (scale+aspect) كافي.
3. قياس إزاحة الراس والتوقيت من فيديو أوميجا (تعليم يدوي 30-40 فريم) بدل التقدير.
4. استنى اللوج من COPY LOG لسبب bad/failed screen/read.
5. بعد كده بس: كود v1 (Capture + Vision + Brain + Act + Panel).

## أدوات الشغل الموجودة
- المشروع: ~/huntbot (Kotlin). التولتشين: ~/tc (JDK17, gradle 7.6.4, sdk 33).
- بروتوتايب البايثون: /downloads/proto/ (cls2.py, templates.json, bg288x640.png, fr/).
- سكربت الديمو: /tmp/render.py + /tmp/demo_log.json (مؤقت، /tmp بيتفضى).
- opencv-python-headless + arabic-reshaper + python-bidi مثبتين في الـworkspace.
- خط عربي بيشتغل مع Latin: /usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf (NotoSansArabic مفيهوش Latin).
- PIL عنده raqm → متعملش reshape/bidi يدوي، هيتعكس مرتين.

## محدّث بعد اختبار المقاسات (اتسلّم)
- اختبار المقاسات اتعمل: نفس النسبة 20/20 نجحت (0.95-1.0 على 0.625x→2.5x)؛ نسب طول مختلفة 0/12؛ من جهاز تاني 0.59.
- السكربت: /downloads/proto/restest.py ؛ النتايج في /downloads/v1-design.md قسم ٩.
- قرار Main: المعايرة على جهاز المستخدم خطوة أولى إجبارية (قسم ٨ في التصميم).
- قرار Main: متطلبش اللوج من أوميجا؛ الكود يعالج التلات رسائل دفاعيًا ويكون فيه COPY LOG من الأول.
- لسه: كود v1 (Capture+Vision+Brain+Act+Panel) — ممنوع يبدأ قبل إذن Main بعد التصميم.
- تحذير فني: /downloads/proto/fr هي 288x640 مش 576x1280؛ أي حساب نسب لازم ياخد عرض الإطار الفعلي.

## v1 code — حالة الكود (بيبني تمام، 5 ديسمبر 10:52)
ملفات جديدة كلها بتـcompile:
- Matcher.kt — تطبيع عرض 360 + sweep 0.85-1.15 + TM_CCOEFF_NORMED + toScreen(). مفيش إحداثيات مخزنة.
- Templates.kt — قوالب المعايرة في filesDir/templates + meta.json (w/h لكل قالب) + calibrated()/clear().
- Capture.kt — AccessibilityService.takeScreenshot (API30+) + إخفاء البانل لحظة الالتقاط + سبب واضح لكل كود فشل (1-5 + timeout).
- HuntVision.kt — كشف بالحركة (frame diff) على عرض العمل، شريط 30%-78%، بلوبات مفلترة.
- BotV1.kt — آلة حالات: entry/challenge/heroes_ok/victory + confirm() بعد كل دوس (3 محاولات) + hunt() بالتأكيد + dry صادق في اللوج.
- Panel.kt — سحب + مكان محفوظ (prefs) + طي + شفافية 100/60/30 + FLAG_SECURE + hideForCapture/showAfterCapture + DRY صادق + COPY/SAVE LOG callbacks.
- app/build.gradle — OpenCV 4.11.0 + arm64-v8a فقط.

## لسه فاضل قبل التسليم
1. CalibrationActivity: شاشة تلتقط القوالب الأربعة (entry/challenge/heroes_ok/victory) من جهازه وتخزنها.
2. ربط BotV1 + Capture + Panel في BotService (الخدمة لسه بتستخدم Bot القديم) + MainActivity: status + زرار المعايرة + فحص إن المعايرة موجودة.
3. تصغير الـAPK: release + minify + shrinkResources (دلوقتي 25.4 ميجا debug، واتساب حد 16 ميجا).
4. جدول اختبار المقاسات من الكود الجديد (16:9/18:9/19.5:9/20:9) + تقرير مضمون/غير مضمون.
5. تنظيف: Bot.kt/Detector.kt/Classifier.kt القديمة تتشال أو تتعزل بعد ما v1 يشتغل.

## قواعد ثابتة
- مفيش إرسال لأوميجا. Main بيبعت.
- مفيش نسخة جزئية تتبعت لـMain كمان (قراره 10:49): ابعت لما يخلص كله.

## v1.1 — اتسلّم لـMain (11:12)
- /downloads/HuntBot-v1.1.apk + .zip — release، 9.7 ميجا، versionCode 11، versionName 1.1.
- release build: minify + shrinkResources + useLegacyPackaging (ده اللي نزّل الحجم من 24 لـ9.7) + signingConfig debug + lint.checkReleaseBuilds=false.
- كل حاجة متركّبة: MainActivity (status + زرار معايرة + شيل القوالب) / CalibrationActivity / BotService (Panel+Capture+BotV1) / Templates / Matcher / HuntVision.
- الهانت: منطقة 30-72% واختيار أكبر بلوب متحرك (بعد ما اتأكد إن الأصغر-من-تحت كان بيختار القوس).

## لسه مش متأكد منه (لازم تجربة على تليفون)
- شاشة المعايرة (لمس الصورة + القص) متجربتش.
- البانل بالسحب والطي والشفافية متجربش.
- توقيت الالتقاط (~3 لقطة/ثانية) كفاية للهانت؟ مش مقاس.
- اختيار كارت البطل في شاشة الأبطال ناقص (بندوس موافق بس).
- أرقام جدول المقاسات من سكربت بايثون بنفس الثوابت، مش من تشغيل أندرويد.

## أخطاء اتعلمتها (متكررهاش)
- قص النسب: الطول = العرض * (num/den) مش العكس. غلطة اتعملت مرتين وطلعت نتيجة غلط اتبعتت.
- أي ترتيب أهداف "من تحت" في اللعبة دي بيختار القوس.
- /downloads/proto/fr عرضها 288 مش 576.

## v1.3 — اتسلّم (11:22)
- المعايرة بقت من البانل العائم (زرار «معايرة» بالأصفر) وانت واقف على اللعبة، مش من شاشة التطبيق.
- التدفق: معايرة → لقطة (البانل مخفي + 120ms) → CalibOverlay بصورة الشاشة كاملة → يدوس على الزرار → ConfirmOverlay بصورة القص + «تمام، احفظ» / «أعد التصوير».
- 4 قوالب بالترتيب: entry, challenge, heroes_ok, victory. nextMissing() بياخد اللي ناقص.
- كل سطر لوج بقى "معلومة:" أو "خطأ:".
- MainActivity: شال زرار المعايرة القديم (كان بياخد لقطة للتطبيق نفسه = باج)، وفضل "شيل القوالب".
- CalibrationActivity بقيت مش مستخدمة (سايبها في المشروع، مش مربوطة بـmanifest؟ — مربوطة، بس مفيش زرار بيوصلها. تتشال لاحقًا).

## مهم للجلسة الجاية
- لو أوميجا قال "الصورة اللي ظهرت مش اللعبة": يبقى accessibility screenshot بياخد البانل أو نافذة تانية → نزوّد مدة الإخفاء أو نستخدم MediaProjection.
- لو اللمس في شاشة المعايرة مش مضبوط: FIT_XY على صورة بنفس نسبة الشاشة المفروض يبقى مظبوط؛ لو لأ، نحسب letterbox.

## 2026-12-05 (after v1.3)
- CoordMath.kt: pure tap->bitmap mapping + crop box, extracted so it can be unit tested.
  CalibOverlay and BotService.cropAndConfirm now call it (same expressions as v1.3, so the
  shipped v1.3 APK still has them inline; behaviour identical).
- JVM unit test: app/src/test/java/com/omega/huntbot/CoordMathTest.kt -> 5 tests, 0 failures
  (gradle testDebugUnitTest). Crop box truncates: can be 1px smaller than nominal and up to
  1px off centre. Harmless, asserted with +/-1 tolerance.
- Instrumented test: app/src/androidTest/.../CaptureProvenanceTest.kt (2 tests) +
  debug-only TestImageActivity (4-quadrant fullscreen pattern) + src/debug/AndroidManifest.xml.
  Proves (a) the captured frame is the front window, not HuntBot's panel, (b) tap->bitmap mapping
  on a real Bitmap. Compiles: app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk.
  NEVER RUN YET (no KVM, no emulator in this sandbox).
- .github/workflows/android-instrumented.yml: emulator runner, API 33 = Android 13, artifacts.
- Repo changes for CI: gradle wrapper 7.6.4 (./gradlew), android.useAndroidX=true (was false),
  androidTest deps (runner/rules/ext-junit/uiautomator), debug buildType abiFilters adds x86_64
  so the x86_64 emulator can load OpenCV. Release untouched: app-release.apk 9,691,530 bytes.
- Still open: CalibrationActivity is orphaned (unreachable) - candidate for removal.

## Pending fix if the capture shows our overlay (NOT implemented, agreed plan)
Current state: Panel is a TYPE_ACCESSIBILITY_OVERLAY window with FLAG_SECURE;
hideForCapture() only sets root.visibility = GONE (window stays in WindowManager), and it is
called from the bot thread, not the main thread.
Plan, one commit:
1. wm.removeViewImmediate(root) before the shot, wm.addView(root, lp) after (same View object,
   so log text / collapsed / drag position / opacity survive). ~1-3 ms.
2. Replace the fixed 120 ms sleep with one/two Choreographer frame callbacks (~32 ms at 60 Hz).
3. Do removal and re-add on the main thread with a latch (WindowManager is not thread-safe).
4. Keep FLAG_SECURE as the second belt: a raced window shows black, which the test names.
5. Panel.attached (@Volatile) true/false on add/remove; the instrumented test asserts
   attached == false at the moment takeScreenshot returns.
Not usable on his phone: takeScreenshotOfWindow (API 34 only; his is Android 13 / API 33).
Rejected: lp.alpha = 0 (uncertain compositing with FLAG_SECURE).

## v1.4 (2026-12-05)
- Panel: @Volatile attached; detach()/attach() remove and re-add the same View + LayoutParams on the
  main looper with a latch. hideForCapture/showAfterCapture deleted (GONE left the window attached).
- Capture: shot started inside Choreographer.postFrameCallback, no 120 ms sleep; records
  panelAttachedAtShot at the moment takeScreenshot returns.
- CaptureProvenanceTest: uses the live panel and asserts panelAttachedAtShot == false, plus the
  colour checks kept unchanged.
- versionCode 14 / versionName 1.4.

## v1.5 (2026-12-05)
- Panel detaches once at START, returns at STOP; during a run no window of ours exists.
- RunNotification.kt: ongoing, non-dismissable, STOP action, live counters (captures/taps/stage),
  delete intent -> stop the run and restore the panel.
- BotService: startBot() posts the notification first and only detaches the panel if it was
  published; 800 ms later re-checks areNotificationsEnabled() (Android 13 permission prompt) and
  restores the panel if refused, with one log line. stopRun() cancels the notification, restores
  the panel, refreshes the log. STOP from the panel now goes through stopRun().
- Progress.kt: captures/taps/stage/running, incremented in BotV1.
- Test: added captureWithNoPanelAttachedContainsOnlyTheForegroundActivity (3 tests total).
- versionCode 15 / versionName 1.5.

## v1.7 (2026-12-05)
- TaskEngine.kt: Finder / Step / Task / TaskRunner (pure Kotlin, 8 JVM tests).
- DeviceFinder.kt: one fresh capture per question, matched against calibrated templates.
- Tasks: gather / alliance / shield / daily / production as ordered template-name steps.
- Panel: «مهام» button runs the gather group once (dry-run aware, stoppable).
- Calibration slots extended with gather_open / gather_bonus / gather_start / gather_ok.
- Pacing.kt: seeded delays + tap offsets (7 JVM tests). TaskRunner uses it; tapTemplate varies the
  tap point inside the button.
- versionCode 17 / versionName 1.7.
