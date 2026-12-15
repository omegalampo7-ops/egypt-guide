/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import kotlin.math.abs
import kotlin.math.hypot

data class Target(val cx: Float, val cy: Float, val vx: Float, val vy: Float, val bx0: Int, val by0: Int, val bx1: Int, val by1: Int)

/**
 * Finds living animals in the hunt screen. The camera is fixed, so: subtract the empty background (assets/bg288x640.png,
 * the median of Omega's video; a fallback learns its own median), take blobs, drop text/dots/carcasses, track them, estimate the head.
 * Works on a 288x640 copy of the screenshot ("small" coordinates), results are scaled back to screen pixels by the caller.
 */
class Detector(ctx: Context) {
    companion object { const val SW = 288; const val SH = 640 }
    private val bg: IntArray = run {
        val b = BitmapFactory.decodeStream(ctx.assets.open("bg288x640.png"))
        IntArray(SW * SH).also { b.getPixels(it, 0, SW, 0, 0, SW, SH) }
    }
    private class Track(var cx: Float, var cy: Float, var vx: Float, var vy: Float, val born: Long, var seen: Long)
    private val tracks = ArrayList<Track>()
    private val tapped = ArrayList<Triple<Float, Float, Long>>()   // where we tapped, ignore blobs there for a while

    fun small(bmp: Bitmap): IntArray {
        val s = Bitmap.createScaledBitmap(bmp, SW, SH, true)
        return IntArray(SW * SH).also { s.getPixels(it, 0, SW, 0, 0, SW, SH) }
    }

    fun markTapped(sx: Float, sy: Float, now: Long) { tapped.add(Triple(sx, sy, now)) }

    /** @return living targets sorted by closeness to the bottom (closest animals first). */
    fun find(px: IntArray, now: Long): List<Target> {
        val y0 = (SH * P.PLAY_Y0 / 100).toInt(); val y1 = (SH * P.PLAY_Y1 / 100).toInt()
        val mask = BooleanArray(SW * SH)
        for (y in y0 until y1) for (x in 0 until SW) {
            val i = y * SW + x
            val a = px[i]; val b = bg[i]
            val d = abs(((a shr 16) and 255) - ((b shr 16) and 255)) + abs(((a shr 8) and 255) - ((b shr 8) and 255)) + abs((a and 255) - (b and 255))
            mask[i] = d > 90
        }
        val m = dilate(erode(mask, 1), 4)
        val seen = BooleanArray(SW * SH)
        val out = ArrayList<Target>()
        val stack = IntArray(SW * SH)
        for (y in y0 until y1) for (x in 0 until SW) {
            val s0 = y * SW + x
            if (!m[s0] || seen[s0]) continue
            var sp = 0; stack[sp++] = s0; seen[s0] = true
            var minX = x; var maxX = x; var minY = y; var maxY = y
            var bright = 0L; var cnt = 0; var yellow = 0
            while (sp > 0) {
                val i = stack[--sp]; val cx = i % SW; val cy = i / SW
                if (cx < minX) minX = cx; if (cx > maxX) maxX = cx; if (cy < minY) minY = cy; if (cy > maxY) maxY = cy
                val c = px[i]; val r = (c shr 16) and 255; val g = (c shr 8) and 255; val b = c and 255
                bright += (r + g + b) / 3; cnt++
                if (r > 200 && g > 170 && b < 120) yellow++
                for (n in intArrayOf(i - 1, i + 1, i - SW, i + SW)) {
                    if (n < 0 || n >= SW * SH) continue
                    if (m[n] && !seen[n]) { seen[n] = true; stack[sp++] = n }
                }
            }
            val w = maxX - minX; val h = maxY - minY
            if (w * h < 150 || w > 140 || h > 100) continue                    // too small, or not an animal (big overlay)
            if (bright / cnt > 200 && abs(w - h) <= 6 && w <= 35) continue    // white touch dot
            if (yellow.toFloat() / cnt > 0.35f) continue                       // yellow score text
            out.add(Target((minX + maxX) / 2f, (minY + maxY) / 2f, 0f, 0f, minX, minY, maxX, maxY))
        }
        return track(out, now)
    }

    private fun track(blobs: List<Target>, now: Long): List<Target> {
        tapped.removeAll { now - it.third > 4000 }
        val res = ArrayList<Target>()
        val used = HashSet<Track>()
        for (b in blobs) {
            var best: Track? = null; var bd = 45f
            for (t in tracks) { if (t in used) continue; val d = hypot(t.cx - b.cx, t.cy - b.cy); if (d < bd) { bd = d; best = t } }
            val t = best ?: Track(b.cx, b.cy, 0f, 0f, now, now).also { tracks.add(it) }
            used.add(t)
            val dt = (now - t.seen) / 1000f
            if (dt > 0.05f && best != null) {
                t.vx = 0.6f * t.vx + 0.4f * (b.cx - t.cx) / dt
                t.vy = 0.6f * t.vy + 0.4f * (b.cy - t.cy) / dt
            }
            t.cx = b.cx; t.cy = b.cy; t.seen = now
            val speed = hypot(t.vx, t.vy)
            val age = (now - t.born) / 1000f
            if (age > 1.5f && speed < 4f) continue                         // lying still: carcass
            if (tapped.any { hypot(it.first - b.cx, it.second - b.cy) < 25f }) continue
            res.add(b.copy(vx = t.vx, vy = t.vy))
        }
        tracks.removeAll { now - it.seen > 1500 }
        return res.sortedByDescending { it.cy }
    }

    /** Head point in small coordinates. Assumed: head is at the leading end of the body, about 20% in, 40% down. Needs calibration. */
    fun headOf(t: Target, leadMs: Int): Pair<Float, Float> {
        val w = (t.bx1 - t.bx0).toFloat(); val h = (t.by1 - t.by0).toFloat()
        val dir = if (abs(t.vx) > 6f) (if (t.vx > 0) 1 else -1) else 0
        val hx = when (dir) { 1 -> t.bx1 - 0.2f * w; -1 -> t.bx0 + 0.2f * w; else -> t.cx }
        val hy = t.by0 + 0.4f * h
        val lead = leadMs / 1000f
        return (hx + t.vx * lead) to (hy + t.vy * lead)
    }

    private fun erode(m: BooleanArray, it: Int): BooleanArray {
        var a = m
        repeat(it) { val o = BooleanArray(a.size)
            for (y in 1 until SH - 1) for (x in 1 until SW - 1) { val i = y * SW + x
                o[i] = a[i] && a[i - 1] && a[i + 1] && a[i - SW] && a[i + SW] }
            a = o }
        return a
    }
    private fun dilate(m: BooleanArray, it: Int): BooleanArray {
        var a = m
        repeat(it) { val o = BooleanArray(a.size)
            for (y in 1 until SH - 1) for (x in 1 until SW - 1) { val i = y * SW + x
                o[i] = a[i] || a[i - 1] || a[i + 1] || a[i - SW] || a[i + SW] }
            a = o }
        return a
    }
}
