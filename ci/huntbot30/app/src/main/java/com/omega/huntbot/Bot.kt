/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import kotlin.random.Random

/** What the bot needs from the phone. BotService implements it; a fake can implement it for tests. */
interface Device {
    val stopped: Boolean
    val widthPx: Int
    val heightPx: Int
    fun screenshot(): Bitmap?
    fun tapPx(x: Float, y: Float): Boolean
    fun back()
    fun launchGame(): Boolean
    fun saveShot(bmp: Bitmap, tag: String)
}

/**
 * Alliance Hunt loop. Every step: expect a screen (visual check) -> act -> expect the next screen within a timeout.
 * Failure of any check returns to the loop top, which re-classifies the screen (last known good state is kept in [last]).
 */
class Bot(private val dev: Device, private val cls: Classifier, private val det: Detector, private val cfg: Settings) {
    private var last = Screen.UNKNOWN          // last confirmed screen = checkpoint
    private var runsDone = 0
    private var unknown = 0
    private var stuck = 0

    private fun log(s: String) = AppLog.d(s)
    private fun sleep(ms: Long) { var left = ms; while (left > 0 && !dev.stopped) { val s = minOf(left, 100L); Thread.sleep(s); left -= s } }
    private fun jitter(ms: Int) = (ms * (0.85 + Random.nextDouble() * 0.3)).toLong()

    private fun tapPct(p: Pair<Double, Double>, spread: Float = 6f): Boolean {
        val x = (dev.widthPx * p.first / 100).toFloat() + Random.nextFloat() * spread * 2 - spread
        val y = (dev.heightPx * p.second / 100).toFloat() + Random.nextFloat() * spread * 2 - spread
        if (cfg.dryRun) { log("DRY would tap %.0f,%.0f (%.0f%%,%.0f%%)".format(x, y, p.first, p.second)); return false }
        log("tap %.0f,%.0f (%.0f%%,%.0f%%)".format(x, y, p.first, p.second))
        return dev.tapPx(x, y)
    }

    private var blackRun = 0
    private var dryShots = 0

    /** Percent of near-black pixels (sampled). A secure/blocked window gives ~100%. */
    private fun blackPct(b: Bitmap): Int {
        var black = 0; var n = 0
        var y = 0
        while (y < b.height) { var x = 0
            while (x < b.width) { val c = b.getPixel(x, y); if (((c shr 16 and 255) + (c shr 8 and 255) + (c and 255)) / 3 < 12) black++; n++; x += 24 }
            y += 24 }
        return black * 100 / n
    }

    private fun look(): Screen? {
        val b = dev.screenshot() ?: return null
        val bp = blackPct(b)
        if (bp >= 95) { blackRun++; log("SHOT ${b.width}x${b.height} display ${dev.widthPx}x${dev.heightPx} black=$bp% -> BLACK/BLOCKED ($blackRun)"); if (blackRun >= 3) { log("STOP: screenshots are black, the game blocks capture or the screen is off"); throw IllegalStateException("black screenshots") }; return Screen.UNKNOWN }
        blackRun = 0
        val (s, sc) = cls.classify(b)
        if (s == Screen.UNKNOWN && cfg.saveFailShots) dev.saveShot(b, "unknown")
        log("shot ${b.width}x${b.height} display ${dev.widthPx}x${dev.heightPx} black=$bp% real picture; screen=$s " + sc.entries.joinToString(" ") { "%s:%.0f".format(it.key, it.value) })
        return s
    }

    /** Dry run: draw where we would tap on a copy of the screenshot and save it (max 20). */
    private fun saveMarked(b: Bitmap, marks: List<Pair<Float, Float>>) {
        if (dryShots >= 20) return
        dryShots++
        val c = b.copy(Bitmap.Config.ARGB_8888, true); val cv = Canvas(c)
        val p = Paint().apply { color = Color.RED; style = Paint.Style.STROKE; strokeWidth = 6f }
        for ((x, y) in marks) { cv.drawCircle(x, y, 40f, p); cv.drawLine(x - 60, y, x + 60, y, p); cv.drawLine(x, y - 60, x, y + 60, p) }
        dev.saveShot(c, "dry")
    }

    /** Wait until the screen becomes [want] (checked every 700 ms) or timeout. */
    private fun expect(want: Screen, timeoutMs: Long): Boolean {
        val t0 = System.currentTimeMillis()
        while (!dev.stopped && System.currentTimeMillis() - t0 < timeoutMs) {
            sleep(700)
            if (look() == want) { last = want; return true }
        }
        log("FAIL expected $want within ${timeoutMs}ms")
        return false
    }

