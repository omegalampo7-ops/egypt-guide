package com.egyptguide

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * The update path. A small version.json sits next to the APK on the Pages site:
 * { versionCode, versionName, apk, apks: { "<abi>": url }, sha256, notes }
 *
 * On launch we fetch it once, cheaply and without blocking, and compare versionCode with the one
 * running. If the published one is newer we offer the download; nothing happens silently, nothing
 * installs without the system installer, and the file is checked against its sha256 first.
 *
 * The new APK is the same package signed with the same key, so the installer treats it as an
 * update: the app's data stays.
 */
object Update {
  val MANIFEST: String = BuildConfig.UPDATE_MANIFEST
  private const val TAG = "EgyptGuide"

  data class Info(
    val versionCode: Int,
    val versionName: String,
    val url: String,
    val sha256: String,
    val notes: String
  )

  private fun get(url: String, timeoutMs: Int = 8000): ByteArray {
    val c = URL(url).openConnection() as HttpURLConnection
    c.connectTimeout = timeoutMs
    c.readTimeout = timeoutMs
    c.requestMethod = "GET"
    try {
      if (c.responseCode !in 200..299) throw IllegalStateException("HTTP " + c.responseCode)
      return c.inputStream.use { it.readBytes() }
    } finally {
      c.disconnect()
    }
  }

  /** Null on any failure: offline, bad JSON, no newer version. Never throws. */
  fun check(currentCode: Int): Info? = try {
    val o = JSONObject(String(get(MANIFEST), Charsets.UTF_8))
    val code = o.optInt("versionCode", 0)
    if (code <= currentCode) null else {
      // Per-ABI builds when the manifest has them, the universal file otherwise.
      val abis = o.optJSONObject("apks")
      val primary = Build.SUPPORTED_ABIS.firstOrNull()
      val perAbi = abis?.optString(primary ?: "", "")?.takeIf { it.isNotBlank() }
      Info(
        versionCode = code,
        versionName = o.optString("versionName", ""),
        url = perAbi ?: o.optString("apk"),
        sha256 = o.optString("sha256"),
        notes = o.optString("notes")
      )
    }
  } catch (e: Throwable) {
    Log.i(TAG, "update check failed: " + e.message)
    null
  }

  fun sha256(f: File): String {
    val md = MessageDigest.getInstance("SHA-256")
    f.inputStream().use { ins ->
      val buf = ByteArray(1 shl 16)
      while (true) {
        val n = ins.read(buf)
        if (n <= 0) break
        md.update(buf, 0, n)
      }
    }
    return md.digest().joinToString("") { "%02x".format(it) }
  }

  /** Downloads and verifies. Returns the file, or null with the reason in [error]. */
  fun download(ctx: Context, info: Info): File? {
    val dir = File(ctx.cacheDir, "updates").apply { mkdirs() }
    val out = File(dir, "egypt-guide-" + info.versionCode + ".apk")
    try {
      val bytes = get(info.url, 60000)
      out.writeBytes(bytes)
      val got = sha256(out)
      if (info.sha256.isNotBlank() && !got.equals(info.sha256, ignoreCase = true)) {
        out.delete()
        error = "الملف اللي نزل مش مطابق للنسخة المنشورة، فمش هنسطّبه."
        return null
      }
      error = null
      return out
    } catch (e: Throwable) {
      Log.i(TAG, "update download failed: " + e.message)
      out.delete()
      error = "التحميل وقف في النص. جرّب تاني لما تكون على واي فاي."
      return null
    }
  }

  var error: String? = null
    private set

  /** Hands the verified file to the system installer as an update of this package. */
  fun install(ctx: Context, apk: File) {
    val uri: Uri = FileProvider.getUriForFile(ctx, "com.egyptguide.app.updates", apk)
    val i = Intent(Intent.ACTION_VIEW).apply {
      setDataAndType(uri, "application/vnd.android.package-archive")
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    ctx.startActivity(i)
  }

  // ---- snooze: at most one prompt per app open, and "متأخر" silences it for a day ----
  private const val KEY_SNOOZE = "upd_snooze"
  private const val DAY_MS = 24L * 60 * 60 * 1000

  fun snoozed(ctx: Context): Boolean {
    val until = ctx.getSharedPreferences("eg", Context.MODE_PRIVATE).getLong(KEY_SNOOZE, 0L)
    return System.currentTimeMillis() < until
  }

  fun snooze(ctx: Context) {
    ctx.getSharedPreferences("eg", Context.MODE_PRIVATE).edit()
      .putLong(KEY_SNOOZE, System.currentTimeMillis() + DAY_MS).apply()
  }
}
