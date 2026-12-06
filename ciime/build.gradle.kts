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
  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
}
