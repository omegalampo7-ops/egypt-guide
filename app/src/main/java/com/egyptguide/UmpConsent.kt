package com.egyptguide

import android.app.Activity
import com.google.android.gms.ads.MobileAds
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
    val params = ConsentRequestParameters.Builder().build()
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
      {
        // No answer from UMP: leave ads off rather than guess. The next launch retries.
        canRequest = false
        personalised = false
        started = false
      }
    )
  }

  private fun startAds(activity: Activity) {
    if (!canRequest) return
    try { MobileAds.initialize(activity) } catch (e: Exception) {}
    try { InterstitialAds.preload(activity) } catch (e: Exception) {}
  }
}
