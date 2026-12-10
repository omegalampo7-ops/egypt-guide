package com.egyptguide

import android.content.Context
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Place
import androidx.compose.material.icons.filled.MailOutline
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.zIndex
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

val Gold = Color(0xFFB8860B)
val GoldDark = Color(0xFF7A5A06)
val Sand = Color(0xFFFFFBF2)
@Composable fun t(en: String, ar: String): String { I18n.version; return I18n.tr(en, ar) }

// Every governorate plus the cities tourists book, defined once in Pickers.kt so the filter row, the
// registration form and the admin form cannot drift apart again.
val CITIES = CITIES_ALL.map { it.first }
val CITIES_AR = CITIES_ALL.toMap()
@Composable fun cityName(c: String): String {
  // The database stores the city as typed, so "cairo" and "Cairo" both have to resolve.
  val key = CITIES.firstOrNull { it.equals(c.trim(), ignoreCase = true) } ?: c.trim()
  return t(key, CITIES_AR[key] ?: key)
}

class Prefs(ctx: Context) {
  private val p = ctx.getSharedPreferences("eg", Context.MODE_PRIVATE)
  // Until the person picks a language themselves, the app follows the phone: an Arabic phone opens
  // the app in Arabic. A manual pick is stored and wins from then on, even if the phone changes.
  private fun deviceLang(): String =
    if (java.util.Locale.getDefault().language.equals("ar", true)) "ar" else "en"
  var lang: String get() = p.getString("lang", null) ?: deviceLang(); set(v) { p.edit().putString("lang", v).apply() }
  val installId: String get() = p.getString("iid", null) ?: UUID.randomUUID().toString().replace("-", "").also { p.edit().putString("iid", it).apply() }
  val touristKey: String get() = p.getString("tkey", null) ?: UUID.randomUUID().toString().replace("-", "").also { p.edit().putString("tkey", it).apply() }
  var guideId: String get() = p.getString("gid", "") ?: ""; set(v) { p.edit().putString("gid", v).apply() }
  var guideKey: String get() = p.getString("gkey", "") ?: ""; set(v) { p.edit().putString("gkey", v).apply() }
  var touristName: String get() = p.getString("tname", "") ?: ""; set(v) { p.edit().putString("tname", v).apply() }
  var touristContact: String get() = p.getString("tcontact", "") ?: ""; set(v) { p.edit().putString("tcontact", v).apply() }
  var langPicked: Boolean get() = p.getBoolean("lp", false); set(v) { p.edit().putBoolean("lp", v).apply() }
  // The terms version this phone agreed to. A new version asks again.
  var consentVersion: String get() = p.getString("consent", "") ?: ""; set(v) { p.edit().putString("consent", v).apply() }
  var consentPending: Boolean get() = p.getBoolean("consentPending", false); set(v) { p.edit().putBoolean("consentPending", v).apply() }
  var consentAt: Long get() = p.getLong("consentAt", 0L); set(v) { p.edit().putLong("consentAt", v).apply() }
  var consentRecord: String get() = p.getString("consentRecord", "") ?: ""; set(v) { p.edit().putString("consentRecord", v).apply() }
  var notifAsked: Boolean get() = p.getBoolean("notifAsked", false); set(v) { p.edit().putBoolean("notifAsked", v).apply() }
  // Owner admin key, typed once on the hidden screen. Never shipped in the APK.
  var adminKey: String get() = p.getString("adminkey", "") ?: ""; set(v) { p.edit().putString("adminkey", v).apply() }
}

class MainActivity : ComponentActivity() {
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    // Ads, notifications and the status check all reach the network, so none of them start until the
    // person has agreed to the terms. App() calls startWork() the moment they do.
    if (Prefs(this).consentVersion == TERMS_VERSION) startWork()
    setContent { App(Prefs(this), onConsent = { startWork() }) }
  }

  // Everything that talks to the network or shows a notification. Called only after consent.
  fun startWork() {
    try { com.google.android.gms.ads.MobileAds.initialize(this) } catch (e: Exception) {}
    try {
      Notify.channel(this)
      // The prompt itself waits for the language choice, further down: it used to land on top of the
      // language dialog on the first launch.
      scheduleStatusCheck(this)
      val app = applicationContext
      kotlinx.coroutines.CoroutineScope(kotlinx.coroutines.Dispatchers.IO).launch {
        StatusCheck.run(app)
      }
    } catch (e: Exception) { }
  }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
fun App(prefs: Prefs, onConsent: () -> Unit = {}) {
  val ctx = LocalContext.current
  var consented by remember { mutableStateOf(prefs.consentVersion == TERMS_VERSION) }
  LaunchedEffect(consented) {
    // A phone whose language changed since the last open is followed, unless the person chose one.
    if (!prefs.langPicked && prefs.lang != (if (java.util.Locale.getDefault().language.equals("ar", true)) "ar" else "en")) {
      prefs.lang = if (java.util.Locale.getDefault().language.equals("ar", true)) "ar" else "en"
    }
    I18n.init(ctx, prefs.lang)
    if (!consented) return@LaunchedEffect
    try { Api.pingInstall(prefs.installId) } catch (e: Exception) {}
    // An agreement made without a signal is sent the next time the app opens.
    if (prefs.consentPending) try { Api.recordConsentFull(prefs.installId, "tourist", TERMS_VERSION, PRIVACY_VER, GATE_VER, null, gateTextSha256(), appVersion(ctx), android.os.Build.MODEL, prefs.consentAt); prefs.consentPending = false } catch (e: Exception) {}
    InterstitialAds.preload(ctx)
  }
  val ar = I18n.lang in I18n.rtl
  // No language dialog on first launch: the phone already answers that question. The chip in the
  // header opens the list for anyone who wants a different language.
  var pickLang by remember { mutableStateOf(false) }
  // Asked once, after the person has chosen a language: never over the language dialog.
  LaunchedEffect(pickLang) {
    if (!pickLang && android.os.Build.VERSION.SDK_INT >= 33 && !prefs.notifAsked && !Notify.can(ctx)) {
      prefs.notifAsked = true
      (ctx as? android.app.Activity)?.requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 7)
    }
  }
  var tab by remember { mutableStateOf(0) }
  var cityFilter by remember { mutableStateOf<String?>(null) }
  var open by remember { mutableStateOf<Guide?>(null) }
  var adminOpen by remember { mutableStateOf(false) }
  // How many times the user moved between tabs. The interstitial fires on a multiple of this
  // count and never on the first screen, so it lands between screens instead of on top of one.
  var navCount by remember { mutableStateOf(0) }
  CompositionLocalProvider(LocalLayoutDirection provides if (ar) LayoutDirection.Rtl else LayoutDirection.Ltr) {
    MaterialTheme(colorScheme = lightColorScheme(primary = Gold, onPrimary = Color.White, secondary = GoldDark, background = Sand, surface = Color.White,
      primaryContainer = Color(0xFFFFE9A8), onPrimaryContainer = GoldDark)) {
      if (!consented) {
        ConsentGate(prefs) { consented = true; onConsent() }
      } else {
      Scaffold(
        containerColor = Sand,
        topBar = {
          TopAppBar(
            title = {
              // Hidden owner entry: long-press the title. Nothing else in the UI leads here.
              Text(t("Egypt Guide", "مرشد مصر"), fontWeight = FontWeight.Bold,
                modifier = Modifier.combinedClickable(onClick = {}, onLongClick = { adminOpen = true }))
            },
            colors = TopAppBarDefaults.topAppBarColors(containerColor = Gold, titleContentColor = Color.White, actionIconContentColor = Color.White),
            actions = { TextButton(onClick = { pickLang = true }) { Text("\uD83C\uDF10 " + I18n.lang.uppercase(), color = Color.White) } }
          )
        },
        bottomBar = {
          // A label is never cut mid-word. At the largest text size the five items need more room than the
          // screen has, so the bar scrolls sideways and every word stays whole. At normal text size each
          // item is exactly one fifth of the width, which is the same shape the bar had before.
          Surface(color = Color.White, shadowElevation = 8.dp) {
            BoxWithConstraints {
              val oneFifth = maxWidth / 5
              val state = rememberScrollState()
              Row(Modifier.fillMaxWidth().horizontalScroll(state).navigationBarsPadding(),
                verticalAlignment = Alignment.CenterVertically) {
                val items = listOf(
                  Triple(Icons.Filled.Home, t("Guides", "المرشدين"), 0),
                  Triple(Icons.Filled.Place, t("Map", "الخريطة"), 1),
                  Triple(Icons.Filled.MailOutline, t("Community", "المجتمع"), 2),
                  Triple(Icons.Filled.Check, t("My trips", "رحلاتي"), 3),
                  Triple(Icons.Filled.Person, t("I am a guide", "أنا مرشد"), 4))
                items.forEach { (icon, label, idx) ->
                  val on = tab == idx
                  Column(Modifier.widthIn(min = oneFifth).clickable {
                    if (tab != idx) { navCount++; if (navCount % 5 == 0) InterstitialAds.maybeShow(ctx, "nav_5") }
                    tab = idx; open = null
                  }
                      .padding(vertical = 10.dp, horizontal = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(icon, null, tint = if (on) GoldDark else Color(0xFF8A8A8A), modifier = Modifier.size(24.dp))
                    Spacer(Modifier.height(4.dp))
                    Text(label, maxLines = 1, softWrap = false, fontSize = 11.sp,
                      fontWeight = if (on) FontWeight.Bold else FontWeight.Normal,
                      color = if (on) GoldDark else Color(0xFF5A5A5A))
                  }
                }
              }
            }
          }
        }
      ) { pad ->
        if (pickLang) LanguageDialog(onPick = { c -> prefs.lang = c; prefs.langPicked = true; I18n.choose(c); pickLang = false }, onClose = { prefs.langPicked = true; pickLang = false })
        Box(Modifier.padding(pad).fillMaxSize()) {
          // zIndex, because a later child in this Box draws over an earlier one: without it the
          // banner sat in the tree but behind the screen content, invisible to the user.
          UpdateBanner(prefs, Modifier.align(Alignment.TopCenter).zIndex(2f))
          if (I18n.status.isNotBlank()) Text(I18n.status, Modifier.align(Alignment.TopCenter).background(Color(0xFFFFE9A8)).padding(8.dp).fillMaxWidth(), fontSize = 13.sp)
          val g = open
          when {
            tab == 0 && g != null -> { BackHandler { open = null }; GuideDetail(g, prefs, onBack = { open = null }, onSent = { open = null; tab = 3 }) }
            tab == 0 -> GuidesScreen(cityFilter, { cityFilter = it }, prefs, { tab = 1 }) { open = it }
            tab == 1 -> MapScreen { c -> cityFilter = c; tab = 0 }
            tab == 2 -> CommunityScreen(prefs)
            tab == 3 -> TripsScreen(prefs) { tab = 0 }
            else -> GuideArea(prefs)
          }
          if (adminOpen) AdminPanel(prefs) { adminOpen = false }
        }
      }
      }
    }
  }
}

