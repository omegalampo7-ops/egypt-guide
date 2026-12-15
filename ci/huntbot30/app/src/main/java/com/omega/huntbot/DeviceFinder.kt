/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/**
 * The on-device Finder: one fresh capture per question, matched against the calibrated templates.
 * Slow on purpose (a capture per check) so a task never decides on a stale frame.
 */
class DeviceFinder(
    private val capture: Capture,
    private val tpl: Templates
) : Finder {
    override fun present(name: String): Boolean {
        val t = tpl.load(name) ?: return false
        val bmp = capture.shot() ?: return false
        val work = Matcher.toWork(bmp)
        return try {
            val wt = Matcher.templateToWork(t.bmp, t.screenWidth)
            val hit = Matcher.find(work, wt, name, 0.80)
            wt.release()
            hit != null
        } finally { work.release() }
    }
}
