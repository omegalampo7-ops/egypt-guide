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
const val TERMS_VERSION = "2026-12-07-legal-v1"
const val TERMS_SUPPORT_EMAIL = "omegaemrat@gmail.com"

// Copied word for word from the legal document the owner delivered. It is here, in the app, and it is
// the same text the gate shows and the links open. A new version of the document means a new version
// string above, and everyone is asked again.
const val TERMS_TEXT = """النص ده مستني مراجعة محامي مصري

البيانات النهائية
التطبيق بيشغّله «مرشد مصر»، والتواصل على omegaemrat@gmail.com. خدمة العملاء إيميل بس.

بند ١

مين إحنا

«مرشد مصر» تطبيق أندرويد بيوصّل السايح بمرشدين سياحيين مصريين مرخّصين. التطبيق بيشغّله «مرشد مصر»، وبنقول عليه «إحنا».

للتواصل: omegaemrat@gmail.com.

إحنا مش شركة سياحية، ومش منظمين رحلات، ومش طرف في أي اتفاق بينك وبين المرشد.

بند ٢

إيه التطبيق وإيه اللي هو مش
بيعرض مرشدين مرخّصين، وبيوصل السايح بواحد منهم.
السايح بيبعت طلب حجز: المدينة، التاريخ، عدد الأيام، عدد الأفراد.
المرشد بيقبل أو يعتذر. رقم تليفونه بيظهر للسايح بعد القبول بس.
الدفع كاش بين السايح والمرشد. إحنا مش بنحصّل ومش بنستلم فلوس.
إحنا مش ضامنين جودة الشغل ولا سلوك أي طرف، ومش مسؤولين عن اتفاق أو خلاف بينهم، في حدود اللي القانون المصري بيسمح بيه.
الخريطة والأماكن من OpenStreetMap، ومش بيانات رسمية.

بند ٣

مين يقدر يستخدم
لازم يكون عندك ١٨ سنة أو أكتر.
المرشد لازم يكون مصري، وعنده ترخيص ساري من وزارة السياحة والآثار، ومقيّد في نقابة المرشدين السياحيين.
لو المرشد فقد ترخيصه أو اتوقف، لازم يبلّغنا، وإحنا بنشيل حسابه من العرض.

بند ٤

تسجيل المرشد والتحقق
البيانات اللي بتدخلها لازم تكون صحيحة وبتاعتك: الاسم، المدينة، اللغات، السعر، النبذة، رقم الرخصة، الصورة، وصور التحقق.
إحنا بنراجع كل طلب تسجيل قبل ما يظهر. وبنقدر نرفض أو نوقف أي حساب.
إنت مسؤول إن رخصتك سارية طول فترة ظهورك.
بنقدر نطلب تحديث الرخصة أو مستندات إضافية في أي وقت.

بند ٥

الحجز
الطلب مش حجز مؤكد. الحجز بيتم لما المرشد يقبل.
بعد القبول، السايح بيشوف رقم المرشد، والمرشد بيشوف رقم السايح.
أي تعديل في الموعد بالاتفاق بينهم، وبنحاول نسجله في التطبيق.
لو المرشد اعتذر، الطلب بيقفل ومفيش أي التزام على حد.

بند ٦

السعر والدفع
المرشد بيحدد سعره لليوم. السعر الظاهر تقديري، والاتفاق النهائي بينه وبين السايح.
الدفع كاش. إحنا مش بناخد عمولة دلوقتي، ولو ده اتغير هنعلن قبلها في التطبيق.
ممنوع على المرشد ياخد عمولة من محلات أو تجار، وده محظور في قانون المرشدين نفسه.

بند ٧

الإلغاء والرجوع
قبل قبول المرشد: تقدر تلغي من غير أي التزام.
بعد القبول: بلّغ الطرف التاني من التطبيق في أقرب وقت.
قانون حماية المستهلك بيديك حق الرجوع في التعاقد عن بعد في ١٤ يوم من التعاقد، لو الخدمة ما اتنفذتش. لو اتنفذت بالكامل، الحق بيسقط.
أي مبلغ مدفوع بيرجعه المرشد مباشرة، لأن إحنا مش بنستلم فلوس.

بند ٨

اللي ممنوع
انتحال شخصية حد، أو استخدام رخصة مش بتاعتك.
تقييمات مزيفة، أو تقييم من غير رحلة حقيقية.
إساءة أو تحرش أو تهديد أو تمييز.
عرض خدماتك على السايح قبل ما يقبل الطلب، أو محاولة تلفّ على عمولة من برّه.
أي استخدام مخالف للقانون المصري.

بند ٩

المحتوى والتقييمات
المحتوى اللي بتكتبه لازم يكون حقيقي ومش مخالف للقانون.
بتدينا حق عرضه في التطبيق بس، وممكن نشيله لو خالف الشروط.
المراجعة بتتكتب بعد رحلة مكتملة بس.
بنقدر نصحح أو نشيل محتوى فيه بيانات شخصية لحد تاني.

بند ١٠

الشكاوي

الشكوى من داخل التطبيق أو على omegaemrat@gmail.com. اكتب اسمك، رقم الحجز، واللي حصل.

بنرد في ٧ أيام عمل، وبناخد إجراء لو ثبتت المخالفة: تنبيه، أو إيقاف، أو شيل الحساب.

برّه التطبيق: جهاز حماية المستهلك على 19588 أو info@cpa.gov.eg، ومركز حماية البيانات الشخصية لمواضيع الخصوصية.

بند ١١

حدود المسؤولية
إحنا مش مسؤولين عن أفعال المرشد أو السايح، ولا عن خسارة أو إصابة أو ضرر بيحصل في الرحلة، في حدود القانون.
مفيش بند هنا بيقلل من حقوقك اللي قانون حماية المستهلك بيديهالك. أي بند كده باطل.
بنعمل اللي نقدر عليه في التحقق، لكن التحقق مش ضمان.

بند ١٢

التعديلات

لو غيرنا الشروط، هننشر نسخة جديدة برقم وتاريخ، وهنطلب موافقتك تاني قبل ما تستخدم التطبيق. الموافقة القديمة بتفضل محفوظة عندنا.

بند ١٣

القانون والمحاكم

القانون المصري هو اللي بيحكم الشروط دي. المحاكم المصرية هي المختصة بأي نزاع.

آخر تحديث: ٧ ديسمبر ٢٠٢٦. الإصدار ١.٠."""