@Composable
fun Avatar(photo: String?, name: String, size: Int = 72) {
  val bmp = remember(photo) { decodePhoto(photo) }
  if (bmp != null) Image(bmp.asImageBitmap(), null, Modifier.size(size.dp).clip(CircleShape), contentScale = ContentScale.Crop)
  else Box(Modifier.size(size.dp).clip(CircleShape).background(Color(0xFFFFE9A8)), contentAlignment = Alignment.Center) {
    Text(name.take(1).uppercase(), fontSize = (size / 2.2).sp, color = GoldDark, fontWeight = FontWeight.Bold)
  }
}

@Composable
fun RatingText(g: Guide) {
  val r = g.rating
  if (r == null) Text(t("New guide", "مرشد جديد"), color = Color.Gray, fontSize = 13.sp)
  else Row(verticalAlignment = Alignment.CenterVertically) {
    Icon(Icons.Filled.Star, null, tint = Gold, modifier = Modifier.size(16.dp))
    Text(" " + I18n.num(String.format(Locale.US, "%.1f", r)) + " (" + I18n.num(g.ratingCount) + ")", fontSize = 13.sp)
  }
}

// The advertising partner's link. It is one URL opened in the phone's own browser: no WebView, no SDK,
// nothing that opens by itself and nothing that stands between the user and the app. The card is only
// drawn when a URL is compiled in, so a build without one shows nothing rather than a dead tap.
@Composable
fun PartnerOfferCard() {
  val ctx = LocalContext.current
  val url = BuildConfig.SMARTLINK_URL
  // Hidden while the URL is the placeholder, and back on its own the moment a real one is set:
  // a card that says «إعلان عروض سفر» and opens example.com is worse than no card at all.
  val placeholder = !url.startsWith("http") || url.contains("example.com") || url.contains("adsterra-smartlink")
  if (placeholder) return
  Card(Modifier.fillMaxWidth().padding(12.dp, 6.dp),
    colors = CardDefaults.cardColors(containerColor = Color(0xFFFFF4D6)), elevation = CardDefaults.cardElevation(0.dp)) {
    // Top-aligned and free to grow: at the largest text size the description wraps onto more lines
    // instead of being cut, and the button sits beside the first line, not the middle of a tall card.
    Row(Modifier.padding(12.dp), verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
      Column(Modifier.weight(1f)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
          Text(t("Ad", "إعلان"), fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White,
            modifier = Modifier.clip(RoundedCornerShape(4.dp)).background(Gold).padding(6.dp, 2.dp))
          Spacer(Modifier.width(8.dp))
          Text(t("Travel offers", "عروض سفر"), fontWeight = FontWeight.Bold, fontSize = 15.sp, color = GoldDark)
        }
        Text(t("A link from an advertising partner. It opens in your browser.", "لينك من شريك إعلاني. بيفتح في المتصفح."),
          fontSize = 12.sp, color = Color.DarkGray, modifier = Modifier.padding(top = 4.dp))
      }
      Button(onClick = {
        try { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, Uri.parse(url))) } catch (e: Exception) { }
      }, colors = ButtonDefaults.buttonColors(containerColor = GoldDark)) { Text(t("Open", "افتح")) }
    }
  }
}

// His own channel in the slot above the guide list. It is written here, by hand, and it never changes
// with a network's inventory: no ad code runs behind it, so nothing can put a trading ad on a screen
// that has to look official. The partner card stays in the file and stays hidden while its URL is the
// placeholder, so the ad code path is still here the day a network with real category control opens.
// Verified: this handle resolves to the channel whose id is UCy_z3vKMnY2cr0rd94JVSKw.
val OUR_CHANNEL_URL = "https://www.youtube.com/@omegasong3079"

@Composable
fun OurChannelCard() {
  val ctx = LocalContext.current
  Card(Modifier.fillMaxWidth().padding(12.dp, 6.dp),
    colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
    Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
      Column(Modifier.weight(1f)) {
        Text(t("My YouTube channel", "قناتي على يوتيوب"), fontWeight = FontWeight.Bold, fontSize = 16.sp, color = GoldDark)
        Text(t("Short videos about space and the sea.", "فيديوهات قصيرة عن الفضاء والمحيط."), fontSize = 13.sp, color = Color.DarkGray, modifier = Modifier.padding(top = 2.dp))
      }
      TextButton(onClick = {
        try { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, Uri.parse(OUR_CHANNEL_URL))) } catch (e: Exception) { }
      }) { Text(t("Open", "افتح"), fontWeight = FontWeight.Bold, color = GoldDark) }
    }
  }
}

