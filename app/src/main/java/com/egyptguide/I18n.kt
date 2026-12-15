/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import com.google.mlkit.common.model.DownloadConditions
import org.json.JSONObject
import java.util.Locale

/** English and Arabic are written by hand. Every other language is translated on the device with ML Kit (free, offline after one model download) and cached. */
object I18n {
  var lang by mutableStateOf("en")
  var version by mutableStateOf(0)
  var status by mutableStateOf("")
  private var prefs: android.content.SharedPreferences? = null
  private val cache = HashMap<String, String>()
  private val pending = LinkedHashSet<String>()
  private var translator: Translator? = null
  private var translatorLang = ""
  private var ready = false
  private var running = false
  val rtl = setOf("ar", "he", "fa", "ur", "yi")

  fun init(ctx: Context, code: String) {
    prefs = ctx.getSharedPreferences("eg_i18n", Context.MODE_PRIVATE)
    prefs!!.all.forEach { (k, v) -> if (v is String) cache[k] = v }
    choose(code)
  }

  fun all(): List<Pair<String, String>> {
    // Arabic and English are hand-written; the rest are translated on the device with ML Kit.
    // Keep the picker to the languages we stand behind, not every ML Kit code.
    val curated = listOf("de", "ru", "fr", "it", "es", "zh", "tr", "pt")
    val rest = curated.map { it to Locale.forLanguageTag(it).let { l -> l.getDisplayName(l).replaceFirstChar { c -> c.uppercase() } } }.sortedBy { it.second }
    return listOf("ar" to "العربية", "en" to "English") + rest
  }

  fun choose(code: String) {
    lang = code; ready = false; pending.clear()
    translator?.close(); translator = null
    status = ""
    if (code != "en" && code != "ar") {
      translatorLang = code
      val t = Translation.getClient(TranslatorOptions.Builder().setSourceLanguage(TranslateLanguage.ENGLISH).setTargetLanguage(code).build())
      translator = t
      status = "Downloading language..."
      t.downloadModelIfNeeded(DownloadConditions.Builder().build())
        .addOnSuccessListener { if (translatorLang == code) { ready = true; status = ""; version++; pump() } }
        .addOnFailureListener { if (translatorLang == code) status = "Language download failed. Check internet." ; version++ }
    }
    version++
  }

  // Digits follow the language: Arabic reads ٥٠٠ where English reads 500. Anything that puts a number
  // on screen goes through here, so one screen never mixes the two systems.
  // Plain digits back out of an Arabic-Indic keyboard, so a typed number still parses.
  fun toAscii(s: String): String = s.map { if (it in '\u0660'..'\u0669') ('0' + (it - '\u0660')) else it }.joinToString("")

  fun num(x: Any?): String {
    val s = x?.toString() ?: ""
    if (lang != "ar") return s
    return s.map { if (it in '0'..'9') "٠١٢٣٤٥٦٧٨٩"[it - '0'] else it }.joinToString("")
  }

  // Typed digits follow the language on screen while the value underneath stays plain ASCII, so a
  // number field never shows 1 in the middle of an Arabic sentence and never breaks its own parsing.
  val digits = androidx.compose.ui.text.input.VisualTransformation { text ->
    if (lang != "ar") androidx.compose.ui.text.input.TransformedText(text, androidx.compose.ui.text.input.OffsetMapping.Identity)
    else androidx.compose.ui.text.input.TransformedText(
      androidx.compose.ui.text.AnnotatedString(num(text.text)),
      androidx.compose.ui.text.input.OffsetMapping.Identity)
  }

  // A price in the language's own words: ٥٠٠ جنيه in Arabic, EGP 500 in English.
  fun money(x: Any?): String = if (lang == "ar") num(x) + " جنيه" else "EGP " + num(x)

  // Arabic counts its nouns differently at 1, 2, 3 to 10, and 11 and up. English only at 1.
  fun count(n: Int, enOne: String, enMany: String, arOne: String, arTwo: String, arFew: String, arMany: String): String {
    if (lang != "ar") return num(n) + " " + (if (n == 1) enOne else enMany)
    val w = when { n == 1 -> arOne; n == 2 -> arTwo; n in 3..10 -> arFew; else -> arMany }
    return num(n) + " " + w
  }

  private val AR_MONTHS = listOf("يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
    "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر")

  // A date written the way the language writes it: ٤ ديسمبر ٢٠٢٦ in Arabic, 2026-12-04 in English.
  // A raw ISO string inside an Arabic sentence reads as a jumble because of the mixed direction.
  fun date(raw: String): String {
    val m = Regex("(\\d{4})-(\\d{2})-(\\d{2})(?:[T ](\\d{2}):(\\d{2}))?").find(raw) ?: return num(raw)
    val y = m.groupValues[1]; val mo = m.groupValues[2]; val d = m.groupValues[3]
    val hh = m.groupValues[4]; val mi = m.groupValues[5]
    if (lang != "ar") return y + "-" + mo + "-" + d + (if (hh.isNotEmpty()) " " + hh + ":" + mi else "")
    val mon = AR_MONTHS.getOrNull((mo.toIntOrNull() ?: 0) - 1) ?: mo
    val base = num(d.toIntOrNull() ?: 0) + " " + mon + " " + num(y)
    return if (hh.isNotEmpty()) base + " · " + num(hh) + ":" + num(mi) else base
  }

  fun tr(en: String, ar: String): String {
    val l = lang
    if (l == "en") return en
    if (l == "ar") return ar
    val k = l + "|" + en
    val c = cache[k]
    if (c != null) return c
    if (pending.add(en) && ready) pump()
    return en
  }

  private fun pump() {
    if (running || !ready) return
    val t = translator ?: return
    val l = translatorLang
    val next = pending.firstOrNull() ?: return
    running = true
    t.translate(next).addOnSuccessListener { out ->
      running = false
      if (l == lang) {
        cache[l + "|" + next] = out; pending.remove(next)
        prefs?.edit()?.putString(l + "|" + next, out)?.apply()
        version++
        pump()
      }
    }.addOnFailureListener { running = false; pending.remove(next); pump() }
  }
}