const val PRIVACY_TEXT = """النص ده مستني مراجعة محامي مصري

السياسة دي مكتوبة على أساس اللي التطبيق بيجمعه دلوقتي. لو زودت حاجة جديدة، لازم تتضاف هنا قبل ما تشتغل.

بند ١

مين المسؤول عن بياناتك

المسؤول عن بياناتك هو «مرشد مصر»، وبنقول عليه «إحنا». للتواصل في أي طلب متعلق ببياناتك: omegaemrat@gmail.com.

بند ٢

إيه اللي بنجمعه وليه
بيانات السايح: الاسم، رقم التليفون، وتفاصيل الحجز. الغرض: توصيلك بالمرشد وإدارة الحجز.
مفتاح الجهاز: رقم عشوائي على تليفونك بدل حساب، عشان تلاقي حجوزاتك.
بيانات المرشد: الاسم، المدينة، اللغات، السعر، النبذة، الصورة، رقم الرخصة، وصور التحقق. الغرض: التحقق والعرض.
التقييمات والمحتوى اللي بتكتبه، والشكاوي، وطلبات إضافة الأماكن.
بيانات الإعلانات من Google AdMob، زي معرّف الإعلان ومعلومات الجهاز.
عدّاد تثبيت مجمّع، من غير أي هوية.
بلاطات الخريطة من OpenFreeMap: السيرفر بيشوف عنوان الإنترنت بتاعك، وإحنا مش بنخزنه.
الرسوم والمهل
الأساس القانوني: تنفيذ الخدمة اللي طلبتها، وموافقتك الصريحة على جمع البيانات ونقلها خارج مصر.

بند ٣

مين يشوف إيه
العام: اسم المرشد، مدينته، لغاته، سعره، صورته، تقييمه، شارات التحقق، ورقم رخصته.
المرشد: طلب الحجز بتاعك وتفاصيل الرحلة، ورقمك بعد ما يقبل.
السايح: رقم المرشد بعد القبول.
إحنا: كل حاجة، للمراجعة والشكاوي، وبأقل عدد ممكن من الناس.
محدش بياخد بياناتك مقابل فلوس، ومش بنبيعها.

بند ٤

رقم المرشد إمتى بيظهر

رقم المرشد مخفي عن السايح لحد ما المرشد يقبل الطلب. لو اعتذر، الرقم مبيظهرش. والمرشد بيشوف رقم السايح بعد القبول عشان يتفقوا على التفاصيل.

بند ٥

مين بنشارك معاه
Supabase: استضافة قاعدة البيانات، وسيرفراتها برّه مصر.
Google AdMob: الإعلانات.
OpenFreeMap: بلاطات الخريطة.
ML Kit: ترجمة على الجهاز، ومش بيبعت نص للنت.
بنشارك كمان لو القانون طلب ده أو فيه أمر قضائي.

بند ٦

نقل البيانات خارج مصر

قاعدة البيانات على Supabase برّه مصر، وده معناه إن بياناتك بتتنقل وتتخزن خارج مصر. عشان كده بناخد موافقتك على النقل، وإحنا ملزمين بتصريح نقل بيانات عبر الحدود من المركز.

بند ٧

مدة الاحتفاظ
طلب مرفوض أو ملغي: ٦ شهور.
حجز مكتمل: ٣ سنين، للنزاعات والمحاسبة.
صور التحقق للمرشد: طول ما الحساب شغال وزائد سنة، و٣٠ يوم لو الطلب اترفض.
شكاوي: سنتين. طلبات إضافة أماكن: سنة.
مراجعات: طول ما الحساب موجود، وممكن تشيلها بنفسك.
بعد المدة بنمحو البيانات أو بنخليها مجهولة الهوية.

بند ٨

حقوقك
تعرف إيه البيانات اللي عندنا وتشوفها.
تصحح أو تعدل أو تحذف.
تسحب موافقتك في أي وقت.
تعترض على المعالجة أو تخصصها في نطاق معين.
تعرف لو حصل خرق لبياناتك.
بنرد على طلبك في ٦ أيام عمل، وطلب الحذف من جوه التطبيق أو على omegaemrat@gmail.com، وبننفذه في ٣٠ يوم.

بند ٩

الأمان

كل الاتصالات مشفرة، والوصول لصور التحقق محدود. لو حصل خرق، بنبلّغ المركز في ٧٢ ساعة، وبنبلّغك في ٣ أيام عمل.

بند ١٠

الأطفال

التطبيق لـ ١٨ سنة أو أكتر. لو عرفنا إن فيه بيانات لطفل، بنحذفها.

بند ١١

الإعلانات

بنستخدم Google AdMob، وGoogle ممكن تستخدم معرّف الإعلان عشان تعرض إعلانات. تقدر تقفل الإعلانات المخصصة من إعدادات تليفونك.

بند ١٢

التغييرات والشكاوي

لو غيرنا السياسة، هننشر نسخة جديدة برقم وتاريخ، وهنطلب موافقتك تاني لو التغيير مهم.

لو مش راضي عن ردنا، تقدر تشتكي لمركز حماية البيانات الشخصية على pdpc.gov.eg.

آخر تحديث: ٧ ديسمبر ٢٠٢٦. الإصدار ١.٠."""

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
