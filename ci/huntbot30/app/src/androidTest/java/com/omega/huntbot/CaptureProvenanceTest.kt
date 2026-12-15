/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.UiDevice
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * The two things the JVM unit test cannot prove, on a real Android device/emulator:
 *  1. the frame the bot reads is the front window (the game), not HuntBot's own overlay;
 *  2. a tap on the displayed calibration image maps to the same point in the bitmap.
 *
 * Every failure names its cause: a null capture, a thrown exception, an empty/black frame,
 * HuntBot's overlay window in the frame, or a frame that is not the test activity at all.
 */
@RunWith(AndroidJUnit4::class)
class CaptureProvenanceTest {

    private val inst = InstrumentationRegistry.getInstrumentation()
    private lateinit var device: UiDevice

    @Before fun enableAccessibilityService() {
        device = UiDevice.getInstance(inst)
        device.executeShellCommand("settings put secure enabled_accessibility_services com.omega.huntbot/.BotService")
        device.executeShellCommand("settings put secure accessibility_enabled 1")
        val deadline = System.currentTimeMillis() + 15_000
        while (BotService.instance == null && System.currentTimeMillis() < deadline) Thread.sleep(200)
        if (BotService.instance == null) {
            fail(
                "خدمة إمكانية الوصول ما اشتغلتش، فالالتقاط مش ممكن يتجرّب. " +
                    "اتأكد إن settings put secure enabled_accessibility_services نفّذت " +
                    "(الخدمة: com.omega.huntbot/.BotService) وإن accessibility_enabled=1."
            )
        }
    }

