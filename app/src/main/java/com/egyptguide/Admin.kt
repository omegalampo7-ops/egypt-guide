package com.egyptguide

import androidx.compose.foundation.background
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

// Arabic-Indic digits: a number inside an Arabic sentence should look Arabic.
private fun arNum(n: Int): String = n.toString().map { if (it in '0'..'9') "٠١٢٣٤٥٦٧٨٩"[it - '0'] else it }.joinToString("")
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

// Hidden owner screen: reached only by long-pressing the top bar title, then entering the admin key.
// The key is never shipped in the APK and never stored in the repo; the server refuses every call
// without it, so a tourist or a guide who finds this screen sees only "not authorized".
//
// Two tabs. Reports is the queue: every reported post, why it was reported, and two decisions.
// Hiding needs a written reason, because the reason is the only thing that tells a poster why their
// post went away, and because an unexplained hide is indistinguishable from a bug.
@Composable
fun AdminPanel(prefs: Prefs, onClose: () -> Unit) {
  var key by remember { mutableStateOf(prefs.adminKey) }
  var entry by remember { mutableStateOf("") }
  var authed by remember { mutableStateOf(false) }
  var tab by remember { mutableStateOf(0) }              // 0 = reports, 1 = guides
  var guides by remember { mutableStateOf<List<PendingGuide>>(emptyList()) }
  var reports by remember { mutableStateOf<List<ReportItem>>(emptyList()) }
  var msg by remember { mutableStateOf("") }
  var busy by remember { mutableStateOf(false) }
  // The post a decision is being made on, and which decision.
  var deciding by remember { mutableStateOf<Pair<ReportItem, String>?>(null) }
  // Approving a guide asks for the evidence first; the database refuses an approval without it.
  var reviewing by remember { mutableStateOf<PendingGuide?>(null) }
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
      authed = true; key = k; prefs.adminKey = k
    } catch (e: Exception) {
      authed = false; prefs.adminKey = ""; msg = e.message ?: "error"
    }
    busy = false
  }

  suspend fun reload() {
    try {
      reports = parseReports(Api.adminReports(key))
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
                      Text(p.kind + " · " + p.createdAt, fontSize = 12.sp, color = Color.Gray)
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
                  if (p.reporters > 0) Text(p.reporters.toString() + " " + t("different people reported it", "أشخاص مختلفين بلغوا عنه"),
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
      } else if (guides.isEmpty()) {
        Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("Nothing waiting. Every guide has been reviewed.", "مفيش حد مستني. كل المرشدين اتراجعوا."), color = Color.Gray) }
      } else {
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
                    Text(t("Applied", "اتقدم") + " " + p.createdAt, fontSize = 12.sp, color = Color.Gray)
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
