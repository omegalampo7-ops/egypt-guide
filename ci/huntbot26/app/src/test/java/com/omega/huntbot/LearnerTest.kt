/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LearnerTest {
    @Test fun boxIsCentredOnTheTouch() {
        val b = Learner.fromTouch(540, 1200, 1080, 2160)!!
        assertEquals(540, b.cx)
        assertEquals(1200, b.cy)
        assertEquals(240, b.w)
        assertEquals(120, b.h)
    }

    @Test fun boxIsClampedAtTheNearEdgeAndStillContainsTheTouch() {
        val b = Learner.fromTouch(30, 30, 1080, 2160)!!
        assertEquals(Learner.MARGIN, b.x)
        assertEquals(Learner.MARGIN, b.y)
        assertEquals(240, b.w)
        assertTrue(Learner.contains(b, 30, 30))
    }

    @Test fun boxIsClampedAtTheFarEdge() {
        val b = Learner.fromTouch(1050, 2130, 1080, 2160)!!
        assertTrue(b.right <= 1080 - Learner.MARGIN)
        assertTrue(b.bottom <= 2160 - Learner.MARGIN)
        assertEquals(240, b.w)
        assertEquals(120, b.h)
        assertTrue(Learner.contains(b, 1050, 2130))
    }

    @Test fun aBoxSmallerThanTheMinimumIsRejected() {
        assertNull(Learner.fromTouch(540, 1200, 1080, 2160, halfW = 10, halfH = 5))
        assertFalse(Learner.valid(Learner.Box(0, 0, 47, 100)))
        assertFalse(Learner.valid(Learner.Box(0, 0, 100, 23)))
        assertFalse(Learner.valid(null))
    }

    @Test fun aScreenTooSmallForAMarginGivesNoCandidate() {
        assertNull(Learner.fromTouch(5, 5, 40, 40))
    }

    @Test fun resolutionMustMatchExactly() {
        assertTrue(Learner.sameResolution(1080, 2160, 1080, 2160))
        assertFalse(Learner.sameResolution(1080, 2160, 720, 1280))
        assertFalse(Learner.sameResolution(1080, 2160, 1080, 2400))
        assertFalse(Learner.sameResolution(0, 0, 1080, 2160))
    }

    @Test fun slotNamesAreStableAndFilesystemSafe() {
        assertEquals("learn_missions_0", Learner.slotName("Missions", 0))
        assertEquals("learn_daily_quests_3", Learner.slotName("Daily Quests", 3))
        assertEquals("learn_screen_1", Learner.slotName("  ", 1))
        assertEquals("learn_alliance_home_2", Learner.slotName("Alliance/Home", 2))
    }
}

class LearnerUsableTest {
    @Test fun unconfirmedTemplateNeverArms() {
        assertFalse(Learner.usable(false, 1080, 2160, 1080, 2160))
        assertTrue(Learner.usable(true, 1080, 2160, 1080, 2160))
    }

    @Test fun confirmedButWrongResolutionNeverArms() {
        assertFalse(Learner.usable(true, 1080, 2160, 1080, 2400))
        assertFalse(Learner.usable(true, 576, 1280, 1080, 2160))
    }
}

class LearnerCandidatesTest {
    private fun blank(w: Int, h: Int) = IntArray(w * h) { 40 }

    @Test fun aBlankFrameHasNoCandidates() {
        assertTrue(Learner.candidates(blank(300, 600), 300, 600).isEmpty())
    }

    @Test fun theBusiestCellComesFirst() {
        val w = 300; val h = 600
        val px = blank(w, h)
        // draw a striped block inside the cell at column 1, row 2 (cell = 100x100)
        for (y in 200 until 300) for (x in 100 until 199) px[y * w + x] = if (x % 4 < 2) 240 else 20
        val c = Learner.candidates(px, w, h)
        assertTrue(c.isNotEmpty())
        assertEquals(100, c[0].x)
        assertEquals(200, c[0].y)
        assertTrue(c.all { it.x >= 0 && it.y >= 0 && it.right <= w && it.bottom <= h })
    }

    @Test fun candidatesAreDeterministicAndBounded() {
        val w = 300; val h = 600
        val px = IntArray(w * h) { i -> if (i % 7 == 0) 250 else 30 }
        val a = Learner.candidates(px, w, h)
        val b = Learner.candidates(px, w, h)
        assertEquals(a, b)
        assertTrue(a.size <= 6)
    }

    @Test fun nonsenseInputGivesNoCandidates() {
        assertTrue(Learner.candidates(IntArray(0), 0, 0).isEmpty())
        assertTrue(Learner.candidates(IntArray(10), 100, 100).isEmpty())
    }
}

class LearnerTightenTest {
    @Test fun aCellShrinksToTheButtonInsideIt() {
        val w = 300; val h = 600
        val px = IntArray(w * h) { 40 }
        // button: x 120..199, y 210..249 (striped so it has edges)
        for (y in 210..249) for (x in 120 until 199) px[y * w + x] = if (x % 6 < 3) 230 else 30
        val cell = Learner.Box(100, 200, 100, 100)
        val t = Learner.tighten(px, w, h, cell, margin = 4)!!
        assertTrue(t.x in 112..120)
        assertTrue(t.y in 202..210)
        assertTrue(t.right in 200..208)
        assertTrue(t.bottom in 250..258)
        assertTrue(t.w < cell.w && t.h < cell.h)
    }

    @Test fun anEmptyCellShrinksToNothing() {
        val w = 100; val h = 100
        assertNull(Learner.tighten(IntArray(w * h) { 50 }, w, h, Learner.Box(10, 10, 60, 60)))
    }

    @Test fun tightenIsClampedToTheScreen() {
        val w = 100; val h = 100
        val px = IntArray(w * h) { i -> if (i % 5 == 0) 250 else 20 }
        val t = Learner.tighten(px, w, h, Learner.Box(0, 0, 100, 100))!!
        assertTrue(t.x >= 0 && t.y >= 0 && t.right <= w && t.bottom <= h)
    }
}

class LearnerWindowTest {
    @Test fun windowIsCentredAndClamped() {
        val w = Learner.window(180, 360, 70, 360, 720, 56, 34)!!
        assertEquals(110, w.x0); assertEquals(290, w.y0)
        assertEquals(140, w.w); assertEquals(140, w.h)
    }

    @Test fun windowClampsAtTheEdges() {
        val a = Learner.window(10, 10, 70, 360, 720, 56, 34)!!
        assertEquals(0, a.x0); assertEquals(0, a.y0)
        val b = Learner.window(355, 715, 70, 360, 720, 56, 34)!!
        assertEquals(360, b.x0 + b.w); assertEquals(720, b.y0 + b.h)
    }

    @Test fun aFrameTooSmallForAWindowGivesNull() {
        assertNull(Learner.window(20, 20, 5, 40, 40, 56, 34))
        assertNull(Learner.window(0, 0, 70, 0, 0, 10, 10))
    }

    @Test fun learnedPointMapsToWorkCoordinates() {
        val (x, y) = Learner.toWorkPoint(540, 1200, 1080, 2160, 360, 720)
        assertEquals(180, x); assertEquals(400, y)
        val (x2, y2) = Learner.toWorkPoint(576, 1280, 576, 1280, 360, 800)
        assertEquals(360, x2); assertEquals(800, y2)
        assertEquals(0 to 0, Learner.toWorkPoint(10, 10, 0, 0, 360, 720))
    }
}
