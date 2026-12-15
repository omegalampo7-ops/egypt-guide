/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.graphics.Bitmap
import org.opencv.android.Utils
import org.opencv.core.Core
import org.opencv.core.Mat
import org.opencv.core.Size
import org.opencv.imgproc.Imgproc

data class Hit(val name: String, val score: Double, val cx: Double, val cy: Double, val scale: Double)

object Matcher {
    init { Native.opencv() }

    const val WORK_W = 360
    val SCALES = doubleArrayOf(0.70, 0.75, 0.80, 0.85, 0.90, 0.95, 1.0, 1.05, 1.10, 1.15, 1.20, 1.25, 1.30)

    fun toWork(bmp: Bitmap): Mat {
        val full = Mat(); Utils.bitmapToMat(bmp, full)
        val gray = Mat(); Imgproc.cvtColor(full, gray, Imgproc.COLOR_RGBA2GRAY); full.release()
        val h = (gray.rows().toDouble() * WORK_W / gray.cols()).toInt()
        val out = Mat()
        Imgproc.resize(gray, out, Size(WORK_W.toDouble(), h.toDouble()), 0.0, 0.0, Imgproc.INTER_AREA)
        gray.release()
        return out
    }

    fun templateToWork(bmp: Bitmap, capturedScreenWidth: Int): Mat {
        val full = Mat(); Utils.bitmapToMat(bmp, full)
        val gray = Mat(); Imgproc.cvtColor(full, gray, Imgproc.COLOR_RGBA2GRAY); full.release()
        val k = WORK_W.toDouble() / capturedScreenWidth
        val out = Mat()
        Imgproc.resize(gray, out, Size(gray.cols() * k, gray.rows() * k), 0.0, 0.0, Imgproc.INTER_AREA)
        gray.release()
        return out
    }

    fun find(screen: Mat, tpl: Mat, name: String, minScore: Double = 0.80): Hit? {
        val b = best(screen, tpl, name) ?: return null
        return if (b.score >= minScore) b else null
    }

    /** The best match anywhere on the frame, whatever its score. Callers decide the threshold. */
    fun best(screen: Mat, tpl: Mat, name: String): Hit? {
        var best: Hit? = null
        for (s in SCALES) {
            val t = Mat()
            Imgproc.resize(tpl, t, Size(tpl.cols() * s, tpl.rows() * s), 0.0, 0.0, Imgproc.INTER_AREA)
            if (t.cols() >= screen.cols() || t.rows() >= screen.rows()) { t.release(); continue }
            val res = Mat()
            Imgproc.matchTemplate(screen, t, res, Imgproc.TM_CCOEFF_NORMED)
            val mm = Core.minMaxLoc(res); res.release()
            val cx = mm.maxLoc.x + t.cols() / 2.0
            val cy = mm.maxLoc.y + t.rows() / 2.0
            val cur = best
            if (cur == null || mm.maxVal > cur.score) best = Hit(name, mm.maxVal, cx, cy, s)
            t.release()
        }
        return best
    }

    /** A hit plus which search produced it: the window around where the template was learned, or the whole frame. */
    data class Found(val hit: Hit, val windowed: Boolean)

    /**
     * Search the window around [centerX],[centerY] first. Only when that window holds nothing above
     * [minScore] does it search the whole frame. [windowed] says which one fired, so the log can be honest.
     */
    fun findNear(
        screen: Mat, tpl: Mat, name: String, minScore: Double,
        centerX: Int, centerY: Int, radius: Int = 70
    ): Found? {
        val w = Learner.window(centerX, centerY, radius, screen.cols(), screen.rows(), tpl.cols(), tpl.rows())
        if (w != null) {
            val sub = screen.submat(w.y0, w.y0 + w.h, w.x0, w.x0 + w.w)
            val b = best(sub, tpl, name)
            sub.release()
            if (b != null && b.score >= minScore) {
                return Found(Hit(name, b.score, b.cx + w.x0, b.cy + w.y0, b.scale), true)
            }
        }
        val f = find(screen, tpl, name, minScore) ?: return null
        return Found(f, false)
    }

    /**
     * A hit in work coordinates -> a touch in the pixels of the frame it was found in.
     * [frameW],[frameH] must be the captured bitmap's own width and height, never the view's or
     * resources.displayMetrics: those are a different box and the tap lands short.
     */
    fun toScreen(h: Hit, workCols: Int, workRows: Int, frameW: Int, frameH: Int): Pair<Float, Float> =
        CoordMath.screenOf(h.cx, h.cy, workCols, workRows, frameW, frameH)

    /**
     * Proves OpenCV actually runs on this device: builds a bitmap, converts it, matches a piece of
     * it against itself. Called once when the service connects, so the log says whether the vision
     * stack is alive before anything is tapped.
     */
    fun selfTest(): String = try {
        val bmp = Bitmap.createBitmap(64, 64, Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(bmp)
        c.drawColor(android.graphics.Color.DKGRAY)
        val paint = android.graphics.Paint()
        paint.color = android.graphics.Color.WHITE
        c.drawRect(20f, 20f, 44f, 44f, paint)
        val work = toWork(bmp)
        val tpl = Mat(work, org.opencv.core.Rect(18, 18, 28, 28)).clone()
        val r = best(work, tpl, "selftest")
        tpl.release(); work.release(); bmp.recycle()
        if (r == null) "OpenCV اتحمّل بس المطابقة رجعت فاضية"
        else "OpenCV شغال (اختبار داخلي %.2f)".format(r.score)
    } catch (t: Throwable) {
        "OpenCV مش شغال: " + t.javaClass.simpleName + ": " + (t.message ?: "")
    }
}
