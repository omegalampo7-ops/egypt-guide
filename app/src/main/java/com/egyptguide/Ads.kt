package com.egyptguide

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.AndroidView
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView

object AdCfg {
  // Google test banner unit. Replace with the real unit from the owner's AdMob account.
  const val BANNER = "ca-app-pub-3940256099942544/6300978111"
}

@Composable
fun BannerAd() {
  AndroidView(modifier = Modifier.fillMaxWidth(), factory = { c ->
    AdView(c).apply { setAdSize(AdSize.BANNER); adUnitId = AdCfg.BANNER; loadAd(AdRequest.Builder().build()) }
  })
}
