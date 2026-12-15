/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

/**
 * The property the taps depend on: a point learned on a frame must come back out of the mapping as
 * the same point, so a tap lands where the button was learned. This was violated in v2.7 by scaling
 * the tap with the app window's height instead of the frame's, which put every tap 171 px high.
 */
class CoordRoundTripTest {
    /** Mirrors Matcher.WORK_W; kept local so this test stays free of OpenCV class loading. */
    private val workW = 360

    private fun workH(frameW: Int, frameH: Int) = (frameH.toDouble() * workW / frameW).toInt()

    private fun roundTrip(learnedX: Int, learnedY: Int, frameW: Int, frameH: Int): Pair<Float, Float> {
        val wh = workH(frameW, frameH)
        val (wx, wy) = Learner.toWorkPoint(learnedX, learnedY, frameW, frameH, workW, wh)
        return CoordMath.screenOf(wx.toDouble(), wy.toDouble(), workW, wh, frameW, frameH)
    }

    /**
     * The round trip is exact to within one work pixel. The matcher itself works at 360 px wide, so
     * one work pixel is the smallest step it can resolve; on a 1080-wide frame that is 3 display px.
     * A tolerance tighter than that would be testing integer division, not the mapping.
     */
    @Test
    fun learnedPointRoundTripsUnchangedOnEveryFrameSize() {
        val frames = listOf(1080 to 2416, 1080 to 2400, 1080 to 2160, 720 to 1600, 1440 to 3200, 576 to 1280)
        for ((fw, fh) in frames) {
            val learnedX = 414
            val learnedY = minOf(1615, fh - 2)
            val (sx, sy) = roundTrip(learnedX, learnedY, fw, fh)
            val tolX = 1.5f * fw / workW
            val tolY = 1.5f * fh / workH(fw, fh)
            assertTrue("x on ${fw}x${fh}: got $sx, learned $learnedX", abs(sx - learnedX) <= tolX)
            assertTrue("y on ${fw}x${fh}: got $sy, learned $learnedY", abs(sy - learnedY) <= tolY)
        }
    }

    /** The exact numbers the factory measured on the emulator: learned y 1615, tapped y 1444. */
    @Test
    fun scalingByTheAppWindowReproducesTheReportedDrift() {
        val fw = 1080
        val fh = 2416      // the captured frame
        val windowH = 2160 // resources.displayMetrics.heightPixels
        val wh = workH(fw, fh)
        val (_, wy) = Learner.toWorkPoint(414, 1615, fw, fh, workW, wh)

        val rightY = CoordMath.screenOf(0.0, wy.toDouble(), workW, wh, fw, fh).second
        val oldWrongY = (wy * windowH / wh).toFloat()

        assertTrue("frame-scaled mapping must land on the learned point, got $rightY", abs(rightY - 1615f) <= 1.0f)
        assertTrue("window-scaled mapping must reproduce the 1444 px tap, got $oldWrongY", abs(oldWrongY - 1444f) <= 2.0f)
    }

    @Test
    fun aWindowSmallerThanTheFrameShrinksYByTheAspectRatio() {
        // documents why the old mapping failed: the error is the frame/window height ratio
        val fw = 1080
        val fh = 2416
        val windowH = 2160
        val wh = workH(fw, fh)
        val (_, wy) = Learner.toWorkPoint(0, 1615, fw, fh, workW, wh)
        val drift = 1615f - (wy * windowH / wh).toFloat()
        assertTrue("drift was $drift, expected about 171", drift > 150f && drift < 190f)
    }

    /** Learning: the overlay covers the frame, so a touch there is already a frame pixel. */
    @Test
    fun mapTouchIsIdentityWhenTheViewIsTheFrame() {
        val (bx, by) = CoordMath.mapTouch(414f, 1615f, 1080, 2416, 1080, 2416)
        assertEquals(414f, bx, 0.001f)
        assertEquals(1615f, by, 0.001f)
    }

    /** The windowed search uses the same mapping, so its centre must land on the learned point too. */
    @Test
    fun windowCentreMatchesTheLearnedPoint() {
        val fw = 1080
        val fh = 2416
        val wh = workH(fw, fh)
        val (wx, wy) = Learner.toWorkPoint(414, 1615, fw, fh, workW, wh)
        val w = Learner.window(wx, wy, 60, workW, wh, 80, 40)
        assertTrue("window must exist around the learned point", w != null)
        val centreX = w!!.x0 + w.w / 2
        val centreY = w.y0 + w.h / 2
        assertTrue("window centre x off by ${abs(centreX - wx)}", abs(centreX - wx) <= 1)
        assertTrue("window centre y off by ${abs(centreY - wy)}", abs(centreY - wy) <= 1)
    }
}
