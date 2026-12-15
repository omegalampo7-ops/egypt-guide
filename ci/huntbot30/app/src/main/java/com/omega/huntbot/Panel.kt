/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Floating panel: draggable anywhere, position and opacity persist, collapses to one line,
 * and is FLAG_SECURE. A secure window still shows up as a black rectangle in a screenshot, so
 * [detach] takes the window out of the WindowManager for the capture and [attach] puts the same
 * window back. A GONE view is not enough: the window would still be attached.
 */
class Panel(
    private val ctx: Context,
    private val onStart: () -> Unit,
    private val onStop: () -> Unit,
    private val isDry: () -> Boolean,
    private val toggleDry: () -> Unit,
    private val onCalibrate: () -> Unit,
    private val onLearn: () -> Unit,
    private val onTasks: () -> Unit,
    private val onCopyLog: () -> Unit,
    private val onSaveLog: () -> Unit
) {
    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val sp = ctx.getSharedPreferences("panel", Context.MODE_PRIVATE)
    private var root: LinearLayout? = null
    private var lp: WindowManager.LayoutParams? = null
    private var body: LinearLayout? = null
    private var logView: TextView? = null
    private var statusLine: TextView? = null
    private var dryBtn: Button? = null
    /** True while the panel window is attached to the WindowManager. Read by Capture and the tests. */
    @Volatile var attached = false
    private var collapsed = false
    private var opacity = 1f

    private fun px(key: String, def: Int) = sp.getInt(key, def)

    fun show() {
        if (root != null) return
        val box = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.argb(200, 15, 15, 15))
            setPadding(8, 8, 8, 8)
        }
        val head = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
        head.addView(Button(ctx).apply { text = "START"; textSize = 11f; setOnClickListener { onStart() } })
        dryBtn = Button(ctx).apply { textSize = 11f; setOnClickListener { toggleDry(); refreshDry() } }
        head.addView(dryBtn)
        head.addView(Button(ctx).apply { text = "STOP"; textSize = 11f; setBackgroundColor(Color.RED); setOnClickListener { onStop() } })
        head.addView(Button(ctx).apply { text = "▾"; textSize = 11f; setOnClickListener { setCollapsed(!collapsed) } })
        head.addView(Button(ctx).apply { text = "◐"; textSize = 11f; setOnClickListener { cycleOpacity() } })

        val bodyBox = LinearLayout(ctx).apply { orientation = LinearLayout.VERTICAL }
        val row2 = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL }
        row2.addView(Button(ctx).apply { text = "معايرة"; textSize = 11f; setBackgroundColor(android.graphics.Color.parseColor("#FFB300")); setTextColor(android.graphics.Color.BLACK); setOnClickListener { onCalibrate() } })
        row2.addView(Button(ctx).apply { text = "تعلّم"; textSize = 11f; setBackgroundColor(android.graphics.Color.parseColor("#2196F3")); setTextColor(android.graphics.Color.WHITE); setOnClickListener { onLearn() } })
        row2.addView(Button(ctx).apply { text = "مهام"; textSize = 11f; setBackgroundColor(android.graphics.Color.parseColor("#4CAF50")); setTextColor(android.graphics.Color.BLACK); setOnClickListener { onTasks() } })
        row2.addView(Button(ctx).apply { text = "COPY LOG"; textSize = 11f; setOnClickListener { onCopyLog() } })
        row2.addView(Button(ctx).apply { text = "SAVE LOG"; textSize = 11f; setOnClickListener { onSaveLog() } })
        statusLine = TextView(ctx).apply { setTextColor(Color.WHITE); textSize = 11f }
        val tv = TextView(ctx).apply { setTextColor(Color.WHITE); textSize = 10f }
        bodyBox.addView(row2)
        bodyBox.addView(statusLine)
        bodyBox.addView(tv, LinearLayout.LayoutParams(540, 280))
        body = bodyBox
        logView = tv

        box.addView(head)
        box.addView(bodyBox)
        root = box

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_SECURE,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP or Gravity.START; x = px("x", 0); y = px("y", 200) }
        lp = params
        opacity = sp.getInt("opacity", 100) / 100f
        box.alpha = opacity
        wm.addView(box, params)
        attached = true

        box.setOnTouchListener(object : View.OnTouchListener {
            private var downX = 0f; private var downY = 0f; private var startX = 0; private var startY = 0
            override fun onTouch(v: View, e: MotionEvent): Boolean {
                val p = lp ?: return false
                when (e.action) {
                    MotionEvent.ACTION_DOWN -> { downX = e.rawX; downY = e.rawY; startX = p.x; startY = p.y; return true }
                    MotionEvent.ACTION_MOVE -> {
                        p.x = startX + (e.rawX - downX).toInt()
                        p.y = startY + (e.rawY - downY).toInt()
                        try { wm.updateViewLayout(box, p) } catch (_: Throwable) {}
                        return true
                    }
                    MotionEvent.ACTION_UP -> { sp.edit().putInt("x", p.x).putInt("y", p.y).apply(); return true }
                }
                return false
            }
        })
        refreshDry()
    }

    fun refreshDry() { dryBtn?.text = if (isDry()) "DRY: ON" else "DRY: OFF" }

    fun setStatus(s: String) { statusLine?.text = s }

    fun setLog(t: String) { logView?.text = t }

    private fun setCollapsed(c: Boolean) {
        collapsed = c
        body?.visibility = if (c) View.GONE else View.VISIBLE
    }

    private fun cycleOpacity() {
        opacity = when { opacity > 0.9f -> 0.6f; opacity > 0.5f -> 0.3f; else -> 1f }
        root?.alpha = opacity
        sp.edit().putInt("opacity", (opacity * 100).toInt()).apply()
    }

    /**
     * Takes the panel window out of the WindowManager entirely, on the main thread, and waits.
     * A hidden (GONE) view still leaves the window attached, and a FLAG_SECURE window shows up
     * as a black rectangle in a screenshot, so the window has to be removed, not hidden.
     * The same View object and LayoutParams are kept, so log text, collapse state, position and
     * opacity all survive the round trip.
     */
    fun detach() {
        val r = root ?: run { attached = false; return }
        if (!attached) return
        val latch = CountDownLatch(1)
        Handler(Looper.getMainLooper()).post {
            try { wm.removeViewImmediate(r) } catch (_: Throwable) {}
            attached = false
            latch.countDown()
        }
        try { latch.await(1, TimeUnit.SECONDS) } catch (_: Throwable) {}
    }

    /** Puts the same window back, on the main thread, and waits. */
    fun attach() {
        val r = root ?: return
        val p = lp ?: return
        if (attached) return
        val latch = CountDownLatch(1)
        Handler(Looper.getMainLooper()).post {
            try { wm.addView(r, p); attached = true } catch (_: Throwable) {}
            latch.countDown()
        }
        try { latch.await(1, TimeUnit.SECONDS) } catch (_: Throwable) {}
    }

    fun remove() {
        root?.let { try { wm.removeView(it) } catch (_: Throwable) {} }
        attached = false
        root = null; lp = null
    }
}
