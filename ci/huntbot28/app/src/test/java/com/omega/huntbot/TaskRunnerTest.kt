/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TaskRunnerTest {

    private class FakeFinder(var onScreen: MutableSet<String>) : Finder {
        override fun present(name: String) = onScreen.contains(name)
    }

    private fun runner(
        finder: Finder,
        taps: MutableList<String>,
        logs: MutableList<String>,
        dry: Boolean = false,
        stop: Boolean = false,
        tapOk: Boolean = true
    ) = TaskRunner(
        finder = finder,
        tap = { n -> taps.add(n); tapOk },
        log = { logs.add(it) },
        dry = { dry },
        stopped = { stop },
        sleep = {}
    )

    @Test fun runsEveryStepInOrder() {
        val screen = mutableSetOf("gather_open", "gather_bonus", "gather_start", "gather_ok")
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs).run(Tasks.gather())
        assertTrue(ok)
        assertEquals(listOf("gather_open", "gather_bonus", "gather_start", "gather_ok"), taps)
        assertTrue(logs.last().contains("خلصت"))
    }

    @Test fun missingTemplateStopsAndSaysWhichOne() {
        val screen = mutableSetOf("gather_open") // bonus button is not on this screen
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs).run(Tasks.gather())
        assertFalse(ok)
        assertEquals(listOf("gather_open"), taps)
        assertTrue(logs.any { it.startsWith("خطأ:") && it.contains("gather_bonus") })
    }

    @Test fun dryRunTapsNothing() {
        val screen = mutableSetOf("gather_open", "gather_bonus", "gather_start", "gather_ok")
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs, dry = true).run(Tasks.gather())
        assertTrue(ok)
        assertTrue(taps.isEmpty())
        assertTrue(logs.count { it.contains("كنت هدوس") } == 4)
    }

    @Test fun stopEndsTheTask() {
        val screen = mutableSetOf("gather_open", "gather_bonus")
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs, stop = true).run(Tasks.gather())
        assertFalse(ok)
        assertTrue(taps.isEmpty())
        assertTrue(logs.any { it.contains("اتوقفت") })
    }

    @Test fun failedTapIsAnError() {
        val screen = mutableSetOf("gather_open", "gather_bonus")
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs, tapOk = false).run(Tasks.gather())
        assertFalse(ok)
        assertTrue(logs.any { it.startsWith("خطأ:") && it.contains("فشل") })
    }

    @Test fun confirmationThatNeverAppearsIsAnError() {
        val task = Task("t", "اختبار", listOf(Step("a", confirm = "b", confirmTries = 2)))
        val screen = mutableSetOf("a")
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(FakeFinder(screen), taps, logs).run(task)
        assertFalse(ok)
        assertTrue(logs.any { it.startsWith("خطأ:") && it.contains("مظهرش") })
    }

    @Test fun confirmationAppearingLaterPasses() {
        val finder = object : Finder {
            var calls = 0
            override fun present(name: String): Boolean {
                if (name == "a") return true
                calls++
                return calls >= 2 // "b" appears on the second poll
            }
        }
        val taps = mutableListOf<String>(); val logs = mutableListOf<String>()
        val ok = runner(finder, taps, logs).run(Task("t", "اختبار", listOf(Step("a", confirm = "b"))))
        assertTrue(ok)
    }

    @Test fun missingSlotsNamesWhatIsNotCalibrated() {
        val calibrated = setOf("alliance_open", "alliance_help")
        val missing = Tasks.missingSlots(Tasks.alliance()) { it in calibrated }
        assertEquals(listOf("alliance_donate", "alliance_treasure"), missing)
        assertTrue(Tasks.missingSlots(Tasks.gather()) { true }.isEmpty())
    }

    @Test fun everyGroupHasAtLeastOneStepAndUniqueSlots() {
        val names = Tasks.all().flatMap { t -> t.steps.map { it.tap } }
        assertEquals(names.size, names.toSet().size)
        assertTrue(Tasks.all().all { it.steps.isNotEmpty() })
    }
}
