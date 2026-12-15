/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.egyptguide

import android.view.ViewGroup
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.style.expressions.Expression
import org.maplibre.android.style.layers.CircleLayer
import org.maplibre.android.style.layers.PropertyFactory
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.GeoJsonOptions
import org.maplibre.android.style.sources.GeoJsonSource

data class Place(val name: String, val nameAr: String, val city: String, val lat: Double, val lon: Double, val about: String)

/** One place from the OpenStreetMap extract shipped in assets. */
data class MapPlace(val lat: Double, val lon: Double, val name: String, val nameAr: String, val cat: String,
  /** A description that comes from Wikipedia or Wikidata and was matched to this exact place. Empty when there is none. */
  val desc: String = "", val descAr: String = "",
  /** The governorate this point falls in, taken from Egypt's ADM1 boundaries. */
  val gov: String = "",
  /** True when the point was outside every boundary polygon and the governorate is the nearest one, not a match. */
  val govDerived: Boolean = false)

/** The hand-written places that were on the map before the OSM extract, kept as they were. */
val PLACES = listOf(
  Place("Giza Pyramids", "أهرامات الجيزة", "Giza", 29.9792, 31.1342, "The last of the Seven Wonders of the ancient world still standing."),
  Place("Grand Egyptian Museum", "المتحف المصري الكبير", "Giza", 29.9947, 31.1190, "The largest archaeological museum in the world, next to the Pyramids."),
  Place("Khan el-Khalili", "خان الخليلي", "Cairo", 30.0477, 31.2625, "Cairo's old bazaar: spices, lamps, silver and cafes."),
  Place("Citadel of Saladin", "قلعة صلاح الدين", "Cairo", 30.0287, 31.2611, "Medieval fortress with the Muhammad Ali Mosque and a city view."),
  Place("Karnak Temple", "معبد الكرنك", "Luxor", 25.7188, 32.6573, "The biggest ancient temple complex in Egypt."),
  Place("Valley of the Kings", "وادي الملوك", "Luxor", 25.7402, 32.6014, "Royal tombs of the New Kingdom pharaohs."),
  Place("Luxor Temple", "معبد الأقصر", "Luxor", 25.6995, 32.6391, "Temple on the Nile, beautiful at night."),
  Place("Abu Simbel", "أبو سمبل", "Aswan", 22.3372, 31.6258, "Two rock temples of Ramesses II, far south near the Sudan border."),
  Place("Philae Temple", "معبد فيلة", "Aswan", 24.0250, 32.8844, "Island temple of Isis, reached by small boat."),
  Place("Edfu Temple", "معبد إدفو", "Aswan", 24.9780, 32.8736, "Best preserved temple in Egypt, on the way between Luxor and Aswan."),
  Place("Bibliotheca Alexandrina", "مكتبة الإسكندرية", "Alexandria", 31.2089, 29.9092, "Modern library on the Mediterranean, built near the ancient one."),
  Place("Qaitbay Citadel", "قلعة قايتباي", "Alexandria", 31.2140, 29.8856, "15th century fort on the site of the ancient lighthouse."),
  Place("Ras Mohammed", "رأس محمد", "Sharm El Sheikh", 27.7330, 34.2570, "National park with some of the best snorkeling and diving in the Red Sea."),
  Place("Saint Catherine's Monastery", "دير سانت كاترين", "Sharm El Sheikh", 28.5561, 33.9760, "Monastery at the foot of Mount Sinai."),
  Place("Blue Hole", "الثقب الأزرق", "Dahab", 28.5722, 34.5372, "Famous dive and snorkel spot."),
  Place("Shali Fortress", "قلعة شالي", "Siwa", 29.2032, 25.5195, "Mud-brick old town in the Siwa oasis."),
  Place("Wadi El Rayan", "وادي الريان", "Fayoum", 29.2615, 30.4106, "Desert lakes, waterfalls and dunes near Cairo.")
)

// The order here is the order of the chips, most useful first.
val MAP_CATS = listOf("ancient", "attraction", "museum", "historic", "fort", "viewpoint", "nature", "beach", "worship", "family", "gallery")

@Composable
fun mapCatLabel(c: String): String = when (c) {
  "ancient" -> t("Ancient sites", "آثار")
  "attraction" -> t("Attractions", "أماكن جذب")
  "museum" -> t("Museums", "متاحف")
  "historic" -> t("Historic", "تاريخية")
  "fort" -> t("Forts and palaces", "قِلاع وقصور")
  "viewpoint" -> t("Viewpoints", "مناظر")
  "nature" -> t("Nature", "محميات وطبيعة")
  "beach" -> t("Beaches", "شواطئ")
  "worship" -> t("Religious sites", "دور عبادة")
  "family" -> t("Family", "للعيلة")
  "gallery" -> t("Galleries", "معارض")
  "other" -> t("Other", "تاني")
  else -> c
}

/** Arabic-Indic digits for the Arabic strings, so the counters match the markers. */
private fun arDigits(n: Int): String = n.toString().map { if (it in '0'..'9') ('\u0660' + (it - '0')) else it }.joinToString("")

