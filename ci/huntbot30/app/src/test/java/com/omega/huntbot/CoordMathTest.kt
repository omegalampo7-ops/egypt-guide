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

class CoordMathTest {
    @Test fun touchMapsToSameRelativePoint() {
        val (bx, by) = CoordMath.mapTouch(540f, 1200f, 1080, 2400, 1080, 2160)
        assertEquals(540f, bx, 0.01f)
        assertEquals(1080f, by, 0.01f)
    }

    @Test fun scaledDisplayMapsBack() {
        // image shown at half size
        val (bx, by) = CoordMath.mapTouch(270f, 600f, 540, 1200, 1080, 2400)
        assertEquals(540f, bx, 0.01f)
        assertEquals(1200f, by, 0.01f)
    }

    @Test fun touchOutsideIsClampedInside() {
        val (bx, by) = CoordMath.mapTouch(-50f, 99999f, 1080, 2400, 1080, 2160)
        assertTrue(bx >= 0f && bx <= 1079f)
        assertTrue(by >= 0f && by <= 2159f)
    }

    @Test fun cropStaysInsideBitmap() {
        val r = CoordMath.cropRect(5f, 2155f, 1080, 2160, 0.22, 0.07)
        assertTrue(Math.abs(r[2] - 238) <= 1); assertTrue(Math.abs(r[3] - 151) <= 1)
        assertTrue(r[0] >= 0 && r[0] + r[2] <= 1080)
        assertTrue(r[1] >= 0 && r[1] + r[3] <= 2160)
    }

    @Test fun cropCentresOnTouch() {
        val r = CoordMath.cropRect(540f, 1080f, 1080, 2160, 0.22, 0.07)
        assertTrue(Math.abs((r[0] + r[2] / 2) - 540) <= 1)
        assertTrue(Math.abs((r[1] + r[3] / 2) - 1080) <= 1)
    }
}