@Composable
fun GuidesScreen(city: String?, setCity: (String?) -> Unit, prefs: Prefs, onMap: () -> Unit = {}, onOpen: (Guide) -> Unit) {
  var list by remember { mutableStateOf<List<Guide>>(emptyList()) }
  var loading by remember { mutableStateOf(true) }
  var err by remember { mutableStateOf<String?>(null) }
  var reload by remember { mutableStateOf(0) }
  LaunchedEffect(city, reload) {
    loading = true; err = null
    try { list = Api.guides(city) } catch (e: Exception) { err = e.message ?: "error" }
    loading = false
  }
  var helping by remember { mutableStateOf(false) }
  var deleting by remember { mutableStateOf(false) }
  var doc by remember { mutableStateOf("") }
  if (helping) {
    ComplaintScreen(prefs, "tourist", null, onClose = { helping = false })
    return
  }
  if (deleting) {
    DeleteDataScreen(prefs) { deleting = false }
    return
  }
  if (doc.isNotBlank()) {
    DocScreen(doc) { doc = "" }
    return
  }
  Column(Modifier.fillMaxSize()) {
    Column(Modifier.fillMaxWidth().background(androidx.compose.ui.graphics.Brush.verticalGradient(listOf(Color(0xFFFFE9A8), Sand))).padding(16.dp, 14.dp, 16.dp, 8.dp)) {
      Text(t("Welcome to Egypt", "أهلاً بك في مصر"), fontSize = 24.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      Text(t("Pick a licensed guide who stays with you for the whole trip. No scams, ratings from real tourists.", "اختار مرشد مرخّص يفضل معاك طول رحلتك. من غير نصب، وتقييمات من سياح حقيقيين."), fontSize = 14.sp, color = Color.DarkGray)
      Spacer(Modifier.height(8.dp))
      val steps = listOf(
        "1" to t("Pick a guide", "اختار مرشد"),
        "2" to t("Send a request", "ابعت طلب"),
        "3" to t("Meet and pay cash", "اتقابلوا وادفع كاش")
      )
      // Three cards side by side stop working once the system text size grows: the sentences wrap into
      // ragged columns and the badges jam against the words. At that size the three steps stack, one
      // sentence per line with its badge inline, so nothing is squeezed.
      if (androidx.compose.ui.platform.LocalDensity.current.fontScale >= 1.3f) {
        Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
          steps.forEach { (n, txt) ->
            Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).background(Color(0x99FFFFFF)).padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
              Text(I18n.num(n), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp,
                modifier = Modifier.clip(CircleShape).background(Gold).padding(7.dp, 1.dp))
              Spacer(Modifier.width(8.dp))
              Text(txt, fontSize = 13.sp, color = GoldDark, fontWeight = FontWeight.Bold)
            }
          }
        }
      } else {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
          steps.forEach { (n, txt) ->
            val step = I18n.num(n)
            Row(Modifier.weight(1f).clip(RoundedCornerShape(10.dp)).background(Color(0x99FFFFFF)).padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
              Text(step, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp,
                modifier = Modifier.clip(CircleShape).background(Gold).padding(7.dp, 1.dp))
              Spacer(Modifier.width(6.dp))
              Text(txt, fontSize = 11.sp, color = GoldDark, fontWeight = FontWeight.Bold)
            }
          }
        }
      }
    }
    OurChannelCard()
    HelpCard(onComplaint = { helping = true }, onDelete = { deleting = true })
    PartnerOfferCard()
    LazyRow(contentPadding = PaddingValues(12.dp, 4.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
      item { FilterChip(selected = city == null, onClick = { setCity(null) }, label = { Text(t("All", "الكل")) }) }
      items(CITIES) { c -> FilterChip(selected = city == c, onClick = { setCity(c) }, label = { Text(cityName(c)) }) }
    }
    Box(Modifier.weight(1f)) { when {
      loading -> Box(Modifier.fillMaxSize(), Alignment.Center) { CircularProgressIndicator(color = Gold) }
      err != null -> Column(Modifier.fillMaxSize().padding(24.dp), Arrangement.Center, Alignment.CenterHorizontally) {
        Text(t("Could not load guides. Check your internet.", "مش قادر أحمّل المرشدين. اتأكد من الإنترنت."), color = Color.Red)
        Button(onClick = { reload++ }, Modifier.padding(top = 12.dp)) { Text(t("Try again", "حاول تاني")) }
      }
      list.isEmpty() -> Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(t("Guides are registering now", "المرشدين بيسجلوا دلوقتي"), fontSize = 19.sp, fontWeight = FontWeight.Bold, color = GoldDark)
        Text(t("Every guide is read by a person before they appear, so this list fills one guide at a time. Leave your trip request below and the first approved guide who takes it gets your name and number. You can look at the map while you wait.", "كل مرشد بيتراجع من شخص قبل ما يظهر، فالليستة بتكبر مرشد ورا مرشد. سيب طلب رحلتك تحت، وأول مرشد معتمد يقبله هياخد اسمك ورقمك. وتقدر تبص على الخريطة في الوقت ده."),
          Modifier.padding(top = 8.dp), color = Color.DarkGray, fontSize = 14.sp)
        Spacer(Modifier.height(12.dp))
        OutlinedButton(onClick = onMap) { Text(t("See the map", "شوف الخريطة")) }
        Spacer(Modifier.height(18.dp))
        OpenRequestForm(prefs)
      }
      else -> LazyColumn(contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        items(list, key = { it.id }) { g ->
          Card(Modifier.fillMaxWidth().clickable { onOpen(g) }, colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
            Row(Modifier.padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
              Avatar(g.photo, g.name)
              Column(Modifier.weight(1f)) {
                Text(g.name, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                Text(cityName(g.city) + (if (g.languages.isNotBlank()) "  |  " + g.languages else ""), fontSize = 13.sp, color = Color.DarkGray)
                RatingText(g)
                // A badge only when a person actually checked the licence; otherwise the honest line.
                val today = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())
                val checked = g.verifiedAt != null && (g.verifyExpiresAt == null || g.verifyExpiresAt.take(10) >= today)
                Text(
                  if (checked) t("Licence checked " + g.verifiedAt!!.take(10), "الرخصة اتأكدت " + g.verifiedAt!!.take(10))
                  else t("Licence number on file, not checked", "رقم الرخصة مسجل، مش متأكد منه"),
                  fontSize = 12.sp, fontWeight = if (checked) FontWeight.Bold else FontWeight.Normal,
                  color = if (checked) Color(0xFF1B5E20) else Color.Gray)
                Text(I18n.num(g.trips) + " " + t("trips", "رحلة"), fontSize = 13.sp, color = Color.DarkGray)
              }
              Column(horizontalAlignment = Alignment.End) {
                Text(I18n.money(g.price), fontWeight = FontWeight.Bold, color = GoldDark, fontSize = 17.sp)
                Text(t("per day", "في اليوم"), fontSize = 12.sp, color = Color.Gray)
              }
            }
          }
        }
      }
    } }
    // The terms and the privacy policy are one tap away, in the same words the gate shows.
    val termsCtx = LocalContext.current
    Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp), horizontalArrangement = Arrangement.Center) {
      TextButton(onClick = { openUrl(termsCtx, PUBLIC_TERMS_URL) }) {
        Text(t("Terms of use", "شروط الاستخدام"), fontSize = 12.sp, color = Color.Gray)
      }
      TextButton(onClick = { openUrl(termsCtx, PUBLIC_PRIVACY_URL) }) {
        Text(t("Privacy", "الخصوصية"), fontSize = 12.sp, color = Color.Gray)
      }
    }
    UnlockRow()
    BannerAd()
  }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun OpenRequestForm(prefs: Prefs) {
  val ctx = LocalContext.current
  var name by remember { mutableStateOf(prefs.touristName) }
  var contact by remember { mutableStateOf(prefs.touristContact) }
  var date by remember { mutableStateOf("") }
  var days by remember { mutableStateOf("1") }
  var people by remember { mutableStateOf("1") }
  var notes by remember { mutableStateOf("") }
  var showPicker by remember { mutableStateOf(false) }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  var sent by remember { mutableStateOf(false) }
  var city by remember { mutableStateOf(CITIES[0]) }
  var showDays by remember { mutableStateOf(false) }
  var showPeople by remember { mutableStateOf(false) }
  var showCity by remember { mutableStateOf(false) }
  val scope = rememberCoroutineScope()
  val d = days.toIntOrNull() ?: 0
  if (sent) {
    Column(Modifier.fillMaxWidth().padding(8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
      Text(t("Request sent.", "الطلب اتبعت."), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = GoldDark)
      Text(t("It is listed under My trips. When a guide picks it up you will see their contact there.", "هتلاقيه في رحلاتي. لما مرشد يقبله هتشوف بياناته هناك."), Modifier.padding(top = 6.dp), color = Color.DarkGray)
    }
    return
  }
  Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text(t("Leave a trip request", "سيب طلب رحلة"), fontSize = 18.sp, fontWeight = FontWeight.Bold)
    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text(t("Your name", "اسمك")) }, singleLine = true)
    // A short label and a helper line under the field. A long label inside the field wraps at large
    // system font sizes and crosses the field's own edge, which is unreadable.
    OutlinedTextField(contact, { contact = it }, Modifier.fillMaxWidth(),
      label = { Text(t("WhatsApp or phone", "واتساب أو تليفون")) },
      supportingText = { Text(t("Shown only to the guide who accepts your request.", "بيظهر بس للمرشد اللي يقبل طلبك."), fontSize = 12.sp) })
    OutlinedButton(onClick = { showPicker = true }, Modifier.fillMaxWidth()) { Text(if (date.isBlank()) t("Pick start date", "اختار تاريخ البداية") else I18n.date(date)) }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
      PickerField(t("Days", "الأيام"), I18n.num(days), { showDays = true }, Modifier.weight(1f))
      PickerField(t("People", "الأشخاص"), I18n.num(people), { showPeople = true }, Modifier.weight(1f))
    }
    PickerField(t("City", "المدينة"), cityName(city), { showCity = true })
    if (showDays) PickerDialog(t("Days", "الأيام"), numberOptions(1, 30), (days.toIntOrNull() ?: 1) - 1,
      t("Type the number of days", "اكتب عدد الأيام"),
      onPick = { days = (it + 1).toString(); showDays = false },
      onManual = { days = digitsOnly(it).ifBlank { "1" }; showDays = false },
      onDismiss = { showDays = false })
    if (showPeople) PickerDialog(t("People", "الأشخاص"), numberOptions(1, 20), (people.toIntOrNull() ?: 1) - 1,
      t("Type how many people", "اكتب عدد الأشخاص"),
      onPick = { people = (it + 1).toString(); showPeople = false },
      onManual = { people = digitsOnly(it).ifBlank { "1" }; showPeople = false },
      onDismiss = { showPeople = false })
    if (showCity) CityPickerDialog(t("City", "المدينة"), city, { city = it; showCity = false }, { showCity = false })
    OutlinedTextField(notes, { notes = it }, Modifier.fillMaxWidth(), label = { Text(t("Where do you want to go? Any notes", "عايز تروح فين؟ أي ملاحظات")) }, minLines = 2)
    Text(t("You agree the price with the guide directly, in cash.", "هتتفق على السعر مع المرشد مباشرة، كاش."), fontSize = 13.sp, color = Color.DarkGray)
    err?.let { Text(it, color = Color.Red) }
    Button(
      onClick = {
        busy = true; err = null
        scope.launch {
          try {
            prefs.touristName = name; prefs.touristContact = contact
            Api.book(null, name.trim(), contact.trim(), prefs.touristKey, date, d, people.toIntOrNull() ?: 1, notes.trim(), city)
            InterstitialAds.maybeShow(ctx, "booking_sent")
            sent = true
          } catch (e: Exception) { err = e.message ?: "error" }
          busy = false
        }
      },
      enabled = !busy && name.trim().length >= 2 && contact.trim().length >= 5 && date.isNotBlank() && d in 1..60,
      modifier = Modifier.fillMaxWidth().height(52.dp)
    ) { Text(if (busy) "..." else t("Send request", "ابعت الطلب"), fontSize = 17.sp) }
    Spacer(Modifier.height(24.dp))
  }
  if (showPicker) {
    val st = rememberDatePickerState()
    DatePickerDialog(onDismissRequest = { showPicker = false }, confirmButton = {
      TextButton(onClick = {
        st.selectedDateMillis?.let { date = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = java.util.TimeZone.getTimeZone("UTC") }.format(Date(it)) }
        showPicker = false
      }) { Text("OK") }
    }) { DatePicker(st) }
  }
}

