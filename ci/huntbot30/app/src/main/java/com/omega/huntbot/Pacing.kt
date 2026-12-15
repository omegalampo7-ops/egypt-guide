/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import java.util.Random

/**
 * Natural pacing in one place: every delay and every tap offset comes from here, from a seed, so
 * a test can assert the bounds and a CI run is reproducible with a fixed seed.
 *
 * Natural means a human rhythm, not detection evasion: nothing here touches the network, the
 * game's security, or another account.
 */
class Pacing(seed: Long = System.nanoTime()) {
    private val r = Random(seed)

    /** Between two taps on the same screen. */
    fun interTapMs(): Long = 900L + r.nextInt(1301)        // 900 .. 2200

    /** A short pause, like someone glancing at the screen. */
    fun shortPauseMs(): Long = 2500L + r.nextInt(3501)     // 2500 .. 6000

    /** A longer break, like someone putting the phone down for a moment. */
    fun longBreakMs(): Long = 20_000L + r.nextInt(25_001)  // 20000 .. 45000

    /** Polling delay while waiting for a confirmation. */
    fun pollMs(): Long = 300L + r.nextInt(301)             // 300 .. 600

    fun shouldShortPause(): Boolean = r.nextInt(100) < 12
    fun shouldLongBreak(): Boolean = r.nextInt(100) < 2

    /** Offset inside +/-[radius], uniform. */
    fun offset(radius: Double): Double = if (radius <= 0.0) 0.0 else (r.nextDouble() * 2 - 1) * radius

    /** A tap point near [cx],[cy] but never outside the +/-[radiusX],[radiusY] box. */
    fun tapPoint(cx: Double, cy: Double, radiusX: Double, radiusY: Double): Pair<Double, Double> =
        (cx + offset(radiusX)) to (cy + offset(radiusY))

    /** A permutation of 0..n-1: independent actions run in a slightly different order each time. */
    fun orderOf(n: Int): List<Int> {
        val l = (0 until n).toMutableList()
        for (i in n - 1 downTo 1) { val j = r.nextInt(i + 1); val t = l[i]; l[i] = l[j]; l[j] = t }
        return l
    }
}
