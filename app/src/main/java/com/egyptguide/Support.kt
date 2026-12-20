/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** The app's own address. No personal phone number goes in this app, and support is email only. */
const val SUPPORT_EMAIL = "omegaemrat@gmail.com"

/**
 * One card, on the first screen, under the channel card: the two things a person needs when something
 * is wrong, without hunting through a menu. «ابعت شكوى» opens the complaint form; «خدمة العملاء» opens
 * the mail app with the app's own address already in it.
 */
@Composable
fun HelpCard(onComplaint: () -> Unit, onDelete: () -> Unit = {}) {
  val ctx = LocalContext.current
  // The documents themselves, not a web page: the same text the gate shows, in the app's language.
  var docTitle by remember { mutableStateOf("") }
  var docBody by remember { mutableStateOf("") }
  // Read here, in the composition: an onClick lambda is not a composable context, so t() cannot be
  // called inside it.
  val termsLabel = t("Terms of Use", "شروط الاستخدام")
  val privacyLabel = t("Privacy Policy", "سياسة الخصوصية")
  if (docBody.isNotBlank()) {
    DocScreen(docBody, docTitle, t("Back", "رجوع"), onClose = { docBody = ""; docTitle = "" })
    return
  }
  Card(Modifier.fillMaxWidth().padding(12.dp, 0.dp),
    colors = CardDefaults.cardColors(containerColor = Color(0xFFFFFBF2)), elevation = CardDefaults.cardElevation(0.dp)) {
    Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
      Text(t("Need help?", "محتاج مساعدة؟"), fontWeight = FontWeight.Bold, fontSize = 16.sp, color = GoldDark)
      Text(t("Tell us what went wrong. It reaches the app owner only.",
             "قوللنا إيه اللي حصل. بتوصل لصاحب التطبيق بس."), fontSize = 13.sp, color = Color.DarkGray)
      Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button(onClick = onComplaint, modifier = Modifier.weight(1f).clip2(),
          colors = ButtonDefaults.buttonColors(containerColor = GoldDark)) {
          Text(t("Send a complaint", "ابعت شكوى"), fontSize = 14.sp)
        }
        OutlinedButton(onClick = {
          val subject = I18n.tr("Egypt Guide support", "دعم مرشد مصر")
          try {
            val i = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:" + SUPPORT_EMAIL))
            i.putExtra(Intent.EXTRA_SUBJECT, subject)
            ctx.startActivity(i)
          } catch (e: Exception) { }
        }, modifier = Modifier.weight(1f).clip2()) {
          Text(t("Customer service", "خدمة العملاء"), fontSize = 14.sp, color = GoldDark)
        }
      }
      Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        TextButton(onClick = { docTitle = termsLabel; docBody = termsText() },
          contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp)) {
          Text(termsLabel, fontSize = 13.sp, color = GoldDark)
        }
        TextButton(onClick = { docTitle = privacyLabel; docBody = privacyText() },
          contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp)) {
          Text(privacyLabel, fontSize = 13.sp, color = GoldDark)
        }
      }
      Row(Modifier.fillMaxWidth()) {
        TextButton(onClick = onDelete, contentPadding = androidx.compose.foundation.layout.PaddingValues(0.dp)) {
          Text(t("Delete my data", "حذف بياناتي"), fontSize = 13.sp, color = Color(0xFF8B0000))
        }
      }
      Text(SUPPORT_EMAIL, fontSize = 12.sp, color = Color.Gray)
    }
  }
}

private fun Modifier.clip2() = this.then(Modifier.height(44.dp))