@Composable
fun BadgeChip(txt: String, ok: Boolean) {
  Text(txt, fontSize = 12.sp, color = if (ok) GoldDark else Color.Gray,
    modifier = Modifier.clip(RoundedCornerShape(50)).background(if (ok) Color(0xFFFFE9A8) else Color(0xFFEEEEEE)).padding(8.dp, 3.dp))
}

@Composable
fun BadgesSection(g: Guide) {
  var badges by remember { mutableStateOf<JSONObject?>(null) }
  var refs by remember { mutableStateOf<List<JSONObject>?>(null) }
  LaunchedEffect(g.id) {
    try { badges = Api.badges(g.id) } catch (e: Exception) {}
    try { val a = Api.references(g.id); refs = (0 until a.length()).map { a.getJSONObject(it) } } catch (e: Exception) {}
  }
  val b = badges
  // The licence badge reads the same way the guide card does: the date the check was made, from the
  // guide row the list already loaded, and the same words when there is no check. A badge that says
  // only "checked" is weaker than one that says when.
  val licToday = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())
  val licAt = g.verifiedAt
  val licLive = licAt != null && (g.verifyExpiresAt == null || g.verifyExpiresAt.take(10) >= licToday)
  Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
    Text(t("Trust and verification", "التوثيق والثقة"), fontWeight = FontWeight.Bold, fontSize = 15.sp)
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
      BadgeChip(if (licLive) t("Licence checked " + licAt!!.take(10), "الرخصة اتأكدت " + licAt!!.take(10)) else t("Licence number on file, not checked", "رقم الرخصة مسجل، مش متأكد منه"), licLive)
      BadgeChip(if (b?.optBoolean("identity_checked") == true) t("Identity confirmed", "الهوية مؤكدة") else t("Identity not confirmed yet", "الهوية لسه"), b?.optBoolean("identity_checked") == true)
    }
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
      BadgeChip(g.trips.toString() + " " + t("trips done", "رحلة خلصت"), g.trips > 0)
      val resp = b?.opt("avg_response_minutes")?.takeIf { it != JSONObject.NULL }?.toString()?.toDoubleOrNull()?.toInt()
      if (resp != null) BadgeChip(t("Replies in ~", "بيرد في حوالي ") + resp + t(" min", " دقيقة"), true)
      val canc = b?.opt("cancellation_rate")?.takeIf { it != JSONObject.NULL }?.toString()?.toDoubleOrNull()?.toInt()
      if (canc != null) BadgeChip(t("Cancels ", "بيلغي ") + canc + "%", canc < 10)
    }
    val video = b?.optString("intro_video")?.takeIf { it.isNotBlank() && it != "null" }
    if (video != null) {
      val c3 = LocalContext.current
      OutlinedButton(onClick = { try { c3.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, Uri.parse(video))) } catch (e: Exception) {} }, Modifier.fillMaxWidth()) {
        Text(t("Watch the guide's intro video", "شوف فيديو تعريفي من المرشد"))
      }
    }
    val rl = refs
    if (!rl.isNullOrEmpty()) {
      Text(t("References listed by the guide (not verified by us)", "توصيات ذكرها المرشد (مش متحقق منها)"), fontWeight = FontWeight.Bold, fontSize = 15.sp)
      rl.take(5).forEach { r ->
        Text("• " + r.getString("tourist_name") + ((if (r.isNull("note")) null else r.getString("note"))?.takeIf { it.isNotBlank() }?.let { ": " + it } ?: ""), fontSize = 13.sp)
      }
    }
  }
}

@OptIn(ExperimentalMaterial3Api::class)
/**
 * One quiet line at the top when a newer build is published: the version, one Arabic changelog line,
 * an update button and a "متأخر" button that silences it for a day. Checked once per app open, and
 * nothing here runs when the device is offline.
 */