    @Test fun capturedFrameIsTheFrontWindowNotHuntBot() {
        val ctx = ApplicationProvider.getApplicationContext<Context>()
        ctx.startActivity(Intent(ctx, TestImageActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        Thread.sleep(1500) // let the pattern draw and the panel hide

        val (b, cap) = captureOrFail()

        // 0. the direct proof: our window was not attached when takeScreenshot returned
        val attached = cap.panelAttachedAtShot
        if (attached != false) {
            fail(
                "البانل كان لسه متشال/موجود في الـ WindowManager وقت ما takeScreenshot رجعت " +
                    "(panelAttachedAtShot=" + attached + "). ده معناه إن نافذتنا كانت ممكن تكون في اللقطة، " +
                    "وده عيب v1.1 نفسه. المفروض تكون false."
            )
        }

        // 1. an empty or black frame has a cause of its own
        val seen = HashSet<Int>()
        for (i in 1..9) for (j in 1..9) seen.add(b.getPixel(b.width * i / 10, b.height * j / 10))
        if (seen.size <= 1) {
            fail(
                "اللقطة فاضية: كل البكسلات لون واحد 0x" + Integer.toHexString(seen.first()) +
                    " على مقاس " + b.width + "x" + b.height +
                    ". يعني takeScreenshot رجّع فريم من غير محتوى (شاشة سودا أو سطح المكتب فاضي)، " +
                    "مش شاشة اللعبة."
            )
        }

        // 2. where the floating panel sits must be the image, not the panel
        val panelPx = b.getPixel((b.width * 0.10).toInt(), (b.height * 0.06).toInt())
        if (!close(panelPx, TestImageActivity.Q1)) {
            val r = Color.red(panelPx); val g = Color.green(panelPx); val bl = Color.blue(panelPx)
            val darkGrey = r < 95 && g < 95 && bl < 95 && Math.abs(r - g) < 25 && Math.abs(g - bl) < 25
            if (darkGrey) {
                fail(
                    "نافذة HuntBot العائمة ظاهرة في اللقطة نفسها. البكسل عند (10%, 6%) = 0x" +
                        Integer.toHexString(panelPx) + "، داكن زي خلفية البانل، والمفروض يكون أحمر (0x" +
                        Integer.toHexString(TestImageActivity.Q1) + "). يعني الالتقاط بياخد نافذتنا فوق الشاشة " +
                        "بدل ما ياخد اللي قدامها، وده بالظبط عيب v1.1."
                )
            }
            fail(
                "اللقطة مش شاشة الاختبار: عند (10%, 6%) لقيت 0x" + Integer.toHexString(panelPx) +
                    " بدل الأحمر. غالباً فيه تطبيق تاني في المقدمة، أو TestImageActivity ما ظهرش. " +
                    "اللقطة " + b.width + "x" + b.height + "."
            )
        }

        // 3. the four quadrants
        assertQuadrant(b, "الربع الشمال فوق", TestImageActivity.Q1, 0.25, 0.25)
        assertQuadrant(b, "الربع اليمين فوق", TestImageActivity.Q2, 0.75, 0.25)
        assertQuadrant(b, "الربع الشمال تحت", TestImageActivity.Q3, 0.25, 0.75)
        assertQuadrant(b, "الربع اليمين تحت", TestImageActivity.Q4, 0.75, 0.75)
    }

    @Test fun tapOnDisplayedImageMapsToSamePointInBitmap() {
        val bmpW = 1080; val bmpH = 2160
        val b = Bitmap.createBitmap(bmpW, bmpH, Bitmap.Config.ARGB_8888)
        b.eraseColor(Color.BLACK)
        val markerX = 300; val markerY = 700; val r = 20
        for (x in markerX - r until markerX + r) for (y in markerY - r until markerY + r)
            b.setPixel(x, y, Color.RED)

        // the image is displayed at half size on screen; the user taps the marker there
        val viewW = 540; val viewH = 1200
        val (bx, by) = CoordMath.mapTouch(150f, 350f, viewW, viewH, bmpW, bmpH)
        assertEquals(
            "لمسة (150,350) على صورة معروضة 540x1200 لازم تقع على العلامة (300,700) في bitmap 1080x2160، " +
                "ووقعت على (" + bx + "," + by + ")",
            Color.RED, b.getPixel(bx.toInt(), by.toInt())
        )

        // a touch outside the image still lands inside the bitmap
        val (cx, cy) = CoordMath.mapTouch(-20f, 5000f, viewW, viewH, bmpW, bmpH)
        assertTrue(
            "لمسة بره الصورة رجّعت (" + cx + "," + cy + ") وده بره حدود " + bmpW + "x" + bmpH,
            cx in 0f..(bmpW - 1).toFloat() && cy in 0f..(bmpH - 1).toFloat()
        )
    }

    /** The run path: the panel is detached for the whole run, so a capture has no window of ours. */
    @Test fun captureWithNoPanelAttachedContainsOnlyTheForegroundActivity() {
        val svc = BotService.instance!!
        val panel = svc.panelForTest
        panel?.detach()
        try {
            val ctx = ApplicationProvider.getApplicationContext<Context>()
            ctx.startActivity(Intent(ctx, TestImageActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            Thread.sleep(1200)

            val (b, cap) = captureOrFail()
            assertEquals(
                "البانل المفروض يكون مش متشال/موجود أثناء اللقطة (panelAttachedAtShot=" + cap.panelAttachedAtShot + ")",
                false, cap.panelAttachedAtShot
            )
            assertQuadrant(b, "الربع الشمال فوق", TestImageActivity.Q1, 0.25, 0.25)
            assertQuadrant(b, "الربع اليمين فوق", TestImageActivity.Q2, 0.75, 0.25)
            assertQuadrant(b, "الربع الشمال تحت", TestImageActivity.Q3, 0.25, 0.75)
            assertQuadrant(b, "الربع اليمين تحت", TestImageActivity.Q4, 0.75, 0.75)
        } finally {
            panel?.attach()
        }
    }

    /** The one place that turns a capture into a named cause instead of a bare assertion. */
    private fun captureOrFail(): Pair<Bitmap, Capture> {
        val svc = BotService.instance!!
        val cap = Capture(svc, svc.panelForTest)
        val bmp: Bitmap? = try {
            cap.shot()
        } catch (t: Throwable) {
            throw AssertionError(
                "الالتقاط رمى " + t.javaClass.name + ": " + (t.message ?: "(مفيش رسالة)") +
                    ". يعني takeScreenshot نفسها فشلت، مش إن الصورة غلط."
            )
        }
        return (bmp ?: throw AssertionError("الالتقاط رجع null. السبب اللي الكود سجّله: " + cap.lastError)) to cap
    }

    private fun assertQuadrant(b: Bitmap, what: String, expected: Int, fx: Double, fy: Double) {
        val actual = b.getPixel((b.width * fx).toInt(), (b.height * fy).toInt())
        if (!close(actual, expected)) {
            fail(
                what + ": المفروض 0x" + Integer.toHexString(expected) + " ولقيت 0x" +
                    Integer.toHexString(actual) + " عند (" + (fx * 100).toInt() + "%, " +
                    (fy * 100).toInt() + "%). يعني اللي اتلقط مش شاشة الاختبار."
            )
        }
    }

    private fun close(actual: Int, expected: Int): Boolean {
        return Math.abs(Color.red(actual) - Color.red(expected)) <= 8 &&
            Math.abs(Color.green(actual) - Color.green(expected)) <= 8 &&
            Math.abs(Color.blue(actual) - Color.blue(expected)) <= 8
    }
}