/** Reads the OSM extract once. 5,575 rows, about 370 KB, so it is on the phone before the map opens. */
private fun loadMapPlaces(ctx: android.content.Context): List<MapPlace> {
  val out = ArrayList<MapPlace>(6000)
  try {
    val txt = ctx.assets.open("places.json").bufferedReader().use { it.readText() }
    val arr = JSONObject(txt).getJSONArray("places")
    // The extract is trimmed to Egypt: places.json used to carry 5575 rows, and 3193 of them were in
    // Israel, Jordan, Sudan and Libya, 1742 of those with Hebrew-only names. On an Egypt guide that is
    // wrong data, and it also pulled "tap a cluster to zoom in" straight out of the country, because
    // the densest cluster was in Jerusalem. The asset is filtered against Egypt's border; this drops any
    // Hebrew-only name that comes back if the asset is ever regenerated from the raw extract.
    val hebrew = Regex("[\\u0590-\\u05FF]")
    for (i in 0 until arr.length()) {
      val r = arr.getJSONArray(i)
      val nm = r.getString(2)
      val ar = r.optString(3, "")
      if (hebrew.containsMatchIn(nm) && ar.isBlank()) continue
      // Rows 6 and 7 are the description in English and Arabic, added in 0.2.11 for the 312 places whose
      // name matched a Wikipedia/Wikidata item exactly at the same spot. Older rows end at the category.
      val dEn = if (r.length() > 5) r.optString(5, "") else ""
      val dAr = if (r.length() > 6) r.optString(6, "") else ""
      // Row 8 is the governorate, row 9 is "1" when that governorate is the nearest one rather than a
      // boundary match. Both are written by the asset build script, never guessed on the phone.
      val gov = if (r.length() > 7) r.optString(7, "") else ""
      val govDerived = r.length() > 8 && r.optString(8, "0") == "1"
      out.add(MapPlace(r.getDouble(0), r.getDouble(1), nm, ar, r.getString(4), dEn, dAr, gov, govDerived))
    }
  } catch (e: Exception) { }
  return out
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MapScreen(onFindGuides: (String) -> Unit) {
  val ctx = LocalContext.current
  var sel by remember { mutableStateOf<Place?>(null) }
  var selOsm by remember { mutableStateOf<MapPlace?>(null) }
  var all by remember { mutableStateOf<List<MapPlace>>(emptyList()) }
  // Search by name. The places are already in memory, so a query filters that list: no request, no
  // database call, and only the two names each place carries, never the description.
  var query by remember { mutableStateOf("") }
  // The live map, so a search result can move the camera and not only open a card.
  var mapRef by remember { mutableStateOf<MapLibreMap?>(null) }
  // How many guide profiles the database has right now. Null means the call has not answered, and the
  // screen then shows the map count alone rather than a zero it cannot back up.
  var guideCount by remember { mutableStateOf<Int?>(null) }
  LaunchedEffect(Unit) {
    guideCount = try { Api.guides(null).size } catch (e: Exception) { null }
  }
  var cat by remember { mutableStateOf<String?>(null) }
  var openMs by remember { mutableStateOf(0L) }
  var pickMode by remember { mutableStateOf(false) }
  var pickLat by remember { mutableStateOf<Double?>(null) }
  var pickLon by remember { mutableStateOf<Double?>(null) }
  var reqName by remember { mutableStateOf("") }
  var reqKind by remember { mutableStateOf("attraction") }
  var reqDetails by remember { mutableStateOf("") }
  var reqBusy by remember { mutableStateOf(false) }
  var reqMsg by remember { mutableStateOf<String?>(null) }
  var reqSent by remember { mutableStateOf(false) }
  val scope = rememberCoroutineScope()
  val prefs = remember { Prefs(ctx) }
  // What the map is actually drawing, in screen pixels: x, y, and how many places are in that spot.
  var marks by remember { mutableStateOf<List<FloatArray>>(emptyList()) }
  // The grouping the last camera move produced: the tap test reuses it instead of re-projecting
  // every place three more times on the press.
  var lastBuckets by remember { mutableStateOf<List<FloatArray>>(emptyList()) }
  // Recomputes the markers when the chip filter changes; set once the map exists.
  val refreshMarks = remember { mutableStateOf<(() -> Unit)?>(null) }
  val owner = LocalLifecycleOwner.current
  // Texture mode, not the default surface mode: the map then draws into a TextureView inside our own
  // view hierarchy, so Compose content placed after it in the same Box is drawn on top of the map.
  // In surface mode the map owns a separate window layer and covers everything drawn over it, which is
  // why the markers could never simply be drawn above it.
  val mapView = remember {
    MapLibre.getInstance(ctx)
    MapView(ctx, MapLibreMapOptions.createFromAttributes(ctx).textureMode(true))
  }
  val started = remember { System.currentTimeMillis() }

  LaunchedEffect(Unit) {
    val loaded = withContext(Dispatchers.IO) { loadMapPlaces(ctx) }
    // Places the owner approved after a tourist asked for them: they live in the database, not in the
    // bundled extract, so they arrive after the asset does and are drawn exactly like the rest.
    val extra = try {
      withContext(Dispatchers.IO) {
        val a = Api.approvedPlaces()
        (0 until a.length()).map { i ->
          val o = a.getJSONObject(i)
          MapPlace(o.getDouble("lat"), o.getDouble("lon"), o.getString("name"), "", o.optString("kind", "other"))
        }
      }
    } catch (e: Exception) { emptyList() }
    all = loaded + extra
    openMs = System.currentTimeMillis() - started
    // Debug builds only, and only when the test harness asks: opening the map with a place index shows
    // that place's card straight away, so every card can be photographed on the emulator. The store
    // build has no way to set this and ignores it.
    if (BuildConfig.DEBUG) {
      // LocalContext is usually the activity itself, but it can be a wrapper, so walk out to one.
      val act = generateSequence(ctx as android.content.Context?) { (it as? android.content.ContextWrapper)?.baseContext }
        .filterIsInstance<android.app.Activity>().firstOrNull()
      val idx = act?.intent?.getIntExtra("selPlace", -1) ?: -1
      if (idx >= 0 && idx < all.size) selOsm = all[idx]
    }
  }

  // One feature collection per filter, so a chip never leaves stale pins behind.
  fun features(list: List<MapPlace>): org.maplibre.geojson.FeatureCollection {
    val fs = list.map { p ->
      org.maplibre.geojson.Feature.fromGeometry(org.maplibre.geojson.Point.fromLngLat(p.lon, p.lat)).apply {
        addStringProperty("name", p.name)
        addStringProperty("nameAr", p.nameAr)
        addStringProperty("cat", p.cat)
      }
    }
    return org.maplibre.geojson.FeatureCollection.fromFeatures(fs)
  }

  DisposableEffect(owner) {
    val obs = LifecycleEventObserver { _, e ->
      when (e) {
        Lifecycle.Event.ON_START -> mapView.onStart()
        Lifecycle.Event.ON_RESUME -> mapView.onResume()
        Lifecycle.Event.ON_PAUSE -> mapView.onPause()
        Lifecycle.Event.ON_STOP -> mapView.onStop()
        else -> {}
      }
    }
    mapView.onCreate(null)
    owner.lifecycle.addObserver(obs)
    if (owner.lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) mapView.onStart()
    if (owner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) mapView.onResume()
    onDispose { owner.lifecycle.removeObserver(obs); mapView.onPause(); mapView.onStop(); mapView.onDestroy() }
  }

  // Bands, not overlays: the hint, the chips and the count sit above the map, the credit sits below
  // it, and nothing is drawn over the map at all. Markers used to cover the hint and the count text
  // because the map's surface draws over Compose content; giving each band its own row ends that.
  // Bands, not overlays: hint, chips and count above the map, credit below it, and nothing drawn
  // over the map at all. Markers used to cover the hint and the count because the map's surface draws
  // over Compose content; giving each band its own row ends that.
  // A chip changes which places are shown, and the markers have to follow it.
  LaunchedEffect(cat) { refreshMarks.value?.invoke() }

  // A name typed in either script finds the place: the 1,802 places with an Arabic name are matched on
  // it, and the 629 that only have a Latin name are matched on that, so nothing on the map is
  // unreachable by search. Diacritics are dropped and the alef, yeh and teh-marbuta variants are folded
  // together, because a phone keyboard writes them in several ways for the same word.
  fun fold(s: String): String = s
    .replace(Regex("[\u064B-\u0652\u0670\u0640\u0651]"), "")
    .replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ٱ', 'ا')
    .replace('ى', 'ي').replace('ئ', 'ي').replace('ة', 'ه')
    .trim().lowercase()
  val qfold = fold(query)
  val hits = remember(qfold, all) {
    if (qfold.length < 2) emptyList()
    else all.filter { fold(it.name).contains(qfold) || fold(it.nameAr).contains(qfold) }.take(30)
  }

  Column(Modifier.fillMaxSize()) {
    // Search sits above the map, in its own band. It used to be missing entirely: a tourist with 2,431
    // places had to drag the map by hand to reach one he already knew the name of.
    OutlinedTextField(
      value = query,
      onValueChange = { query = it },
      modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp),
      singleLine = true,
      textStyle = androidx.compose.ui.text.TextStyle(fontSize = 14.sp),
      placeholder = { Text(t("Search a place by name", "ابحث عن مكان بالاسم"), fontSize = 14.sp) },
      trailingIcon = {
        if (query.isNotBlank()) TextButton(onClick = { query = "" }) { Text("\u2715", fontSize = 16.sp, color = GoldDark) }
      }
    )
    Row(Modifier.fillMaxWidth().background(Color(0xFFFFFBF2)).padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically) {
      Text(t("Tap a pin to see the place. Tap a cluster to zoom in.", "اضغط على علامة لتشوف المكان. اضغط على مجموعة لتكبّرها."),
        Modifier.weight(1f), fontSize = 12.sp, color = GoldDark)
      // The owner read this as glued to the end of the hint sentence: a bare TextButton shares the
      // sentence's baseline and has no edge of its own. Give it a bordered pill and a gap, so it
      // reads as a control standing on its own next to the hint.
      Spacer(Modifier.width(8.dp))
      Text(t("Can't find a place?", "مش لاقي مكان؟"),
        modifier = Modifier
          .border(1.dp, GoldDark.copy(alpha = 0.45f), RoundedCornerShape(50))
          .clickable {
            pickMode = true; reqSent = false; reqMsg = null; pickLat = null; pickLon = null; reqName = ""; reqDetails = ""
          }
          .padding(horizontal = 10.dp, vertical = 5.dp),
        fontSize = 11.sp, color = GoldDark, fontWeight = FontWeight.Bold)
    }
    if (pickMode && pickLat == null) Text(
      t("Tap the exact spot on the map.", "اضغط على المكان بالظبط على الخريطة."),
      Modifier.fillMaxWidth().background(Color(0xFFFFE9A8)).padding(8.dp), fontSize = 12.sp, color = GoldDark)
    // One row that scrolls sideways, «الكل» first and selected, like every map app people already use.
    // A short fade at each end, so a chip at the edge reads as "there is more this way" instead of
    // "this chip is broken". The fade draws nothing that takes a tap: it has no pointer input.
    Box(Modifier.fillMaxWidth().background(Color(0xFFFFFBF2))) {
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState())
          .padding(horizontal = 8.dp, vertical = 4.dp),
      horizontalArrangement = Arrangement.spacedBy(6.dp)) {
      FilterChip(selected = cat == null, onClick = { cat = null },
        label = { Text(t("All", "الكل"), fontSize = 11.sp) })
      MAP_CATS.forEach { c ->
        val n = all.count { it.cat == c }
        if (n > 0) FilterChip(selected = cat == c, onClick = { cat = c },
          label = { Text(mapCatLabel(c), fontSize = 11.sp) })
      }
    }
    Box(Modifier.matchParentSize().background(androidx.compose.ui.graphics.Brush.horizontalGradient(
      0f to Color(0xFFFFFBF2), 0.05f to Color(0x00FFFBF2), 0.95f to Color(0x00FFFBF2), 1f to Color(0xFFFFFBF2))))
    }
    val catCount = MAP_CATS.count { c -> all.any { it.cat == c } }
    // The hand-written places are drawn as their own layer, so they are on the map in front of the
    // reader but were never in `all`. The number has to be the pins the map draws: asset rows, plus
    // approved database places (already inside `all`), plus the curated layer.
    val shown = (if (cat == null) all.size else all.count { it.cat == cat }) + PLACES.size
    val shownLabel = if (cat == null) "" else " · " + mapCatLabel(cat!!)
    // One line, and every number on it is read off the data when the screen draws: the points the map
    // actually loaded from the bundled extract, the categories present in them, and how many guide
    // profiles the database returned. Nothing here is typed into the source. When the guide call does
    // not answer the documented half is left out, rather than shown as a zero it cannot back up.
    // A zero never goes on the line: "0 documented" tells the reader the app has nothing ready.
    // The documented half appears only once the database actually returns a guide.
    val docText = if (guideCount == null || guideCount!! <= 0)
      t("$shown map points" + shownLabel, "${arDigits(shown)} مكان على الخريطة" + shownLabel)
    else t("$shown map points, $guideCount documented" + shownLabel,
           "${arDigits(shown)} مكان على الخريطة، منها ${arDigits(guideCount!!)} موثّق" + shownLabel)
    Text(docText + t(" · $catCount categories", " · ${arDigits(catCount)} فئة"),
      Modifier.fillMaxWidth().background(Color(0xFFFFFBF2)).padding(horizontal = 8.dp, vertical = 2.dp),
      fontSize = 10.sp, color = Color(0xFF555555))

    // The map's own band: nothing is drawn over it, so no marker can cover a word.
    Box(Modifier.weight(1f).fillMaxWidth()) {
    AndroidView(factory = {
      mapView.layoutParams = ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
      mapView.getMapAsync { map: MapLibreMap ->
        mapRef = map
        map.setStyle("https://tiles.openfreemap.org/styles/liberty") { style ->
          // The hand-written places stay, drawn on top and never clustered: they are the ones with a guide button.
          val curated = org.maplibre.geojson.FeatureCollection.fromFeatures(PLACES.map {
            val f = org.maplibre.geojson.Feature.fromGeometry(org.maplibre.geojson.Point.fromLngLat(it.lon, it.lat))
            f.addStringProperty("name", it.name); f
          })
          // Attribution gets its own clear line above the bottom bar: unreadable attribution is a
          // legal problem and a credibility one, and it used to sit under the bar and the logo.
          // The map's own credit strip collided with its logo and with the bottom bar, so it is off and
          // the same three credits are drawn as one readable line above the bar (see the bottom of this
          // screen). Nothing is dropped: OpenFreeMap, OpenMapTiles and OpenStreetMap are all named.
          try { map.uiSettings.setAttributionEnabled(false) } catch (e: Exception) { }
          // Its wordmark sat right above our credit line, which reads as a second, half-legible credit.
          // The licence does not require the mark; the credits it stands for are all in our own line.
          try { map.uiSettings.setLogoEnabled(false) } catch (e: Exception) { }
          style.addSource(GeoJsonSource("curated", curated))
          style.addLayer(CircleLayer("curated-halo", "curated").withProperties(
            PropertyFactory.circleRadius(14f), PropertyFactory.circleColor("#FFFFFF")))
          style.addLayer(CircleLayer("curated-dot", "curated").withProperties(
            PropertyFactory.circleRadius(10f), PropertyFactory.circleColor("#B8860B"),
            PropertyFactory.circleStrokeColor("#5C4300"), PropertyFactory.circleStrokeWidth(2f)))

          // The markers are not map layers any more: the renderer stopped drawing them above country
          // zoom while still drawing its own basemap tiles, and the counts it was given were correct.
          // They are drawn by Compose from the same grouping the counts and the taps use.

          // The map draws its own clusters, but its feature query returns nothing on this renderer, so
          // the app groups the same points into 48-pixel cells itself: one cell with several places is a
          // cluster, a cell with one place is a pin. The same grouping decides what a tap hits, so the
          // numbers, the drawing and the tap all agree.
          fun visible(): List<MapPlace> = if (cat == null) all else all.filter { it.cat == cat }
          // Screen positions of everything the current filter shows, computed once per camera move
          // instead of once per place per pass.
          fun screenPoints(pts: List<MapPlace>, w: Int, h: Int, margin: Float): List<FloatArray> {
            val out = ArrayList<FloatArray>(pts.size)
            for (idx in pts.indices) {
              val p = pts[idx]
              val pt = try { map.projection.toScreenLocation(LatLng(p.lat, p.lon)) } catch (e: Exception) { null } ?: continue
              if (pt.x < -margin || pt.y < -margin || pt.x > w + margin || pt.y > h + margin) continue
              out.add(floatArrayOf(pt.x, pt.y, idx.toFloat()))
            }
            return out
          }
          fun bucketsOf(pts: List<FloatArray>, cell: Float): List<FloatArray> {
            val acc = HashMap<Long, FloatArray>()
            for (sp in pts) {
              val k = ((sp[0] / cell).toInt().toLong() shl 32) xor ((sp[1] / cell).toInt().toLong() and 0xffffffffL)
              val a = acc.getOrPut(k) { floatArrayOf(0f, 0f, 0f, sp[2]) }
              a[0] += sp[0]; a[1] += sp[1]; a[2] += 1f
            }
            return acc.values.toList()
          }
          // The cells grow with the zoom level until what is drawn is small enough to stay smooth.
          // Nothing is hidden by this: a cell that holds several places is a bubble carrying its count,
          // and pressing it zooms in until the places inside are single pins. A fixed 48-pixel cell was
          // the problem: at country zoom nearly every place landed in a cell of its own, so the map drew
          // around a thousand separate pins and every pan carried all of them.
          fun buckets(pts: List<FloatArray>): List<FloatArray> {
            var cell = 48f
            var bs = bucketsOf(pts, cell)
            var rounds = 0
            while (bs.size > 120 && cell < 1536f && rounds < 10) { cell *= 2f; bs = bucketsOf(pts, cell); rounds++ }
            lastBuckets = bs
            return bs
          }

          map.addOnMapClickListener { ll ->
            if (pickMode) { pickLat = ll.latitude; pickLon = ll.longitude; return@addOnMapClickListener true }
            val tap = map.projection.toScreenLocation(ll)
            // What is drawn on top wins the tap. A cluster bubble is painted over the curated dots and
            // over the single pins, so a bubble the user can see and press has to zoom even when a
            // curated place happens to sit a few pixels away. Before this order the biggest cluster at
            // country zoom (Cairo, over the pyramids) could not be tapped at all: every press landed on
            // the curated pin underneath and opened its card instead of zooming.
            var best: FloatArray? = null
            var bestD = 1e9
            for (b in lastBuckets) {
              if (b[2] < 2f) continue
              val cx = b[0] / b[2]
              val cy = b[1] / b[2]
              val d = Math.hypot((cx - tap.x).toDouble(), (cy - tap.y).toDouble())
              if (d < bestD) { bestD = d; best = b }
            }
            val bubble = best
            if (bubble != null && bestD <= 40.0) {
              val target = map.projection.fromScreenLocation(android.graphics.PointF(bubble[0] / bubble[2], bubble[1] / bubble[2]))
              map.animateCamera(CameraUpdateFactory.newLatLngZoom(target, map.cameraPosition.zoom + 2.0))
              return@addOnMapClickListener true
            }
            // Then the hand-written places: they carry a guide button, so they win over a lone OSM pin.
            val curatedHit = PLACES.minByOrNull { p ->
              val pt = map.projection.toScreenLocation(LatLng(p.lat, p.lon))
              Math.hypot((pt.x - tap.x).toDouble(), (pt.y - tap.y).toDouble())
            }?.let { p ->
              val pt = map.projection.toScreenLocation(LatLng(p.lat, p.lon))
              if (Math.hypot((pt.x - tap.x).toDouble(), (pt.y - tap.y).toDouble()) <= 44.0) p else null
            }
            if (curatedHit != null) { sel = curatedHit; selOsm = null; return@addOnMapClickListener true }
            // A single OSM place: show its card.
            var pin: FloatArray? = null
            var pinD = 1e9
            for (b in lastBuckets) {
              if (b[2] >= 2f) continue
              val cx = b[0] / b[2]
              val cy = b[1] / b[2]
              val d = Math.hypot((cx - tap.x).toDouble(), (cy - tap.y).toDouble())
              if (d < pinD) { pinD = d; pin = b }
            }
            val b = pin
            if (b != null && pinD <= 56.0) {
              val cx = b[0] / b[2]
              val cy = b[1] / b[2]
              val one = visible().minByOrNull { p ->
                val pt = map.projection.toScreenLocation(LatLng(p.lat, p.lon))
                Math.hypot((pt.x - cx).toDouble(), (pt.y - cy).toDouble())
              }
              if (one != null) { selOsm = one; sel = null; return@addOnMapClickListener true }
            }
            false
          }
          fun describe() {
            try {
              val z = String.format(java.util.Locale.US, "%.2f", map.cameraPosition.zoom)
              val mw: Int = map.width.toInt()
              val mh: Int = map.height.toInt()
              val w: Int = if (mw > 0) mw else mapView.width
              val h: Int = if (mh > 0) mh else mapView.height
              val wF: Float = w.toFloat()
              val hF: Float = h.toFloat()
              val pts = visible()
              val ptsOnScreen = screenPoints(pts, w, h, 48f)
              val bs = buckets(ptsOnScreen)
              // Hand the same list to Compose, so the markers on screen are the list that was counted.
              marks = bs.map { floatArrayOf(it[0] / it[2], it[1] / it[2], it[2]) }
              // How many of the places on screen carry an Arabic name. The tour prints this at each zoom
              // level, so "most of what a tourist sees is Arabic" is a number from the run, not a claim.
              var visPlaces = 0
              var visArabic = 0
              for (sp in ptsOnScreen) {
                val pl = pts.getOrNull(sp[2].toInt()) ?: continue
                visPlaces++
                if (pl.nameAr.isNotBlank()) visArabic++
              }
              var pins = 0
              var clusters = 0
              var biggest = 0f
              var bx = 0f
              var by = 0f
              for (b in bs) {
                if (b[2] >= 2f) { clusters++; if (b[2] > biggest) { biggest = b[2]; bx = b[0] / b[2]; by = b[1] / b[2] } } else pins++
              }
              val loc = IntArray(2)
              try { mapView.getLocationOnScreen(loc) } catch (e: Exception) { }
              var c0 = "none"
              if (biggest >= 2f && !bx.isNaN() && !by.isNaN()) {
                // Clamped into the map band: a cluster whose centre falls a few pixels outside the
                // edge is still the cluster to tap, and a point off the band would tap the wrong row.
                val cx = bx.coerceIn(24f, wF - 24f)
                val cy = by.coerceIn(24f, hF - 24f)
                c0 = (cx.toInt() + loc[0]).toString() + "," + (cy.toInt() + loc[1]).toString()
              }
              // A single marker near the middle of the map, named. The tour taps it and then checks that
              // the card which opens carries this same name, so "it draws" and "it taps right" are two
              // separate assertions instead of one hopeful one. Curated places win a tap within 44px, so
              // a pin that close to one is skipped rather than testing the wrong code path.
              var p1 = "none"
              run {
                val pts = visible()
                val curatedPts = PLACES.mapNotNull { pl ->
                  try { map.projection.toScreenLocation(LatLng(pl.lat, pl.lon)) } catch (e: Exception) { null }
                }
                // A single pin only counts as tappable if nothing drawn on top of it would win the tap:
                // the hit test checks cluster bubbles first (40 px), then curated places (44 px). In the
                // necropolis the bubbles sit about 30 px apart, so the nearest single pin is usually
                // under a bubble and pressing it zooms, which is correct behaviour and a useless test.
                val bubblePts = bs.filter { it[2] >= 2f }.map { it[0] / it[2] to it[1] / it[2] }
                var best = 1e18
                for (b in bs) {
                  if (b[2] != 1f) continue
                  val cx = b[0]; val cy = b[1]
                  if (curatedPts.any { Math.hypot((it.x - cx).toDouble(), (it.y - cy).toDouble()) <= 60.0 }) continue
                  if (bubblePts.any { Math.hypot((it.first - cx).toDouble(), (it.second - cy).toDouble()) <= 40.0 }) continue
                  val d = Math.hypot((cx - wF / 2f).toDouble(), (cy - hF / 2f).toDouble())
                  if (d < best) {
                    best = d
                    val pl = pts.getOrNull(b[3].toInt())
                    if (pl != null) {
                      val nm = if (pl.nameAr.isNotBlank()) pl.nameAr else pl.name
                      p1 = (cx.toInt() + loc[0]).toString() + "," + (cy.toInt() + loc[1]).toString() + "|" + nm
                    }
                  }
                }
              }
              var km = 0.0
              try {
                val a = map.projection.fromScreenLocation(android.graphics.PointF(0f, hF / 2f))
                val b = map.projection.fromScreenLocation(android.graphics.PointF(wF, hF / 2f))
                val res = FloatArray(1)
                android.location.Location.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude, res)
                km = res[0] / 1000.0
              } catch (e: Exception) { }
              val kmS = String.format(java.util.Locale.US, "%.1f", km)
              val sampleBubble = bs.firstOrNull { it[2] >= 2f }?.let { I18n.num(it[2].toInt()) + "/" + it[2].toInt() } ?: "none"
              mapView.contentDescription = "zoom=" + z + " km=" + kmS + " w=" + w + " h=" + h +
                " pins=" + pins + " clusters=" + clusters + " biggest=" + biggest.toInt() + " sample=" + sampleBubble +
                " c0=" + c0 + " drawn=" + bs.size + " ar=" + visArabic + "/" + visPlaces + " total=" + all.size + " p1=" + p1
            } catch (e: Exception) { }
          }
          refreshMarks.value = { describe() }
          map.addOnCameraIdleListener { describe() }
          map.moveCamera(CameraUpdateFactory.newLatLngZoom(LatLng(27.0, 31.0), 5.2))
          describe()
        }
      }
      mapView
    }, modifier = Modifier.fillMaxSize())

    // The markers, drawn by Compose from the list the map just counted. Same numbers as the count line,
    // same positions the tap handler uses, at every zoom level, with no dependence on the tile pipeline.
    // A Canvas takes no pointer input, so every tap still reaches the map underneath.
    val mk = marks
    val bubbleText = remember {
      android.graphics.Paint().apply {
        isAntiAlias = true
        textAlign = android.graphics.Paint.Align.CENTER
        // sans-serif resolves through the system font fallback, which is what carries Arabic-Indic
        // digits on Android. DEFAULT_BOLD does not always, and a bubble with no number says nothing.
        typeface = android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.BOLD)
        color = android.graphics.Color.WHITE
      }
    }
    Canvas(Modifier.matchParentSize()) {
      for (m in mk) {
        val cx = m[0]; val cy = m[1]; val n = m[2]
        if (n >= 2f) {
          // A cluster: the size carries how many places are in it, and the number is written inside.
          val r = when { n >= 500f -> 34f; n >= 100f -> 28f; n >= 20f -> 22f; else -> 18f }
          drawCircle(Color(0xFFFFF3CC), radius = r + 3f, center = Offset(cx, cy))
          drawCircle(Color(0xFF7A5A06), radius = r, center = Offset(cx, cy))
          bubbleText.textSize = r * 0.95f
          val label = I18n.num(n.toInt())
          // A soft dark ring keeps the digits legible on the brown disc at small radii.
          val ring = android.graphics.Paint(bubbleText).apply { style = android.graphics.Paint.Style.STROKE; strokeWidth = 3f; color = android.graphics.Color.argb(90, 0, 0, 0) }
          drawContext.canvas.nativeCanvas.drawText(label, cx, cy + r * 0.34f, ring)
          drawContext.canvas.nativeCanvas.drawText(label, cx, cy + r * 0.34f, bubbleText)
        } else {
          // A single place.
          drawCircle(Color(0xFFFFF3FA), radius = 8f, center = Offset(cx, cy))
          drawCircle(Color(0xFFB8860B), radius = 7f, center = Offset(cx, cy))
        }
      }
    }

    // The results, over the map and only while something is typed. A tap opens the place's own card
    // and moves the camera to it, which is the whole point of typing a name.
    if (qfold.length >= 2) {
      Card(Modifier.align(Alignment.TopCenter).fillMaxWidth().padding(horizontal = 8.dp),
        colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(6.dp)) {
        if (hits.isEmpty()) {
          Text(t("No place with that name. Try another name, or look for it on the map.",
                 "مفيش مكان بالاسم ده. جرّب اسم تاني، أو دوّر عليه على الخريطة."),
            Modifier.padding(12.dp), fontSize = 13.sp, color = Color(0xFF555555))
        } else {
          Column(Modifier.heightIn(max = 280.dp).verticalScroll(rememberScrollState())) {
            hits.forEach { h ->
              Column(Modifier.fillMaxWidth().clickable {
                selOsm = h; sel = null; query = ""
                mapRef?.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(h.lat, h.lon), 13.0))
              }.padding(horizontal = 12.dp, vertical = 9.dp)) {
                Text(if (h.nameAr.isNotBlank()) h.nameAr else h.name, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                val sub = listOf(h.name, mapCatLabel(h.cat), h.gov).filter { it.isNotBlank() }.joinToString(" · ")
                if (sub.isNotBlank()) Text(sub, fontSize = 12.sp, color = Color.Gray)
              }
              HorizontalDivider(color = Color(0x22000000))
            }
          }
        }
      }
    }

    val p = sel
    val q = selOsm
    if (p != null) Card(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(12.dp), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(6.dp)) {
      Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(t(p.name, p.nameAr), fontWeight = FontWeight.Bold, fontSize = 18.sp)
        Text(cityName(p.city), color = GoldDark, fontSize = 13.sp)
        Text(t(p.about, p.about))
        Button(onClick = { onFindGuides(p.city) }) { Text(t("Find guides in ", "دوّر على مرشدين في ") + cityName(p.city)) }
      }
    }
    if (q != null) Card(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(12.dp), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(6.dp)) {
      Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        // An Arabic app must not head a place card with a bare English word. 935 of the 2,434 places in
        // the bundled extract have no Arabic name in OSM at all (one node is literally called "Temple"),
        // and inventing a translation would be inventing a name. So the card heads with the Arabic name
        // when OSM has one, and with the Arabic category when it does not, keeping the OSM name small and
        // grey underneath so nothing is hidden and nothing is made up.
        val qTitle = if (q.nameAr.isNotBlank()) q.nameAr else mapCatLabel(q.cat)
        Text(qTitle, fontWeight = FontWeight.Bold, fontSize = 18.sp)
        if (q.name != qTitle) Text(q.name, color = Color.Gray, fontSize = 13.sp)
        if (qTitle != mapCatLabel(q.cat)) Text(mapCatLabel(q.cat), color = GoldDark, fontSize = 13.sp)
        // The governorate comes from Egypt's ADM1 boundaries. When the point sat outside every polygon
        // the nearest governorate was used, and the card says so instead of passing it off as a match.
        if (q.gov.isNotBlank()) Text(
          if (q.govDerived) t("Governorate (nearest): " + q.gov, "المحافظة (بالأقرب): " + q.gov)
          else t("Governorate: " + q.gov, "المحافظة: " + q.gov),
          color = if (q.govDerived) Color.Gray else GoldDark, fontSize = 13.sp)
        // A place card must never open as an empty box. 312 of the 2,434 places carry a description that
        // was matched to the exact place name from Wikipedia or Wikidata; the rest say plainly that there
        // is no verified information, show the coordinates so the card is still useful, and offer a
        // Wikipedia search for the name. Nothing here is written by us.
        val qDesc = t(q.desc, q.descAr.ifBlank { q.desc })
        if (qDesc.isNotBlank()) {
          Text(qDesc, fontSize = 14.sp)
        } else {
          Text(t("No verified information about this place yet.", "مفيش معلومات موثّقة عن المكان ده لحد الآن."), fontSize = 14.sp, color = Color(0xFF555555))
          // Two bare numbers either side of a comma, sitting in Arabic text, get reordered by
          // bidirectional rendering, so a reader can take the longitude for the latitude. Labels
          // settle the order however the line is laid out, in either language.
          val latS = String.format(java.util.Locale.US, "%.4f", q.lat)
          val lonS = String.format(java.util.Locale.US, "%.4f", q.lon)
          Text(t("Latitude $latS, Longitude $lonS", "خط العرض $latS، خط الطول $lonS"), fontSize = 12.sp, color = Color.Gray)
          val searchName = q.nameAr.ifBlank { q.name }
          TextButton(onClick = {
            try {
              val u = "https://ar.wikipedia.org/w/index.php?search=" + android.net.Uri.encode(searchName)
              ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(u)))
            } catch (e: Exception) { }
          }) { Text(t("Search Wikipedia", "دوّر عليه في ويكيبيديا")) }
        }
        TextButton(onClick = { selOsm = null }) { Text(t("Close", "إغلاق")) }
      }
    }
    if (pickLat != null) {
      val la = pickLat!!; val lo = pickLon!!
      Card(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(12.dp), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(6.dp)) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
          Text(t("A place that is not on the map", "مكان مش موجود على الخريطة"), fontWeight = FontWeight.Bold, fontSize = 17.sp)
          if (reqSent) {
            Text(t("Sent. We will look at it and add it if it is real.", "اتبعت. هنبص عليه ونضيفه لو حقيقي."), color = Color(0xFF1B7F3B), fontSize = 14.sp)
            TextButton(onClick = { pickMode = false; pickLat = null; reqSent = false }) { Text(t("Close", "إغلاق")) }
          } else {
            OutlinedTextField(reqName, { reqName = it }, Modifier.fillMaxWidth(),
              label = { Text(t("Place name", "اسم المكان")) }, singleLine = true)
            Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
              listOf("ancient", "attraction", "museum", "historic", "nature", "other").forEach { k ->
                FilterChip(selected = reqKind == k, onClick = { reqKind = k }, label = { Text(mapCatLabel(k), fontSize = 11.sp) })
              }
            }
            OutlinedTextField(reqDetails, { reqDetails = it }, Modifier.fillMaxWidth(),
              label = { Text(t("Anything else (optional)", "أي تفاصيل (اختياري)")) }, minLines = 2)
            reqMsg?.let { Text(it, color = Color(0xFFB00020), fontSize = 13.sp) }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
              OutlinedButton(onClick = { pickMode = false; pickLat = null }, modifier = Modifier.weight(1f)) { Text(t("Cancel", "إلغاء")) }
              Button(onClick = {
                reqBusy = true; reqMsg = null
                scope.launch {
                  try {
                    Api.createPlaceRequest(reqName.trim(), reqKind, reqDetails.trim(), la, lo, prefs.touristKey, prefs.touristName)
                    reqSent = true; reqName = ""; reqDetails = ""
                  } catch (e: Exception) { reqMsg = e.message }
                  reqBusy = false
                }
              }, enabled = !reqBusy && reqName.trim().length >= 2, modifier = Modifier.weight(1f)) {
                Text(if (reqBusy) "..." else t("Send", "ابعت"))
              }
            }
          }
        }
      }
    }
    }

    // The whole credit the style asks for, on one line below the map and above the bottom bar, with no
    // second wordmark anywhere near it.
    Text(t("© OpenFreeMap · © OpenMapTiles · Data from OpenStreetMap",
           "© OpenFreeMap · © OpenMapTiles · بيانات من OpenStreetMap"),
      Modifier.fillMaxWidth().background(Color(0xFFFFFBF2)).padding(horizontal = 8.dp, vertical = 3.dp),
      fontSize = 10.sp, color = Color.DarkGray)
  }
}
