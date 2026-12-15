/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

object Cfg {
  const val URL = "https://wzntzpqnxgckuoortmze.supabase.co"
  const val KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Ind6bnR6cHFueGdja3Vvb3J0bXplIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYyNzEyMzgsImV4cCI6MjExMTg0NzIzOH0.IxDOyexmmUje_a6-Ri1pSzDpse2ZeWIBk-1kAPIhthc"
  // Payments stay OFF until the owner has a real payment account. Cash only for now.
  const val PAYMENTS_ENABLED = false
}

data class Guide(val id: String, val name: String, val city: String, val bio: String, val languages: String,
                 val price: Int, val photo: String?, val ratingSum: Int, val ratingCount: Int, val trips: Int,
                 val verifiedAt: String? = null, val verifyExpiresAt: String? = null) {
  val rating: Double? get() = if (ratingCount > 0) ratingSum.toDouble() / ratingCount else null
}

data class Booking(val id: String, val guideName: String, val guidePhone: String?, val tourist: String, val contact: String,
                   val status: String, val start: String, val days: Int, val people: Int, val notes: String,
                   val price: Int, val rating: Int?, val review: String?)

class ApiError(msg: String) : Exception(msg)

object Api {
  private suspend fun call(method: String, path: String, body: String? = null): String = withContext(Dispatchers.IO) {
    val c = URL(Cfg.URL + path).openConnection() as HttpURLConnection
    c.requestMethod = method
    c.connectTimeout = 15000; c.readTimeout = 20000
    c.setRequestProperty("apikey", Cfg.KEY)
    c.setRequestProperty("Authorization", "Bearer " + Cfg.KEY)
    c.setRequestProperty("Content-Type", "application/json")
    if (body != null) { c.doOutput = true; c.outputStream.use { it.write(body.toByteArray()) } }
    val code = c.responseCode
    val text = (if (code in 200..299) c.inputStream else c.errorStream)?.bufferedReader()?.readText() ?: ""
    if (code !in 200..299) {
      val m = try { JSONObject(text).optString("message", text) } catch (e: Exception) { text }
      throw ApiError(m.ifBlank { "HTTP " + code })
    }
    text
  }

  suspend fun guides(city: String?): List<Guide> {
    val q = "/rest/v1/guides?select=id,name,city,bio,languages,price_per_day,photo,rating_sum,rating_count,trips_count,verified_at,verify_expires_at&order=rating_count.desc,id" +
      (if (city != null) "&city=eq." + java.net.URLEncoder.encode(city, "UTF-8") else "")
    val a = JSONArray(call("GET", q))
    return (0 until a.length()).map { val o = a.getJSONObject(it)
      Guide(o.getString("id"), o.getString("name"), o.getString("city"), o.optString("bio", ""), o.optString("languages", ""),
        o.getInt("price_per_day"), o.optString("photo", "").ifBlank { null }, o.getInt("rating_sum"), o.getInt("rating_count"), o.getInt("trips_count"),
        if (o.isNull("verified_at")) null else o.optString("verified_at"),
        if (o.isNull("verify_expires_at")) null else o.optString("verify_expires_at")) }
  }

  suspend fun registerGuide(name: String, city: String, bio: String, langs: String, price: Int, license: String, phone: String, photo: String?, key: String): String {
    val o = JSONObject().put("p_name", name).put("p_city", city).put("p_bio", bio).put("p_languages", langs).put("p_price", price)
      .put("p_license", license).put("p_phone", phone).put("p_photo", photo ?: JSONObject.NULL).put("p_key", key)
    return call("POST", "/rest/v1/rpc/register_guide", o.toString()).trim().trim('"')
  }

  suspend fun guideState(id: String, key: String): JSONObject? {
    val a = JSONArray(call("POST", "/rest/v1/rpc/guide_state", JSONObject().put("p_guide", id).put("p_key", key).toString()))
    return if (a.length() > 0) a.getJSONObject(0) else null
  }

