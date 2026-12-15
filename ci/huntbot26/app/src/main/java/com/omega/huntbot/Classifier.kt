/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.graphics.Bitmap
import org.json.JSONObject
import kotlin.math.abs

enum class Screen { S1_ENTRY, S2_RANKING, S3_HEROES, S5_HUNT, S6_VICTORY, UNKNOWN }

/** Screen classifier: compares small gray thumbnails of fixed regions with templates (templates.json, made from the video). */
class Classifier(ctx: Context) {
    private val tw: Int; private val th: Int
    private val regions = HashMap<String, DoubleArray>()
    private val keys = HashMap<String, List<String>>()
    private val tpl = HashMap<String, HashMap<String, DoubleArray>>()
    var threshold = 22.0

    init {
        val j = JSONObject(ctx.assets.open("templates.json").bufferedReader().readText())
        tw = j.getInt("w"); th = j.getInt("h")
        val r = j.getJSONObject("regions")
        for (k in r.keys()) { val a = r.getJSONArray(k); regions[k] = DoubleArray(4) { a.getDouble(it) } }
        val kk = j.getJSONObject("keys")
        for (s in kk.keys()) { val a = kk.getJSONArray(s); keys[s] = List(a.length()) { a.getString(it) } }
        val t = j.getJSONObject("templates")
        for (s in t.keys()) {
            val m = HashMap<String, DoubleArray>(); val o = t.getJSONObject(s)
            for (k in o.keys()) { val a = o.getJSONArray(k); m[k] = DoubleArray(a.length()) { a.getDouble(it) } }
            tpl[s] = m
        }
    }

    private fun thumb(px: IntArray, w: Int, h: Int, reg: DoubleArray): DoubleArray {
        val x0 = (w * reg[0] / 100).toInt(); val y0 = (h * reg[1] / 100).toInt()
        val x1 = (w * reg[2] / 100).toInt(); val y1 = (h * reg[3] / 100).toInt()
        val rw = x1 - x0; val rh = y1 - y0
        val out = DoubleArray(tw * th)
        for (j in 0 until th) {
            val ya = (rh * j) / th; val yb = maxOf(ya + 1, (rh * (j + 1)) / th)
            for (i in 0 until tw) {
                val xa = (rw * i) / tw; val xb = maxOf(xa + 1, (rw * (i + 1)) / tw)
                var sum = 0L; var n = 0
                for (y in ya until yb) for (x in xa until xb) {
                    val c = px[(y0 + y) * w + (x0 + x)]
                    val r = (c shr 16) and 255; val g = (c shr 8) and 255; val b = c and 255
                    sum += (299 * r + 587 * g + 114 * b) / 1000; n++
                }
                out[j * tw + i] = sum.toDouble() / n
            }
        }
        return out
    }

    private fun dist(a: DoubleArray, b: DoubleArray): Double { var s = 0.0; for (i in a.indices) s += abs(a[i] - b[i]); return s / a.size }

    fun classify(bmp: Bitmap): Pair<Screen, Map<String, Double>> {
        val w = bmp.width; val h = bmp.height
        val px = IntArray(w * h); bmp.getPixels(px, 0, w, 0, 0, w, h)
        val cache = HashMap<String, DoubleArray>()
        val scores = HashMap<String, Double>()
        for ((s, ks) in keys) {
            var tot = 0.0
            for (k in ks) { val t = cache.getOrPut(k) { thumb(px, w, h, regions[k]!!) }; tot += dist(t, tpl[s]!![k]!!) }
            scores[s] = tot / ks.size
        }
        val best = scores.minByOrNull { it.value }!!
        val scr = if (best.value >= threshold) Screen.UNKNOWN else when (best.key) {
            "S1" -> Screen.S1_ENTRY; "S2" -> Screen.S2_RANKING; "S3" -> Screen.S3_HEROES
            "S5" -> Screen.S5_HUNT; "S6" -> Screen.S6_VICTORY; else -> Screen.UNKNOWN
        }
        return scr to scores
    }
}
