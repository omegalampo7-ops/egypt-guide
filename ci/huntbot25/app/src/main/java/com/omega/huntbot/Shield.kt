/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/** What the city screen says about the shield. UNKNOWN means we could not read it. */
enum class ShieldState { NONE, ACTIVE, UNKNOWN }

data class ShieldPlan(val act: Boolean, val reason: String)

/**
 * The one decision that can cost an account, kept out of the Android code so it is fully tested.
 *
 * Screen state is the only source of truth: there is no timer here on purpose. A timer we invent
 * would be wrong exactly when the phone sleeps or the game is killed. When the state cannot be
 * read, the answer is always "do nothing": not tapping beats tapping blind.
 */
object ShieldDecider {
    fun decide(state: ShieldState, dry: Boolean): ShieldPlan = when (state) {
        ShieldState.ACTIVE -> ShieldPlan(false, "الدرع شغال — مش هلمسه")
        ShieldState.NONE -> if (dry) ShieldPlan(false, "مفيش درع، وتجربة بدون لمس: كنت هفعّله")
                           else ShieldPlan(true, "مفيش درع — هفعّله")
        ShieldState.UNKNOWN -> ShieldPlan(
            false,
            "مش قادر أقرا حالة الدرع (الشاشة مش شاشة المدينة أو قالب الدرع مش متعمّل) — مش هدوس"
        )
    }
}
