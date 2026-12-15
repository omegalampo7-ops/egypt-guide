/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** The daily group's order is a decision, so it is pinned: open, VIP, quests, event gifts. */
class DailyGroupTest {
    @Test fun dailyStepsAreInTheAgreedOrder() {
        assertEquals(
            listOf("daily_open", "daily_vip", "daily_quest", "event_gift"),
            Tasks.daily().steps.map { it.tap }
        )
    }

    @Test fun everyDailyStepCarriesAHintForTheUser() {
        assertTrue(Tasks.daily().steps.all { it.note.isNotBlank() })
    }

    @Test fun aGroupWithOneMissingSlotIsNotRunAtAll() {
        val has = { n: String -> n != "daily_quest" }
        assertEquals(listOf("daily_quest"), Tasks.missingSlots(Tasks.daily(), has))
    }
}
