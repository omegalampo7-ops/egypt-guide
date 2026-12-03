package com.egyptguide

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.AndroidView
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView

object AdCfg {
  // Real banner unit "Main Banner" from the owner AdMob account (pub-9364958832360252).
  const val BANNER = "ca-app-pub-9364958832360252/6428022870"
}

@Composable
fun BannerAd() {
  if (BuildConfig.NO_ADS) return
  AndroidView(modifier = Modifier.fillMaxWidth(), factory = { c ->
    AdView(c).apply { setAdSize(AdSize.BANNER); adUnitId = AdCfg.BANNER; loadAd(AdRequest.Builder().build()) }
  })
}
