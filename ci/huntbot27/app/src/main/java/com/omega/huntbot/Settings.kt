/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context

class Settings(ctx: Context) {
    private val sp = ctx.getSharedPreferences("cfg", Context.MODE_PRIVATE)
    /** How many hunts to play before stopping. Start with 1 until the loop is trusted. */
    var maxRuns: Int get() = sp.getInt("maxRuns", 1); set(v) { sp.edit().putInt("maxRuns", v).apply() }
    /** Time between taps in the hunt (ms). */
    var tapIntervalMs: Int get() = sp.getInt("tapIntervalMs", 700); set(v) { sp.edit().putInt("tapIntervalMs", v).apply() }
    /** How far ahead of a moving animal to aim (ms of its velocity). Calibrate with more video. */
    var leadMs: Int get() = sp.getInt("leadMs", 500); set(v) { sp.edit().putInt("leadMs", v).apply() }
    /** Dry run: read, classify and detect, log what it WOULD tap, but never tap. Default ON for the first test. */
    var dryRun: Boolean get() = sp.getBoolean("dryRun", true); set(v) { sp.edit().putBoolean("dryRun", v).apply() }
    /** Save a screenshot on every failure for debugging. */
    var saveFailShots: Boolean get() = sp.getBoolean("saveFailShots", true); set(v) { sp.edit().putBoolean("saveFailShots", v).apply() }
}
