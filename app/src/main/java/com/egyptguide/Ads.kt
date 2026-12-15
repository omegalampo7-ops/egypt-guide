/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback

object AdCfg {
  // Real banner unit "Main Banner" from the owner AdMob account (pub-9364958832360252).
  // Build-time overridable so an emulator build carries Google's test unit and never pollutes the
  // owner's account with an impression it did not earn.
  val BANNER: String = BuildConfig.BANNER_UNIT
  // Rewarded unit. Google's official test unit until a real one exists in the account; a real unit
  // id goes in at build time through REWARDED_UNIT, no code change.
  val REWARDED: String = BuildConfig.REWARDED_UNIT
}

/**
 * Watching one rewarded ad buys 24 hours without the banner. It is the app's only unlock, it costs
 * the user nothing, and it needs no payment account on our side.
 */
object NoAds {
  private const val KEY = "noads_until"
  private const val HOURS = 24L

  fun active(ctx: Context): Boolean =
    ctx.getSharedPreferences("eg", Context.MODE_PRIVATE).getLong(KEY, 0L) > System.currentTimeMillis()

  fun until(ctx: Context): Long =
    ctx.getSharedPreferences("eg", Context.MODE_PRIVATE).getLong(KEY, 0L)

  fun grant(ctx: Context) {
    ctx.getSharedPreferences("eg", Context.MODE_PRIVATE).edit()
      .putLong(KEY, System.currentTimeMillis() + HOURS * 60 * 60 * 1000).apply()
  }
}

internal fun findActivity(c: Context?): Activity? {
  var x = c
  while (x is ContextWrapper) {
    if (x is Activity) return x
    x = x.baseContext
  }
  return null
}

@Composable
fun BannerAd() {
  if (BuildConfig.NO_ADS) return
  if (!UmpConsent.canRequest) return
  val ctx = LocalContext.current
  if (NoAds.active(ctx)) return
  AndroidView(modifier = Modifier.fillMaxWidth(), factory = { c ->
    AdView(c).apply { setAdSize(AdSize.BANNER); adUnitId = AdCfg.BANNER; loadAd(AdRequest.Builder().build()) }
  })
}

/**
 * The unlock: one line under the list, with a rewarded ad behind it. While the 24 hours are running
 * it shows the time left instead of asking again.
 */
@Composable
fun UnlockRow(modifier: Modifier = Modifier) {
  // Nothing to unlock when the ads are off: the row promised to remove a banner that is not there,
  // and its button asked Google for a real rewarded ad and played it (found 2026-12-10).
  if (BuildConfig.NO_ADS) return
  if (!UmpConsent.canRequest) return
  val ctx = LocalContext.current
  var busy by remember { mutableStateOf(false) }
  var msg by remember { mutableStateOf<String?>(null) }
  var free by remember { mutableStateOf(NoAds.active(ctx)) }
  // Resolved here, at composable scope: the ad callbacks below are not composable.
  val noOpen = t("Could not open the video.", "مش قادر أفتح الفيديو.")
  val noFill = t("No video available right now.", "مفيش فيديو متاح دلوقتي.")
  val watch = t("Watch", "شاهد")

  if (free) {
    val hoursLeft = ((NoAds.until(ctx) - System.currentTimeMillis()) / 3600000L).coerceAtLeast(0)
    Text(
      t("No ads for you: ", "من غير إعلانات: ") + hoursLeft + t("h left", " ساعة فاضلة"),
      modifier = modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp),
      fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold
    )
    return
  }

  Row(modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
    Text(t("Remove the ads for 24 hours by watching one video.", "شيل الإعلانات " + I18n.num(24) + " ساعة بمشاهدة فيديو واحد."), fontSize = 12.sp, color = Color.DarkGray, modifier = Modifier.weight(1f))
    TextButton(enabled = !busy, onClick = {
      busy = true; msg = null
      RewardedAd.load(ctx, AdCfg.REWARDED, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
        override fun onAdLoaded(r: RewardedAd) {
          busy = false
          val act = findActivity(ctx)
          if (act == null) { msg = noOpen; return }
          r.fullScreenContentCallback = object : FullScreenContentCallback() {
            override fun onAdDismissedFullScreenContent() { }
            override fun onAdFailedToShowFullScreenContent(e: AdError) { }
          }
          r.show(act) { NoAds.grant(ctx); free = true }
        }
        override fun onAdFailedToLoad(e: LoadAdError) {
          busy = false
          msg = noFill
        }
      })
    }) { Text(if (busy) "..." else watch) }
  }
  msg?.let { Text(it, modifier.padding(horizontal = 12.dp), fontSize = 12.sp, color = Color(0xFFB00020)) }
}
