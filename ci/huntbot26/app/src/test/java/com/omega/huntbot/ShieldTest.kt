/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ShieldTest {

    @Test fun activeShieldIsNeverTapped() {
        val p = ShieldDecider.decide(ShieldState.ACTIVE, dry = false)
        assertFalse(p.act)
        assertTrue(p.reason.contains("شغال"))
    }

    @Test fun missingShieldIsEnabled() {
        val p = ShieldDecider.decide(ShieldState.NONE, dry = false)
        assertTrue(p.act)
    }

    @Test fun dryRunDoesNotEnable() {
        val p = ShieldDecider.decide(ShieldState.NONE, dry = true)
        assertFalse(p.act)
        assertTrue(p.reason.contains("كنت هفعّله"))
    }

    @Test fun unknownStateNeverActs() {
        val p = ShieldDecider.decide(ShieldState.UNKNOWN, dry = false)
        assertFalse("حالة مش معروفة ممنوع تدوس", p.act)
        assertTrue(p.reason.contains("مش هدوس"))
    }

    @Test fun shieldStepsAreExactlyApplyThenConfirm() {
        val steps = Tasks.shield().steps
        assertTrue(steps.size == 2)
        assertTrue(steps[0].tap == "shield_apply" && steps[0].confirm == "shield_ok")
        assertTrue(steps[1].tap == "shield_ok")
    }
}
