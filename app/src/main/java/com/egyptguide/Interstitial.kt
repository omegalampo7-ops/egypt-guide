/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.content.Context
import android.util.Log
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback

/**
 * The interstitial that sits between actions, never on top of them.
 *
 * Three placements exist, all of them after the user finished something and the server answered:
 *   - a trip request was accepted            ("booking_sent")
 *   - a guide page opened, i.e. a contact    ("guide_open")
 *   - a community post or reply was published ("post_published")
 *
 * The limits are what keep the AdMob account alive: Google treats interstitials that fire on every
 * tap as abusive, and enough of them disables the account. So:
 *   - at least 60 seconds between two interstitials, and the clock is persisted, so restarting
 *     the app does not reset it and two actions in a row can never both show one;
 *   - at most 3 per app session, at most 8 per calendar day;
 *   - nothing at all while the 24-hour rewarded unlock is running: that unlock promised no ads,
 *     and an interstitial after it would break the promise the user paid a video for.
 * A placement that arrives early is simply skipped; it is never queued and never shown later.
 */
object InterstitialAds {
  private const val MIN_GAP_MS = 60_000L
  private const val SESSION_MAX = 3
  private const val DAY_MAX = 8
  private const val P = "eg_ads"
  private const val K_LAST = "is_last"
  private const val K_DAY = "is_day"
  private const val K_COUNT = "is_count"

  private var ad: InterstitialAd? = null
  private var loading = false
  private var sessionShows = 0

  /** Load one ahead of time, so the first placement does not have to wait for a download. */
  fun preload(ctx: Context) {
    if (BuildConfig.NO_ADS) return
    if (!UmpConsent.canRequest) return
    if (BuildConfig.INTERSTITIAL_UNIT.isBlank()) return
    if (NoAds.active(ctx)) return
    if (ad != null || loading) return
    loading = true
    InterstitialAd.load(ctx, BuildConfig.INTERSTITIAL_UNIT, AdRequest.Builder().build(),
      object : InterstitialAdLoadCallback() {
        override fun onAdLoaded(loaded: InterstitialAd) { loading = false; ad = loaded }
        override fun onAdFailedToLoad(e: LoadAdError) { loading = false; ad = null }
      })
  }

  fun maybeShow(ctx: Context, placement: String) {
    if (BuildConfig.NO_ADS) return
    if (!UmpConsent.canRequest) return
    if (BuildConfig.INTERSTITIAL_UNIT.isBlank()) return
    if (NoAds.active(ctx)) return
    val now = System.currentTimeMillis()
    val p = ctx.getSharedPreferences(P, Context.MODE_PRIVATE)
    val last = p.getLong(K_LAST, 0L)
    if (last != 0L && now - last < MIN_GAP_MS) return
    if (sessionShows >= SESSION_MAX) return
    val day = now / 86_400_000L
    val count = if (p.getLong(K_DAY, 0L) == day) p.getLong(K_COUNT, 0L) else 0L
    if (count >= DAY_MAX) return
    val act = findActivity(ctx) ?: return
    val ready = ad ?: run { preload(ctx); return }
    // Recorded before showing, so a double tap inside the same second cannot show two.
    p.edit().putLong(K_LAST, now).putLong(K_DAY, day).putLong(K_COUNT, count + 1).apply()
    sessionShows++
    ad = null
    ready.fullScreenContentCallback = object : FullScreenContentCallback() {
      override fun onAdDismissedFullScreenContent() { preload(ctx) }
      override fun onAdFailedToShowFullScreenContent(e: AdError) { preload(ctx) }
    }
    Log.i("EgyptGuide", "interstitial: " + placement)
    ready.show(act)
  }
}
