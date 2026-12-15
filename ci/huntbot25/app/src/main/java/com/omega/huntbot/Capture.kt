/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Choreographer
import android.view.Display
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Screen capture through the accessibility service (Android 11+): no consent dialog, no
 * notification, no MediaProjection session.
 *
 * The panel window is removed before the shot and put back after it, and the shot is started
 * inside a Choreographer frame callback, so by the time takeScreenshot runs the compositor has
 * already composed a frame without our window. Nothing of ours can be in the frame the bot reads.
 */
class Capture(private val svc: AccessibilityService, private val panel: Panel?) {
    @Volatile var lastError: String = ""

    /**
     * Whether the panel window was still attached at the moment takeScreenshot returned.
     * null when no panel is wired. The instrumented test asserts this is false: it is the direct
     * proof that our window was not on screen during the capture.
     */
    @Volatile var panelAttachedAtShot: Boolean? = null

    val supported: Boolean get() = Build.VERSION.SDK_INT >= 30

    fun shot(): Bitmap? {
        if (!supported) { lastError = "الالتقاط محتاج أندرويد 11 أو أحدث"; return null }
        panelAttachedAtShot = null
        panel?.detach()
        try {
            var out: Bitmap? = null
            var code = -99
            val result = CountDownLatch(1)
            val started = CountDownLatch(1)
            Handler(Looper.getMainLooper()).post {
                Choreographer.getInstance().postFrameCallback {
                    try {
                        svc.takeScreenshot(Display.DEFAULT_DISPLAY, svc.mainExecutor,
                            object : AccessibilityService.TakeScreenshotCallback {
                                override fun onSuccess(res: AccessibilityService.ScreenshotResult) {
                                    out = Bitmap.wrapHardwareBuffer(res.hardwareBuffer, res.colorSpace)
                                        ?.copy(Bitmap.Config.ARGB_8888, false)
                                    try { res.hardwareBuffer.close() } catch (_: Throwable) {}
                                    panelAttachedAtShot = panel?.attached
                                    result.countDown()
                                }
                                override fun onFailure(c: Int) {
                                    code = c
                                    panelAttachedAtShot = panel?.attached
                                    result.countDown()
                                }
                            })
                    } catch (e: Throwable) {
                        lastError = "الالتقاط رمى استثناء: " + (e.message ?: e.javaClass.simpleName)
                        result.countDown()
                    }
                    started.countDown()
                }
            }
            try { started.await(2, TimeUnit.SECONDS) } catch (_: Throwable) {}
            try { result.await(3, TimeUnit.SECONDS) } catch (_: Throwable) {}
            if (out == null && lastError.isEmpty()) lastError = reason(code)
            return out
        } finally { panel?.attach() }
    }

    /** Every failure code says what actually happened, instead of one vague "failed". */
    private fun reason(code: Int) = when (code) {
        -99 -> "الالتقاط مارجعش خالص (timeout)"
        -1 -> "الالتقاط مارجعش في الوقت المحدد (timeout)"
        1 -> "فشل داخلي في خدمة الالتقاط (code=1)"
        2 -> "خدمة إمكانية الوصول مش مفعّلة أو مش مسموح لها (code=2)"
        3 -> "لقطتين ورا بعض بسرعة أكتر من المسموح (code=3)"
        4 -> "الشاشة غير معروفة للخدمة (code=4)"
        5 -> "النافذة غير معروفة للخدمة (code=5)"
        else -> "خطأ التقاط غير متوقع (code=$code)"
    }
}
