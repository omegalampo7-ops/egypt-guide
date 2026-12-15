/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

/**
 * One task = an ordered list of steps. Each step taps a template that was calibrated on the
 * device, and optionally waits for another template to appear as the confirmation that the tap
 * did what it was supposed to do. Pure Kotlin: no Android imports, so the whole decision path is
 * covered by JVM tests with a scripted finder.
 */
interface Finder {
    /** True when the calibrated template [name] is on the screen right now. */
    fun present(name: String): Boolean
}

data class Step(
    val tap: String,
    val confirm: String? = null,
    val confirmTries: Int = 3,
    val note: String = ""
)

class Task(val id: String, val title: String, val steps: List<Step>)

class TaskRunner(
    private val finder: Finder,
    private val tap: (String) -> Boolean,
    private val log: (String) -> Unit,
    private val dry: () -> Boolean,
    private val stopped: () -> Boolean,
    private val sleep: (Long) -> Unit,
    private val pacing: Pacing = Pacing()
) {
    /** Returns true only when every step ran and every confirmation appeared. */
    fun run(task: Task): Boolean {
        log("معلومة: بدء «" + task.title + "»")
        for (st in task.steps) {
            if (stopped()) { log("معلومة: «" + task.title + "» اتوقفت"); return false }
            if (!finder.present(st.tap)) {
                log("خطأ: «" + task.title + "» — ملقيتش «" + st.tap + "» على الشاشة" + suffix(st.note))
                return false
            }
            if (dry()) {
                log("معلومة: تجربة بدون لمس: كنت هدوس «" + st.tap + "»" + suffix(st.note))
                sleep(300)
                continue
            }
            if (!tap(st.tap)) {
                log("خطأ: «" + task.title + "» — الدوس على «" + st.tap + "» فشل")
                return false
            }
            val c = st.confirm
            if (c != null) {
                var ok = false
                for (i in 1..st.confirmTries) {
                    sleep(pacing.pollMs())
                    if (stopped()) return false
                    if (finder.present(c)) { ok = true; break }
                }
                if (!ok) {
                    log("خطأ: «" + task.title + "» — بعد دوس «" + st.tap + "» مظهرش «" + c + "»")
                    return false
                }
            }
            log("معلومة: «" + task.title + "» — دُس «" + st.tap + "»")
            if (pacing.shouldLongBreak()) { log("معلومة: استراحة قصيرة"); sleep(pacing.longBreakMs()) }
            else if (pacing.shouldShortPause()) sleep(pacing.shortPauseMs())
            else sleep(pacing.interTapMs())
        }
        log("معلومة: «" + task.title + "» خلصت")
        return true
    }

    private fun suffix(note: String) = if (note.isEmpty()) "" else " (" + note + ")"
}

/**
 * The action groups, each as a template-name sequence. The names are the calibration slots: the
 * user calibrates each button once on his own screen, and the same task then works on any size.
 */
object Tasks {
    fun gather() = Task(
        "gather", "جمع الموارد", listOf(
            Step("gather_open", note = "أيقونة الجمع في المدينة"),
            Step("gather_bonus", note = "بونص الجمع"),
            Step("gather_start", note = "بدء الجمع"),
            Step("gather_ok", note = "تأكيد بدء الجمع")
        )
    )

    fun alliance() = Task(
        "alliance", "التحالف", listOf(
            Step("alliance_open", note = "أيقونة التحالف"),
            Step("alliance_help", note = "مساعدة الأعضاء"),
            Step("alliance_donate", note = "التبرع"),
            Step("alliance_treasure", note = "كنز التحالف")
        )
    )

    /** The shield's steps. Only run after ShieldDecider says NONE: never tapped blind. */
    fun shield() = Task(
        "shield", "الدرع", listOf(
            Step("shield_apply", confirm = "shield_ok", note = "زرار تفعيل الدرع"),
            Step("shield_ok", note = "تأكيد الدرع")
        )
    )

    fun daily() = Task(
        "daily", "اليومي", listOf(
            Step("daily_open", note = "أيقونة المهام اليومية"),
            Step("daily_vip", note = "استلام VIP"),
            Step("daily_quest", note = "استلام المهام"),
            Step("event_gift", note = "هدايا الأيفنت")
        )
    )

    fun production() = Task(
        "production", "الإنتاج والتجنيد", listOf(
            Step("prod_open", note = "شاشة الإنتاج"),
            Step("prod_collect", note = "تحصيل الإنتاج"),
            Step("recruit_open", note = "التجنيد"),
            Step("recruit_start", note = "بدء التجنيد"),
            Step("wall_repair", note = "تصليح السور")
        )
    )

    fun all() = listOf(gather(), alliance(), shield(), daily(), production())

    /** Slots of [task] that are not calibrated yet. Empty means the group is ready to run. */
    fun missingSlots(task: Task, has: (String) -> Boolean): List<String> =
        task.steps.map { it.tap }.filterNot(has).distinct()
}
