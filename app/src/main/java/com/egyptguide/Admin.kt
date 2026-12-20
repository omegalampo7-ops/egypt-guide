/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

// Digits follow the language, through the one helper in I18n.
private fun arNum(n: Int): String = I18n.num(n)
// Arabic counts a report, two reports and three-plus reports with different words.
private fun arReports(n: Int): String = when (n) { 1 -> "تبليغ"; 2 -> "تبليغين"; else -> "تبليغات" }

data class PendingGuide(val id: String, val name: String, val city: String, val license: String, val photo: String?, val createdAt: String)

// One post waiting for a decision. `reports` is the lifetime counter on the post (it includes
// reports made before this table existed); `reporters` counts the distinct people in post_reports.
data class ReportItem(
  val id: String, val body: String, val author: String, val kind: String, val city: String,
  val createdAt: String, val reports: Int, val reporters: Int, val state: String,
  val lastReports: List<String>
)

data class DeletionRow(
  val id: String, val installId: String, val touristKey: String, val note: String,
  val status: String, val createdAt: String, val ageDays: Int = -1, val overdue: Boolean = false
)

fun parseDeletions(a: org.json.JSONArray): List<DeletionRow> = (0 until a.length()).map { i ->
  val o = a.getJSONObject(i)
  DeletionRow(
    o.optString("id"), o.optString("install_id"), o.optString("tourist_key"), o.optString("note"),
    o.optString("status", "new"), o.optString("created_at").take(16).replace("T", " "),
    o.optInt("age_days", -1), o.optBoolean("overdue", false)
  )
}

data class PlaceRequestRow(
  val id: String, val name: String, val kind: String, val details: String, val lat: Double, val lon: Double,
  val fromName: String, val status: String, val createdAt: String
)

fun parsePlaceRequests(a: org.json.JSONArray): List<PlaceRequestRow> = (0 until a.length()).map { i ->
  val o = a.getJSONObject(i)
  PlaceRequestRow(
    o.optString("id"), o.optString("name"), o.optString("kind", "other"), o.optString("details"),
    o.optDouble("lat", 0.0), o.optDouble("lon", 0.0), o.optString("from_name"),
    o.optString("status", "new"), o.optString("created_at").take(16).replace("T", " ")
  )
}

data class AdminBookingRow(
  val id: String, val tourist: String, val contact: String, val guide: String, val status: String,
  val start: String, val days: Int, val people: Int, val price: Int, val rating: Int, val createdAt: String
)

fun parseBookings(a: org.json.JSONArray): List<AdminBookingRow> = (0 until a.length()).map { i ->
  val o = a.getJSONObject(i)
  AdminBookingRow(
    o.optString("id"), o.optString("tourist_name"), o.optString("tourist_contact"), o.optString("guide_name"),
    o.optString("status"), o.optString("start_date").take(10), o.optInt("days"), o.optInt("people"),
    o.optInt("agreed_price"), o.optInt("rating"), o.optString("created_at").take(16).replace("T", " ")
  )
}

