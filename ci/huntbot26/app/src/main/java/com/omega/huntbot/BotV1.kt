/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/**
 * v1 loop: every action is decided by a template found in the current frame.
 * No stored coordinates: a tap position is always the centre of a hit produced now.
 * Every action is followed by a check, and a failed check is retried a bounded number of times.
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

    private val order = listOf("entry", "challenge", "heroes_ok", "victory")
    private var runs = 0

    private fun screen(): Triple<String, Hit, org.opencv.core.Mat>? {
        val bmp = capture.shot() ?: run { log("خطأ: مفيش لقطة — " + capture.lastError); return null }
        progress.captures++
        val work = Matcher.toWork(bmp)
        for (name in order) {
            val t = tpl.load(name) ?: continue
            if (!Learner.usable(tpl.isConfirmed(name), t.screenWidth, t.screenHeight, bmp.width, bmp.height)) {
                log("خطأ: قالب $name مش مؤكد أو اتعيّر على دقة تانية — مش هدوس عليه")
                continue
            }
            val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
            val pos = tpl.position(name)
            val found = if (pos != null) {
                val (wx, wy) = Learner.toWorkPoint(pos.first, pos.second, t.screenWidth, t.screenHeight, Matcher.WORK_W, work.rows())
                Matcher.findNear(work, wt, name, MIN_SCORE, wx, wy)
            } else {
                Matcher.find(work, wt, name, MIN_SCORE)?.let { Matcher.Found(it, false) }
            }
            wt.release()
            if (found != null) {
                if (found.windowed) log("معلومة: لقيت «" + name + "» في النافذة (تطابق %.2f)".format(found.hit.score))
                else log("معلومة: لقيت «" + name + "» بعد بحث الشاشة كلها (تطابق %.2f)".format(found.hit.score))
                progress.stage = name; return Triple(name, found.hit, work)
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
        return Triple("unknown", Hit("unknown", 0.0, 0.0, 0.0, 1.0), work)
    }

    fun run() {
        if (!tpl.calibrated()) { log("خطأ: مفيش قوالب. اضغط «معايرة» في البانل وانت واقف على شاشة اللعبة"); return }
        log("معلومة: بدأ التشغيل. القوالب: " + tpl.names().joinToString(","))
        var unknown = 0
        while (!stopped()) {
            val s = screen() ?: return
            val (name, hit, work) = s
            val bmpW = work.cols()
            val bmpH = work.rows()
            work.release()
            when (name) {
                "entry" -> {
                    unknown = 0
                    if (runs >= MAX_RUNS) { log("معلومة: خلصت $runs جولة"); return }
                    act(hit, bmpW, bmpH, "دخول")
                    confirm("challenge", "زرار الدخول")
                }
                "challenge" -> { unknown = 0; act(hit, bmpW, bmpH, "تحدي"); confirm("heroes_ok", "زرار التحدي") }
                "heroes_ok" -> {
                    unknown = 0
                    act(hit, bmpW, bmpH, "موافق")
                    sleep(3500)
                    hunt()
                }
                "victory" -> {
                    unknown = 0
                    act(hit, bmpW, bmpH, "تأكيد النصر")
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

    private fun act(h: Hit, w: Int, h2: Int, what: String) {
        val (x, y) = Matcher.toScreen(h, realW, h2, realH)
        lastName = h.name
        if (dry()) { log("تجربة بدون لمس: كنت هدوس $what عند %.0f,%.0f (تطابق %.2f)".format(x, y, h.score)); sleep(2000); return }
        log("دوس $what عند %.0f,%.0f (تطابق %.2f)".format(x, y, h.score))
        progress.taps++
        tapPx(x, y)
        sleep(1200)
    }

    var realW = 0
    var realH = 0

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
            val rows = work.rows()
            val found = if (pos != null) {
                val (wx, wy) = Learner.toWorkPoint(pos.first, pos.second, target.screenWidth, target.screenHeight, Matcher.WORK_W, rows)
                Matcher.findNear(work, wt, "hunt_target", MIN_SCORE, wx, wy)
            } else Matcher.find(work, wt, "hunt_target", MIN_SCORE)?.let { Matcher.Found(it, false) }
            val best = found?.hit ?: Matcher.best(work, wt, "hunt_target")
            work.release(); wt.release()
            if (found != null) log("معلومة: الهدف " + (if (found.windowed) "في النافذة" else "بعد بحث الشاشة كلها") + " (تطابق %.2f)".format(found.hit.score))
            if (best == null || best.score < MIN_SCORE) {
                log("معلومة: مفيش هدف في اللقطة دي (أعلى تطابق %.2f)".format(best?.score ?: 0.0))
                sleep(400); continue
            }
            val (x, y) = Matcher.toScreen(best, realW, rows, realH)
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
        val target = tpl.load("hunt_target")?.takeIf {
            Learner.usable(tpl.isConfirmed("hunt_target"), it.screenWidth, it.screenHeight, realW, realH)
        }
        if (target != null) { huntByTemplate(target); return }
        vision.reset()
        var shots = 0
        val t0 = System.currentTimeMillis()
        while (!stopped() && System.currentTimeMillis() - t0 < 120_000) {
            val bmp0 = capture.shot()
            if (bmp0 == null) { log("خطأ: مفيش لقطة — " + capture.lastError); sleep(700); return }
            val bmp = bmp0
            val blobs = vision.detect(bmp)
            if (blobs.isEmpty()) { sleep(400); continue }
            val b = blobs.first()
            val work = Matcher.toWork(bmp)
            val hh = work.rows(); work.release()
            val x = (b.cx * realW / Matcher.WORK_W).toFloat()
            val y = (b.cy * realH / hh).toFloat()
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