@Composable
fun UpdateBanner(prefs: Prefs, modifier: Modifier = Modifier) {
  val ctx = LocalContext.current
  var info by remember { mutableStateOf<UpdateInfo?>(null) }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  val scope = rememberCoroutineScope()
  LaunchedEffect(Unit) {
    if (Update.snoozed(ctx)) return@LaunchedEffect
    info = withContext(kotlinx.coroutines.Dispatchers.IO) { Update.check(BuildConfig.VERSION_CODE) }
  }
  val i = info ?: return
  Card(modifier.padding(8.dp).fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFFFFF4D6))) {
    Column(Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
      Text(t("A new version is here", "فيه نسخة جديدة") + " " + i.versionName, fontWeight = FontWeight.Bold, fontSize = 15.sp, color = GoldDark)
      if (i.notes.isNotBlank()) Text(i.notes, fontSize = 13.sp, color = Color.DarkGray)
      err?.let { Text(it, fontSize = 13.sp, color = Color(0xFFB00020)) }
      Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button(enabled = !busy, onClick = {
          busy = true; err = null
          scope.launch {
            val f = withContext(kotlinx.coroutines.Dispatchers.IO) { Update.download(ctx, i) }
            busy = false
            if (f == null) err = Update.error ?: "مش عارف أنزّل التحديث دلوقتي." else Update.install(ctx, f)
          }
        }) { Text(if (busy) "..." else t("Update now", "حدّث دلوقتي")) }
        TextButton(onClick = { Update.snooze(ctx); info = null }) { Text(t("Later", "متأخر")) }
      }
    }
  }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GuideDetail(g: Guide, prefs: Prefs, onBack: () -> Unit, onSent: () -> Unit) {
  val ctx = LocalContext.current
  // A guide page opened, so the tourist is looking at a guide's contact: one placement here.
  LaunchedEffect(g.id) { Monetag.guideOpened(ctx); InterstitialAds.maybeShow(ctx, "guide_open") }
  var name by remember { mutableStateOf(prefs.touristName) }
  var contact by remember { mutableStateOf(prefs.touristContact) }
  var date by remember { mutableStateOf("") }
  var days by remember { mutableStateOf("1") }
  var people by remember { mutableStateOf("1") }
  var notes by remember { mutableStateOf("") }
  var showPicker by remember { mutableStateOf(false) }
  var showDays by remember { mutableStateOf(false) }
  var showPeople by remember { mutableStateOf(false) }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  val scope = rememberCoroutineScope()
  val d = days.toIntOrNull() ?: 0
  Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    TextButton(onClick = onBack) { Text(t("< Back", "رجوع >")) }
    Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
      Avatar(g.photo, g.name, 96)
      Column {
        Text(g.name, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Text(cityName(g.city), color = Color.DarkGray)
        RatingText(g)
        Text(I18n.count(g.trips, "trip", "trips", "رحلة", "رحلتين", "رحلات", "رحلة") + "  |  " + I18n.money(g.price) + " " + t("per day", "في اليوم"), fontSize = 13.sp)
      }
    }
    if (g.languages.isNotBlank()) Text(t("Languages: ", "اللغات: ") + g.languages)
    if (g.bio.isNotBlank()) Text(g.bio)
    BadgesSection(g)
    HorizontalDivider()
    Text(t("Request this guide", "اطلب المرشد ده"), fontSize = 18.sp, fontWeight = FontWeight.Bold)
    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text(t("Your name", "اسمك")) }, singleLine = true)
    OutlinedTextField(contact, { contact = it }, Modifier.fillMaxWidth(),
      label = { Text(t("WhatsApp or phone", "واتساب أو تليفون")) },
      supportingText = { Text(t("The guide you choose sees it when you send.", "المرشد اللي بتختاره بيشوفه أول ما تبعت."), fontSize = 12.sp) })
    OutlinedButton(onClick = { showPicker = true }, Modifier.fillMaxWidth()) { Text(if (date.isBlank()) t("Pick start date", "اختار تاريخ البداية") else I18n.date(date)) }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
      PickerField(t("Days", "الأيام"), I18n.num(days), { showDays = true }, Modifier.weight(1f))
      PickerField(t("People", "الأشخاص"), I18n.num(people), { showPeople = true }, Modifier.weight(1f))
    }
    if (showDays) PickerDialog(t("Days", "الأيام"), numberOptions(1, 30), (days.toIntOrNull() ?: 1) - 1,
      t("Type the number of days", "اكتب عدد الأيام"),
      onPick = { days = (it + 1).toString(); showDays = false },
      onManual = { days = digitsOnly(it).ifBlank { "1" }; showDays = false },
      onDismiss = { showDays = false })
    if (showPeople) PickerDialog(t("People", "الأشخاص"), numberOptions(1, 20), (people.toIntOrNull() ?: 1) - 1,
      t("Type how many people", "اكتب عدد الأشخاص"),
      onPick = { people = (it + 1).toString(); showPeople = false },
      onManual = { people = digitsOnly(it).ifBlank { "1" }; showPeople = false },
      onDismiss = { showPeople = false })
    OutlinedTextField(notes, { notes = it }, Modifier.fillMaxWidth(), label = { Text(t("Where do you want to go? Any notes", "عايز تروح فين؟ أي ملاحظات")) }, minLines = 2)
    Text(t("Estimated total: ", "الإجمالي التقريبي: ") + I18n.money(g.price * d) + t("  (cash, paid to the guide directly)", "  (كاش للمرشد مباشرة)"), fontWeight = FontWeight.Bold, color = GoldDark)
    Text(t("Pay your guide in cash. The app records the trip and the rating.", "ادفع للمرشد كاش. التطبيق بيسجل الرحلة والتقييم."), fontSize = 13.sp, color = Color.DarkGray)
    err?.let { Text(it, color = Color.Red) }
    Button(
      onClick = {
        busy = true; err = null
        scope.launch {
          try {
            prefs.touristName = name; prefs.touristContact = contact
            Api.book(g.id, name.trim(), contact.trim(), prefs.touristKey, date, d, people.toIntOrNull() ?: 1, notes.trim())
            // The request was accepted by the server: the placement after it.
            Monetag.bookingSent(ctx)
            InterstitialAds.maybeShow(ctx, "booking_sent")
            onSent()
          } catch (e: Exception) { err = e.message ?: "error" }
          busy = false
        }
      },
      enabled = !busy && name.trim().length >= 2 && contact.trim().length >= 5 && date.isNotBlank() && d in 1..60,
      modifier = Modifier.fillMaxWidth().height(52.dp)
    ) { Text(if (busy) "..." else t("Send request", "ابعت الطلب"), fontSize = 17.sp) }
    Spacer(Modifier.height(24.dp))
  }
  if (showPicker) {
    val st = rememberDatePickerState()
    DatePickerDialog(onDismissRequest = { showPicker = false }, confirmButton = {
      TextButton(onClick = {
        st.selectedDateMillis?.let { date = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = java.util.TimeZone.getTimeZone("UTC") }.format(Date(it)) }
        showPicker = false
      }) { Text("OK") }
    }) { DatePicker(st) }
  }
}

@Composable
fun StatusChip(status: String) {
  val (txt, col) = when (status) {
    "requested" -> t("Waiting for guide", "مستني المرشد") to Color(0xFFB26A00)
    "accepted" -> t("Accepted", "اتقبل") to Color(0xFF1B7F3B)
    "declined" -> t("Declined", "مرفوض") to Color(0xFFB00020)
    "completed" -> t("Completed", "خلصت") to Color(0xFF1565C0)
    else -> status to Color.Gray
  }
  Text(txt, color = Color.White, modifier = Modifier.clip(RoundedCornerShape(50)).background(col).padding(10.dp, 3.dp), fontSize = 12.sp)
}

@Composable
fun TripsScreen(prefs: Prefs, onFindGuide: () -> Unit = {}) {
  var list by remember { mutableStateOf<List<Booking>>(emptyList()) }
  var loading by remember { mutableStateOf(true) }
  var err by remember { mutableStateOf<String?>(null) }
  var reload by remember { mutableStateOf(0) }
  val scope = rememberCoroutineScope()
  LaunchedEffect(reload) {
    loading = true; err = null
    try { list = Api.myBookings(prefs.touristKey) } catch (e: Exception) { err = e.message }
    loading = false
  }
  var complaining by remember { mutableStateOf(false) }
  if (complaining) {
    ComplaintScreen(prefs, "tourist", null, onClose = { complaining = false })
    return
  }
  Column(Modifier.fillMaxSize().padding(12.dp)) {
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
      Text(t("My trips", "رحلاتي"), fontSize = 20.sp, fontWeight = FontWeight.Bold)
      TextButton(onClick = { reload++ }) { Text(t("Refresh", "تحديث")) }
    }
    if (loading) Box(Modifier.fillMaxWidth().padding(24.dp), Alignment.Center) { CircularProgressIndicator(color = Gold) }
    else if (err != null) Text(err!!, color = Color.Red)
    else if (list.isEmpty()) Column(Modifier.fillMaxWidth().padding(top = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
      Text(t("No trips yet", "مفيش رحلات لسه"), fontSize = 17.sp, fontWeight = FontWeight.Bold)
      Text(t("Pick a guide and send a request, or send a request to the city and let an approved guide take it.", "اختار مرشد وابعت طلب، أو ابعت طلب للمدينة وخلّي مرشد معتمد ياخده."),
        Modifier.padding(top = 6.dp, bottom = 12.dp), color = Color.Gray, fontSize = 14.sp)
      Button(onClick = onFindGuide) { Text(t("Find a guide", "دوّر على مرشد")) }
    }
    else LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
      items(list, key = { it.id }) { b ->
        var stars by remember { mutableStateOf(0) }
        var review by remember { mutableStateOf("") }
        Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
          Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) { Text(b.guideName, fontWeight = FontWeight.Bold, fontSize = 17.sp); StatusChip(b.status) }
            Text(I18n.date(b.start) + "  |  " + I18n.count(b.days, "day", "days", "يوم", "يومين", "أيام", "يوم") + "  |  " + I18n.count(b.people, "person", "people", "شخص", "شخصين", "أفراد", "شخص") + (if (b.price > 0) "  |  " + I18n.money(b.price) + " " + t("cash", "كاش") else ""), fontSize = 13.sp)
            if (b.price <= 0) Text(t("Price to agree with the guide, in cash.", "السعر هتتفق عليه مع المرشد، كاش."), fontSize = 13.sp, color = Color.DarkGray)
            if (b.guidePhone != null) {
              Text(t("Guide contact: ", "تواصل مع المرشد: ") + b.guidePhone, color = GoldDark, fontWeight = FontWeight.Bold)
              val c2 = LocalContext.current
              OutlinedButton(onClick = { try { c2.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, Uri.parse("https://wa.me/" + b.guidePhone.filter { ch -> ch.isDigit() }))) } catch (e: Exception) {} }) { Text(t("Open WhatsApp", "افتح واتساب")) }
            }
            if (b.status == "requested" || b.status == "accepted") {
              TextButton(onClick = { scope.launch { try { Api.cancelBooking(b.id, prefs.touristKey); reload++ } catch (e: Exception) { err = e.message } } }) { Text(t("Cancel this trip", "إلغاء الرحلة"), color = Color(0xFFB00020)) }
            }
            // A refused request stays on the screen, because the tourist sent it and needs to know it
            // happened. What it must not do is leave him with nowhere to go, so the row carries the next
            // step: back to the guides with a different one.
            if (b.status == "declined") {
              Text(t("This guide could not take your trip.", "المرشد ده مقدرش ياخد رحلتك."), fontSize = 13.sp, color = Color(0xFFB00020))
              Button(onClick = onFindGuide) { Text(t("Find another guide", "دوّر على مرشد تاني")) }
            }
            if (b.status == "completed" && b.rating == null) {
              Text(t("Rate your guide", "قيّم المرشد"), fontWeight = FontWeight.Bold)
              Row { for (i in 1..5) IconButton(onClick = { stars = i }) { Icon(Icons.Filled.Star, null, tint = if (i <= stars) Gold else Color.LightGray) } }
              OutlinedTextField(review, { review = it }, Modifier.fillMaxWidth(), label = { Text(t("Comment (optional)", "تعليق (اختياري)")) })
              Button(onClick = { scope.launch { try { Api.rate(b.id, prefs.touristKey, stars, review); reload++ } catch (e: Exception) { err = e.message } } }, enabled = stars > 0) { Text(t("Submit rating", "ابعت التقييم")) }
            } else if (b.rating != null) {
              Text(t("Your rating: ", "تقييمك: ") + b.rating + " / 5" + (b.review?.let { "  -  " + it } ?: ""), fontSize = 13.sp)
            }
          }
        }
      }
    }
  }
}

