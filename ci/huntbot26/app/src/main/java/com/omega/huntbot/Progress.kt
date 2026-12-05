package com.omega.huntbot

/** Live counters the run notification shows, so the panel can be off screen during a run. */
class Progress {
    @Volatile var captures = 0
    @Volatile var taps = 0
    @Volatile var stage = "—"
    @Volatile var running = false
}
