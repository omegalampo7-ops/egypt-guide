/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

plugins {
  alias(libs.plugins.android.application)
  alias(libs.plugins.kotlin.compose)
}
android {
  namespace = "com.egyptguide"
  compileSdk { version = release(36) { minorApiLevel = 1 } }
  defaultConfig {
    applicationId = "com.egyptguide.app"
    minSdk = 24
    targetSdk = 36
    // VC lets a CI run build the same code under an older version code, so an update can be tested
    // against a real previous install. Release builds never set it.
    // The version lives in a plain VERSION file at the repo root: "<versionName> <versionCode>".
    // Editing it is an ordinary commit, so every build can carry a new number without touching CI.
    val versionFile = rootProject.file("VERSION")
    val versionParts = if (versionFile.exists()) versionFile.readText().trim().split(Regex("\\s+")) else emptyList()
    versionCode = (System.getenv("VC") ?: versionParts.getOrNull(1) ?: "19").toInt()
    versionName = System.getenv("VN") ?: versionParts.getOrNull(0) ?: "0.2.17"
    // Ads are ON by default since 2026-12-11. The old default ("1") shipped every build with the ad
    // code returning early, so a week of downloads produced zero ad requests; AdMob's own report
    // showed impressions only from versions built before the flag existed. Pass NO_ADS=1 to build a
    // deliberately ad-free binary (emulator runs, screenshots).
    // REVIEW: any flag that switches off a revenue path carries a review date. This one: re-check
    // after the first real impression lands on 0.3.x+ in AdMob.
    buildConfigField("boolean", "NO_ADS", ((System.getenv("NO_ADS") ?: "0") == "1").toString())
    // Monetag interstitial: off until the owner's zone exists. With the flag off nothing is
    // initialised or shown, so the shipped behaviour is unchanged.
    buildConfigField("boolean", "MONETAG_ENABLED", (System.getenv("MONETAG_ENABLED") == "1").toString())
    // The real banner unit. Overridable so emulator builds use Google's test unit.
    buildConfigField("String", "BANNER_UNIT", "\"" + (System.getenv("BANNER_UNIT") ?: "ca-app-pub-9364958832360252/3733842703") + "\"")
    // The real interstitial unit "Egypt Guide interstitial", shown after an action, rate limited.
    buildConfigField("String", "INTERSTITIAL_UNIT", "\"" + (System.getenv("INTERSTITIAL_UNIT") ?: "ca-app-pub-9364958832360252/9550040505") + "\"")
    // The real rewarded unit: watching one video hides the banner for 24 hours.
    buildConfigField("String", "REWARDED_UNIT", "\"" + (System.getenv("REWARDED_UNIT") ?: "ca-app-pub-9364958832360252/9243305787") + "\"")
    // Where the updater reads version.json. Overridable so a CI run can point at a test manifest;
    // the default is the published one.
    buildConfigField("String", "UPDATE_MANIFEST", "\"" + (System.getenv("UPDATE_MANIFEST") ?: "https://omegalampo7-ops.github.io/egypt-guide/version.json") + "\"")
    buildConfigField("String", "MONETAG_ZONE_ID", "\"" + (System.getenv("MONETAG_ZONE_ID") ?: "") + "\"")
    // The advertising partner's Smartlink. It is only ever opened by a tap, in the phone's own browser.
    // This is a placeholder: replace it with the real Smartlink from the owner's Adsterra account before
    // a build goes to anyone. While it is the placeholder the card opens a dead page, not an ad.
    buildConfigField("String", "SMARTLINK_URL", "\"" + (System.getenv("SMARTLINK_URL") ?: "https://example.com/adsterra-smartlink") + "\"")
  }
  signingConfigs {
    create("debugConfig") {
      storeFile = file("${rootDir}/debug.keystore")
      storePassword = "android"
      keyAlias = "androiddebugkey"
      keyPassword = "android"
    }
  }
  signingConfigs {
    // Release key comes from CI secrets only. Never commit it. It is permanent: do not rotate.
    val ks = System.getenv("RELEASE_KEYSTORE")
    if (ks != null) {
      create("release") {
        storeFile = file(ks)
        storePassword = System.getenv("RELEASE_STORE_PASSWORD")
        keyAlias = System.getenv("RELEASE_KEY_ALIAS")
        keyPassword = System.getenv("RELEASE_STORE_PASSWORD")
      }
    }
  }
  buildTypes {
    debug { signingConfig = signingConfigs.getByName("debugConfig") }
    release {
      signingConfigs.findByName("release")?.let { signingConfig = it }
      // Two ABIs, not one: a 64-bit-only APK refuses to install on a 32-bit phone, and the failure
      // reads as "the package appears to be invalid" rather than as a compatibility message.
      // ABI_ALL=1 is for the launch check only: the release build type with no filters, built for the
      // emulator's own ABI, so the thing tested is the release variant rather than a debug build.
      // ABI_FILTER=<abi> is for the emulator update proof: one ABI keeps the test APK small enough
      // to publish on a branch, and the emulator is x86_64 anyway.
      val abiFilter = System.getenv("ABI_FILTER")
      if (System.getenv("ABI_ALL") != "1") {
        ndk { abiFilters += (if (!abiFilter.isNullOrBlank()) listOf(abiFilter) else listOf("arm64-v8a", "armeabi-v7a")) }
      }
    }
  }
  packaging {
    // The AGP default stores the native libraries uncompressed, which made the arm64 APK 38 MB.
    // useLegacyPackaging compresses them and extracts them at install, the path every Android
    // version supports.
    jniLibs { useLegacyPackaging = true }
  }
  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_11
    targetCompatibility = JavaVersion.VERSION_11
  }
  buildFeatures { compose = true; buildConfig = true }
  lint { abortOnError = false }
}
dependencies {
  implementation(platform(libs.androidx.compose.bom))
  implementation(libs.androidx.activity.compose)
  implementation(libs.androidx.compose.material3)
  implementation(libs.androidx.compose.material.icons.core)
  implementation(libs.androidx.compose.ui)
  implementation(libs.androidx.core.ktx)
  implementation(libs.androidx.lifecycle.runtime.compose)
  implementation(libs.androidx.lifecycle.viewmodel.compose)
  implementation(libs.kotlinx.coroutines.android)
  implementation("com.google.mlkit:translate:17.0.3")
  implementation("org.maplibre.gl:android-sdk:11.8.0")
  implementation("com.google.android.gms:play-services-ads:23.6.0")
  implementation("com.google.android.ump:user-messaging-platform:3.0.0")
  implementation("androidx.work:work-runtime-ktx:2.9.1")
}
