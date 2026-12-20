/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.content.Context
import com.shared.updatecheck.AppUpdate
import java.io.File

/**
 * Egypt Guide's settings for the shared update check: which repo and release it asks, which
 * FileProvider authority the installer gets, and which prefs file keeps the "متأخر" snooze.
 * The logic itself lives in shared/updatecheck/AppUpdate.kt, the same file every app uses.
 */
typealias UpdateInfo = AppUpdate.Info

object Update {

  private const val OWNER = "omegalampo7-ops"
  private const val REPO = "egypt-guide"
  private const val TAG = "store-apk"
  private const val AUTHORITY = "com.egyptguide.app.updates"
  private const val PREFS = "eg"

  fun check(currentCode: Int): UpdateInfo? = AppUpdate.find(OWNER, REPO, TAG, currentCode)
  fun download(ctx: Context, info: UpdateInfo): File? = AppUpdate.download(ctx, info, "egypt-guide")
  fun install(ctx: Context, apk: File) = AppUpdate.install(ctx, apk, AUTHORITY)
  fun snoozed(ctx: Context): Boolean = AppUpdate.snoozed(ctx, PREFS)
  fun snooze(ctx: Context) = AppUpdate.snooze(ctx, PREFS)
  val error: String? get() = AppUpdate.error
}
