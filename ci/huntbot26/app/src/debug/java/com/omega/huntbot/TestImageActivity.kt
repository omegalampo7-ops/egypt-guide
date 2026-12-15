/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.app.Activity
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.os.Bundle
import android.view.View

/**
 * Debug-only activity used by the instrumented tests. It paints a known 4-quadrant
 * pattern fullscreen so a captured frame can be checked pixel by pixel: if the frame
 * is really the front window, the quadrants are these exact colours. If HuntBot's own
 * window leaked into the capture, the panel corner is not.
 */
class TestImageActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(PatternView(this))
    }

    class PatternView(ctx: Context) : View(ctx) {
        private val p = Paint()
        override fun onDraw(canvas: Canvas) {
            val w = width.toFloat(); val h = height.toFloat()
            p.color = Q1; canvas.drawRect(0f, 0f, w / 2, h / 2, p)
            p.color = Q2; canvas.drawRect(w / 2, 0f, w, h / 2, p)
            p.color = Q3; canvas.drawRect(0f, h / 2, w / 2, h, p)
            p.color = Q4; canvas.drawRect(w / 2, h / 2, w, h, p)
        }
    }

    companion object {
        const val Q1 = 0xFFFF0000.toInt() // top-left  red
        const val Q2 = 0xFF00FF00.toInt() // top-right green
        const val Q3 = 0xFF0000FF.toInt() // bottom-left blue
        const val Q4 = 0xFFFFFF00.toInt() // bottom-right yellow
    }
}