@Composable
fun GuideArea(prefs: Prefs) {
  var gid by remember { mutableStateOf(prefs.guideId) }
  var gkey by remember { mutableStateOf(prefs.guideKey) }
  if (gid.isBlank()) GuideRegister(prefs) { id, key -> gid = id; gkey = key }
  else GuideDashboard(gid, gkey, onLogout = { prefs.guideId = ""; prefs.guideKey = ""; gid = ""; gkey = "" })
}

@Composable
fun GuideRegister(prefs: Prefs, onDone: (String, String) -> Unit) {
  val ctx = LocalContext.current
  var name by remember { mutableStateOf("") }
  var city by remember { mutableStateOf(CITIES[0]) }
  var langs by remember { mutableStateOf("") }
  var price by remember { mutableStateOf("") }
  var showCity by remember { mutableStateOf(false) }
  var license by remember { mutableStateOf("") }
  var phone by remember { mutableStateOf("") }
  var bio by remember { mutableStateOf("") }
  var photo by remember { mutableStateOf<String?>(null) }
  var busy by remember { mutableStateOf(false) }
  var err by remember { mutableStateOf<String?>(null) }
  // The three statements from the legal document, each on its own. None is ticked for anybody.
  var gLicensed by remember { mutableStateOf(false) }
  var gVerify by remember { mutableStateOf(false) }
  var gShown by remember { mutableStateOf(false) }
  val scope = rememberCoroutineScope()
  val pick = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
    if (uri != null) try { ctx.contentResolver.openInputStream(uri)?.use { photo = encodePhoto(it.readBytes()) } } catch (e: Exception) { err = e.message }
  }
  Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    Text(t("Register as a guide", "سجّل كمرشد"), fontSize = 22.sp, fontWeight = FontWeight.Bold)
    // A person reads every registration before it is listed. The licence number is what they look at,
    // so the sentence says exactly that and does not claim a check the flow does not perform.
    Text(t("A person reads every registration before it is listed. Enter your own current licence number; that is what we look at.",
           "كل تسجيل بيتراجع من شخص قبل ما يظهر. اكتب رقم رخصتك السارية، وهو اللي بنبص عليه."), color = GoldDark)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
      Avatar(photo, name.ifBlank { "?" }, 80)
      OutlinedButton(onClick = { pick.launch("image/*") }) { Text(if (photo == null) t("Add your photo", "ضيف صورتك") else t("Change photo", "غيّر الصورة")) }
    }
    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text(t("Full name", "الاسم بالكامل")) }, singleLine = true)
    PickerField(t("City", "المدينة"), cityName(city), { showCity = true })
    if (showCity) CityPickerDialog(t("City", "المدينة"), city, { city = it; showCity = false }, { showCity = false })
    LangChips(t("Languages you guide in", "اللغات اللي بترشد بيها"),
      langs.split(",").map { it.trim() }.filter { it.isNotBlank() },
      onToggle = { code ->
        val cur = langs.split(",").map { it.trim() }.filter { it.isNotBlank() }.toMutableList()
        val hit = cur.firstOrNull { it.equals(code, true) }
        if (hit != null) cur.remove(hit) else cur.add(code)
        langs = cur.joinToString(", ")
      })
    // Free typing, not a wheel of fixed prices: the server takes any whole number, so the field takes
    // any whole number, and the guide sets his own rate.
    OutlinedTextField(price, { price = digitsOnly(it) }, Modifier.fillMaxWidth(),
      label = { Text(t("Price per day (EGP)", "السعر في اليوم (جنيه)")) },
      supportingText = { Text(t("Write your own number.", "اكتب الرقم اللي تحبه."), fontSize = 12.sp) },
      keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number), singleLine = true)
    // The server refuses anything that is not 5 to 12 digits. The button has to say the same thing
    // before the tap, in Arabic, instead of letting a guide send "abc" and read a server error in English.
    val lic = license.trim()
    val licOk = lic.length in 5..12 && lic.all { it.isDigit() }
    OutlinedTextField(license, { license = it }, Modifier.fillMaxWidth(),
      label = { Text(t("Tourist guide license number", "رقم رخصة المرشد السياحي")) },
      supportingText = { Text(t("5 to 12 digits.", "من ٥ لـ١٢ رقم."), fontSize = 12.sp) },
      isError = license.isNotBlank() && !licOk, singleLine = true)
    if (license.isNotBlank() && !licOk) Text(t("A licence number is 5 to 12 digits.", "رقم الرخصة لازم يكون من ٥ لـ١٢ رقم."), color = Color(0xFFB00020), fontSize = 12.sp)
    OutlinedTextField(phone, { phone = it }, Modifier.fillMaxWidth(),
      label = { Text(t("WhatsApp / phone", "واتساب / تليفون")) },
      supportingText = { Text(t("Shown only to tourists you accept.", "بيظهر بس للسياح اللي بتقبلهم."), fontSize = 12.sp) }, singleLine = true)
    OutlinedTextField(bio, { bio = it }, Modifier.fillMaxWidth(), label = { Text(t("About you and the places you cover", "نبذة عنك والأماكن اللي بتغطيها")) }, minLines = 3)
    // The words are the legal document's, not written here.
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
      Checkbox(gLicensed, { gLicensed = it })
      Text(t("I declare that I am a tourist guide licensed by the Ministry of Tourism and Antiquities and registered with the Guides' Syndicate, and that the licence number I wrote is correct.",
             "أُقرّ إني مرشد سياحي مرخّص من وزارة السياحة والآثار ومقيّد في نقابة المرشدين، وإن رقم الرخصة اللي كتبته صح."), fontSize = 13.sp)
    }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
      Checkbox(gVerify, { gVerify = it })
      Text(t("I agree that you verify my licence number and record the result and its date.",
             "موافق إنكم تتحققوا من رقم رخصتي، وتسجلوا نتيجة التحقق وتاريخه."), fontSize = 13.sp)
    }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
      Checkbox(gShown, { gShown = it })
      Text(t("I agree that my name, city, languages, price, bio and photo appear to tourists.",
             "موافق إن اسمي ومدينتي ولغاتي وسعري ونبذتي وصورتي تظهر للسايحين."), fontSize = 13.sp)
    }
    // Where the data goes, said plainly before the send button, with the policy one tap away.
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(2.dp)) {
      Text(t("Your data is stored on servers outside Egypt so we can run the service. By registering you agree to that. You can ask us to delete your data at any time.",
             "بياناتك بتتخزن على سيرفرات خارج مصر عشان نقدر نشغّل الخدمة. لما تسجل، انت موافق على كده. تقدر تطلب حذف بياناتك في أي وقت."), fontSize = 13.sp, color = Color.DarkGray)
      TextButton(onClick = { openUrl(ctx, PUBLIC_PRIVACY_URL) }, contentPadding = PaddingValues(0.dp)) {
        Text(t("Privacy policy", "سياسة الخصوصية"), fontSize = 13.sp, color = GoldDark)
      }
    }
    err?.let { Text(it, color = Color.Red) }
    Button(
      onClick = {
        // A greyed-out button tells a guide nothing. It stays live and names the field that is missing.
        val missing = when {
          name.trim().length < 2 -> I18n.tr("Write your full name.", "اكتب اسمك بالكامل.")
          langs.isBlank() -> I18n.tr("Choose at least one language.", "اختار لغة واحدة على الأقل.")
          (price.toIntOrNull() ?: 0) < 1 -> I18n.tr("Write your price per day.", "اكتب سعرك في اليوم.")
          !licOk -> I18n.tr("A licence number is 5 to 12 digits.", "رقم الرخصة لازم يكون من ٥ لـ١٢ رقم.")
          phone.trim().length < 7 -> I18n.tr("Write a phone number we can reach you on.", "اكتب رقم تليفون نوصلك عليه.")
          !(gLicensed && gVerify && gShown) -> I18n.tr("Tick the three statements before sending.", "علّم على التلات إقرارات قبل الإرسال.")
          else -> null
        }
        if (missing != null) { err = missing; return@Button }
        busy = true; err = null
        scope.launch {
          try {
            val key = UUID.randomUUID().toString().replace("-", "").take(16)
            val id = Api.registerGuide(name.trim(), city, bio.trim(), langs.trim(), price.toInt(), license.trim(), phone.trim(), photo, key)
            prefs.guideId = id; prefs.guideKey = key
            // The guide's three statements are on record before the registration is sent, with the
            // version of each document and the hash of the words that were on screen.
            try {
              Api.recordConsentFull(prefs.installId, "guide", TERMS_VERSION, PRIVACY_VER, GATE_VER, GUIDE_VER,
                gateTextSha256(), appVersion(ctx), android.os.Build.MODEL, System.currentTimeMillis())
            } catch (e: Exception) { }
            onDone(id, key)
          } catch (e: Exception) {
            val m = e.message ?: "error"
            err = if (m.contains("licence number must be")) I18n.tr("A licence number is 5 to 12 digits.", "رقم الرخصة لازم يكون من ٥ لـ١٢ رقم.") else m
          }
          busy = false
        }
      },
      enabled = !busy,
      modifier = Modifier.fillMaxWidth().height(52.dp)
    ) { Text(if (busy) "..." else t("Send for review", "ابعت للمراجعة"), fontSize = 17.sp) }
    Spacer(Modifier.height(24.dp))
  }
}

