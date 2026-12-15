/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

/**
 * The deletion path. It asks; it does not delete. The owner sees the request in the panel and is the
 * one who runs the delete, because that is a step nobody should take silently.
 */
@Composable
fun DeleteDataScreen(prefs: Prefs, onClose: () -> Unit) {
  val scope = rememberCoroutineScope()
  var note by remember { mutableStateOf("") }
  var lostContact by remember { mutableStateOf("") }
  var lostSent by remember { mutableStateOf(false) }
  var sent by remember { mutableStateOf(false) }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf("") }

  Column(Modifier.fillMaxSize().background(Sand).padding(18.dp)) {
    Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
      Text(t("Delete my data", "حذف بياناتي"), fontSize = 22.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      if (sent) {
        // No date here. Nothing in the system deletes a request on a schedule: the owner reads the
        // request and runs the delete, so a promised number of days would be a promise nothing keeps.
        Text(t("We have your request. We carry it out, and then the things listed above are deleted.",
               "تم استلام طلبك. بننفّذه، وبعدها بيتمسح اللي مكتوب فوق."),
          fontSize = 15.sp, color = Color(0xFF1B7F3B), fontWeight = FontWeight.Bold)
      } else {
        Text(t("When you send this, we delete what is held for this phone: the bookings you made, the complaints you sent, your place requests and your consent record.",
               "لما تبعت الطلب ده، بنمسح اللي محفوظ عن التليفون ده: الحجوزات اللي عملتها، الشكاوى اللي بعتّها، طلبات الأماكن، وسجل موافقتك على الشروط."),
          fontSize = 14.sp)
        if (prefs.guideId.isNotBlank() && prefs.guideKey.isNotBlank()) {
          Text(t("You are registered as a guide, so your guide profile goes too: the profile itself, every booking made with you and the ratings and reviews written about you, and your community posts.",
                 "إنت مسجل كمرشد، فملف المرشد بيتمسح كمان: الملف نفسه، وكل حجز اتعمل معاك والتقييمات والمراجعات المكتوبة عنك، ومنشوراتك في المجتمع."),
            fontSize = 14.sp)
        }
        Text(t("The request goes to the app owner, who replies at the email below.",
               "الطلب بيوصل لصاحب التطبيق، وبيرد عليك على الإيميل اللي تحت."), fontSize = 14.sp)
        OutlinedTextField(value = note, onValueChange = { note = it },
          label = { Text(t("Anything to add? (optional)", "حاجة تحب تضيفها؟ (اختياري)")) },
          modifier = Modifier.fillMaxWidth(), maxLines = 4)
        if (prefs.guideId.isBlank()) {
          Text(t("Lost your guide profile? A guide who reinstalled the app has no way back in. Write the phone or the licence number you registered with and send a deletion request; the owner checks it before anything is deleted.",
                 "ضيّعت ملف المرشد؟ المرشد اللي مسح التطبيق أو غيّر تليفونه مش قادر يدخل تاني. اكتب رقم التليفون أو رقم الرخصة اللي سجّلت بيهم، وابعت طلب حذف، وصاحب التطبيق بيتأكد منه قبل أي مسح."),
            fontSize = 14.sp)
          OutlinedTextField(value = lostContact, onValueChange = { lostContact = it },
            label = { Text(t("Phone or licence number", "رقم التليفون أو رقم الرخصة")) },
            modifier = Modifier.fillMaxWidth())
          TextButton(
            onClick = {
              busy = true; err = ""
              scope.launch {
                try {
                  Api.createGuideDeletionRequestByContact(prefs.installId, lostContact, prefs.touristKey, note.trim())
                  lostSent = true
                } catch (e: Exception) {
                  err = e.message ?: I18n.tr("Could not send. Try again.", "مش عارف يتبعت. جرب تاني.")
                }
                busy = false
              }
            },
            enabled = !busy && lostContact.trim().length >= 5
          ) {
            Text(if (lostSent) t("Request sent", "الطلب اتبعت")
                 else t("Send the request without the profile", "ابعت الطلب من غير ملف"),
              color = GoldDark, fontWeight = FontWeight.Bold)
          }
        }
        if (err.isNotBlank()) Text(err, color = Color(0xFFB00020), fontSize = 13.sp)
        Button(
          onClick = {
            busy = true; err = ""
            scope.launch {
              try {
                if (prefs.guideId.isNotBlank() && prefs.guideKey.isNotBlank())
                  Api.createGuideDeletionRequest(prefs.installId, prefs.guideId, prefs.guideKey, prefs.touristKey, note.trim())
                else Api.createDeletionRequest(prefs.installId, prefs.touristKey, note.trim())
                sent = true
              }
              catch (e: Exception) { err = e.message ?: I18n.tr("Could not send. Try again.", "مش عارف يتبعت. جرب تاني.") }
              busy = false
            }
          },
          enabled = !busy,
          colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF8B0000)),
          modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
        ) { Text(t("Send the deletion request", "ابعت طلب الحذف"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White) }
      }
      Spacer(Modifier.height(6.dp))
      Text(TERMS_SUPPORT_EMAIL, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    }
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
      TextButton(onClick = onClose, modifier = Modifier.fillMaxWidth()) { Text(t("Back", "رجوع"), color = GoldDark) }
    }
  }
}