// Hidden owner screen: reached only by long-pressing the top bar title, then entering the admin key.
// The key is never shipped in the APK and never stored in the repo; the server refuses every call
// without it, so a tourist or a guide who finds this screen sees only "not authorized".
//
// Two tabs. Reports is the queue: every reported post, why it was reported, and two decisions.
// Hiding needs a written reason, because the reason is the only thing that tells a poster why their
// post went away, and because an unexplained hide is indistinguishable from a bug.
@Composable
fun AdminPanel(prefs: Prefs, onClose: () -> Unit) {
  // The key lives only in memory for this screen: nothing is written to the device.
  // Clear any key an older build saved on this phone the first time the screen opens.
  LaunchedEffect(Unit) { prefs.adminKey = "" }
  var key by remember { mutableStateOf("") }
  var entry by remember { mutableStateOf("") }
  var authed by remember { mutableStateOf(false) }
  var tab by remember { mutableStateOf(0) }              // 0 = reports, 1 = guides
  var guides by remember { mutableStateOf<List<PendingGuide>>(emptyList()) }
  var reports by remember { mutableStateOf<List<ReportItem>>(emptyList()) }
  var complaints by remember { mutableStateOf<List<ComplaintItem>>(emptyList()) }
  var bookings by remember { mutableStateOf<List<AdminBookingRow>>(emptyList()) }
  var places by remember { mutableStateOf<List<PlaceRequestRow>>(emptyList()) }
  var deletions by remember { mutableStateOf<List<DeletionRow>>(emptyList()) }
  var msg by remember { mutableStateOf("") }
  var busy by remember { mutableStateOf(false) }
  // The post a decision is being made on, and which decision.
  var deciding by remember { mutableStateOf<Pair<ReportItem, String>?>(null) }
  // Approving a guide asks for the evidence first; the database refuses an approval without it.
  var reviewing by remember { mutableStateOf<PendingGuide?>(null) }
  // The owner's own form: type a real guide in, and it is live when the form is saved.
  var adding by remember { mutableStateOf(false) }
  var evKind by remember { mutableStateOf<String?>(null) }
  var evRef by remember { mutableStateOf("") }
  var reason by remember { mutableStateOf("") }
  val scope = rememberCoroutineScope()
  val okApproved = t("Approved: ", "تم الاعتماد: ")
  val okRejected = t("Rejected: ", "تم الرفض: ")
  val okHidden = t("Hidden: ", "اتشال: ")
  val okKept = t("Kept, reports cleared: ", "اتساب، التقارير اتمسحت: ")
  val fr = remember { FocusRequester() }
  LaunchedEffect(authed) { if (!authed) { kotlinx.coroutines.delay(400); try { fr.requestFocus() } catch (e: Exception) {} } }

  fun parseReports(a: JSONArray): List<ReportItem> = (0 until a.length()).map { i ->
    val o = a.getJSONObject(i)
    val last = o.optJSONArray("last_reports")
    val notes = if (last == null) emptyList() else (0 until last.length()).map { j ->
      val r = last.getJSONObject(j)
      val note = r.optString("note", "")
      r.optString("reason") + (if (note.isBlank()) "" else " · " + note) + " · " + r.optString("at", "").take(10)
    }
    ReportItem(
      o.optString("id"), o.optString("body"), o.optString("author_name"), o.optString("author_kind"),
      o.optString("city"), o.optString("created_at").take(10), o.optInt("reports"), o.optInt("reporters"),
      o.optString("review_state", "visible"), notes
    )
  }

  suspend fun load(k: String) {
    busy = true; msg = ""
    try {
      // Both calls check the key, so a wrong key fails here and nowhere later.
      val g = Api.adminPendingGuides(k)
      guides = (0 until g.length()).map { val o = g.getJSONObject(it)
        PendingGuide(o.optString("id"), o.optString("name"), o.optString("city"), o.optString("license_no"),
          o.optString("photo").ifBlank { null }, o.optString("created_at").take(10)) }
      reports = parseReports(Api.adminReports(k))
      complaints = parseComplaints(Api.adminComplaints(k))
      bookings = parseBookings(Api.adminBookings(k))
      places = parsePlaceRequests(Api.adminPlaceRequests(k))
      deletions = parseDeletions(Api.adminDeletionRequests(k))
      authed = true; key = k
    } catch (e: Exception) {
      authed = false; key = ""; msg = e.message ?: "error"
    }
    busy = false
  }

  suspend fun reload() {
    try {
      reports = parseReports(Api.adminReports(key))
      complaints = parseComplaints(Api.adminComplaints(key))
      bookings = parseBookings(Api.adminBookings(key))
      places = parsePlaceRequests(Api.adminPlaceRequests(key))
      deletions = parseDeletions(Api.adminDeletionRequests(key))
      val g = Api.adminPendingGuides(key)
      guides = (0 until g.length()).map { i -> val o = g.getJSONObject(i)
        PendingGuide(o.optString("id"), o.optString("name"), o.optString("city"), o.optString("license_no"),
          o.optString("photo").ifBlank { null }, o.optString("created_at").take(10)) }
    } catch (e: Exception) { msg = e.message ?: "error" }
  }

  LaunchedEffect(Unit) { if (key.isNotBlank()) load(key) }

  Surface(Modifier.fillMaxSize(), color = Sand) {
    Column(Modifier.fillMaxSize()) {
      Row(Modifier.fillMaxWidth().background(GoldDark).padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
          Text(t("Owner panel", "لوحة المالك"), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
          if (authed) Text(
            t(reports.size.toString() + " reported, " + guides.size + (if (guides.size == 1) " guide waiting" else " guides waiting"),
              arNum(reports.size) + " تبليغ، " + arNum(guides.size) + (if (guides.size == 1) " مرشد مستني" else " مرشدين مستنيين")),
            color = Color(0xFFFFE9A8), fontSize = 13.sp)
        }
        TextButton(onClick = onClose) { Text(t("Close", "إغلاق"), color = Color.White) }
      }
      if (authed) {
        TabRow(selectedTabIndex = tab, containerColor = Color.White, contentColor = GoldDark) {
          Tab(selected = tab == 0, onClick = { tab = 0 }, text = {
            Text(t("Reports (" + reports.size + ")", "التقارير (" + arNum(reports.size) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
          Tab(selected = tab == 1, onClick = { tab = 1 }, text = {
            Text(t("Guides (" + guides.size + ")", "المرشدين (" + arNum(guides.size) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
          Tab(selected = tab == 2, onClick = { tab = 2 }, text = {
            Text(t("Complaints (" + complaints.count { it.status == "new" } + ")",
                   "الشكاوي (" + arNum(complaints.count { it.status == "new" }) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
          Tab(selected = tab == 3, onClick = { tab = 3 }, text = {
            Text(t("Bookings (" + bookings.size + ")", "الحجوزات (" + arNum(bookings.size) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
          Tab(selected = tab == 4, onClick = { tab = 4 }, text = {
            Text(t("Place requests (" + places.count { it.status == "new" } + ")",
                   "طلبات أماكن (" + arNum(places.count { it.status == "new" }) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
          Tab(selected = tab == 5, onClick = { tab = 5 }, text = {
            Text(t("Deletion (" + deletions.count { it.status == "new" } + ")",
                   "حذف بيانات (" + arNum(deletions.count { it.status == "new" }) + ")"), fontSize = 14.sp, fontWeight = FontWeight.Bold) })
        }
      }
      if (busy) LinearProgressIndicator(Modifier.fillMaxWidth(), color = Gold)
      if (msg.isNotBlank()) Text(msg, Modifier.fillMaxWidth().background(Color(0xFFFFE9A8)).padding(10.dp), color = Color(0xFF8B0000), fontSize = 13.sp)
      if (!authed) {
        Column(Modifier.fillMaxSize().padding(24.dp), verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
          Text(t("Owner only", "للمالك فقط"), fontWeight = FontWeight.Bold, fontSize = 20.sp, color = GoldDark)
          Text(t("Enter the admin key to review reports and guides.", "اكتب مفتاح الإدارة لمراجعة التقارير والمرشدين."), fontSize = 14.sp, color = Color.DarkGray, modifier = Modifier.padding(8.dp))
          OutlinedTextField(value = entry, onValueChange = { entry = it }, singleLine = true,
            label = { Text(t("Admin key", "مفتاح الإدارة")) },
            visualTransformation = PasswordVisualTransformation(),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
            modifier = Modifier.fillMaxWidth().padding(top = 8.dp).focusRequester(fr))
          Button(onClick = { scope.launch { load(entry.trim()) } }, enabled = !busy && entry.trim().isNotBlank(),
            modifier = Modifier.fillMaxWidth().padding(top = 14.dp)) { Text(t("Open", "فتح")) }
        }
      } else if (tab == 0) {
        if (reports.isEmpty()) {
          Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("No reported posts. Nothing to review.", "مفيش بوستات مبلغ عنها. مفيش حاجة للمراجعة."), color = Color.Gray) }
        } else {
          LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(reports, key = { it.id }) { p ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
                Column(Modifier.padding(12.dp)) {
                  Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                      Text(p.author + " · " + cityName(p.city), fontWeight = FontWeight.Bold, fontSize = 15.sp)
                      Text(p.kind + " · " + I18n.date(p.createdAt), fontSize = 12.sp, color = Color.Gray)
                    }
                    Box(Modifier.clip(RoundedCornerShape(8.dp)).background(
                      if (p.state == "under_review") Color(0xFFFFE9A8) else Color(0xFFEDEDED)).padding(horizontal = 8.dp, vertical = 4.dp)) {
                      val chipEn = when (p.state) {
                        "under_review" -> "under review"; "hidden" -> "hidden"; else -> "visible"
                      } + " · " + p.reports + (if (p.reports == 1) " report" else " reports")
                      val chipAr = when (p.state) {
                        "under_review" -> "قيد المراجعة"; "hidden" -> "مخفي"; else -> "ظاهر"
                      } + " · " + arNum(p.reports) + " " + arReports(p.reports)
                      Text(t(chipEn, chipAr), fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                    }
                  }
                  Text(p.body, fontSize = 15.sp, modifier = Modifier.padding(top = 8.dp))
                  if (p.reporters > 0) Text(I18n.count(p.reporters, "different person reported it", "different people reported it",
                    "شخص بلّغ عنه", "شخصين بلّغوا عنه", "أشخاص بلّغوا عنه", "شخص بلّغوا عنه"),
                    fontSize = 12.sp, color = Color.DarkGray, modifier = Modifier.padding(top = 4.dp))
                  else Text(t("Reported before the reason field existed, so there are no reasons on file.",
                      "اتبليغ عنه قبل ما يكون فيه خانة سبب، فمفيش أسباب مسجلة."), fontSize = 12.sp, color = Color.Gray, modifier = Modifier.padding(top = 4.dp))
                  if (p.lastReports.isNotEmpty()) {
                    Column(Modifier.fillMaxWidth().background(Color(0xFFFFFBF2)).padding(8.dp).padding(top = 6.dp)) {
                      p.lastReports.forEach { r -> Text("• " + r, fontSize = 12.sp, color = Color.DarkGray) }
                    }
                  }
                  Row(Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Button(onClick = { reason = ""; deciding = p to "hide" },
                      colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF8B0000)),
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Hide", "إخفاء")) }
                    OutlinedButton(onClick = { reason = ""; deciding = p to "keep" },
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Keep", "إبقاء"), color = GoldDark) }
                  }
                }
              }
            }
          }
        }
      } else if (tab == 4) {
        if (places.isEmpty()) {
          Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("No place requests.", "مفيش طلبات أماكن."), color = Color.Gray) }
        } else {
          LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(places, key = { it.id }) { r ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                  Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                      Text(r.name, fontWeight = FontWeight.Bold, fontSize = 16.sp, color = GoldDark)
                      Text(mapCatLabel(r.kind) + (if (r.fromName.isNotBlank()) " · " + r.fromName else "") + " · " + I18n.date(r.createdAt),
                        fontSize = 12.sp, color = Color.DarkGray)
                    }
                    Box(Modifier.clip(RoundedCornerShape(8.dp)).background(
                      when (r.status) { "approved" -> Color(0xFFE8F5E9); "rejected" -> Color(0xFFEDEDED); else -> Color(0xFFFFE9A8) }
                    ).padding(horizontal = 8.dp, vertical = 4.dp)) {
                      Text(t(when (r.status) { "approved" -> "approved"; "rejected" -> "rejected"; else -> "new" },
                             when (r.status) { "approved" -> "معتمد"; "rejected" -> "مرفوض"; else -> "جديد" }),
                        fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                    }
                  }
                  if (r.details.isNotBlank()) Text(r.details, fontSize = 14.sp)
                  if (r.lat != 0.0) MiniMap(r.lat, r.lon, 140)
                  Row(Modifier.fillMaxWidth().padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (r.status != "approved") Button(
                      onClick = { scope.launch { busy = true; msg = try { Api.adminDecidePlace(key, r.id, "approved"); places = parsePlaceRequests(Api.adminPlaceRequests(key)); I18n.tr("Added to the map: ", "اتضاف للخريطة: ") + r.name } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                      colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF1B7F3B)),
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Approve and add", "اعتماد وإضافة")) }
                    if (r.status != "rejected") OutlinedButton(
                      onClick = { scope.launch { busy = true; msg = try { Api.adminDecidePlace(key, r.id, "rejected"); places = parsePlaceRequests(Api.adminPlaceRequests(key)); I18n.tr("Rejected, kept on file.", "اترفض، واتسجل.") } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Reject", "رفض"), color = Color(0xFF8B0000)) }
                  }
                }
              }
            }
          }
        }
      } else if (tab == 5) {
        if (deletions.isEmpty()) {
          Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("No deletion requests.", "مفيش طلبات حذف بيانات."), color = Color.Gray) }
        } else {
          LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            item {
              Text(t("The button really deletes: that install's bookings, complaints, place requests and consent record.",
                     "الزرار بيمسح فعلًا: حجوزات وشكاوى وطلبات أماكن وسجل الموافقة بتاع التثبيت ده."),
                fontSize = 12.sp, color = Color(0xFF8B0000))
            }
            items(deletions, key = { it.id }) { r ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                  Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                      Text(t("Install ", "التثبيت ") + r.installId.take(12), fontWeight = FontWeight.Bold, fontSize = 14.sp, color = GoldDark)
                      Text(I18n.date(r.createdAt), fontSize = 12.sp, color = Color.DarkGray)
                      if (r.overdue) Text(
                        t("Overdue by ", "متأخر بقاله ") + arNum(r.ageDays.coerceAtLeast(0)) + t(" days", " يوم"),
                        fontSize = 12.sp, color = Color(0xFF8B0000), fontWeight = FontWeight.Bold)
                    }
                    Box(Modifier.clip(RoundedCornerShape(8.dp)).background(if (r.status == "done") Color(0xFFE8F5E9) else Color(0xFFFFE9A8)).padding(horizontal = 8.dp, vertical = 4.dp)) {
                      Text(t(if (r.status == "done") "deleted" else "new", if (r.status == "done") "اتمسح" else "جديد"),
                        fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                    }
                  }
                  if (r.note.isNotBlank()) Text(r.note, fontSize = 14.sp)
                  if (r.status != "done") Button(
                    onClick = {
                      scope.launch {
                        busy = true
                        msg = try {
                          val r2 = org.json.JSONObject(Api.adminPurgeInstall(key, r.id))
                          deletions = parseDeletions(Api.adminDeletionRequests(key))
                          I18n.tr("Deleted. Bookings ", "اتمسح. حجوزات ") + r2.optInt("bookings") + " · " + I18n.tr("complaints ", "شكاوى ") + r2.optInt("complaints") + " · " + I18n.tr("consents ", "موافقات ") + r2.optInt("consents")
                        } catch (e: Exception) { e.message ?: "error" }
                        busy = false
                      }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF8B0000)),
                    modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp))
                  ) { Text(t("Delete their data", "امسح بياناته")) }
                }
              }
            }
          }
        }
      } else if (tab == 2) {
        if (complaints.isEmpty()) {
          Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("No complaints. Nothing to answer.", "مفيش شكاوي. مفيش حاجة للرد."), color = Color.Gray) }
        } else {
          LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(complaints, key = { it.id }) { c ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
                Column(Modifier.padding(12.dp)) {
                  Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                      Text(complaintKindLabel(c.kind), fontWeight = FontWeight.Bold, fontSize = 16.sp, color = GoldDark)
                      Text(t("From a ", "من ") + (if (c.fromKind == "guide") t("guide", "مرشد") else t("tourist", "سايح"))
                        + (if (c.fromName.isNotBlank()) " · " + c.fromName else "")
                        + (if (c.guideName.isNotBlank()) " · " + t("about ", "عن ") + c.guideName else ""),
                        fontSize = 12.sp, color = Color.DarkGray)
                      Text(I18n.date(c.createdAt), fontSize = 12.sp, color = Color.Gray)
                    }
                    Box(Modifier.clip(RoundedCornerShape(8.dp)).background(
                      when (c.status) { "new" -> Color(0xFFFFE9A8); "resolved" -> Color(0xFFE8F5E9); else -> Color(0xFFEDEDED) }
                    ).padding(horizontal = 8.dp, vertical = 4.dp)) {
                      Text(complaintStatusLabel(c.status), fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                    }
                  }
                  Text(c.body, fontSize = 15.sp, modifier = Modifier.padding(top = 8.dp))
                  Row(Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (c.status == "new") OutlinedButton(
                      onClick = { scope.launch { busy = true; msg = try { Api.adminSetComplaintStatus(key, c.id, "read"); complaints = parseComplaints(Api.adminComplaints(key)); I18n.tr("Marked read.", "اتعلمت مقروءة.") } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Read", "اتقرت"), color = GoldDark) }
                    if (c.status != "resolved") Button(
                      onClick = { scope.launch { busy = true; msg = try { Api.adminSetComplaintStatus(key, c.id, "resolved"); complaints = parseComplaints(Api.adminComplaints(key)); I18n.tr("Marked resolved.", "اتعلمت اتحلت.") } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                      colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF1B7F3B)),
                      modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Resolved", "اتحلت")) }
                  }
                }
              }
            }
          }
        }
      } else if (tab == 3) {
        if (bookings.isEmpty()) {
          Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("No bookings yet.", "مفيش حجوزات لسه."), color = Color.Gray) }
        } else {
          LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items(bookings, key = { it.id }) { b ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(1.dp)) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                  Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                    Text(b.tourist + (if (b.guide.isNotBlank()) " → " + b.guide else " → " + t("any guide", "أي مرشد")), fontWeight = FontWeight.Bold, fontSize = 15.sp)
                    Text(b.status, fontSize = 12.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                  }
                  Text(b.contact + " · " + I18n.date(b.start) + " · " + I18n.count(b.days, "day", "days", "يوم", "يومين", "أيام", "يوم")
                    + (if (b.price > 0) " · " + I18n.money(b.price) + " " + t("EGP", "جنيه") else ""), fontSize = 13.sp, color = Color.DarkGray)
                  Text(t("Created ", "اتعمل ") + I18n.date(b.createdAt) + (if (b.rating > 0) " · " + t("rated ", "اتقيّم ") + I18n.num(b.rating) + "/5" else ""), fontSize = 12.sp, color = Color.Gray)
                }
              }
            }
          }
        }
      } else if (guides.isEmpty()) {
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
          Text(t("Nothing waiting. Every guide has been reviewed.", "مفيش حد مستني. كل المرشدين اتراجعوا."), color = Color.Gray)
          Button(onClick = { adding = true }, modifier = Modifier.padding(top = 16.dp).height(48.dp)) {
            Text(t("Add a guide", "أضف مرشد"))
          }
        }
      } else if (tab == 1) {
        Column(Modifier.fillMaxSize()) {
        Button(onClick = { adding = true }, modifier = Modifier.fillMaxWidth().padding(12.dp, 10.dp, 12.dp, 0.dp).height(46.dp)) {
          Text(t("Add a guide", "أضف مرشد"))
        }
        LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
          items(guides, key = { it.id }) { p ->
            Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
              Column(Modifier.padding(12.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                  Avatar(p.photo, p.name, 56)
                  Column(Modifier.weight(1f)) {
                    Text(p.name, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                    Text(cityName(p.city), fontSize = 14.sp, color = Color.DarkGray)
                    Text(t("License", "الرخصة") + ": " + p.license, fontSize = 14.sp, color = GoldDark, fontWeight = FontWeight.Bold)
                    // The date reads the way the language writes dates: ٥ ديسمبر ٢٠٢٦ in Arabic, not an ISO
                    // string with Latin digits inside an Arabic panel.
                    Text(t("Applied", "اتقدم") + " " + I18n.date(p.createdAt), fontSize = 12.sp, color = Color.Gray)
                  }
                }
                Row(Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                  Button(onClick = { evKind = null; evRef = ""; reviewing = p },
                    modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Approve", "اعتماد")) }
                  OutlinedButton(onClick = { scope.launch { busy = true; msg = try { Api.adminSetGuideStatus(key, p.id, "rejected"); guides = guides.filter { it.id != p.id }; okRejected + p.name } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                    modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Reject", "رفض"), color = Color(0xFF8B0000)) }
                }
              }
            }
          }
        }
        }
      }
    }
  }

  if (adding) {
    OwnerAddGuide(key, onClose = { adding = false }) { msg = okApproved + it; adding = false; scope.launch { reload() } }
  }

  // The decision sheet. The reason is required by the server too, so an empty one cannot slip through.
  val d = deciding
  if (d != null) {
    val isHide = d.second == "hide"
    AlertDialog(
      onDismissRequest = { deciding = null },
      title = { Text(if (isHide) t("Hide this post", "إخفاء المنشور") else t("Keep this post", "إبقاء المنشور"), fontWeight = FontWeight.Bold, color = GoldDark) },
      text = {
        Column {
          Text(if (isHide) t("It leaves the feed for everyone. The reason is saved with the decision.",
              "هيختفي من الصفحة للكل. السبب بيتسجل مع القرار.")
            else t("It stays visible and its reports are cleared. The reason is saved with the decision.",
              "هيفضل ظاهر والتقارير بتتمسح. السبب بيتسجل مع القرار."), fontSize = 14.sp)
          OutlinedTextField(value = reason, onValueChange = { reason = it }, singleLine = false,
            label = { Text(t("Reason (required)", "السبب (مطلوب)")) },
            modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
        }
      },
      confirmButton = {
        Button(enabled = reason.trim().length >= 3 && !busy,
          colors = ButtonDefaults.buttonColors(containerColor = if (isHide) Color(0xFF8B0000) else GoldDark),
          onClick = {
            val target = d.first; val action = d.second; val why = reason.trim()
            deciding = null
            scope.launch {
              busy = true
              msg = try {
                Api.adminModerate(key, target.id, action, why)
                (if (action == "hide") okHidden else okKept) + target.author
              } catch (e: Exception) { e.message ?: "error" }
              busy = false
              reload()
            }
          }) { Text(if (isHide) t("Hide", "إخفاء") else t("Keep", "إبقاء")) }
      },
      dismissButton = { TextButton(onClick = { deciding = null }) { Text(t("Cancel", "إلغاء")) } }
    )
  }

  // The evidence sheet for an approval: what was looked at, and where it is.
  val rv = reviewing
  if (rv != null) {
    AlertDialog(
      onDismissRequest = { reviewing = null },
      title = { Text(t("Approve this guide", "اعتماد المرشد"), fontWeight = FontWeight.Bold, color = GoldDark) },
      text = {
        Column {
          Text(t("Approving records what you checked. Without evidence the server refuses the approval.",
                 "الاعتماد بيسجل أنت راجعت إيه. من غير دليل السيرفر بيرفض الاعتماد."), fontSize = 14.sp)
          Text(rv.name + " · " + cityName(rv.city) + " · " + t("licence ", "رخصة ") + rv.license,
            fontSize = 13.sp, color = GoldDark, fontWeight = FontWeight.Bold, modifier = Modifier.padding(top = 8.dp))
          Row(Modifier.fillMaxWidth().padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("registry" to t("Registry", "السجل"), "licence_photo" to t("Licence photo", "صورة الرخصة")).forEach { (k, label) ->
              FilterChip(selected = evKind == k, onClick = { evKind = k }, label = { Text(label, fontSize = 13.sp) })
            }
          }
          OutlinedTextField(value = evRef, onValueChange = { evRef = it }, singleLine = false,
            label = { Text(t("What did you see, and where", "شوفت إيه، وفين")) },
            modifier = Modifier.fillMaxWidth().padding(top = 10.dp))
        }
      },
      confirmButton = {
        Button(enabled = evKind != null && evRef.trim().length >= 3 && !busy,
          colors = ButtonDefaults.buttonColors(containerColor = GoldDark),
          onClick = {
            val target = rv; val kind = evKind!!; val ref = evRef.trim()
            reviewing = null
            scope.launch {
              busy = true
              msg = try {
                Api.adminReviewGuide(key, target.id, "approved", kind, ref)
                guides = guides.filter { it.id != target.id }
                okApproved + target.name
              } catch (e: Exception) { e.message ?: "error" }
              busy = false
              reload()
            }
          }) { Text(t("Approve", "اعتماد")) }
      },
      dismissButton = { TextButton(onClick = { reviewing = null }) { Text(t("Cancel", "إلغاء")) } }
    )
  }
}

// The owner's one-screen path from a real guide to a live card: every field a tourist sees, plus the
// evidence the approval is recorded against. Nothing here is invented by the app; the owner types the
// guide's own name, licence and phone, and the row goes live as approved with that evidence attached.
@Composable
fun OwnerAddGuide(adminKey: String, onClose: () -> Unit, onAdded: (String) -> Unit) {
  val ctx = LocalContext.current
  var name by remember { mutableStateOf("") }
  var city by remember { mutableStateOf(CITIES[0]) }
  var langs by remember { mutableStateOf("") }
  var price by remember { mutableStateOf("") }
  var license by remember { mutableStateOf("") }
  var phone by remember { mutableStateOf("") }
  var bio by remember { mutableStateOf("") }
  var photo by remember { mutableStateOf<String?>(null) }
  var showCity by remember { mutableStateOf(false) }
  var showLangs by remember { mutableStateOf(false) }
  var showPrice by remember { mutableStateOf(false) }
  var evKind by remember { mutableStateOf<String?>(null) }
  var evRef by remember { mutableStateOf("") }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  val scope = rememberCoroutineScope()
  val keyLabel = t("guide key: ", "مفتاح المرشد: ")
  val pick = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
    if (uri != null) try { ctx.contentResolver.openInputStream(uri)?.use { photo = encodePhoto(it.readBytes()) } } catch (e: Exception) { err = e.message }
  }
  Surface(Modifier.fillMaxSize(), color = Sand) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
      Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(t("Add a guide", "أضف مرشد"), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = GoldDark, modifier = Modifier.weight(1f))
        TextButton(onClick = onClose) { Text(t("Cancel", "إلغاء")) }
      }
      Text(t("Fill in the guide's own details. Saving puts the card live as approved, with the evidence below recorded against it.",
             "اكتب بيانات المرشد نفسه. الحفظ بينشر الكارت معتمد، والدليل اللي تحت بيتسجل مع الاعتماد."), fontSize = 13.sp, color = Color.DarkGray)
      Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Avatar(photo, name.ifBlank { "?" }, 72)
        OutlinedButton(onClick = { pick.launch("image/*") }) { Text(if (photo == null) t("Add photo", "ضيف صورة") else t("Change photo", "غيّر الصورة")) }
      }
      OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text(t("Full name", "الاسم بالكامل")) }, singleLine = true)
      OutlinedTextField(phone, { phone = it }, Modifier.fillMaxWidth(), label = { Text(t("WhatsApp / phone", "واتساب / تليفون")) }, singleLine = true)
      OutlinedTextField(license, { license = it }, Modifier.fillMaxWidth(), label = { Text(t("Tourist guide license number", "رقم رخصة المرشد السياحي")) }, singleLine = true)
      PickerField(t("City", "المدينة"), cityName(city), { showCity = true })
      if (showCity) CityPickerDialog(t("City", "المدينة"), city, { city = it; showCity = false }, { showCity = false })
      LangChips(t("Languages the guide speaks", "اللغات اللي المرشد بيتكلمها"),
        langs.split(",").map { it.trim() }.filter { it.isNotBlank() },
        onToggle = { code ->
          val cur = langs.split(",").map { it.trim() }.filter { it.isNotBlank() }.toMutableList()
          val hit = cur.firstOrNull { it.equals(code, true) }
          if (hit != null) cur.remove(hit) else cur.add(code)
          langs = cur.joinToString(", ")
        })
      OutlinedTextField(price, { price = digitsOnly(it) }, Modifier.fillMaxWidth(),
        label = { Text(t("Price per day (EGP)", "السعر في اليوم (جنيه)")) },
        keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(keyboardType = androidx.compose.ui.text.input.KeyboardType.Number),
        singleLine = true)
      OutlinedTextField(bio, { bio = it }, Modifier.fillMaxWidth(), label = { Text(t("About the guide and the places they cover", "نبذة عن المرشد والأماكن اللي بيغطيها")) }, minLines = 3)
      Text(t("What you checked", "أنت راجعت إيه"), fontWeight = FontWeight.Bold, fontSize = 15.sp, color = GoldDark, modifier = Modifier.padding(top = 6.dp))
      Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        listOf("registry" to t("Registry", "السجل"), "licence_photo" to t("Licence photo", "صورة الرخصة")).forEach { (k, label) ->
          FilterChip(selected = evKind == k, onClick = { evKind = k }, label = { Text(label, fontSize = 13.sp) })
        }
      }
      OutlinedTextField(evRef, { evRef = it }, Modifier.fillMaxWidth(), minLines = 2,
        label = { Text(t("What did you see, and where", "شوفت إيه، وفين")) })
      err?.let { Text(it, color = Color.Red) }
      Button(
        enabled = !busy && name.trim().length >= 2 && phone.trim().length >= 7 && license.trim().length >= 3 &&
          (price.toIntOrNull() ?: 0) >= 100 && evKind != null && evRef.trim().length >= 3,
        modifier = Modifier.fillMaxWidth().height(52.dp),
        onClick = {
          busy = true; err = null
          scope.launch {
            try {
              val r = Api.adminAddGuide(adminKey, name.trim(), city, bio.trim(), langs.trim(), price.toInt(), license.trim(), phone.trim(), photo, evKind!!, evRef.trim())
              val o = JSONObject(r)
              val gk = o.optString("guide_key")
              onAdded(name.trim() + (if (gk.isBlank()) "" else " · " + keyLabel + gk))
            } catch (e: Exception) { err = e.message ?: "error" }
            busy = false
          }
        }) { Text(if (busy) "..." else t("Save and publish", "احفظ وانشر"), fontSize = 17.sp) }
      // The bottom bar floats over this screen, so the last field and the save button need room to
      // scroll clear of it. Without this the bio field sits under the bar and cannot be reached.
      Spacer(Modifier.height(120.dp))
    }
  }
}