@Composable
fun GuideDashboard(id: String, key: String, onLogout: () -> Unit) {
  var state by remember { mutableStateOf<org.json.JSONObject?>(null) }
  var list by remember { mutableStateOf<List<Booking>>(emptyList()) }
  var err by remember { mutableStateOf<String?>(null) }
  var reload by remember { mutableStateOf(0) }
  var loading by remember { mutableStateOf(true) }
  val scope = rememberCoroutineScope()
  LaunchedEffect(reload) {
    loading = true; err = null
    try {
      state = Api.guideState(id, key)
      list = if (state?.optString("status") == "approved") Api.guideRequests(id, key) else emptyList()
    } catch (e: Exception) { err = e.message }
    loading = false
  }
  val status = state?.optString("status") ?: ""
  var complaining by remember { mutableStateOf(false) }
  var deleting by remember { mutableStateOf(false) }
  if (complaining) {
    ComplaintScreen(Prefs(LocalContext.current), "guide", id, onClose = { complaining = false })
    return
  }
  if (deleting) {
    DeleteDataScreen(Prefs(LocalContext.current)) { deleting = false }
    return
  }
  Column(Modifier.fillMaxSize().padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
      Text(t("Guide area", "منطقة المرشد"), fontSize = 20.sp, fontWeight = FontWeight.Bold)
      TextButton(onClick = { reload++ }) { Text(t("Refresh", "تحديث")) }
    }
    HelpCard(onComplaint = { complaining = true }, onDelete = { deleting = true })
    if (loading) Box(Modifier.fillMaxWidth().padding(24.dp), Alignment.Center) { CircularProgressIndicator(color = Gold) }
    err?.let { Text(it, color = Color.Red) }
    if (!loading && state == null && err == null) Text(t("Profile not found.", "الملف مش موجود."))
    when (status) {
      "pending" -> Card(colors = CardDefaults.cardColors(containerColor = Color(0xFFFFF3CD))) { Text(t("Your details are under review. You will appear to tourists once approved.", "بياناتك تحت المراجعة. هتظهر للسياح بعد الموافقة."), Modifier.padding(14.dp)) }
      "rejected" -> Card(colors = CardDefaults.cardColors(containerColor = Color(0xFFFFE0E0))) { Text(t("Your registration was not approved.", "طلب التسجيل ماتوافقش عليه."), Modifier.padding(14.dp)) }
      "suspended" -> Card(colors = CardDefaults.cardColors(containerColor = Color(0xFFFFE0E0))) { Text(t("Your profile is suspended.", "الملف موقوف."), Modifier.padding(14.dp)) }
      "approved" -> {
        var showTrust by remember { mutableStateOf(false) }
        val rc = state!!.optInt("rating_count"); val rs = state!!.optInt("rating_sum")
        // Every digit on this line follows the language on screen. It used to print a Latin 0 for trips
        // and a Latin "4.5 / 5 (2)" for the rating, on the same Arabic screen that writes ٢٤ and ٤٦٨ in
        // Arabic-Indic digits, which reads as a half-translated app.
        val tripsLine = I18n.count(state!!.optInt("trips_count"), "trip", "trips", "رحلة", "رحلتين", "رحلات", "رحلة")
        val ratingLine = if (rc > 0)
          I18n.num(String.format(Locale.US, "%.1f", rs.toDouble() / rc)) + " / " + I18n.num(5) + " (" + I18n.num(rc) + ")"
        else t("no ratings yet", "لسه مفيش تقييمات")
        Text(t("Approved. ", "معتمد. ") + tripsLine + "  |  " + ratingLine, color = GoldDark, fontWeight = FontWeight.Bold)
        OutlinedButton(onClick = { showTrust = true }, Modifier.fillMaxWidth()) { Text(t("Verification, intro video and references", "التوثيق وفيديو التعريف والتوصيات")) }
        if (showTrust) GuideTrustDialog(key) { showTrust = false }
        OpenRequestsSection(id, key) { reload++ }
        // Requests he turned down are not work to do, so they leave the actionable list and sit under a
        // history heading instead of competing with the ones still waiting for an answer.
        val active = list.filter { it.status != "declined" }
        val history = list.filter { it.status == "declined" }
        Text(t("Your bookings", "حجوزاتك"), fontWeight = FontWeight.Bold, fontSize = 15.sp)
        if (active.isEmpty()) Text(t("No bookings yet.", "مفيش حجوزات لسه."), color = Color.Gray)
        LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
          items(active, key = { it.id }) { b ->
            Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(2.dp)) {
              Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) { Text(b.tourist, fontWeight = FontWeight.Bold, fontSize = 17.sp); StatusChip(b.status) }
                Text(I18n.date(b.start) + "  |  " + I18n.count(b.days, "day", "days", "يوم", "يومين", "أيام", "يوم") + "  |  " + I18n.count(b.people, "person", "people", "شخص", "شخصين", "أفراد", "شخص") + (if (b.price > 0) "  |  " + I18n.money(b.price) + " " + t("cash", "كاش") else ""), fontSize = 13.sp)
            if (b.price <= 0) Text(t("Price to agree with the guide, in cash.", "السعر هتتفق عليه مع المرشد، كاش."), fontSize = 13.sp, color = Color.DarkGray)
                Text(t("Contact: ", "تواصل: ") + b.contact)
                if (b.notes.isNotBlank()) Text(b.notes, fontSize = 13.sp, color = Color.DarkGray)
                if (b.rating != null) Text(t("Rating: ", "التقييم: ") + b.rating + " / 5" + (b.review?.let { "  -  " + it } ?: ""), fontSize = 13.sp)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                  fun act(s: String) { scope.launch { try { Api.setStatus(id, key, b.id, s); reload++ } catch (e: Exception) { err = e.message } } }
                  if (b.status == "requested") { Button(onClick = { act("accepted") }) { Text(t("Accept", "اقبل")) }; OutlinedButton(onClick = { act("declined") }) { Text(t("Decline", "ارفض")) } }
                  if (b.status == "accepted") Button(onClick = { act("completed") }) { Text(t("Trip done, cash received", "الرحلة خلصت واستلمت الكاش")) }
                }
              }
            }
          }
          if (history.isNotEmpty()) {
            item { Text(t("Declined requests", "طلبات رفضتها"), fontWeight = FontWeight.Bold, fontSize = 14.sp, color = Color.Gray, modifier = Modifier.padding(top = 10.dp)) }
            items(history, key = { it.id }) { b ->
              Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFFF4F4F4))) {
                Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                  Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) { Text(b.tourist, fontSize = 15.sp); StatusChip(b.status) }
                  Text(I18n.date(b.start) + "  |  " + I18n.count(b.people, "person", "people", "شخص", "شخصين", "أفراد", "شخص"), fontSize = 12.sp, color = Color.Gray)
                }
              }
            }
          }
        }
      }
    }
    Spacer(Modifier.weight(1f, fill = false))
    OutlinedButton(onClick = onLogout, modifier = Modifier.fillMaxWidth()) {
      Text(t("Sign out of this guide profile", "اخرج من ملف المرشد"), color = Color.Gray)
    }
    // Removing the profile is the guide's own decision, so it is here and not only in the owner panel.
    var confirmDelete by remember { mutableStateOf(false) }
    var delErr by remember { mutableStateOf<String?>(null) }
    TextButton(onClick = { confirmDelete = true }, modifier = Modifier.fillMaxWidth()) {
      Text(t("Delete my guide profile", "امسح ملف المرشد"), color = Color(0xFF8B0000), fontSize = 13.sp)
    }
    delErr?.let { Text(it, color = Color.Red, fontSize = 13.sp) }
    if (confirmDelete) {
      AlertDialog(
        onDismissRequest = { confirmDelete = false },
        title = { Text(t("Delete this profile?", "تمسح الملف ده؟"), fontWeight = FontWeight.Bold, color = GoldDark) },
        text = { Text(t("It disappears from the app for tourists. Bookings already made stay with the tourists.",
                        "هيختفي من التطبيق للسياح. الحجوزات اللي اتأكدت بتفضل مع السياح."), fontSize = 14.sp) },
        confirmButton = { Button(colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF8B0000)),
          onClick = { confirmDelete = false; scope.launch {
            try { Api.deleteGuide(id, key); onLogout() } catch (e: Exception) { delErr = e.message } } }) { Text(t("Delete", "امسح")) } },
        dismissButton = { TextButton(onClick = { confirmDelete = false }) { Text(t("Cancel", "إلغاء")) } }
      )
    }
  }
}

