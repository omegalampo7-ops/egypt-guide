package com.egyptguide

import android.app.Activity
import android.content.Context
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
import androidx.compose.material3.Checkbox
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

/**
 * The terms and the privacy notice. The legal study's final wording replaces these two strings and
 * the version below moves with it: a new version means everyone is asked again.
 */
const val TERMS_VERSION = "2026-12-07-draft"
const val TERMS_SUPPORT_EMAIL = "omegaemrat@gmail.com"

const val TERMS_TEXT = """مرشد مصر — شروط الاستخدام
نسخة أولية. النص النهائي قيد الإعداد.

١. التطبيق بيعرض أماكن في مصر ومرشدين مستقلين، ويسهّل التواصل بينك وبينهم.
٢. الحجز بينك وبين المرشد، والدفع للمرشد مباشرة. التطبيق مش بيستلم فلوس.
٣. اللي بتكتبه في الحجز (الاسم ورقم التواصل) بيوصل للمرشد صاحب الحجز عشان يرد عليك.
٤. ممنوع استخدام التطبيق في أي حاجة مخالفة للقانون، أو نشر كلام مسيء أو بيانات حد تاني من غير إذنه.
٥. التطبيق ممكن يتغير أو يتوقف في أي وقت.
٦. للتواصل: omegaemrat@gmail.com"""

const val PRIVACY_TEXT = """مرشد مصر — سياسة الخصوصية
نسخة أولية. النص النهائي قيد الإعداد.

إيه اللي بنجمعه:
• مفيش حساب ومفيش تسجيل. بنعمل معرّف عشوائي للتثبيت عشان نربط حجوزاتك ببعضها.
• الموقع: بنستخدم موقعك لعرض الأماكن القريبة. لو رفضت إذن الموقع، التطبيق بيفضل شغال.
• الحجز: الاسم ورقم التواصل اللي بتكتبهم بيوصلوا للمرشد صاحب الحجز.
• الشكوى: نص الشكوى ونوعها وبيانات التواصل اللي بتكتبها بتوصل لإدارة التطبيق بس، ومش بتظهر للمرشد اللي عليها ولا لأي حد تاني.
• الموافقة: بنسجّل إنك وافقت على النسخة دي من الشروط وتاريخ الموافقة.

الإعلانات:
التطبيق بيعرض إعلانات من Google AdMob، والـSDK بتاعتها بتجمع معرّف الإعلان حسب سياسة جوجل.

مبنبيعش بياناتك لأي حد.

للتواصل أو لحذف بياناتك: omegaemrat@gmail.com"""

fun appVersion(ctx: Context): String =
  try { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "" } catch (e: Exception) { "" }

