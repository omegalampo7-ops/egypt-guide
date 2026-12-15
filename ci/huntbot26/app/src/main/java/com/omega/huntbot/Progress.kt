/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/** Live counters the run notification shows, so the panel can be off screen during a run. */
class Progress {
    @Volatile var captures = 0
    @Volatile var taps = 0
    @Volatile var stage = "—"
    @Volatile var running = false
}
