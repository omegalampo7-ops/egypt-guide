/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.graphics.Bitmap

/**
 * v1 loop: every action is decided by a template found in the current frame.
 * No stored coordinates: a tap position is always the centre of a hit produced now.
 * Every action is followed by a check, and a failed check is retried a bounded number of times.
 *
 * Coordinate rule (this is what the taps depend on): a hit is found in a work image that was made
 * from one captured frame, so it is mapped back with THAT frame's own width and height. The frame is
 * a screenshot of the display, so its pixels are the pixels a gesture uses. Nothing here scales by
 * the view or by resources.displayMetrics: on a display taller than the app window that shrinks y
 * and every tap lands above the button (measured: learned 1615, tapped 1444).
 */
class BotV1(
    private val capture: Capture,
    private val tpl: Templates,
    private val vision: HuntVision,
    private val log: (String) -> Unit,
    private val tapPx: (Float, Float) -> Boolean,
    private val back: () -> Unit,
    private val stopped: () -> Boolean,
    private val dry: () -> Boolean,
    private val sleep: (Long) -> Unit,
    private val progress: Progress = Progress()
) {
    companion object {
        const val MAX_TRIES = 3
        const val MIN_SCORE = 0.80
        const val MAX_RUNS = 1
    }

    /** One classified frame: the hit plus the frame it came from, so the tap can use the same box. */
    private class Seen(
        val name: String,
        val hit: Hit,
        val workCols: Int,
        val workRows: Int,
        val frameW: Int,
        val frameH: Int
    )

    private val order = listOf("entry", "challenge", "heroes_ok", "victory")
    private var runs = 0
    private var loggedFrame = false

    private fun screen(): Seen? {
        val bmp = capture.shot() ?: run { log("خطأ: مفيش لقطة — " + capture.lastError); return null }
        progress.captures++
        if (!loggedFrame) {
            loggedFrame = true
            log("معلومة: اللقطة اللي البوت بيقرا منها ${bmp.width}x${bmp.height} — الإحداثيات كلها على المقاس ده")
        }
        lastSig = sig(bmp)
        val work = Matcher.toWork(bmp)
        try {
            for (name in order) {
                val t = tpl.load(name) ?: continue
                if (!Learner.usable(tpl.isConfirmed(name), t.screenWidth, t.screenHeight, bmp.width, bmp.height)) {
                    log("خطأ: قالب $name مش مؤكد أو اتعيّر على دقة تانية — مش هدوس عليه")
                    continue
                }
                val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
                val pos = tpl.position(name)
                val found = if (pos != null) {
                    val (wx, wy) = Learner.toWorkPoint(pos.first, pos.second, t.screenWidth, t.screenHeight, work.cols(), work.rows())
                    Matcher.findNear(work, wt, name, MIN_SCORE, wx, wy)
                } else {
                    Matcher.find(work, wt, name, MIN_SCORE)?.let { Matcher.Found(it, false) }
                }
                wt.release()
                if (found != null) {
                    if (found.windowed) log("معلومة: لقيت «" + name + "» في النافذة (تطابق %.2f)".format(found.hit.score))
                    else log("معلومة: لقيت «" + name + "» بعد بحث الشاشة كلها (تطابق %.2f)".format(found.hit.score))
                    progress.stage = name
                    return Seen(name, found.hit, work.cols(), work.rows(), bmp.width, bmp.height)
                }
            }
            // nothing matched: log what each template actually scored, so a dry run is readable
            val scores = StringBuilder()
            for (name in order) {
                val t = tpl.load(name) ?: continue
                val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
                val b = Matcher.best(work, wt, name)
                wt.release()
                scores.append(" ").append(name).append("=").append("%.2f".format(b?.score ?: 0.0))
            }
            log("معلومة: أعلى تطابق في اللقطة دي:" + scores)
            progress.stage = "unknown"
            return Seen("unknown", Hit("unknown", 0.0, 0.0, 0.0, 1.0), work.cols(), work.rows(), bmp.width, bmp.height)
        } finally {
            work.release()
        }
    }

    fun run() {
        if (!tpl.calibrated()) { log("خطأ: مفيش قوالب. اضغط «معايرة» في البانل وانت واقف على شاشة اللعبة"); return }
        log("معلومة: بدأ التشغيل. القوالب: " + tpl.names().joinToString(","))
        var unknown = 0
        while (!halt && !stopped()) {
            val s = screen() ?: return
            when (s.name) {
                "entry" -> {
                    unknown = 0
                    if (runs >= MAX_RUNS) { log("معلومة: خلصت $runs جولة"); return }
                    act(s, "دخول")
                    confirm("challenge", "زرار الدخول")
                }
                "challenge" -> { unknown = 0; act(s, "تحدي"); confirm("heroes_ok", "زرار التحدي") }
                "heroes_ok" -> {
                    unknown = 0
                    act(s, "موافق")
                    sleep(3500)
                    hunt()
                }
                "victory" -> {
                    unknown = 0
                    act(s, "تأكيد النصر")
                    runs++
                    log("جولة رقم $runs خلصت")
                    sleep(3000)
                }
                else -> {
                    unknown++
                    log("شاشة مش معروفة ($unknown) — آخر حاجة معروفة: " + (lastName ?: "ولا حاجة"))
                    if (unknown <= 2) sleep(1500)
                    else if (unknown <= 5) { back(); sleep(1500) }
                    else { log("خطأ: وقفت، تهت. آخر شاشة معروفة " + (lastName ?: "ولا حاجة")); return }
                }
            }
        }
        log("معلومة: اتوقفت")
    }

    private var lastName: String? = null

    // v2.9: a tap that changed nothing is not repeated. On a live game the button is gone after the
    // tap; on a still screen the old loop tapped the same point 20 times in 42 seconds, which on a
    // real game is a double-tap risk. Same point plus an unchanged frame means skip, and three
    // skips stop the run instead of hammering one spot.
    private var halt = false
    private var lastSig: IntArray? = null
    private var sigAtTap: IntArray? = null
    private var lastTapX = -1f
    private var lastTapY = -1f
    private var repeatSkips = 0
    private var repeatTaps = 0
    private var lastTapName = ""

    /** 32x32 luma grid: cheap, and enough to tell a changed screen from an unchanged one. */
    private fun sig(b: Bitmap): IntArray {
        val out = IntArray(32 * 32)
        var i = 0
        for (gy in 0 until 32) for (gx in 0 until 32) {
            val x = minOf(b.width - 1, ((gx + 0.5f) * b.width / 32f).toInt())
            val y = minOf(b.height - 1, ((gy + 0.5f) * b.height / 32f).toInt())
            val c = b.getPixel(x, y)
            out[i++] = (((c shr 16 and 255) * 299 + (c shr 8 and 255) * 587 + (c and 255) * 114) / 1000)
        }
        return out
    }

    private fun sigDiff(a: IntArray, b: IntArray): Int {
        var s = 0
        for (i in a.indices) s += kotlin.math.abs(a[i] - b[i])
        return s / a.size
    }

    private fun act(s: Seen, what: String) {
        val (x, y) = Matcher.toScreen(s.hit, s.workCols, s.workRows, s.frameW, s.frameH)
        lastName = s.hit.name
        if (dry()) { log("تجربة بدون لمس: كنت هدوس $what عند %.0f,%.0f (تطابق %.2f)".format(x, y, s.hit.score)); sleep(2000); return }
        // A live game animates every frame, so "the frame did not change" almost never fires there.
        // The signal that matters is the target itself: if the same template is still matching the
        // same point after we already tapped it, the tap is not doing anything. Three taps at one
        // point and the run stops instead of hammering it.
        val samePoint = kotlin.math.abs(x - lastTapX) < 24f && kotlin.math.abs(y - lastTapY) < 24f
        if (samePoint && s.hit.name == lastTapName) repeatTaps++ else repeatTaps = 0
        if (repeatTaps >= 3) {
            log("STOP: «$what» اتلمس $repeatTaps مرات في نفس النقطة والهدف لسه ظاهر — وقفت")
            halt = true
            return
        }
        val prev = sigAtTap; val cur = lastSig
        if (prev != null && cur != null && sigDiff(prev, cur) <= 2 && samePoint) {
            repeatSkips++
            log("معلومة: «$what» نفس النقطة والشاشة ما اتغيرتش — مش هدوس تاني ($repeatSkips/3)")
            sleep(800)
            return
        }
        repeatSkips = 0
        log("دوس $what عند %.0f,%.0f (تطابق %.2f)".format(x, y, s.hit.score))
        progress.taps++
        tapPx(x, y)
        sigAtTap = cur
        lastTapX = x
        lastTapY = y
        lastTapName = s.hit.name
        sleep(1200)
    }

    /**
     * Generic detection: find the calibrated target template anywhere on the current frame and tap
     * its centre. Every attempt logs the score, including the ones that were too low to act on.
     */
    private fun huntByTemplate(target: Templates.Tpl) {
        log("معلومة: الهانت بيتطارد بقالب «hunt_target» (تطابق >= %.2f)".format(MIN_SCORE))
        var shots = 0
        val t0 = System.currentTimeMillis()
        while (!stopped() && System.currentTimeMillis() - t0 < 120_000) {
            val bmp = capture.shot()
            if (bmp == null) { log("خطأ: مفيش لقطة — " + capture.lastError); sleep(700); continue }
            val work = Matcher.toWork(bmp)
            val wt = Matcher.templateToWork(target.bmp, target.screenWidth)
            val pos = tpl.position("hunt_target")
            val found = if (pos != null) {
                val (wx, wy) = Learner.toWorkPoint(pos.first, pos.second, target.screenWidth, target.screenHeight, work.cols(), work.rows())
                Matcher.findNear(work, wt, "hunt_target", MIN_SCORE, wx, wy)
            } else Matcher.find(work, wt, "hunt_target", MIN_SCORE)?.let { Matcher.Found(it, false) }
            val best = found?.hit ?: Matcher.best(work, wt, "hunt_target")
            if (found != null) log("معلومة: الهدف " + (if (found.windowed) "في النافذة" else "بعد بحث الشاشة كلها") + " (تطابق %.2f)".format(found.hit.score))
            if (best == null || best.score < MIN_SCORE) {
                log("معلومة: مفيش هدف في اللقطة دي (أعلى تطابق %.2f)".format(best?.score ?: 0.0))
                work.release(); wt.release()
                sleep(400); continue
            }
            val (x, y) = Matcher.toScreen(best, work.cols(), work.rows(), bmp.width, bmp.height)
            work.release(); wt.release()
            if (dry()) {
                log("تجربة بدون لمس: هدف بتطابق %.2f عند %.0f,%.0f — مش هدوس".format(best.score, x, y))
                sleep(900); continue
            }
            if (tapPx(x, y)) shots++
            log("ضربة %d عند %.0f,%.0f (تطابق %.2f)".format(shots, x, y, best.score))
            sleep(700)
        }
        log("هانت خلص: $shots ضربة")
    }

    private fun confirm(want: String, what: String) {
        val t = tpl.load(want) ?: return
        repeat(3) {
            sleep(900)
            val bmp = capture.shot() ?: return@repeat
            val work = Matcher.toWork(bmp)
            val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
            val h = Matcher.find(work, wt, want, MIN_SCORE)
            wt.release(); work.release()
            if (h != null) { log("تمام: $what فتح " + want + " (%.2f)".format(h.score)); return }
        }
        log("خطأ: $what مفتحش $want بعد 3 محاولات")
    }

    private fun hunt() {
        log("هانت بدأ")
        val probe = capture.shot()
        if (probe == null) { log("خطأ: مفيش لقطة — " + capture.lastError); return }
        val target = tpl.load("hunt_target")?.takeIf {
            Learner.usable(tpl.isConfirmed("hunt_target"), it.screenWidth, it.screenHeight, probe.width, probe.height)
        }
        if (target != null) { huntByTemplate(target); return }
        vision.reset()
        var shots = 0
        val t0 = System.currentTimeMillis()
        while (!stopped() && System.currentTimeMillis() - t0 < 120_000) {
            val bmp = capture.shot()
            if (bmp == null) { log("خطأ: مفيش لقطة — " + capture.lastError); sleep(700); return }
            val blobs = vision.detect(bmp)
            if (blobs.isEmpty()) { sleep(400); continue }
            val b = blobs.first()
            val work = Matcher.toWork(bmp)
            val hh = work.rows(); val ww = work.cols(); work.release()
            val x = (b.cx * bmp.width / ww).toFloat()
            val y = (b.cy * bmp.height / hh).toFloat()
            if (dry()) {
                log("تجربة بدون لمس: حيوان عند %.0f,%.0f (%.2f%%) — حركة مش ضربة".format(x, y, b.cy * 100 / hh))
                sleep(900); continue
            }
            if (tapPx(x, y)) shots++
            log("ضربة %d عند %.0f,%.0f".format(shots, x, y))
            sleep(700)
            val after = capture.shot()
            if (after != null) {
                val moved = vision.detect(after)
                if (moved.size >= blobs.size) log("الضربة مش واضحة، هعيد على نفس المكان")
            }
        }
        log("هانت خلص: $shots ضربة")
    }
}
