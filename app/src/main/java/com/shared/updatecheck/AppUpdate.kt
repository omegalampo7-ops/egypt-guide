/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.shared.updatecheck

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * The update check every app of ours uses. One copy of this file lives in shared/updatecheck of the
 * egypt-guide repo and is copied into each app, so the logic is written once and behaves the same
 * everywhere. Source of truth is the GitHub releases API of the app's own repo.
 *
 * The release carries a small `version.json` asset: {versionCode, versionName, apk, sha256, notes}.
 * When it is missing, an asset named ...-vc<code>.apk is used, then a tag of the form vc<code>.
 * Anything unreadable means "no update": the check never shows a bar and never throws.
 *
 * Called only after the terms gate: nothing here runs before the person has agreed.
 */
object AppUpdate {
  private const val TAG = "AppUpdate"

  data class Info(
    val versionCode: Int,
    val versionName: String,
    val url: String,
    val sha256: String,
    val notes: String
  )

  var error: String? = null
    private set

  private fun get(url: String, timeoutMs: Int): ByteArray {
    val c = URL(url).openConnection() as HttpURLConnection
    c.connectTimeout = timeoutMs
    c.readTimeout = timeoutMs
    c.requestMethod = "GET"
    c.setRequestProperty("Accept", "application/vnd.github+json")
    c.setRequestProperty("User-Agent", "app-update-check")
    try {
      if (c.responseCode !in 200..299) throw IllegalStateException("HTTP " + c.responseCode)
      return c.inputStream.use { it.readBytes() }
    } finally {
      c.disconnect()
    }
  }

  private val VC_IN_NAME = Regex("""-vc(\d+)\.apk$""", RegexOption.IGNORE_CASE)
  private val VC_IN_TAG = Regex("""^vc(\d+)$""", RegexOption.IGNORE_CASE)

  /** Null on any failure, and null when the published build is not newer than [currentVersionCode]. */
  fun find(owner: String, repo: String, tag: String, currentVersionCode: Int, timeoutMs: Int = 8000): Info? = try {
    val body = String(get("https://api.github.com/repos/$owner/$repo/releases/tags/$tag", timeoutMs), Charsets.UTF_8)
    val release = JSONObject(body)
    val assets = release.optJSONArray("assets")
    var manifestUrl: String? = null
    var namedCode = 0
    var namedUrl = ""
    if (assets != null) {
      for (i in 0 until assets.length()) {
        val a = assets.optJSONObject(i) ?: continue
        val name = a.optString("name", "")
        val url = a.optString("browser_download_url", "")
        if (name == "version.json") manifestUrl = url
        val m = VC_IN_NAME.find(name)
        if (m != null && url.isNotBlank()) {
          val code = m.groupValues[1].toIntOrNull() ?: 0
          if (code > namedCode) { namedCode = code; namedUrl = url }
        }
      }
    }
    var info: Info? = null
    if (manifestUrl != null) {
      val o = JSONObject(String(get(manifestUrl, timeoutMs), Charsets.UTF_8))
      val code = o.optInt("versionCode", 0)
      info = Info(
        versionCode = code,
        versionName = o.optString("versionName", ""),
        url = o.optString("apk", ""),
        sha256 = o.optString("sha256", ""),
        notes = o.optString("notes", "")
      )
    } else if (namedCode > 0) {
      info = Info(namedCode, release.optString("name", ""), namedUrl, "", release.optString("body", "").take(120))
    } else {
      val t = VC_IN_TAG.find(release.optString("tag_name", ""))
      if (t != null) {
        val code = t.groupValues[1].toIntOrNull() ?: 0
        val firstApk = assets?.let { arr ->
          (0 until arr.length()).mapNotNull { arr.optJSONObject(it) }
            .firstOrNull { it.optString("name").endsWith(".apk", true) }
        }
        if (code > 0 && firstApk != null) {
          info = Info(code, release.optString("name", ""), firstApk.optString("browser_download_url", ""), "", release.optString("body", "").take(120))
        }
      }
    }
    if (info == null || info.versionCode <= currentVersionCode || info.url.isBlank()) null else info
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

  /** Downloads and verifies the file. Null on failure, with the reason in [error]. */
  fun download(ctx: Context, info: Info, fileName: String): File? {
    val dir = File(ctx.cacheDir, "updates").apply { mkdirs() }
    val out = File(dir, "$fileName-${info.versionCode}.apk")
    return try {
      out.writeBytes(get(info.url, 60000))
      if (info.sha256.isNotBlank() && !sha256(out).equals(info.sha256, ignoreCase = true)) {
        out.delete()
        error = "الملف اللي نزل مش مطابق للنسخة المنشورة، فمش هنسطّبه."
        null
      } else {
        error = null
        out
      }
    } catch (e: Throwable) {
      Log.i(TAG, "update download failed: " + e.message)
      out.delete()
      error = "التحميل وقف في النص. جرّب تاني لما تكون على واي فاي."
      null
    }
  }

  /** Hands the verified file to the system installer as an update of this package. */
  fun install(ctx: Context, apk: File, authority: String) {
    val uri: Uri = FileProvider.getUriForFile(ctx, authority, apk)
    val i = Intent(Intent.ACTION_VIEW).apply {
      setDataAndType(uri, "application/vnd.android.package-archive")
      addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    ctx.startActivity(i)
  }

  private const val KEY_SNOOZE = "upd_snooze"
  private const val DAY_MS = 24L * 60 * 60 * 1000

  fun snoozed(ctx: Context, prefsName: String): Boolean =
    System.currentTimeMillis() < ctx.getSharedPreferences(prefsName, Context.MODE_PRIVATE).getLong(KEY_SNOOZE, 0L)

  fun snooze(ctx: Context, prefsName: String) {
    ctx.getSharedPreferences(prefsName, Context.MODE_PRIVATE).edit()
      .putLong(KEY_SNOOZE, System.currentTimeMillis() + DAY_MS).apply()
  }
}
