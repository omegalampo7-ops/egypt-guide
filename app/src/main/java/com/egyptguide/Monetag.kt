/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.content.Context
import android.util.Log

/**
 * Monetag interstitials, wired but switched off.
 *
 * The flag is off and the zone id is empty until the owner creates the zone, so on this build
 * nothing here initialises, downloads or shows anything: the APK behaves exactly as it does today.
 * Only two placements exist, and both follow a user action:
 *   - after a guide page opens        (placement "guide_open")
 *   - after the server accepts a booking request (placement "booking_sent")
 * No push, no banner, nothing on first launch.
 *
 * Turning the flag on without binding the SDK does nothing but log: that is deliberate, so nobody
 * ships a build believing ads run when they do not. The one place to bind it is show().
 */
object Monetag {
  /** Two interstitials never come back to back. */
  const val MIN_GAP_MS = 120_000L

  private var lastShown = 0L

  fun guideOpened(ctx: Context) = maybeShow(ctx, "guide_open")

  fun bookingSent(ctx: Context) = maybeShow(ctx, "booking_sent")

  private fun maybeShow(ctx: Context, placement: String) {
    if (!BuildConfig.MONETAG_ENABLED || BuildConfig.MONETAG_ZONE_ID.isBlank()) return
    val now = System.currentTimeMillis()
    if (lastShown != 0L && now - lastShown < MIN_GAP_MS) return
    lastShown = now
    show(ctx, placement)
  }

  /**
   * The single binding point. When the zone id exists: add the Monetag Android SDK dependency and
   * load + show the zone's interstitial here, once. Until then this only logs.
   */
  private fun show(ctx: Context, placement: String) {
    Log.i("EgyptGuide", "monetag: placement=" + placement + " zone=" + BuildConfig.MONETAG_ZONE_ID + " (SDK not bound yet)")
  }
}
