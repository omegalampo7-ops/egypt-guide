/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/**
 * Pure geometry for learning mode: turn a touch into a candidate template box, and decide whether a
 * learned template may be used on the current screen. No Android types, so it is JVM-testable.
 */
object Learner {
    data class Box(val x: Int, val y: Int, val w: Int, val h: Int) {
        val right get() = x + w
        val bottom get() = y + h
        val cx get() = x + w / 2
        val cy get() = y + h / 2
    }

    const val MIN_W = 48
    const val MIN_H = 24
    const val MARGIN = 24
    const val DEFAULT_HALF_W = 120
    const val DEFAULT_HALF_H = 60

    /** A box centred on the touch point, clamped inside the screen, or null when it is too small. */
    fun fromTouch(
        tapX: Int, tapY: Int, screenW: Int, screenH: Int,
        halfW: Int = DEFAULT_HALF_W, halfH: Int = DEFAULT_HALF_H
    ): Box? {
        if (screenW <= 2 * MARGIN || screenH <= 2 * MARGIN) return null
        val w = 2 * halfW
        val h = 2 * halfH
        if (w > screenW - 2 * MARGIN || h > screenH - 2 * MARGIN) return null
        // shift the box inside the screen instead of shrinking it, so it keeps its size
        val x = minOf(maxOf(tapX - halfW, MARGIN), screenW - MARGIN - w)
        val y = minOf(maxOf(tapY - halfH, MARGIN), screenH - MARGIN - h)
        val b = Box(x, y, w, h)
        return if (valid(b)) b else null
    }

    fun valid(b: Box?): Boolean = b != null && b.w >= MIN_W && b.h >= MIN_H && b.x >= 0 && b.y >= 0

    /** A template learned on one screen size is never reused on another. */
    fun sameResolution(tplW: Int, tplH: Int, screenW: Int, screenH: Int): Boolean =
        tplW > 0 && tplH > 0 && tplW == screenW && tplH == screenH

    /** Slot name for a learned template: the screen it came from plus its index on that screen. */
    fun slotName(screen: String, index: Int): String {
        val s = screen.trim().lowercase().replace(Regex("[^a-z0-9_]+"), "_").trim('_')
        val base = if (s.isEmpty()) "screen" else s
        return "learn_" + base + "_" + index
    }

    /**
     * A template may only arm a tap when a person confirmed it and it was learned on this exact
     * screen size. Anything else stays inert, so a half-learned template never causes a tap.
     */
    fun usable(confirmed: Boolean, tplW: Int, tplH: Int, screenW: Int, screenH: Int): Boolean =
        confirmed && sameResolution(tplW, tplH, screenW, screenH)

    /**
     * Splits a frame into candidate boxes without knowing where the button is: the frame is cut
     * into a grid, each cell's edge density is measured, and the busiest cells come back first.
     * [luma] is a row-major brightness array (0..255), so this stays free of Android types.
     */
    fun candidates(
        luma: IntArray, w: Int, h: Int,
        cols: Int = 3, rows: Int = 6,
        minEdge: Double = 0.10, maxBoxes: Int = 6
    ): List<Box> {
        if (w <= 0 || h <= 0 || luma.size < w * h || cols <= 0 || rows <= 0) return emptyList()
        val cw = w / cols
        val ch = h / rows
        if (cw < MIN_W || ch < MIN_H) return emptyList()
        class Scored(val b: Box, val score: Double)
        val found = ArrayList<Scored>()
        for (r in 0 until rows) for (c in 0 until cols) {
            val x0 = c * cw; val y0 = r * ch
            var edges = 0; var total = 0
            for (y in y0 until y0 + ch) {
                val row = y * w
                for (x in x0 until x0 + cw - 1) {
                    val d = kotlin.math.abs(luma[row + x] - luma[row + x + 1])
                    if (d > 24) edges++
                    total++
                }
            }
            if (total == 0) continue
            val density = edges.toDouble() / total
            if (density >= minEdge) found.add(Scored(Box(x0, y0, cw, ch), density))
        }
        return found.sortedWith(compareByDescending<Scored> { it.score }.thenBy { it.b.y }.thenBy { it.b.x })
            .take(maxBoxes).map { it.b }
    }

    /**
     * Shrinks a candidate to the content inside it: the bounding box of the strong edges it holds,
     * plus a small margin. A grid cell becomes the button it contains. Returns null when the box
     * holds too little to be a control.
     */
    fun tighten(luma: IntArray, w: Int, h: Int, box: Box, margin: Int = 8, minEdge: Int = 24): Box? {
        if (w <= 0 || h <= 0 || luma.size < w * h) return null
        val x1 = minOf(box.right, w) - 1
        val y1 = minOf(box.bottom, h) - 1
        var l = Int.MAX_VALUE; var t = Int.MAX_VALUE; var r = -1; var b = -1
        for (y in maxOf(box.y, 0)..y1) {
            val row = y * w
            for (x in maxOf(box.x, 0) until x1) {
                if (kotlin.math.abs(luma[row + x] - luma[row + x + 1]) > minEdge) {
                    if (x < l) l = x
                    if (x > r) r = x
                    if (y < t) t = y
                    if (y > b) b = y
                }
            }
        }
        if (r < 0 || b < 0) return null
        val nx = maxOf(l - margin, 0)
        val ny = maxOf(t - margin, 0)
        val nr = minOf(r + margin, w - 1)
        val nb = minOf(b + margin, h - 1)
        val out = Box(nx, ny, nr - nx + 1, nb - ny + 1)
        return if (valid(out)) out else null
    }

    /** A search window inside a frame: x0,y0 origin and w,h size, already clamped. */
    data class Win(val x0: Int, val y0: Int, val w: Int, val h: Int)

    /**
     * The window searched first, around the place the template was learned. Null when the frame is
     * too small for a window worth searching, in which case the caller goes straight to the frame.
     */
    fun window(centerX: Int, centerY: Int, radius: Int, cols: Int, rows: Int, tplW: Int, tplH: Int): Win? {
        if (cols <= 0 || rows <= 0) return null
        val x0 = maxOf(0, centerX - radius)
        val y0 = maxOf(0, centerY - radius)
        val x1 = minOf(cols, centerX + radius)
        val y1 = minOf(rows, centerY + radius)
        val w = x1 - x0
        val h = y1 - y0
        if (w <= tplW || h <= tplH) return null
        return Win(x0, y0, w, h)
    }

    /** Where a point learned on [screenW]x[screenH] lands on a work image of [workW]x[workH]. */
    fun toWorkPoint(x: Int, y: Int, screenW: Int, screenH: Int, workW: Int, workH: Int): Pair<Int, Int> {
        if (screenW <= 0 || screenH <= 0) return 0 to 0
        return (x.toLong() * workW / screenW).toInt() to (y.toLong() * workH / screenH).toInt()
    }

    /** True when the touch really landed inside the box it is supposed to have learned. */
    fun contains(b: Box, tapX: Int, tapY: Int): Boolean =
        tapX >= b.x && tapX < b.right && tapY >= b.y && tapY < b.bottom
}