  suspend fun guideRequests(id: String, key: String): List<Booking> {
    val a = JSONArray(call("POST", "/rest/v1/rpc/guide_requests", JSONObject().put("p_guide", id).put("p_key", key).toString()))
    return (0 until a.length()).map { val o = a.getJSONObject(it)
      Booking(o.getString("id"), "", null, o.getString("tourist_name"), o.getString("tourist_contact"), o.getString("status"),
        o.getString("start_date"), o.getInt("days"), o.getInt("people"), o.optString("notes", ""), o.getInt("agreed_price"),
        if (o.isNull("rating")) null else o.getInt("rating"), o.optString("review", "").ifBlank { null }) }
  }

  suspend fun setStatus(guide: String, key: String, booking: String, status: String) {
    call("POST", "/rest/v1/rpc/guide_set_status", JSONObject().put("p_guide", guide).put("p_key", key).put("p_booking", booking).put("p_status", status).toString())
  }

  suspend fun book(guide: String?, name: String, contact: String, key: String, start: String, days: Int, people: Int, notes: String, city: String? = null) {
    call("POST", "/rest/v1/rpc/create_booking", JSONObject().put("p_guide", guide ?: JSONObject.NULL).put("p_name", name).put("p_contact", contact)
      .put("p_key", key).put("p_start", start).put("p_days", days).put("p_people", people).put("p_notes", notes)
      .put("p_city", city ?: JSONObject.NULL).toString())
  }

