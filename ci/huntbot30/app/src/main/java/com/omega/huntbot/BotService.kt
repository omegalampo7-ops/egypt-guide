/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.BroadcastReceiver
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.Path
import android.view.accessibility.AccessibilityEvent
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class BotService : AccessibilityService(), Device {

    companion object {
        @Volatile var instance: BotService? = null
    }

    private var panel: Panel? = null
    private val progress = Progress()
    /** One seeded source for every delay and tap offset. */
    private val pacing = Pacing()
    private lateinit var notif: RunNotification
    private var bot: BotV1? = null
    private var updater: Runnable? = null
    private var panelDetachedForRun = false

    /** STOP / START come from the notification, so the run never needs a window of ours. */
    private val runReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: android.content.Context?, intent: Intent?) {
            when (intent?.action) {
                RunNotification.ACTION_STOP -> { AppLog.d("معلومة: STOP من الإشعار"); stopRun() }
                RunNotification.ACTION_GONE -> {
                    AppLog.d("معلومة: الإشعار اختفى، فالبوت بيقف والبانل رجع")
                    stopRun()
                }
            }
        }
    }
    /** The live floating panel, for the instrumented test that asserts the window is detached during a shot. */
    val panelForTest: Panel? get() = panel
    private lateinit var capture: Capture
    private val tpl by lazy { Templates(this) }
    private val vision = HuntVision()
    @Volatile private var stopFlag = false
    private var thread: Thread? = null

    override val stopped get() = stopFlag
    override val widthPx get() = resources.displayMetrics.widthPixels
    override val heightPx get() = resources.displayMetrics.heightPixels

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        AppLog.init(this)
        AppLog.d("معلومة: " + Matcher.selfTest())
        val p = Panel(this,
            onStart = { startBot() },
            onStop = { AppLog.d("معلومة: STOP من البانل"); stopRun() },
            isDry = { Settings(this).dryRun },
            toggleDry = { val s = Settings(this); s.dryRun = !s.dryRun; AppLog.d("dry run = " + s.dryRun) },
            onCalibrate = { calibrate() },
            onLearn = { learn() },
            onTasks = { runTasks() },
            onCopyLog = { copyLog() },
            onSaveLog = { saveLogFile() }
        )
        panel = p
        notif = RunNotification(this)
        notif.channel()
        try {
            if (android.os.Build.VERSION.SDK_INT >= 33)
                registerReceiver(runReceiver, IntentFilter().apply {
                    addAction(RunNotification.ACTION_STOP); addAction(RunNotification.ACTION_GONE)
                }, RECEIVER_NOT_EXPORTED)
            else
                registerReceiver(runReceiver, IntentFilter().apply {
                    addAction(RunNotification.ACTION_STOP); addAction(RunNotification.ACTION_GONE)
                })
        } catch (e: Throwable) { AppLog.d("خطأ: تسجيل مستقبل STOP فشل — " + e.message) }
        capture = Capture(this, p)
        AppLog.onLine = { runOnUi { p.setLog(AppLog.tail()) } }
        p.show()
        AppLog.d("معلومة: الخدمة جاهزة. الشاشة ${widthPx}x$heightPx (نافذة التطبيق) — الشاشة الحقيقية " + realDisplaySize())
        if (!tpl.calibrated()) AppLog.d("معلومة: لسه مفيش قوالب. اضغط زرار «معايرة» في البانل وانت واقف على شاشة اللعبة")
        else AppLog.d("معلومة: القوالب الموجودة: " + tpl.names().joinToString(", "))
    }

    /**
     * The display's real pixel size. Gestures and screenshots live in this box; resources.displayMetrics
     * can be the smaller app window, which is what made v2.7 tap 171 px above the button.
     */
    private fun realDisplaySize(): String = try {
        val p = android.graphics.Point()
        @Suppress("DEPRECATION")
        (getSystemService(WINDOW_SERVICE) as android.view.WindowManager).defaultDisplay.getRealSize(p)
        "${p.x}x${p.y}"
    } catch (t: Throwable) { "غير معروف (" + t.javaClass.simpleName + ")" }

    private fun runOnUi(block: () -> Unit) {
        try { android.os.Handler(mainLooper).post { block() } } catch (_: Throwable) {}
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {}
    override fun onInterrupt() { stopFlag = true }

    override fun onDestroy() {
        stopFlag = true
        try { unregisterReceiver(runReceiver) } catch (_: Throwable) {}
        try { notif.cancel() } catch (_: Throwable) {}
        panel?.remove()
        instance = null
        super.onDestroy()
    }

    private fun startBot() {
        if (thread?.isAlive == true) return
        if (!Native.opencv()) {
            AppLog.d("خطأ: مكتبة OpenCV مش موجودة أو مش بتتحمّل (" + (Native.opencvError ?: "سبب غير معروف") + ") — مش هبدأ")
            panel?.setStatus("خطأ: OpenCV")
            return
        }
        stopFlag = false
        progress.captures = 0; progress.taps = 0; progress.stage = "—"; progress.running = true
        val b = BotV1(
            capture = capture,
            tpl = tpl,
            vision = vision,
            log = { s -> AppLog.d(s) },
            tapPx = { x, y -> tapPx(x, y) },
            back = { back() },
            stopped = { stopFlag },
            dry = { Settings(this).dryRun },
            sleep = { ms -> sleepMs(ms) },
            progress = progress
        )
        bot = b

        // The panel only comes off the screen if a notification is actually there to stop the run.
        val posted = notif.show(progress)
        if (posted) {
            panel?.detach()
            panelDetachedForRun = true
            AppLog.d("معلومة: التشغيل بدأ. البانل اتشال من الشاشة وSTOP في الإشعار")
            // On Android 13 the permission prompt can still be refused a moment after posting.
            android.os.Handler(mainLooper).postDelayed({
                if (panelDetachedForRun && !notif.allowed()) {
                    AppLog.d("معلومة: إشعارات التطبيق مرفوضة، فالبانل رجع للشاشة عشان زرار STOP يفضل موجود")
                    notif.cancel(); restorePanel()
                }
            }, 800)
        } else {
            AppLog.d("معلومة: مفيش إشعار (الإذن مرفوض أو الإشعارات مقفولة)، فالبانل هيفضل على الشاشة عشان زرار STOP")
        }
        panel?.setStatus("جاري التشغيل")
        startUpdater()
        thread = Thread {
            try { b.run() } catch (e: Throwable) { AppLog.d("خطأ: " + e.javaClass.simpleName + ": " + e.message) }
            AppLog.d("معلومة: البوت وقف")
            runOnUi { finishRunUi() }
        }.also { it.start() }
    }

    private fun startUpdater() {
        stopUpdater()
        val h = android.os.Handler(mainLooper)
        val r = object : Runnable {
            override fun run() {
                if (!stopFlag) { notif.update(progress); h.postDelayed(this, 2000) }
            }
        }
        updater = r
        h.postDelayed(r, 2000)
    }

    private fun stopUpdater() { updater?.let { android.os.Handler(mainLooper).removeCallbacks(it) }; updater = null }

    private fun restorePanel() {
        if (panelDetachedForRun) { panel?.attach(); panelDetachedForRun = false }
    }

    private fun finishRunUi() {
        progress.running = false
        stopUpdater()
        notif.cancel()
        restorePanel()
        panel?.setStatus("واقف")
        panel?.setLog(AppLog.tail())
    }

    private fun stopRun() {
        stopFlag = true
        finishRunUi()
    }

    /** Runs the calibrated task groups once (currently gathering), through the same engine the tests cover. */
    private fun runTasks() {
        if (thread?.isAlive == true) { AppLog.d("خطأ: البوت شغال — اضغط STOP الأول"); return }
        stopFlag = false
        panel?.setStatus("مهام")
        thread = Thread {
            try {
                val r = TaskRunner(
                    finder = DeviceFinder(capture, tpl),
                    tap = { name -> tapTemplate(name) },
                    log = { s -> AppLog.d(s) },
                    dry = { Settings(this).dryRun },
                    stopped = { stopFlag },
                    sleep = { ms -> sleepMs(ms) },
                    pacing = pacing
                )
                for (task in Tasks.all()) {
                    if (stopFlag) break
                    if (task.id == "shield") continue   // handled by runShield: state first, never blind
                    val missing = Tasks.missingSlots(task) { n -> tpl.has(n) }
                    if (missing.isNotEmpty()) {
                        AppLog.d("معلومة: «" + task.title + "» متخطاة — فتحات لسه مش متعمّلة: " + missing.joinToString(", "))
                        continue
                    }
                    r.run(task)
                }
                if (!stopFlag) runShield(r)
            } catch (e: Throwable) {
                AppLog.d("خطأ: " + e.javaClass.simpleName + ": " + e.message)
            }
            runOnUi { panel?.setStatus("واقف"); panel?.setLog(AppLog.tail()) }
        }.also { it.start() }
    }

    /**
     * Reads the shield state from the city screen and acts only on a clear NONE. Logs the decision
     * with the time on every pass, so a missed shield leaves a trace instead of a guess.
     */
    private fun runShield(r: TaskRunner) {
        val finder = DeviceFinder(capture, tpl)
        val state = when {
            finder.present("shield_active") -> ShieldState.ACTIVE
            finder.present("shield_none") -> ShieldState.NONE
            else -> ShieldState.UNKNOWN
        }
        val plan = ShieldDecider.decide(state, Settings(this).dryRun)
        val stamp = java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.US).format(java.util.Date())
        val prefix = if (state == ShieldState.UNKNOWN) "خطأ: " else "معلومة: "
        AppLog.d(prefix + "الدرع [$stamp] حالة=" + state + " — " + plan.reason)
        if (!plan.act) return
        if (r.run(Tasks.shield())) {
            val t2 = java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.US).format(java.util.Date())
            AppLog.d("معلومة: الدرع اتفعّل [$t2]")
        } else {
            AppLog.d("خطأ: الدرع ما اشتغلش — شوف اللوج فوق")
        }
    }

    /** Taps the centre of the calibrated template [name] on the current frame. */
    private fun tapTemplate(name: String): Boolean {
        val t = tpl.load(name) ?: run { AppLog.d("خطأ: القالب «" + name + "» مش متعمّل"); return false }
        val bmp = capture.shot() ?: return false
        val work = Matcher.toWork(bmp)
        return try {
            val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
            val h = Matcher.find(work, wt, name, 0.80)
            wt.release()
            if (h == null) false else {
                val (sx, sy) = Matcher.toScreen(h, work.cols(), work.rows(), bmp.width, bmp.height)
                // vary the point inside the button instead of hitting the same pixel every time
                val radX = (t.bmp.width * h.scale * 0.35).coerceAtLeast(2.0)
                val radY = (t.bmp.height * h.scale * 0.35).coerceAtLeast(2.0)
                val (jx, jy) = pacing.tapPoint(sx.toDouble(), sy.toDouble(), radX, radY)
                tapPx(jx.toFloat(), jy.toFloat())
            }
        } finally { work.release() }
    }

    private fun sleepMs(ms: Long) {
        var left = ms
        while (left > 0 && !stopFlag) { val s = minOf(left, 100L); try { Thread.sleep(s) } catch (_: InterruptedException) {}; left -= s }
    }

    private fun copyLog() {
        try {
            val txt = AppLog.all()
            val cm = getSystemService(CLIPBOARD_SERVICE) as android.content.ClipboardManager
            cm.setPrimaryClip(android.content.ClipData.newPlainText("HuntBot log", txt))
            AppLog.d("معلومة: اللوج اتنسخ على الحافظة (" + txt.length + " حرف) — ده تأكيد مش خطأ")
        } catch (e: Throwable) { AppLog.d("خطأ: النسخ فشل — " + e.message) }
    }

    private fun saveLogFile() {
        try {
            val txt = AppLog.all()
            val name = "huntbot-log.txt"
            if (android.os.Build.VERSION.SDK_INT >= 29) {
                val cv = android.content.ContentValues().apply {
                    put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "text/plain")
                    put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, "Download/HuntBot")
                }
                val uri = contentResolver.insert(android.provider.MediaStore.Files.getContentUri("external"), cv)
                if (uri != null) {
                    contentResolver.openOutputStream(uri)?.use { it.write(txt.toByteArray()) }
                    AppLog.d("معلومة: اللوج اتحفظ في Download/HuntBot/" + name)
                    return
                }
            }
            File(getExternalFilesDir(null), name).writeText(txt)
            AppLog.d("معلومة: اللوج اتحفظ في مجلد التطبيق")
        } catch (e: Throwable) { AppLog.d("خطأ: الحفظ فشل — " + e.message) }
    }


    // ---- calibration (from the floating panel, game in front) ----
    private val calibNames = listOf("entry", "challenge", "heroes_ok", "victory", "hunt_target",
        "gather_open", "gather_bonus", "gather_start", "gather_ok",
        "alliance_open", "alliance_help", "alliance_donate", "alliance_treasure",
        "shield_active", "shield_none", "shield_apply", "shield_ok",
        "daily_open", "daily_vip", "daily_quest", "event_gift")
    private fun hint(name: String) = when (name) {
        "entry" -> "شاشة الفعالية: دوس على زرار «دخول»"
        "challenge" -> "شاشة التحدي: دوس على زرار التحدي الأخضر"
        "heroes_ok" -> "شاشة الأبطال: دوس على زرار «موافق» تحت"
        "victory" -> "شاشة النصر: دوس على زرار التأكيد"
        "hunt_target" -> "جوه الهانت: دوس على الهدف اللي بتضربه (الحيوان)"
        "gather_open" -> "من المدينة: دوس على أيقونة الجمع (الموارد)"
        "gather_bonus" -> "جوه شاشة الجمع: دوس على زرار بونص الجمع"
        "gather_start" -> "جوه شاشة الجمع: دوس على زرار بدء الجمع"
        "gather_ok" -> "لو ظهر تأكيد بعد بدء الجمع: دوس على زرار التأكيد"
        "alliance_open" -> "من المدينة: دوس على أيقونة التحالف"
        "alliance_help" -> "جوه التحالف: دوس على زرار المساعدة (help)"
        "alliance_donate" -> "جوه التحالف: دوس على زرار التبرع"
        "alliance_treasure" -> "جوه التحالف: دوس على كنز التحالف"
        "shield_active" -> "شاشة المدينة والدرع شغال: دوس على علامة الدرع (الوقت المتبقي)"
        "shield_none" -> "شاشة المدينة ومفيش درع: دوس على زرار تفعيل الدرع"
        "shield_apply" -> "جوه شاشة الدرع: دوس على الزرار اللي بيفعّل الدرع"
        "shield_ok" -> "لو ظهر تأكيد للدرع: دوس على زرار التأكيد"
        "daily_open" -> "من المدينة: دوس على أيقونة المهام اليومية"
        "daily_vip" -> "جوه اليومي: دوس على زرار استلام VIP"
        "daily_quest" -> "جوه اليومي: دوس على استلام مهام اليوم"
        "event_gift" -> "جوه الأيفنت: دوس على استلام الهدايا"
        else -> "دوس على الزرار المطلوب"
    }
    private fun nextMissing(): String? = calibNames.firstOrNull { !tpl.has(it) }

    private fun calibrate() {
        val name = nextMissing()
        if (name == null) {
            AppLog.d("معلومة: كل القوالب موجودة (" + tpl.names().joinToString(", ") + "). لإعادة المعايرة شيل القوالب من تطبيق HuntBot")
            return
        }
        AppLog.d("معلومة: معايرة «" + name + "» — " + hint(name))
        // The capture waits on a callback posted to the main thread, so it must never run on the
        // main thread itself (that deadlocks until the timeout). Capture off the UI thread, then
        // show the overlay back on it.
        Thread {
            val bmp = capture.shot()
            android.os.Handler(mainLooper).post {
                if (bmp == null) { AppLog.d("خطأ: مفيش لقطة — " + capture.lastError); return@post }
                CalibOverlay(this, bmp, hint(name), { x, y -> cropAndConfirm(name, bmp, x, y) },
                    { AppLog.d("معلومة: المعايرة اتلغت") }).show()
            }
        }.start()
    }

    private fun cropAndConfirm(name: String, shot: Bitmap, bx: Float, by: Float) {
        val r = CoordMath.cropRect(bx, by, shot.width, shot.height, 0.22, 0.07)
        val crop = Bitmap.createBitmap(shot, r[0], r[1], r[2], r[3])
        ConfirmOverlay(this, crop, name,
            {
                tpl.save(name, crop, shot.width, shot.height, true, bx.toInt(), by.toInt())
                val nx = nextMissing()
                AppLog.d("معلومة: اتحفظ قالب «" + name + "». " + if (nx == null) "خلصت كل القوالب" else "اللي بعده: " + nx)
            },
            { calibrate() }).show()
    }

    /**
     * Learning mode: no touch from the user. Capture the screen as it is, cut it into candidates,
     * and show them one by one. A candidate becomes a template only after the person accepts it.
     */
    private fun learn() {
        val name = nextMissing()
        if (name == null) {
            AppLog.d("معلومة: كل القوالب موجودة. شيل القوالب لو عايز تتعلم من جديد")
            return
        }
        Thread {
            val bmp = capture.shot()
            if (bmp == null) {
                android.os.Handler(mainLooper).post { AppLog.d("خطأ: مفيش لقطة — " + capture.lastError) }
                return@Thread
            }
            val luma = toLuma(bmp)
            val cands = Learner.candidates(luma, bmp.width, bmp.height, cols = 4, rows = 10)
            android.os.Handler(mainLooper).post {
                if (cands.isEmpty()) {
                    AppLog.d("خطأ: مفيش مرشحين في الشاشة دي — خلي الأزرار واضحة وجرب تاني")
                    return@post
                }
                AppLog.d("معلومة: تعلّم «" + name + "» — " + cands.size + " مرشح. " + hint(name))
                proposeCandidate(name, bmp, luma, cands, 0)
            }
        }.start()
    }

    private fun proposeCandidate(name: String, shot: Bitmap, luma: IntArray, cands: List<Learner.Box>, i: Int) {
        if (i >= cands.size) { AppLog.d("معلومة: خلصت المرشحين لـ «" + name + "» من غير ما تختار"); return }
        val cell = cands[i]
        // shrink the grid cell to the control inside it, so the template is the button itself
        val b = Learner.tighten(luma, shot.width, shot.height, cell) ?: cell
        val crop = try { Bitmap.createBitmap(shot, b.x, b.y, b.w, b.h) } catch (e: Throwable) {
            AppLog.d("خطأ: مش قادر أقص المرشح " + (i + 1)); return
        }
        ConfirmOverlay(this, crop, name + " — مرشح " + (i + 1) + "/" + cands.size,
            {
                tpl.save(name, crop, shot.width, shot.height, true, b.cx, b.cy)
                AppLog.d("معلومة: اتحفظ قالب «" + name + "» من التعلّم (" + b.w + "×" + b.h + " في " + b.x + "," + b.y + ")")
            },
            { proposeCandidate(name, shot, luma, cands, i + 1) }).show()
    }

    private fun toLuma(bmp: Bitmap): IntArray {
        val w = bmp.width; val h = bmp.height
        val px = IntArray(w * h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        for (i in px.indices) {
            val c = px[i]
            px[i] = (((c shr 16 and 0xFF) * 299 + (c shr 8 and 0xFF) * 587 + (c and 0xFF) * 114) / 1000)
        }
        return px
    }

    // ---- Device ----
    override fun screenshot(): Bitmap? = capture.shot()

    override fun tapPx(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y) }
        val g = GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, 60)).build()
        val latch = CountDownLatch(1); var ok = false
        dispatchGesture(g, object : GestureResultCallback() {
            override fun onCompleted(d: GestureDescription?) { ok = true; latch.countDown() }
            override fun onCancelled(d: GestureDescription?) { latch.countDown() }
        }, null)
        latch.await(1500, TimeUnit.MILLISECONDS)
        if (!ok) AppLog.d("خطأ: الضربة ماوصلتش (gesture cancelled)")
        return ok
    }

    override fun back() {
        try { performGlobalAction(GLOBAL_ACTION_BACK) } catch (_: Throwable) {}
    }

    override fun launchGame(): Boolean {
        val i = packageManager.getLaunchIntentForPackage(P.PKG) ?: return false
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i); return true
    }

    override fun saveShot(bmp: Bitmap, tag: String) {
        val name = "${tag}_${System.currentTimeMillis()}.png"
        try {
            if (android.os.Build.VERSION.SDK_INT >= 29) {
                val cv = android.content.ContentValues().apply {
                    put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, name)
                    put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "image/png")
                    put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, "Pictures/HuntBot")
                }
                val uri = contentResolver.insert(android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv)
                if (uri != null) {
                    contentResolver.openOutputStream(uri)?.use { bmp.compress(Bitmap.CompressFormat.PNG, 85, it) }
                    return
                }
            }
            FileOutputStream(File(getExternalFilesDir(null), name)).use { bmp.compress(Bitmap.CompressFormat.PNG, 85, it) }
        } catch (e: Throwable) {
            try { FileOutputStream(File(getExternalFilesDir(null), name)).use { bmp.compress(Bitmap.CompressFormat.PNG, 80, it) } } catch (_: Throwable) {}
        }
    }
}
