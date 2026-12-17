/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

data class Post(
  val id: String, val parent: String?, val kind: String, val name: String, val guideId: String?,
  val city: String?, val body: String, val photo: String?, val time: String, val mine: Boolean
)

fun postOf(o: JSONObject) = Post(
  o.getString("id"), if (o.isNull("parent_id")) null else o.getString("parent_id"), o.getString("author_kind"),
  o.getString("author_name"), if (o.isNull("guide_id")) null else o.getString("guide_id"),
  if (o.isNull("city")) null else o.getString("city"), o.getString("body"),
  if (o.isNull("photo")) null else o.getString("photo"), I18n.date(o.optString("created_at")),
  o.optBoolean("is_mine", false)
)

fun postsOf(a: JSONArray): List<Post> = (0 until a.length()).map { postOf(a.getJSONObject(it)) }

@Composable
fun KindChip(kind: String) {
  if (kind == "guide") Text(t("Guide", "مرشد"), color = Color.White, fontSize = 11.sp,
    modifier = Modifier.clip(RoundedCornerShape(50)).background(GoldDark).padding(8.dp, 2.dp))
  else Text(t("Tourist", "سائح"), color = Color.White, fontSize = 11.sp,
    modifier = Modifier.clip(RoundedCornerShape(50)).background(Color(0xFF1565C0)).padding(8.dp, 2.dp))
}

@Composable
fun PostCard(p: Post, own: Boolean, onReply: () -> Unit, onReport: () -> Unit, onDelete: () -> Unit) {
  Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
      Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Avatar(null, p.name, 34)
        Column(Modifier.weight(1f)) {
          Text(p.name, fontWeight = FontWeight.Bold, fontSize = 14.sp)
          Text(p.time + (if (p.city != null) "  ·  " + cityName(p.city) else ""), fontSize = 11.sp, color = Color.Gray)
        }
        KindChip(p.kind)
      }
      // A post whose author deleted it keeps the row so the replies under it stay readable; the
      // server sends an empty body for it. It is shown as a tombstone, with no reply or delete.
      val gone = p.body.isBlank()
      if (gone) {
        Text(t("This post was deleted. The replies are kept.", "المنشور ده اتمسح. الردود اللي تحته محفوظة."),
          fontSize = 14.sp, color = Color.Gray, fontStyle = androidx.compose.ui.text.font.FontStyle.Italic)
      } else {
        Text(p.body, fontSize = 15.sp)
      }
      p.photo?.let { b64 ->
        val bmp = remember(b64) { decodePhoto(b64) }
        if (bmp != null) Image(bmp.asImageBitmap(), null, Modifier.fillMaxWidth().heightIn(max = 220.dp).clip(RoundedCornerShape(10.dp)), contentScale = ContentScale.Crop)
      }
      Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        TextButton(onClick = onReply) { Text(t("Replies", "الردود"), fontSize = 13.sp) }
        if (!gone) {
          TextButton(onClick = onReport) { Text(t("Report", "بلاغ"), fontSize = 13.sp, color = Color(0xFFB00020)) }
          if (own) TextButton(onClick = onDelete) { Text(t("Delete", "امسح"), fontSize = 13.sp, color = Color.Gray) }
        }
      }
    }
  }
}

@Composable
fun WritePostDialog(title: String, prefs: Prefs, onClose: () -> Unit, onSend: (String, String?, String, String?) -> Unit) {
  val ctx = LocalContext.current
  var name by remember { mutableStateOf(prefs.touristName) }
  var city by remember { mutableStateOf("") }
  var showCity by remember { mutableStateOf(false) }
  var body by remember { mutableStateOf("") }
  var photo by remember { mutableStateOf<String?>(null) }
  val pick = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
    if (uri != null) try { ctx.contentResolver.openInputStream(uri)?.use { photo = encodePhoto(it.readBytes()) } } catch (e: Exception) {}
  }
  AlertDialog(onDismissRequest = onClose, confirmButton = {
    Button(onClick = { prefs.touristName = name; onSend(name.trim(), city.trim().ifBlank { null }, body.trim(), photo) },
      enabled = name.trim().length >= 2 && body.trim().length >= 3) { Text(t("Post", "انشر")) }
  }, dismissButton = { TextButton(onClick = onClose) { Text(t("Cancel", "إلغاء")) } },
    title = { Text(title) }, text = {
      Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text(t("Your name", "اسمك")) }, singleLine = true)
        PickerField(t("City (optional)", "المدينة (اختياري)"), if (city.isBlank()) t("None", "بدون") else cityName(city), { showCity = true })
        if (showCity) PickerDialog(t("City", "المدينة"), listOf(t("None", "بدون")) + CITIES.map { cityName(it) },
          (CITIES.indexOf(city) + 1).coerceAtLeast(0),
          t("Type the city name", "اكتب اسم المدينة"),
          onPick = { city = if (it == 0) "" else CITIES[it - 1]; showCity = false },
          onManual = { city = it; showCity = false },
          onDismiss = { showCity = false })
        OutlinedTextField(body, { body = it }, Modifier.fillMaxWidth(), label = { Text(t("Write here", "اكتب هنا")) }, minLines = 3)
        OutlinedButton(onClick = { pick.launch("image/*") }, Modifier.fillMaxWidth()) {
          Text(if (photo == null) t("Add a photo (optional)", "ضيف صورة (اختياري)") else t("Photo added", "الصورة اتضافت"))
        }
      }
    })
}