  suspend fun openRequests(id: String, key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/open_requests", JSONObject().put("p_guide", id).put("p_key", key).toString()))

  suspend fun acceptOpenRequest(id: String, key: String, booking: String, price: Int): JSONObject {
    val a = JSONArray(call("POST", "/rest/v1/rpc/accept_open_request", JSONObject().put("p_guide", id).put("p_key", key)
      .put("p_booking", booking).put("p_price", price).toString()))
    return a.getJSONObject(0)
  }

  suspend fun myBookings(key: String): List<Booking> {
    val a = JSONArray(call("POST", "/rest/v1/rpc/tourist_bookings", JSONObject().put("p_key", key).toString()))
    return (0 until a.length()).map { val o = a.getJSONObject(it)
      Booking(o.getString("id"), o.getString("guide_name"), if (o.isNull("guide_phone")) null else o.getString("guide_phone"), "", "",
        o.getString("status"), o.getString("start_date"), o.getInt("days"), o.getInt("people"), o.optString("notes", ""),
        o.getInt("agreed_price"), if (o.isNull("rating")) null else o.getInt("rating"), o.optString("review", "").ifBlank { null }) }
  }

  // Complaints and the owner's two views of them. Every one of these is checked in the database: the
  // table itself grants nothing to the public API, so these functions are the only way in or out.
  suspend fun createComplaint(kind: String, body: String, fromKind: String, name: String, key: String, guide: String?): String =
    call("POST", "/rest/v1/rpc/create_complaint", JSONObject().put("p_kind", kind).put("p_body", body)
      .put("p_from_kind", fromKind).put("p_name", name).put("p_key", key)
      .put("p_guide", guide ?: JSONObject.NULL).toString()).trim().trim('"')

  // "I cannot find this place": a point, a name, and the owner decides. Nothing here is drawn on the
  // map until the owner approves it, and the read the map uses returns approved rows only.
  suspend fun approvedPlaces(): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/approved_places", "{}"))

  suspend fun createPlaceRequest(name: String, kind: String, details: String, lat: Double, lon: Double, key: String, fromName: String): String =
    call("POST", "/rest/v1/rpc/create_place_request", JSONObject().put("p_name", name).put("p_kind", kind)
      .put("p_details", details).put("p_lat", lat).put("p_lon", lon).put("p_key", key)
      .put("p_from_name", fromName).toString()).trim().trim('"')

  suspend fun adminPlaceRequests(key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/admin_place_requests", JSONObject().put("p_key", key).toString()))

  suspend fun adminDecidePlace(key: String, id: String, status: String): String =
    call("POST", "/rest/v1/rpc/admin_decide_place", JSONObject().put("p_key", key).put("p_id", id).put("p_status", status).toString())

  suspend fun adminComplaints(key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/admin_complaints", JSONObject().put("p_key", key).toString()))

  suspend fun adminSetComplaintStatus(key: String, id: String, status: String): String =
    call("POST", "/rest/v1/rpc/admin_set_complaint_status", JSONObject().put("p_key", key).put("p_id", id).put("p_status", status).toString())

  suspend fun adminBookings(key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/admin_bookings", JSONObject().put("p_key", key).toString()))

  suspend fun rate(booking: String, key: String, stars: Int, review: String) {
    call("POST", "/rest/v1/rpc/rate_booking", JSONObject().put("p_booking", booking).put("p_key", key).put("p_stars", stars).put("p_review", review).toString())
  }

  suspend fun cancelBooking(booking: String, key: String) {
    call("POST", "/rest/v1/rpc/cancel_booking", JSONObject().put("p_booking", booking).put("p_key", key).toString())
  }

  suspend fun badges(guide: String): JSONObject {
    val r = call("POST", "/rest/v1/rpc/guide_badges", JSONObject().put("p_guide", guide).toString())
    return JSONObject(r.trim().let { if (it.startsWith("[")) JSONArray(it).getJSONObject(0).getString("guide_badges") else it })
  }

  suspend fun references(guide: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/guide_references_list", JSONObject().put("p_guide", guide).toString()))

  suspend fun addReference(key: String, name: String, contact: String, note: String) {
    call("POST", "/rest/v1/rpc/add_guide_reference", JSONObject().put("p_key", key).put("p_tourist_name", name).put("p_contact", contact).put("p_note", note).toString())
  }

  suspend fun addMedia(key: String, licensePhoto: String?, introVideo: String?) {
    call("POST", "/rest/v1/rpc/guide_add_media", JSONObject().put("p_key", key)
      .put("p_license_photo", licensePhoto ?: JSONObject.NULL).put("p_intro_video", introVideo ?: JSONObject.NULL).toString())
  }



  // Install count we can actually verify. One random id per install, no personal data.
  suspend fun createDeletionRequest(install: String, tourist: String, note: String) {
    call("POST", "/rest/v1/rpc/create_deletion_request",
      org.json.JSONObject().put("p_install", install).put("p_tourist", tourist).put("p_note", note).toString())
  }

  // A guide asking for deletion from the "delete my data" screen: the guide key proves it is theirs,
  // and the owner's purge then removes the profile, its bookings, its ratings and reviews, same as
  // the "delete my guide profile" button.
  suspend fun createGuideDeletionRequest(install: String, guide: String, key: String, tourist: String, note: String) {
    call("POST", "/rest/v1/rpc/create_guide_deletion_request",
      org.json.JSONObject().put("p_install", install).put("p_guide", guide).put("p_key", key)
        .put("p_tourist", tourist).put("p_note", note).toString())
  }

  // A guide who lost the app has no key left, so the key cannot be the only way to ask. They name the
  // phone or the licence they registered with, the request is recorded for the owner to check, and it
  // never runs by itself.
  suspend fun createGuideDeletionRequestByContact(install: String, contact: String, tourist: String, note: String) {
    val trimmed = contact.trim()
    val digits = trimmed.filter { it.isDigit() }
    val isLicence = digits.length in 5..12 && !trimmed.startsWith("0")
    // v2, not the five-argument function 0.3.4 already calls: that one stays as it is on the server.
    call("POST", "/rest/v1/rpc/create_guide_deletion_request_v2",
      org.json.JSONObject().put("p_install", install).put("p_guide", org.json.JSONObject.NULL)
        .put("p_key", org.json.JSONObject.NULL).put("p_tourist", tourist).put("p_note", note)
        .put("p_phone", if (isLicence) org.json.JSONObject.NULL else trimmed)
        .put("p_license", if (isLicence) digits else org.json.JSONObject.NULL).toString())
  }

  suspend fun adminDeletionRequests(key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/admin_deletion_requests", JSONObject().put("p_key", key).toString()))

  suspend fun adminPurgeInstall(key: String, id: String): String =
    call("POST", "/rest/v1/rpc/admin_purge_install", JSONObject().put("p_key", key).put("p_id", id).toString())

  suspend fun recordConsent(install: String, version: String, appVersion: String) {
    call("POST", "/rest/v1/rpc/record_consent",
      org.json.JSONObject().put("p_install", install).put("p_version", version).put("p_app_version", appVersion).toString())
  }

  // The full consent record: which version of each document was accepted, when, on what device, and the
  // hash of the exact gate text that was on screen. The database refuses it unless all three were given.
  suspend fun recordConsentFull(install: String, role: String, terms: String, privacy: String, gate: String, guide: String?,
                                sha: String, appVersion: String, device: String, acceptedMs: Long) {
    val iso = java.text.SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", java.util.Locale.US).apply {
      timeZone = java.util.TimeZone.getTimeZone("UTC")
    }.format(java.util.Date(acceptedMs))
    call("POST", "/rest/v1/rpc/record_consent_v2", org.json.JSONObject()
      .put("p_install", install).put("p_role", role)
      .put("p_terms", terms).put("p_privacy", privacy).put("p_gate", gate).put("p_guide", guide ?: org.json.JSONObject.NULL)
      .put("p_choice_terms", true).put("p_choice_privacy", true).put("p_choice_transfer", true)
      .put("p_sha", sha).put("p_app_version", appVersion).put("p_device", device)
      .put("p_accepted", iso).toString())
  }

  suspend fun pingInstall(install: String) {
    call("POST", "/rest/v1/rpc/app_ping", JSONObject().put("p_install", install).toString())
  }

  // Admin (owner-only) calls. The server checks the key against public.admin_keys on every call.
  suspend fun adminPendingGuides(key: String): JSONArray =
    JSONArray(call("POST", "/rest/v1/rpc/admin_pending_guides", JSONObject().put("p_key", key).toString()))

  // Approving a guide requires evidence: who looked, when, and at what. The database refuses an
  // approval without it, so this is the only way to approve from the panel.
  suspend fun adminReviewGuide(key: String, guide: String, status: String, kind: String?, ref: String?): String =
    call("POST", "/rest/v1/rpc/admin_review_guide", JSONObject().put("p_key", key).put("p_guide", guide)
      .put("p_status", status).put("p_kind", kind ?: JSONObject.NULL).put("p_ref", ref ?: JSONObject.NULL).toString())

  // Owner adds a guide and it is live in one step: the same evidence rule applies, so the approval is
  // recorded with what was checked, and the database refuses it without that.
  suspend fun adminAddGuide(key: String, name: String, city: String, bio: String, languages: String, price: Int,
                            license: String, phone: String, photo: String?, kind: String, ref: String): String =
    call("POST", "/rest/v1/rpc/admin_add_guide", JSONObject().put("p_key", key).put("p_name", name).put("p_city", city)
      .put("p_bio", bio).put("p_languages", languages).put("p_price", price).put("p_license", license)
      .put("p_phone", phone).put("p_photo", photo ?: JSONObject.NULL).put("p_kind", kind).put("p_ref", ref).toString())

  suspend fun adminSetGuideStatus(key: String, guide: String, status: String): String =
    call("POST", "/rest/v1/rpc/admin_set_guide_status", JSONObject().put("p_key", key).put("p_guide", guide).put("p_status", status).toString())

  // The moderation queue: every reported post, newest first, with the reasons people gave.
  suspend fun adminReports(key: String): JSONArray {
    val r = call("POST", "/rest/v1/rpc/admin_reports", JSONObject().put("p_key", key).toString()).trim()
    // The function returns json; depending on the gateway it arrives bare or as a quoted string.
    val body = if (r.startsWith("\"")) JSONObject("{\"v\":$r}").getString("v") else r
    return JSONArray(body)
  }

  // action is "hide" or "keep". The server requires a reason of at least three characters and records
  // it with the decision.
  suspend fun adminModerate(key: String, post: String, action: String, reason: String): String =
    call("POST", "/rest/v1/rpc/admin_moderate", JSONObject().put("p_key", key).put("p_post", post)
      .put("p_action", action).put("p_reason", reason).toString())

  suspend fun posts(tkey: String, gkey: String): JSONArray = JSONArray(call("POST", "/rest/v1/rpc/list_posts", JSONObject().put("p_key", tkey).put("p_key2", if (gkey.isBlank()) JSONObject.NULL else gkey).toString()))
  suspend fun replies(post: String, tkey: String, gkey: String): JSONArray = JSONArray(call("POST", "/rest/v1/rpc/list_replies", JSONObject().put("p_post", post).put("p_key", tkey).put("p_key2", if (gkey.isBlank()) JSONObject.NULL else gkey).toString()))

  suspend fun createPost(parent: String?, kind: String, name: String, key: String, city: String?, body: String, photo: String?): String {
    val o = JSONObject().put("p_parent", parent ?: JSONObject.NULL).put("p_kind", kind).put("p_name", name)
      .put("p_key", key).put("p_city", city ?: JSONObject.NULL).put("p_body", body).put("p_photo", photo ?: JSONObject.NULL)
    return call("POST", "/rest/v1/rpc/create_post", o.toString()).trim().trim('"')
  }

  suspend fun reportPost(post: String) { call("POST", "/rest/v1/rpc/report_post", JSONObject().put("p_post", post).toString()) }
  // A guide can remove their own profile: the key proves it is theirs.
  // The screen may only clear when the server confirms it: the RPC answers with a boolean, and the
  // read-back below is the second half of the proof. Anything else is an error the guide must see,
  // because a cleared screen that leaves the row on the server is a promise the app cannot keep.
  suspend fun deleteGuide(guide: String, key: String) {
    val answer = call("POST", "/rest/v1/rpc/delete_own_guide",
      JSONObject().put("p_guide", guide).put("p_key", key).toString()).trim().trim('"')
    if (!answer.equals("true", ignoreCase = true)) {
      throw ApiError("the server did not confirm the delete: " + answer.take(160))
    }
    if (guideState(guide, key) != null) {
      throw ApiError("the server still has this profile after the delete")
    }
  }

  suspend fun deletePost(post: String, key: String) { call("POST", "/rest/v1/rpc/delete_own_post", JSONObject().put("p_post", post).put("p_key", key).toString()) }
}

fun decodePhoto(b64: String?): android.graphics.Bitmap? = try {
  if (b64 == null) null else { val b = Base64.decode(b64, Base64.DEFAULT); BitmapFactory.decodeByteArray(b, 0, b.size) }
} catch (e: Exception) { null }

fun encodePhoto(bytes: ByteArray): String? {
  val src = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
  val side = 360
  val scale = side.toFloat() / minOf(src.width, src.height)
  val w = (src.width * scale).toInt().coerceAtLeast(side); val h = (src.height * scale).toInt().coerceAtLeast(side)
  val scaled = Bitmap.createScaledBitmap(src, w, h, true)
  val crop = Bitmap.createBitmap(scaled, (w - side) / 2, (h - side) / 2, side, side)
  val out = java.io.ByteArrayOutputStream()
  crop.compress(Bitmap.CompressFormat.JPEG, 72, out)
  return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
}
