/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.app.Activity
import android.provider.Settings
import com.google.android.gms.ads.MobileAds
import com.google.android.ump.ConsentDebugSettings
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform

/**
 * Google's User Messaging Platform (UMP) consent, required before any ad is requested from a user in
 * the EEA or the UK. AdMob's report on 2026-12-11 showed real ad requests from Germany, so this has to
 * be in place before the ads are switched on: a personalised ad shown to a European user without a
 * consent record is how an AdMob account gets restricted.
 *
 * Strict rule: if UMP does not say ads may be requested, no ad is requested at all. A missing
 * impression is cheaper than a disabled account.
 */
object UmpConsent {
  @Volatile
  var canRequest: Boolean = false
    private set

  @Volatile
  var personalised: Boolean = false
    private set

  @Volatile
  private var started: Boolean = false

  /** Ask UMP, show the form if one is required, and only then start the ads SDK. */
  fun gather(activity: Activity) {
    if (started) return
    started = true
    val info: ConsentInformation = UserMessagingPlatform.getConsentInformation(activity)
    val builder = ConsentRequestParameters.Builder()
    // Debug-only hooks so the consent behaviour can be proven on an emulator instead of asserted:
    //   adb shell settings put global ump_debug_geo eea        (pretend the user is in the EEA)
    //   adb shell settings put global ump_debug_device <hash>  (the hash UMP prints in logcat)
    //   adb shell settings put global ump_debug_offline 1      (pretend UMP cannot reach the network)
    if (BuildConfig.DEBUG) debugSettings(activity, builder)
    if (BuildConfig.DEBUG && Settings.Global.getString(activity.contentResolver, "ump_debug_offline") == "1") {
      canRequest = false
      personalised = false
      android.util.Log.i("EGADS", "UMP-OFFLINE simulated: no ad may be requested")
      return
    }
    val params = builder.build()
    info.requestConsentInfoUpdate(
      activity,
      params,
      {
        UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) {
          canRequest = info.canRequestAds()
          personalised = info.consentStatus == ConsentInformation.ConsentStatus.OBTAINED
          startAds(activity)
        }
      },
      { error ->
        // No answer from UMP: leave ads off rather than guess. The next launch retries. The error code
        // is logged because "no ad on the emulator" has to be explained by the SDK, not assumed.
        canRequest = false
        personalised = false
        started = false
        android.util.Log.i("EGADS", "UMP-ERROR code=" + error.getErrorCode() + " msg=" + error.getMessage())
      }
    )
  }

  private fun debugSettings(activity: Activity, b: ConsentRequestParameters.Builder) {
    val cr = activity.contentResolver
    val geo = Settings.Global.getString(cr, "ump_debug_geo")
    val dev = Settings.Global.getString(cr, "ump_debug_device")
    if (geo == null && dev == null) return
    val ds = ConsentDebugSettings.Builder(activity)
    if (!dev.isNullOrBlank()) ds.addTestDeviceHashedId(dev)
    if (geo == "eea") ds.setDebugGeography(ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_EEA)
    b.setConsentDebugSettings(ds.build())
  }

  private fun startAds(activity: Activity) {
    android.util.Log.i("EGADS", "UMP canRequest=" + canRequest + " personalised=" + personalised)
    if (!canRequest) return
    try { MobileAds.initialize(activity) } catch (e: Exception) {}
    try { InterstitialAds.preload(activity) } catch (e: Exception) {}
  }
}
