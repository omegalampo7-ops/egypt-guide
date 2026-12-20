/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONArray

data class ComplaintItem(
  val id: String, val kind: String, val body: String, val fromKind: String,
  val fromName: String, val status: String, val createdAt: String, val guideName: String
)

@Composable
fun complaintKindLabel(kind: String): String = when (kind) {
  "guide" -> t("About a guide", "عن مرشد")
  "tourist" -> t("About a tourist", "عن سايح")
  "app" -> t("A problem in the app", "مشكلة في التطبيق")
  "content" -> t("Offensive content", "محتوى مسيء")
  else -> t("Something else", "حاجة تانية")
}

@Composable
fun complaintStatusLabel(status: String): String = when (status) {
  "read" -> t("Read", "اتقرت")
  "resolved" -> t("Resolved", "اتحلت")
  else -> t("New", "جديدة")
}

/**
 * A complaint from inside the app. A tourist sends it about a guide, a guide sends it about a tourist
 * or about the app itself. Nothing here is shown to the public and nothing is shown to the guide the
 * complaint is about: the row lands in the owner's panel only, and the database refuses to hand it to
 * anyone who does not hold the admin key.
 */
@Composable
fun ComplaintScreen(prefs: Prefs, fromKind: String, aboutGuide: String?, onClose: () -> Unit) {
  var kind by remember { mutableStateOf(if (fromKind == "guide") "tourist" else "guide") }
  var body by remember { mutableStateOf("") }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  var sent by remember { mutableStateOf(false) }
  val scope = rememberCoroutineScope()
  val key = if (fromKind == "guide") prefs.guideKey else prefs.touristKey
  val who = if (fromKind == "guide") prefs.guideId else prefs.touristName.ifBlank { "" }
  val tooShort = t("Write a few more words so we can act on it.", "اكتب كلام أكتر عشان نقدر نعمل حاجة.")
  val kinds = if (fromKind == "guide") listOf("tourist", "app", "content", "other") else listOf("guide", "app", "content", "other")

  Column(Modifier.fillMaxSize().background(Sand).verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
      Text(t("Complaint", "شكوى"), fontSize = 22.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      TextButton(onClick = onClose) { Text(t("Close", "إغلاق"), color = GoldDark) }
    }
    Text(t("It goes to the app owner only. The other side never sees it, and it is not public.",
      "بتوصل لصاحب التطبيق بس. الطرف التاني مش هيشوفها، ومش بتظهر للعامة."), fontSize = 14.sp, color = Color.DarkGray)
    if (sent) {
      Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFFE8F5E9))) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
          Text(t("Sent. We read it.", "اتبعتت. هنقراها."), fontWeight = FontWeight.Bold, fontSize = 17.sp, color = Color(0xFF1B7F3B))
          Text(t("You can keep using the app. If we need more, we will ask you here.",
            "تقدر تكمل استخدام التطبيق. لو احتجنا حاجة تانية هنطلبها منك هنا."), fontSize = 14.sp)
          Button(onClick = onClose) { Text(t("Done", "تمام")) }
        }
      }
    } else {
      Text(t("What is it about?", "الشكوى عن إيه؟"), fontWeight = FontWeight.Bold, fontSize = 15.sp)
      Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        kinds.forEach { k ->
          FilterChip(selected = kind == k, onClick = { kind = k }, label = { Text(complaintKindLabel(k)) })
        }
      }
      OutlinedTextField(body, { body = it }, Modifier.fillMaxWidth().heightIn(min = 140.dp),
        label = { Text(t("Write what happened", "اكتب اللي حصل")) }, minLines = 5)
      Text(t(body.length.toString() + " / 2000", I18n.num(body.length) + " / ٢٠٠٠"), fontSize = 12.sp, color = Color.Gray)
      err?.let { Text(it, color = Color(0xFFB00020), fontSize = 13.sp) }
      Button(onClick = {
        busy = true; err = null
        scope.launch {
          try {
            Api.createComplaint(kind, body.trim(), fromKind, who, key, aboutGuide)
            sent = true
          } catch (e: Exception) { err = e.message }
          busy = false
        }
      }, enabled = !busy && body.trim().length >= 10,
        modifier = Modifier.fillMaxWidth().height(52.dp)) {
        Text(if (busy) "..." else t("Send complaint", "ابعت الشكوى"), fontSize = 17.sp)
      }
      if (body.isNotBlank() && body.trim().length < 10) Text(tooShort, fontSize = 12.sp, color = Color(0xFFB00020))
    }
    Spacer(Modifier.height(20.dp))
  }
}

fun parseComplaints(a: JSONArray): List<ComplaintItem> = (0 until a.length()).map { i ->
  val o = a.getJSONObject(i)
  ComplaintItem(
    o.optString("id"), o.optString("kind"), o.optString("body"), o.optString("from_kind"),
    o.optString("from_name"), o.optString("status", "new"), o.optString("created_at").take(16).replace("T", " "),
    o.optString("guide_name")
  )
}
