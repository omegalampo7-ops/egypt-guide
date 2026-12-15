/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewGroup
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Calibration: the templates are captured on this phone, at this screen size and DPI,
 * so nothing has to match a template from another device (design section 8).
 * One step per screen; the user taps the button on the screenshot and the crop is saved.
 */
class CalibrationActivity : Activity() {

    private val steps = listOf(
        "entry" to "افتح اللعبة على شاشة فعالية «صيد التحالف» (شاشة الأسد) ودوس على زرار «دخول»",
        "challenge" to "روح لشاشة التحدي ودوس على زرار التحدي الأخضر",
        "heroes_ok" to "روح لشاشة اختيار الأبطال ودوس على زرار «موافق» تحت",
        "victory" to "افتح شاشة النصر (أو أي شاشة فيها زرار التأكيد) ودوس عليه"
    )
    private var idx = 0
    private lateinit var shot: Bitmap
    private lateinit var image: ImageView
    private lateinit var title: TextView
    private lateinit var info: TextView
    private lateinit var tpl: Templates

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        tpl = Templates(this)
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(24, 40, 24, 24) }
        title = TextView(this).apply { textSize = 16f; setTextColor(Color.BLACK) }
        info = TextView(this).apply { textSize = 13f; setTextColor(Color.DKGRAY) }
        root.addView(title)
        root.addView(info)
        root.addView(Button(this).apply {
            text = "التقط الشاشة دلوقتي"
            setOnClickListener { grab() }
        })
        image = ImageView(this).apply { adjustViewBounds = true }
        root.addView(image, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        root.addView(Button(this).apply {
            text = "معايرة من الأول"
            setOnClickListener { tpl.clear(); idx = 0; update() }
        })
        setContentView(root)
        update()
    }

    private fun update() {
        if (idx >= steps.size) {
            title.text = "خلصت المعايرة. القوالب المحفوظة: " + tpl.names().joinToString(", ")
            info.text = "ارجع للتطبيق. لو غيّرت مقاس العرض أو الخط في إعدادات الموبايل، اعمل معايرة تانية."
            image.setImageBitmap(null)
            return
        }
        title.text = "خطوة ${idx + 1} من ${steps.size}: ${steps[idx].first}"
        info.text = steps[idx].second
        image.setImageBitmap(null)
    }

    private fun grab() {
        val svc = BotService.instance
        if (svc == null) { info.text = "خدمة إمكانية الوصول مش شغالة. فعّلها من التطبيق الأول."; return }
        val bmp = svc.screenshot()
        if (bmp == null) { info.text = "مفيش لقطة: " + svc.screenshot()?.let { "" }.orEmpty() + "جرّب تاني."; return }
        shot = bmp
        image.setImageBitmap(shot)
        image.setOnTouchListener { v, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                val drawable = image.drawable ?: return@setOnTouchListener false
                val scale = shot.width.toFloat() / v.width.toFloat()
                val bx = (e.x * scale).toInt().coerceIn(0, shot.width - 1)
                val by = (e.y * scale).toInt().coerceIn(0, shot.height - 1)
                saveCrop(bx, by)
            }
            true
        }
        info.text = "دوس على الزرار في الصورة"
    }

    private fun saveCrop(bx: Int, by: Int) {
        val bw = (shot.width * 0.22).toInt()
        val bh = (shot.height * 0.07).toInt()
        val x0 = (bx - bw / 2).coerceIn(0, shot.width - bw)
        val y0 = (by - bh / 2).coerceIn(0, shot.height - bh)
        val crop = Bitmap.createBitmap(shot, x0, y0, bw, bh)
        val name = steps[idx].first
        tpl.save(name, crop, shot.width, shot.height)
        info.text = "اتحفظ: $name (${bw}x$bh من ${shot.width}x${shot.height})"
        idx++
        image.setOnTouchListener(null)
        update()
    }
}
