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

/**
 * Finds moving animals by frame differencing: the UI and the map are static, an animal in
 * motion is not. Nothing device specific is stored, so it works on any screen size.
 * Results are in working-image coordinates (see [Matcher.WORK_W]).
 */
class HuntVision {
    init { Native.opencv() }

    class Blob(val cx: Double, val cy: Double, val box: IntArray, val area: Int)

    private var prev: Mat? = null

    fun reset() { prev?.release(); prev = null }

    fun detect(bmp: Bitmap): List<Blob> {
        val now = Matcher.toWork(bmp)
        val p = prev
        val out = ArrayList<Blob>()
        if (p != null && p.rows() == now.rows() && p.cols() == now.cols()) {
            val diff = Mat()
            Core.absdiff(now, p, diff)
            val mask = Mat()
            Imgproc.threshold(diff, mask, 22.0, 255.0, Imgproc.THRESH_BINARY)
            diff.release()
            // ignore the HUD strips top and bottom: animals only live in the middle band
            val y0 = (mask.rows() * 0.30).toInt()
            val y1 = (mask.rows() * 0.72).toInt()
            for (y in 0 until mask.rows()) {
                if (y in y0 until y1) continue
                for (x in 0 until mask.cols()) mask.put(y, x, 0.0)
            }
            val k = Imgproc.getStructuringElement(Imgproc.MORPH_RECT, Size(3.0, 3.0))
            Imgproc.erode(mask, mask, k)
            Imgproc.dilate(mask, mask, k, org.opencv.core.Point(-1.0, -1.0), 4)
            k.release()
            val contours = ArrayList<org.opencv.core.MatOfPoint>()
            Imgproc.findContours(mask, contours, Mat(), Imgproc.RETR_EXTERNAL, Imgproc.CHAIN_APPROX_SIMPLE)
            for (c in contours) {
                val r = Imgproc.boundingRect(c)
                val area = r.width * r.height
                if (area < 90 || r.width > 150 || r.height > 110) { c.release(); continue }
                out.add(Blob(r.x + r.width / 2.0, r.y + r.height / 2.0, intArrayOf(r.x, r.y, r.width, r.height), area))
                c.release()
            }
            mask.release()
        }
        prev?.release()
        prev = now
        out.sortByDescending { it.area }
        return out
    }
}