@Composable
fun CommunityScreen(prefs: Prefs) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var posts by remember { mutableStateOf<List<Post>?>(null) }
  var err by remember { mutableStateOf<String?>(null) }
  var showNew by remember { mutableStateOf(false) }
  var openPost by remember { mutableStateOf<Post?>(null) }
  var refresh by remember { mutableStateOf(0) }
  LaunchedEffect(refresh) {
    try { posts = postsOf(Api.posts(prefs.touristKey, prefs.guideKey)) } catch (e: Exception) { err = e.message; posts = emptyList() }
  }
  Column(Modifier.fillMaxSize().padding(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text(t("Community", "المجتمع"), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    Text(t("Tourists share trips and questions, guides answer.", "السياح بينشروا رحلاتهم وأسئلتهم، والمرشدين بيردوا."), fontSize = 13.sp, color = Color.DarkGray)
    Button(onClick = { showNew = true }, Modifier.fillMaxWidth()) { Text(t("Share your trip or ask a question", "شارك رحلتك أو اسأل سؤال")) }
    err?.let { Text(it, color = Color.Red) }
    val list = posts
    if (list == null) Text(t("Loading...", "بيحمّل...")) else {
      if (list.isEmpty()) Text(t("No posts yet. Be the first!", "مفيش منشورات لسه. كن أول واحد!"), color = Color.Gray)
      LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        items(list) { p ->
          PostCard(p, own = p.mine,
            onReply = { openPost = p },
            onReport = { scope.launch { try { Api.reportPost(p.id); refresh++ } catch (e: Exception) { err = e.message } } },
            onDelete = { scope.launch { try { Api.deletePost(p.id, if (p.kind == "guide") prefs.guideKey else prefs.touristKey); refresh++ } catch (e: Exception) { err = e.message } } })
        }
      }
    }
  }
  if (showNew) WritePostDialog(t("New post", "منشور جديد"), prefs, { showNew = false }) { name, city, body, photo ->
    showNew = false
    scope.launch {
      try { Api.createPost(null, "tourist", name, prefs.touristKey, city, body, photo); refresh++; InterstitialAds.maybeShow(ctx, "post_published") } catch (e: Exception) { err = e.message }
    }
  }
  openPost?.let { p -> RepliesDialog(p, prefs, { openPost = null }) { err = it } }
}

@Composable
fun RepliesDialog(p: Post, prefs: Prefs, onClose: () -> Unit, onErr: (String?) -> Unit) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var replies by remember { mutableStateOf<List<Post>?>(null) }
  var text by remember { mutableStateOf("") }
  var asGuide by remember { mutableStateOf(false) }
  var refresh by remember { mutableStateOf(0) }
  val canGuide = prefs.guideKey.isNotBlank()
  LaunchedEffect(refresh) { try { replies = postsOf(Api.replies(p.id, prefs.touristKey, prefs.guideKey)) } catch (e: Exception) { onErr(e.message) } }
  AlertDialog(onDismissRequest = onClose, confirmButton = {}, dismissButton = { TextButton(onClick = onClose) { Text(t("Close", "اقفل")) } },
    title = { Text(t("Replies", "الردود")) }, text = {
      Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(p.body, fontWeight = FontWeight.Bold, fontSize = 14.sp)
        HorizontalDivider()
        val rs = replies
        if (rs == null) Text(t("Loading...", "بيحمّل..."))
        else {
          if (rs.isEmpty()) Text(t("No replies yet.", "مفيش ردود لسه."), color = Color.Gray)
          Column(Modifier.heightIn(max = 260.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            rs.forEach { r ->
              Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Column(Modifier.weight(1f)) { Text(r.name, fontWeight = FontWeight.Bold, fontSize = 12.sp); Text(r.body, fontSize = 14.sp) }
                KindChip(r.kind)
              }
            }
          }
        }
        if (canGuide) Row(verticalAlignment = Alignment.CenterVertically) {
          Checkbox(asGuide, { asGuide = it }); Text(t("Reply as a guide", "رد كمرشد"), fontSize = 13.sp)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
          OutlinedTextField(text, { text = it }, Modifier.weight(1f), label = { Text(t("Your reply", "ردك")) }, singleLine = true)
          Button(onClick = {
            val kind = if (asGuide && canGuide) "guide" else "tourist"
            val key = if (kind == "guide") prefs.guideKey else prefs.touristKey
            scope.launch {
              try {
                Api.createPost(p.id, kind, prefs.touristName.ifBlank { "Guide" }, key, null, text.trim(), null)
                text = ""; refresh++; InterstitialAds.maybeShow(ctx, "post_published")
              } catch (e: Exception) { onErr(e.message) }
            }
          }, enabled = text.trim().length >= 2) { Text(t("Send", "ابعت")) }
        }
      }
    })
}
