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
import org.json.JSONObject

data class PendingGuide(val id: String, val name: String, val city: String, val license: String, val photo: String?, val createdAt: String)

// Hidden owner screen: reached only by long-pressing the top bar title, then entering the admin key.
// The key is never shipped in the APK and never stored in the repo; the server refuses every call
// without it, so a tourist or a guide who finds this screen sees only "not authorized".
@Composable
fun AdminPanel(prefs: Prefs, onClose: () -> Unit) {
  var key by remember { mutableStateOf(prefs.adminKey) }
  var entry by remember { mutableStateOf("") }
  var authed by remember { mutableStateOf(false) }
  var items by remember { mutableStateOf<List<PendingGuide>>(emptyList()) }
  var msg by remember { mutableStateOf("") }
  var busy by remember { mutableStateOf(false) }
  val scope = rememberCoroutineScope()
  val okApproved = t("Approved: ", "تم الاعتماد: ")
  val okRejected = t("Rejected: ", "تم الرفض: ")
  val fr = remember { FocusRequester() }
  LaunchedEffect(authed) { if (!authed) { kotlinx.coroutines.delay(400); try { fr.requestFocus() } catch (e: Exception) {} } }

  suspend fun load(k: String) {
    busy = true; msg = ""
    try {
      val a = Api.adminPendingGuides(k)
      items = (0 until a.length()).map { val o = a.getJSONObject(it)
        PendingGuide(o.optString("id"), o.optString("name"), o.optString("city"), o.optString("license_no"),
          o.optString("photo").ifBlank { null }, o.optString("created_at").take(10)) }
      authed = true; key = k; prefs.adminKey = k
    } catch (e: Exception) {
      authed = false; prefs.adminKey = ""; msg = e.message ?: "error"
    }
    busy = false
  }

  LaunchedEffect(Unit) { if (key.isNotBlank()) load(key) }

  Surface(Modifier.fillMaxSize(), color = Sand) {
    Column(Modifier.fillMaxSize()) {
      Row(Modifier.fillMaxWidth().background(GoldDark).padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
          Text(t("Pending guides", "مرشدين مستنيين المراجعة"), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 18.sp)
          if (authed) Text("${items.size} " + t("waiting", "مستني"), color = Color(0xFFFFE9A8), fontSize = 13.sp)
        }
        TextButton(onClick = onClose) { Text(t("Close", "إغلاق"), color = Color.White) }
      }
      if (busy) LinearProgressIndicator(Modifier.fillMaxWidth(), color = Gold)
      if (msg.isNotBlank()) Text(msg, Modifier.fillMaxWidth().background(Color(0xFFFFE9A8)).padding(10.dp), color = Color(0xFF8B0000), fontSize = 13.sp)
      if (!authed) {
        Column(Modifier.fillMaxSize().padding(24.dp), verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
          Text(t("Owner only", "للمالك فقط"), fontWeight = FontWeight.Bold, fontSize = 20.sp, color = GoldDark)
          Text(t("Enter the admin key to review guides waiting for approval.", "اكتب مفتاح الإدارة لمراجعة المرشدين المستنيين."), fontSize = 14.sp, color = Color.DarkGray, modifier = Modifier.padding(8.dp))
          OutlinedTextField(value = entry, onValueChange = { entry = it }, singleLine = true,
            label = { Text(t("Admin key", "مفتاح الإدارة")) },
            visualTransformation = PasswordVisualTransformation(),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
            modifier = Modifier.fillMaxWidth().padding(top = 8.dp).focusRequester(fr))
          Button(onClick = { scope.launch { load(entry.trim()) } }, enabled = !busy && entry.trim().isNotBlank(),
            modifier = Modifier.fillMaxWidth().padding(top = 14.dp)) { Text(t("Open", "فتح")) }
        }
      } else if (items.isEmpty()) {
        Box(Modifier.fillMaxSize(), Alignment.Center) { Text(t("Nothing waiting. Every guide has been reviewed.", "مفيش حد مستني. كل المرشدين اتراجعوا."), color = Color.Gray) }
      } else {
        LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
          items(items, key = { it.id }) { p ->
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
                  Button(onClick = { scope.launch { busy = true; msg = try { Api.adminSetGuideStatus(key, p.id, "approved"); items = items.filter { it.id != p.id }; okApproved + p.name } catch (e: Exception) { e.message ?: "error" }; busy = false } },
                    modifier = Modifier.weight(1f).clip(RoundedCornerShape(10.dp))) { Text(t("Approve", "اعتماد")) }
                  OutlinedButton(onClick = { scope.launch { busy = true; msg = try { Api.adminSetGuideStatus(key, p.id, "rejected"); items = items.filter { it.id != p.id }; okRejected + p.name } catch (e: Exception) { e.message ?: "error" }; busy = false } },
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
