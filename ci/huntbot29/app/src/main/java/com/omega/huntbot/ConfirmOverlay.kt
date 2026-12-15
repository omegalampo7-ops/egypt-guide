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
import android.view.WindowManager
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/** Shows exactly what was captured and lets the user accept it or retake that one. */
class ConfirmOverlay(
    private val ctx: Context,
    private val crop: Bitmap,
    private val title: String,
    private val onSave: () -> Unit,
    private val onRetake: () -> Unit
) {
    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var root: LinearLayout? = null

    fun show() {
        val box = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.argb(235, 20, 20, 20))
            setPadding(24, 24, 24, 24)
            gravity = Gravity.CENTER
        }
        box.addView(TextView(ctx).apply {
            text = "ده اللي اتاخد: $title"
            setTextColor(Color.WHITE); textSize = 16f
        })
        box.addView(ImageView(ctx).apply {
            setImageBitmap(crop)
            scaleType = ImageView.ScaleType.FIT_CENTER
        }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
        box.addView(TextView(ctx).apply {
            text = "لو دي مش شاشة اللعبة أو الزرار مش واضح، اضغط «أعد التصوير»."
            setTextColor(Color.parseColor("#FFCC66")); textSize = 14f
        })
        box.addView(Button(ctx).apply {
            text = "تمام، احفظ"
            setOnClickListener { close(); onSave() }
        })
        box.addView(Button(ctx).apply {
            text = "أعد التصوير"
            setOnClickListener { close(); onRetake() }
        })
        val lp = WindowManager.LayoutParams(
            (ctx.resources.displayMetrics.widthPixels * 0.9).toInt(),
            (ctx.resources.displayMetrics.heightPixels * 0.55).toInt(),
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.CENTER }
        try { wm.addView(box, lp); root = box } catch (_: Throwable) {}
    }

    fun close() {
        root?.let { try { wm.removeView(it) } catch (_: Throwable) {} }
        root = null
    }
}
