/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

// A capture tool for CI only, never shipped: an input method with no keyboard that commits whatever
// text a broadcast hands it. `adb shell input text` turns each character into a key event from the
// keyboard's own map and silently drops Arabic, so the promo's register frame cannot carry a real
// Arabic name without this.
plugins { alias(libs.plugins.android.application) }
android {
  namespace = "com.ci.ime"
  compileSdk { version = release(36) { minorApiLevel = 1 } }
  defaultConfig {
    applicationId = "com.ci.ime"
    minSdk = 24
    targetSdk = 36
    versionCode = 1
    versionName = "1"
  }
  // The debug build is signed with the repo's own debug key, so `adb install` never has to rely on a
  // keystore the runner would have to generate.
  signingConfigs {
    create("ci") {
      storeFile = file("${rootDir}/debug.keystore")
      storePassword = "android"
      keyAlias = "androiddebugkey"
      keyPassword = "android"
    }
  }
  buildTypes {
    getByName("debug") { signingConfig = signingConfigs.getByName("ci") }
  }
  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
}
