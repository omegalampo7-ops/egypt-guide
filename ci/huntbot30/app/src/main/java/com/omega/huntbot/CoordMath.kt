/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/** Pure coordinate maths, kept out of the Android classes so it can be unit tested on the JVM. */
object CoordMath {
    /** A touch on the displayed image -> the same point in the captured bitmap. */
    fun mapTouch(x: Float, y: Float, viewW: Int, viewH: Int, bmpW: Int, bmpH: Int): Pair<Float, Float> {
        val bx = if (viewW <= 0) 0f else x * bmpW / viewW
        val by = if (viewH <= 0) 0f else y * bmpH / viewH
        return bx.coerceIn(0f, (bmpW - 1).toFloat()) to by.coerceIn(0f, (bmpH - 1).toFloat())
    }

    /**
     * A point in the captured frame's own pixels, from work-image coordinates.
     *
     * The frame is the authority: a screenshot of the display has the display's own pixel size, so a
     * point measured in the frame maps straight back to a touch on the display. Scaling by anything
     * else (the view, resources.displayMetrics) shrinks the y axis and the tap lands short.
     */
    fun screenOf(cx: Double, cy: Double, workW: Int, workH: Int, frameW: Int, frameH: Int): Pair<Float, Float> {
        if (workW <= 0 || workH <= 0) return 0f to 0f
        return (cx * frameW / workW).toFloat() to (cy * frameH / workH).toFloat()
    }

    /** Crop box centred on [bx],[by], clamped inside the bitmap. Returns x, y, w, h. */
    fun cropRect(bx: Float, by: Float, bmpW: Int, bmpH: Int, fracW: Double, fracH: Double): IntArray {
        val w = (bmpW * fracW).toInt().coerceIn(1, bmpW)
        val h = (bmpH * fracH).toInt().coerceIn(1, bmpH)
        val x = (bx - w / 2f).toInt().coerceIn(0, bmpW - w)
        val y = (by - h / 2f).toInt().coerceIn(0, bmpH - h)
        return intArrayOf(x, y, w, h)
    }
}
