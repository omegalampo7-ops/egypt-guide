/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.TextView

/**
 * Full screen view of the frame the bot just captured, so the user can tap the button on
 * their own screen. The crop is taken from the captured bitmap at that point, which is how
 * a template ends up being this device's own rendering.
 */
class CalibOverlay(
    private val ctx: Context,
    private val bmp: Bitmap,
    private val hint: String,
    private val onPick: (Float, Float) -> Unit,
    private val onCancel: () -> Unit
) {
    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var root: FrameLayout? = null

    fun show() {
        val box = FrameLayout(ctx)
        val img = ImageView(ctx).apply {
            setImageBitmap(bmp)
            scaleType = ImageView.ScaleType.FIT_XY
        }
        box.addView(img, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        val label = TextView(ctx).apply {
            text = hint
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.argb(200, 0, 0, 0))
            textSize = 16f
            setPadding(24, 24, 24, 24)
        }
        box.addView(label, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.TOP))

        val cancel = TextView(ctx).apply {
            text = "إلغاء"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.argb(200, 160, 0, 0))
            textSize = 16f
            setPadding(30, 18, 30, 18)
            setOnClickListener { close(); onCancel() }
        }
        box.addView(cancel, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM or Gravity.END))

        img.setOnTouchListener(object : View.OnTouchListener {
            override fun onTouch(v: View, e: MotionEvent): Boolean {
                if (e.action == MotionEvent.ACTION_UP) {
                    val (bx, by) = CoordMath.mapTouch(e.x, e.y, v.width, v.height, bmp.width, bmp.height)
                    close()
                    onPick(bx, by)
                }
                return true
            }
        })

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        try { wm.addView(box, lp); root = box } catch (_: Throwable) {}
    }

    fun close() {
        root?.let { try { wm.removeView(it) } catch (_: Throwable) {} }
        root = null
    }
}
