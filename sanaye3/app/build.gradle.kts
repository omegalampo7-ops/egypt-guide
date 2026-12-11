plugins {
  id("com.android.application")
}

android {
  namespace = "com.omegalampo.sanaye3"
  compileSdk { version = release(36) { minorApiLevel = 1 } }
  defaultConfig {
    applicationId = "com.omegalampo.sanaye3"
    minSdk = 24
    targetSdk = 36
    // The version lives in a plain file next to this build: "<versionName> <versionCode>".
    val vf = file("VERSION")
    val parts = if (vf.exists()) vf.readText().trim().split(Regex("\\s+")) else emptyList()
    versionName = System.getenv("VN") ?: parts.getOrNull(0) ?: "2.0.0"
    versionCode = (System.getenv("VC") ?: parts.getOrNull(1) ?: "200").toInt()
  }
  buildTypes {
    release { isMinifyEnabled = false }
  }
  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
  }
}
