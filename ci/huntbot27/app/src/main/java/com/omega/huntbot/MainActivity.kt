/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.accessibility.AccessibilityManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.provider.Settings as AndroidSettings

class MainActivity : Activity() {
    private lateinit var status: TextView

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        AppLog.init(this)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(40, 60, 40, 40) }
        status = TextView(this).apply { textSize = 16f }
        root.addView(status)
        root.addView(Button(this).apply {
            text = "Open Accessibility settings (turn HuntBot ON)"
            setOnClickListener { startActivity(Intent(AndroidSettings.ACTION_ACCESSIBILITY_SETTINGS)) }
        })
        root.addView(Button(this).apply {
            text = "شيل القوالب وابدأ معايرة من جديد"
            setOnClickListener { Templates(this@MainActivity).clear(); onResume() }
        })
        root.addView(TextView(this).apply {
            textSize = 13f
            text = "\n١) فعّل إمكانية الوصول من الزرار اللي فوق.\n٢) ارجع للعبة. البانل هيظهر فوقها.\n٣) من البانل: اضغط «معايرة» وانت واقف على كل شاشة، ودوس على الزرار في الصورة، وبعدين «تمام، احفظ».\n٤) بعد الأربع شاشات اضغط START.\nاللوج: COPY LOG في البانل، أو Download/HuntBot/huntbot-log.txt"
        })
        setContentView(root)
    }

    override fun onResume() {
        super.onResume()
        val am = getSystemService(ACCESSIBILITY_SERVICE) as AccessibilityManager
        val on = am.getEnabledAccessibilityServiceList(android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .any { it.resolveInfo.serviceInfo.packageName == packageName }
        val tpl = Templates(this)
        status.text = "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})\n" +
            "Service: ${if (on) "ON" else "OFF"}\n" +
            "Screenshots: ${if (Build.VERSION.SDK_INT >= 30) "ok" else "NO (needs Android 11+)"}\n" +
            "المعايرة: " + if (tpl.calibrated()) tpl.names().joinToString(", ") else "مفيش"
    }
}
