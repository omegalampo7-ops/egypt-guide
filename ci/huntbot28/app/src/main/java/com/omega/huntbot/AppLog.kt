/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.content.Context
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object AppLog {
    private val lines = ArrayDeque<String>()
    private var file: File? = null
    var onLine: ((String) -> Unit)? = null

    fun init(ctx: Context) { file = File(ctx.getExternalFilesDir(null), "log.txt") }

    @Synchronized fun d(msg: String) {
        val t = SimpleDateFormat("HH:mm:ss", Locale.US).format(Date())
        val l = "$t $msg"
        lines.addLast(l); while (lines.size > 60) lines.removeFirst()
        try { file?.appendText(l + "\n") } catch (_: Exception) {}
        onLine?.invoke(l)
    }
    @Synchronized fun all(): String = try { file?.readText()?.ifBlank { null } ?: lines.joinToString("\n") } catch (_: Exception) { lines.joinToString("\n") }

    @Synchronized fun tail(n: Int = 14): String = lines.toList().takeLast(n).joinToString("\n")
}
