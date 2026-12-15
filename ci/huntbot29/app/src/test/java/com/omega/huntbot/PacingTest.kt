/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PacingTest {

    @Test fun delaysStayInsideTheirBands() {
        val p = Pacing(42)
        repeat(2000) {
            assertTrue(p.interTapMs() in 900..2200)
            assertTrue(p.shortPauseMs() in 2500..6000)
            assertTrue(p.longBreakMs() in 20_000..45_000)
            assertTrue(p.pollMs() in 300..600)
        }
    }

    @Test fun sameSeedIsReproducible() {
        val a = Pacing(7); val b = Pacing(7)
        repeat(20) { assertEquals(a.interTapMs(), b.interTapMs()) }
    }

    @Test fun differentSeedsDiffer() {
        val a = Pacing(1); val b = Pacing(2)
        val da = (1..50).map { a.interTapMs() }
        val db = (1..50).map { b.interTapMs() }
        assertNotEquals(da, db)
    }

    @Test fun tapPointNeverLeavesTheBox() {
        val p = Pacing(99)
        repeat(5000) {
            val (x, y) = p.tapPoint(100.0, 200.0, 12.0, 5.0)
            assertTrue("x=$x", x >= 88.0 && x <= 112.0)
            assertTrue("y=$y", y >= 195.0 && y <= 205.0)
        }
    }

    @Test fun zeroRadiusTapsTheExactPoint() {
        val (x, y) = Pacing(3).tapPoint(10.0, 20.0, 0.0, 0.0)
        assertEquals(10.0, x, 0.0); assertEquals(20.0, y, 0.0)
    }

    @Test fun orderIsAlwaysAPermutation() {
        val p = Pacing(5)
        repeat(200) {
            val o = p.orderOf(6)
            assertEquals(6, o.size)
            assertEquals((0..5).toList(), o.sorted())
        }
    }

    @Test fun pausesAreOccasionalNotConstant() {
        val p = Pacing(11)
        var short = 0; var long = 0
        repeat(10_000) { if (p.shouldShortPause()) short++; if (p.shouldLongBreak()) long++ }
        assertTrue("short=$short", short in 800..1600)   // ~12%
        assertTrue("long=$long", long in 100..300)       // ~2%
    }
}