    fun run() {
        log("bot start: maxRuns=${cfg.maxRuns}")
        while (!dev.stopped) {
            val s = look()
            if (s == null) { stuck++; log("no screenshot ($stuck)"); sleep(1500); if (stuck > 8) { log("STOP: screenshots keep failing"); return }; continue }
            stuck = 0
            when (s) {
                Screen.S1_ENTRY -> {
                    unknown = 0; last = s
                    if (runsDone >= cfg.maxRuns) { log("DONE: $runsDone run(s)"); return }
                    tapPct(P.ENTER); if (cfg.dryRun) { sleep(2500) } else if (!expect(Screen.S2_RANKING, 3500)) log("retry S1")
                }
                Screen.S2_RANKING -> { unknown = 0; last = s; tapPct(P.CHALLENGE); if (cfg.dryRun) sleep(2500) else expect(Screen.S3_HEROES, 3500) }
                Screen.S3_HEROES -> {
                    unknown = 0; last = s
                    tapPct(P.HERO); sleep(jitter(500)); tapPct(P.HERO_OK)
                    if (cfg.dryRun) sleep(2500) else { sleep(3500); hunt() }   // countdown 2,1,go
                }
                Screen.S5_HUNT -> { unknown = 0; hunt() }
                Screen.S6_VICTORY -> {
                    unknown = 0; last = s; tapPct(P.CONFIRM)
                    if (cfg.dryRun) sleep(2500) else { runsDone++; log("run $runsDone done"); expect(Screen.S1_ENTRY, 4000) }
                }
                Screen.UNKNOWN -> {
                    unknown++
                    log("unknown x$unknown (last=$last)")
                    when {
                        unknown in 1..2 -> sleep(2000)                    // popups, notifications, loading
                        unknown in 3..5 -> { dev.back(); sleep(1500) }
                        unknown in 6..8 -> { dev.launchGame(); sleep(8000) }
                        else -> { log("STOP: lost, last known=$last"); return }
                    }
                }
            }
        }
        log("bot stopped by user")
    }

    private fun hunt() {
        log("hunt start")
        val t0 = System.currentTimeMillis()
        var misses = 0; var shots = 0; var notHunt = 0; var i = 0
        while (!dev.stopped && System.currentTimeMillis() - t0 < 115_000) {
            val b = dev.screenshot()
            if (b == null) { sleep(500); continue }
            val now = System.currentTimeMillis()
            if (i++ % 3 == 0) {
                val (s, _) = cls.classify(b)
                if (s == Screen.S5_HUNT) notHunt = 0 else notHunt++
                if (s == Screen.S6_VICTORY) { log("victory seen, shots=$shots"); return }
                if (notHunt >= 4 && s != Screen.UNKNOWN) { log("left hunt screen: $s"); return }
                if (notHunt >= 10) { log("hunt lost"); return }
            }
            val small = det.small(b)
            val targets = det.find(small, now)
            if (targets.isEmpty()) { misses++; sleep(300); continue }
            val t = targets[0]
            if (cfg.dryRun) log("DRY blobs=${targets.size} first box=${t.bx0},${t.by0}-${t.bx1},${t.by1}")
            val (hx, hy) = det.headOf(t, cfg.leadMs)
            val sx = hx * dev.widthPx / Detector.SW; val sy = hy * dev.heightPx / Detector.SH
            // stay inside the play area and away from the quit button
            val yPct = sy * 100 / dev.heightPx; val xPct = sx * 100 / dev.widthPx
            if (yPct < P.PLAY_Y0 || yPct > P.PLAY_Y1 || xPct < 0 || xPct > 100) { sleep(200); continue }
            if (cfg.dryRun) {
                log("DRY would shoot head at %.0f,%.0f px (%.0f%%,%.0f%%) v=%.0f,%.0f".format(sx, sy, xPct, yPct, t.vx, t.vy))
                if (i % 4 == 0) saveMarked(b, targets.take(3).map { val (hx2, hy2) = det.headOf(it, cfg.leadMs); (hx2 * dev.widthPx / Detector.SW) to (hy2 * dev.heightPx / Detector.SH) })
                sleep(jitter(cfg.tapIntervalMs)); continue
            }
            dev.tapPx(sx, sy); shots++
            det.markTapped(hx, hy, now)
            log("shot %d at %.0f%%,%.0f%% v=%.0f,%.0f".format(shots, xPct, yPct, t.vx, t.vy))
            sleep(jitter(cfg.tapIntervalMs))
        }
        log("hunt end: shots=$shots misses=$misses")
        last = Screen.S5_HUNT
    }
}