@Composable
fun ConsentGate(prefs: Prefs, onAccepted: () -> Unit) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var checked by remember { mutableStateOf(false) }
  var refused by remember { mutableStateOf(false) }
  var doc by remember { mutableStateOf("") }

  if (doc.isNotBlank()) {
    DocScreen(doc, onClose = { doc = "" })
    return
  }
  if (refused) {
    RefusedScreen(onBack = { refused = false })
    return
  }

  Column(
    Modifier.fillMaxSize().background(Sand).verticalScroll(rememberScrollState()).padding(20.dp),
    verticalArrangement = Arrangement.spacedBy(10.dp)
  ) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
      TextButton(onClick = { prefs.lang = "ar"; prefs.langPicked = true; I18n.choose("ar") }) {
        Text("العربية", color = if (I18n.lang == "ar") GoldDark else Color(0xFF8A8A8A), fontWeight = FontWeight.Bold)
      }
      TextButton(onClick = { prefs.lang = "en"; prefs.langPicked = true; I18n.choose("en") }) {
        Text("English", color = if (I18n.lang == "en") GoldDark else Color(0xFF8A8A8A), fontWeight = FontWeight.Bold)
      }
    }
    Text(t("Egypt Guide", "مرشد مصر"), fontSize = 26.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    Text(t("Before you use the app", "قبل ما تستخدم التطبيق"), fontSize = 16.sp, fontWeight = FontWeight.Bold)
    Text(
      t("The app shows places and guides in Egypt. Booking and payment are between you and the guide.",
        "التطبيق بيعرض أماكن ومرشدين في مصر. الحجز والدفع بينك وبين المرشد مباشرة."),
      fontSize = 14.sp
    )
    Text(
      t("We use your location to show nearby places. Refuse it and the app still works.",
        "بنستخدم موقعك لعرض الأماكن القريبة. لو رفضت الإذن، التطبيق بيفضل شغال."),
      fontSize = 14.sp
    )
    Text(
      t("When you book or send a complaint, what you write goes to that guide or to the app's team.",
        "لما تحجز أو تبعت شكوى، اللي بتكتبه بيروح للمرشد صاحب الحجز أو لإدارة التطبيق."),
      fontSize = 14.sp
    )
    Text(
      t("The app shows ads from Google, and its SDK collects the advertising id.",
        "التطبيق بيعرض إعلانات من Google، والـSDK بتاعتها بتجمع معرّف الإعلان."),
      fontSize = 14.sp
    )
    Text(
      t("No account, and no data is sold. You can ask for your data to be deleted at the email below.",
        "مفيش حساب، ومفيش بيع بيانات. تقدر تطلب حذف بياناتك على الإيميل اللي تحت."),
      fontSize = 14.sp
    )
    Spacer(Modifier.height(4.dp))
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
      TextButton(onClick = { doc = TERMS_TEXT }, contentPadding = androidx.compose.foundation.layout.PaddingValues(4.dp)) {
        Text(t("Terms of use", "شروط الاستخدام"), color = GoldDark, fontSize = 14.sp, fontWeight = FontWeight.Bold)
      }
      TextButton(onClick = { doc = PRIVACY_TEXT }, contentPadding = androidx.compose.foundation.layout.PaddingValues(4.dp)) {
        Text(t("Privacy policy", "سياسة الخصوصية"), color = GoldDark, fontSize = 14.sp, fontWeight = FontWeight.Bold)
      }
    }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
      Checkbox(checked = checked, onCheckedChange = { checked = it })
      Text(
        t("I have read and I agree to the terms of use and the privacy policy",
          "أقرأت شروط الاستخدام وسياسة الخصوصية وموافق عليهم"),
        fontSize = 14.sp, modifier = Modifier.padding(end = 4.dp)
      )
    }
    Button(
      onClick = {
        // Recorded on the phone first so a lost signal never loses the agreement, then sent once.
        prefs.consentVersion = TERMS_VERSION
        prefs.consentPending = true
        onAccepted()
        scope.launch {
          try { Api.recordConsent(prefs.installId, TERMS_VERSION, appVersion(ctx)); prefs.consentPending = false } catch (e: Exception) { }
        }
      },
      enabled = checked,
      colors = ButtonDefaults.buttonColors(containerColor = Gold, disabledContainerColor = Color(0xFFD9D2C0)),
      modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
    ) { Text(t("I agree", "موافق"), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Color.White) }
    TextButton(onClick = { refused = true }, modifier = Modifier.fillMaxWidth()) {
      Text(t("I do not agree", "مش موافق"), color = Color(0xFF8B0000), fontSize = 15.sp)
    }
    Text(TERMS_SUPPORT_EMAIL, fontSize = 12.sp, color = Color(0xFF6A6A6A))
  }
}

@Composable
fun RefusedScreen(onBack: () -> Unit) {
  val ctx = LocalContext.current
  Column(
    Modifier.fillMaxSize().background(Sand).padding(24.dp),
    verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally
  ) {
    Text(t("Without agreeing, the app cannot be used.", "من غير الموافقة، مش هينفع تستخدم التطبيق."),
      fontSize = 18.sp, fontWeight = FontWeight.Bold, color = GoldDark)
    Spacer(Modifier.height(10.dp))
    Text(t("Nothing is collected while you are here.", "مفيش أي بيانات بتتجمع وإنت هنا."), fontSize = 14.sp, color = Color(0xFF5A5A5A))
    Spacer(Modifier.height(20.dp))
    Button(onClick = onBack, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text(t("Read them again", "رجعني أقرا تاني"), color = Color.White)
    }
    Spacer(Modifier.height(8.dp))
    TextButton(onClick = { (ctx as? Activity)?.finish() }, modifier = Modifier.fillMaxWidth()) {
      Text(t("Close the app", "إغلاق التطبيق"), color = Color(0xFF8B0000))
    }
  }
}

@Composable
fun DocScreen(body: String, onClose: () -> Unit) {
  Column(Modifier.fillMaxSize().background(Sand).padding(18.dp)) {
    Column(Modifier.fillMaxWidth().weight(1f).verticalScroll(rememberScrollState())) {
      Text(body, fontSize = 14.sp, lineHeight = 22.sp)
      Spacer(Modifier.height(14.dp))
      Text(TERMS_SUPPORT_EMAIL, fontSize = 12.sp, color = Color(0xFF6A6A6A))
    }
    Spacer(Modifier.height(8.dp))
    Button(onClick = onClose, colors = ButtonDefaults.buttonColors(containerColor = Gold), modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))) {
      Text(t("Back", "رجوع"), color = Color.White)
    }
  }
}