@Composable
fun OpenRequestsSection(gid: String, gkey: String, onAccepted: () -> Unit) {
  var open by remember { mutableStateOf<List<JSONObject>?>(null) }
  var accepting by remember { mutableStateOf<JSONObject?>(null) }
  var revealed by remember { mutableStateOf<Triple<String, String, String>?>(null) }
  var err by remember { mutableStateOf<String?>(null) }
  var reload by remember { mutableStateOf(0) }
  val scope = rememberCoroutineScope()
  LaunchedEffect(reload) {
    try { val a = Api.openRequests(gid, gkey); open = (0 until a.length()).map { a.getJSONObject(it) } } catch (e: Exception) { open = emptyList() }
  }
  val list = open ?: return
  Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    Text(t("Open trip requests", "طلبات رحلات مفتوحة"), fontWeight = FontWeight.Bold, fontSize = 16.sp)
    if (list.isEmpty()) Text(t("No open requests right now.", "مفيش طلبات مفتوحة دلوقتي."), color = Color.Gray, fontSize = 13.sp)
    list.forEach { o ->
      Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFFF7F2E3))) {
        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
          Text((if (o.isNull("city")) t("Any city", "أي مدينة") else cityName(o.getString("city"))) + "  |  " + I18n.date(o.getString("start_date")) + "  |  " + I18n.count(o.getInt("days"), "day", "days", "يوم", "يومين", "أيام", "يوم") + "  |  " + I18n.count(o.getInt("people"), "person", "people", "شخص", "شخصين", "أفراد", "شخص"), fontWeight = FontWeight.Bold, fontSize = 14.sp)
          Button(onClick = { accepting = o }, Modifier.fillMaxWidth()) { Text(t("Accept this request", "اقبل الطلب ده")) }
        }
      }
    }
    err?.let { Text(it, color = Color.Red, fontSize = 13.sp) }
  }
  val acc = accepting
  if (acc != null) {
    var price by remember { mutableStateOf("") }
    var showPrice by remember { mutableStateOf(false) }
    AlertDialog(onDismissRequest = { accepting = null },
      confirmButton = { Button(onClick = {
        scope.launch {
          try {
            val r = Api.acceptOpenRequest(gid, gkey, acc.getString("id"), price.toIntOrNull() ?: 0)
            accepting = null; revealed = (r.getString("tourist_name") + "\u0000" + r.getString("tourist_contact") + "\u0000" + r.optString("notes", "")).split("\u0000").let { Triple(it[0], it[1], it[2]) }; reload++; onAccepted()
          } catch (e: Exception) { err = e.message; accepting = null }
        }
      }, enabled = (price.toIntOrNull() ?: 0) > 0) { Text(t("Confirm", "أكد")) } },
      dismissButton = { TextButton(onClick = { accepting = null }) { Text(t("Cancel", "إلغاء")) } },
      title = { Text(t("Accept request", "قبول الطلب")) },
      text = {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
          Text(t("Set the total price in EGP. Once you accept, you get the tourist's contact and the request is yours.", "حدد السعر الإجمالي بالجنيه. أول ما تقبل، بيانات السائح هتظهرلك والطلب يبقى بتاعك."), fontSize = 14.sp)
          PickerField(t("Total price (EGP)", "السعر الإجمالي (جنيه)"), I18n.num(price.ifBlank { "0" }), { showPrice = true })
          if (showPrice) PickerDialog(t("Total price (EGP)", "السعر الإجمالي (جنيه)"), numberOptions(100, 5000, 50),
            ((price.toIntOrNull() ?: 100) - 100) / 50,
            t("Type the total", "اكتب الإجمالي"),
            onPick = { price = (100 + it * 50).toString(); showPrice = false },
            onManual = { price = digitsOnly(it).ifBlank { "100" }; showPrice = false },
            onDismiss = { showPrice = false })
        }
      })
  }
  revealed?.let { (n, c, note) ->
    AlertDialog(onDismissRequest = { revealed = null }, confirmButton = { TextButton(onClick = { revealed = null }) { Text(t("OK", "تمام")) } },
      title = { Text(t("Request is yours", "الطلب بتاعك")) },
      text = { Text(t("Tourist: ", "السائح: ") + n + "\n" + t("Contact: ", "تواصل: ") + c + (if (note.isNotBlank()) "\n" + t("Notes: ", "ملاحظات: ") + note else "")) })
  }
}

@Composable
fun GuideTrustDialog(key: String, onClose: () -> Unit) {
  val ctx = LocalContext.current
  val scope = rememberCoroutineScope()
  var video by remember { mutableStateOf("") }
  var refName by remember { mutableStateOf("") }
  var refNote by remember { mutableStateOf("") }
  var refContact by remember { mutableStateOf("") }
  var msg by remember { mutableStateOf<String?>(null) }
  var err by remember { mutableStateOf<String?>(null) }
  AlertDialog(onDismissRequest = onClose, confirmButton = {}, dismissButton = { TextButton(onClick = onClose) { Text(t("Close", "اقفل")) } },
    title = { Text(t("Build trust", "قوّي ملفك")) }, text = {
      Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(t("More proof, more bookings.", "كل ما تثبت أكتر، كل ما تحصل حجوزات أكتر."), fontSize = 13.sp, color = GoldDark)
        // The licence is not photographed. A card image is an identity document, so the app asks for
        // nothing of the kind. What we hold is the licence number, whether it was checked, and the date
        // of the check, and this screen says exactly that. Nothing here can upload an image.
        Text(t("Your licence number is on file. We record whether it was checked and the date of the check. We do not take photos of the card.",
               "رقم رخصتك محفوظ عندنا، وبنحفظ هل اتأكدنا منه ولا لسه وتاريخ التأكد. إحنا مش بناخد صور للكارنيه."), fontSize = 13.sp)
        OutlinedTextField(video, { video = it }, Modifier.fillMaxWidth(), label = { Text(t("Intro video link (YouTube etc.)", "لينك فيديو تعريفي (يوتيوب مثلاً)")) }, singleLine = true)
        Button(onClick = {
          scope.launch { try { Api.addMedia(key, null, video.trim()); msg = "ok"; err = null } catch (e: Exception) { err = e.message } }
        }, Modifier.fillMaxWidth(), enabled = video.trim().length > 8) { Text(t("Save intro video", "احفظ الفيديو التعريفي")) }
        HorizontalDivider()
        Text(t("Add a reference from a tourist who travelled with you", "ضيف توصية من سائح سافر معاك"), fontWeight = FontWeight.Bold, fontSize = 14.sp)
        OutlinedTextField(refName, { refName = it }, Modifier.fillMaxWidth(), label = { Text(t("Tourist name", "اسم السائح")) }, singleLine = true)
        OutlinedTextField(refContact, { refContact = it }, Modifier.fillMaxWidth(), label = { Text(t("Their contact (not shown)", "وسيلة تواصلهم (مش بتظهر)")) }, singleLine = true)
        OutlinedTextField(refNote, { refNote = it }, Modifier.fillMaxWidth(), label = { Text(t("What they say about you", "بيقولوا عنك إيه")) })
        Button(onClick = {
          scope.launch { try { Api.addReference(key, refName.trim(), refContact.trim(), refNote.trim()); refName = ""; refNote = ""; refContact = ""; msg = "ok"; err = null } catch (e: Exception) { err = e.message } }
        }, Modifier.fillMaxWidth(), enabled = refName.trim().length >= 2) { Text(t("Add reference", "ضيف التوصية")) }
        msg?.let { Text(t("Saved.", "اتحفظ."), color = GoldDark, fontWeight = FontWeight.Bold) }
        err?.let { Text(it, color = Color.Red) }
      }
    })
}

@Composable
fun LanguageDialog(onPick: (String) -> Unit, onClose: () -> Unit) {
  val langs = remember { I18n.all() }
  AlertDialog(onDismissRequest = onClose, confirmButton = { TextButton(onClick = onClose) { Text("OK") } },
    title = { Text("Language / اللغة") },
    text = { LazyColumn(Modifier.heightIn(max = 420.dp)) { items(langs) { (code, name) ->
      Text(name + "  (" + code + ")", Modifier.fillMaxWidth().clickable { onPick(code) }.padding(vertical = 10.dp), fontWeight = if (code == I18n.lang) FontWeight.Bold else FontWeight.Normal)
    } } })
}
