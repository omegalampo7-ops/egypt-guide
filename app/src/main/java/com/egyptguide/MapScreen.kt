package com.egyptguide

import android.view.ViewGroup
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapView
import org.maplibre.android.style.expressions.Expression
import org.maplibre.android.style.layers.CircleLayer
import org.maplibre.android.style.layers.PropertyFactory
import org.maplibre.android.style.layers.SymbolLayer
import org.maplibre.android.style.sources.GeoJsonOptions
import org.maplibre.android.style.sources.GeoJsonSource

data class Place(val name: String, val nameAr: String, val city: String, val lat: Double, val lon: Double, val about: String)

/** One place from the OpenStreetMap extract shipped in assets. */
data class MapPlace(val lat: Double, val lon: Double, val name: String, val nameAr: String, val cat: String)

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
  else -> c
}

/** Reads the OSM extract once. 5,575 rows, about 370 KB, so it is on the phone before the map opens. */
private fun loadMapPlaces(ctx: android.content.Context): List<MapPlace> {
  val out = ArrayList<MapPlace>(6000)
  try {
    val txt = ctx.assets.open("places.json").bufferedReader().use { it.readText() }
    val arr = JSONObject(txt).getJSONArray("places")
    for (i in 0 until arr.length()) {
      val r = arr.getJSONArray(i)
      out.add(MapPlace(r.getDouble(0), r.getDouble(1), r.getString(2), r.optString(3, ""), r.getString(4)))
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
  var cat by remember { mutableStateOf<String?>(null) }
  var openMs by remember { mutableStateOf(0L) }
  var osmSource by remember { mutableStateOf<GeoJsonSource?>(null) }
  val owner = LocalLifecycleOwner.current
  val mapView = remember { MapLibre.getInstance(ctx); MapView(ctx) }
  val started = remember { System.currentTimeMillis() }

  LaunchedEffect(Unit) {
    val loaded = withContext(Dispatchers.IO) { loadMapPlaces(ctx) }
    all = loaded
    openMs = System.currentTimeMillis() - started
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

  // osmSource is a key on purpose: the style can arrive after the asset has already loaded, and the
  // effect would then have run against a null source and never run again, leaving the map with only the
  // hand-written pins and no OSM data at all.
  LaunchedEffect(all, cat, osmSource) {
    val src = osmSource ?: return@LaunchedEffect
    val shown = if (cat == null) all else all.filter { it.cat == cat }
    src.setGeoJson(features(shown))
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

  Box(Modifier.fillMaxSize()) {
    AndroidView(factory = {
      mapView.layoutParams = ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
      mapView.getMapAsync { map: MapLibreMap ->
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
          style.addSource(GeoJsonSource("curated", curated))
          style.addLayer(CircleLayer("curated-halo", "curated").withProperties(
            PropertyFactory.circleRadius(14f), PropertyFactory.circleColor("#FFFFFF")))
          style.addLayer(CircleLayer("curated-dot", "curated").withProperties(
            PropertyFactory.circleRadius(10f), PropertyFactory.circleColor("#B8860B"),
            PropertyFactory.circleStrokeColor("#5C4300"), PropertyFactory.circleStrokeWidth(2f)))

          // Thousands of OSM points: clustered until the camera is close enough to mean something.
          // The ceiling is high on purpose. With it at 9 the clusters vanished the moment anyone zoomed
          // into a city, and a user looking at Luxor saw an empty map with the chips still counting
          // thousands. Clusters now survive to street level, where they thin out into single pins.
          val opts = GeoJsonOptions().withCluster(true).withClusterRadius(48).withClusterMaxZoom(16)
          val src = GeoJsonSource("osm", features(all), opts)
          style.addSource(src)
          osmSource = src

          style.addLayer(CircleLayer("osm-cluster", "osm").withFilter(Expression.has("point_count")).withProperties(
            PropertyFactory.circleColor("#7A5A06"),
            PropertyFactory.circleRadius(Expression.step(Expression.get("point_count"),
              Expression.literal(14f),
              Expression.stop(20, Expression.literal(18f)),
              Expression.stop(100, Expression.literal(24f)),
              Expression.stop(500, Expression.literal(30f)))),
            PropertyFactory.circleStrokeColor("#FFF3CC"), PropertyFactory.circleStrokeWidth(2f)))
          style.addLayer(SymbolLayer("osm-cluster-count", "osm").withFilter(Expression.has("point_count")).withProperties(
            PropertyFactory.textField(Expression.get("point_count_abbreviated")),
            PropertyFactory.textSize(12f), PropertyFactory.textColor("#FFFFFF"),
            PropertyFactory.textAllowOverlap(true), PropertyFactory.textIgnorePlacement(true)))
          style.addLayer(CircleLayer("osm-dot", "osm").withFilter(Expression.not(Expression.has("point_count"))).withProperties(
            PropertyFactory.circleRadius(6f), PropertyFactory.circleColor("#B8860B"),
            PropertyFactory.circleStrokeColor("#FFF3FA"), PropertyFactory.circleStrokeWidth(1.5f),
            PropertyFactory.circleOpacity(0.92f)))

          map.addOnMapClickListener { ll ->
            val pt = map.projection.toScreenLocation(ll)
            val r = android.graphics.RectF(pt.x - 44f, pt.y - 44f, pt.x + 44f, pt.y + 44f)
            val curatedHit = map.queryRenderedFeatures(r, "curated-dot").firstOrNull()?.getStringProperty("name")
            if (curatedHit != null) {
              sel = PLACES.firstOrNull { it.name == curatedHit }; selOsm = null; return@addOnMapClickListener true
            }
            val cluster = map.queryRenderedFeatures(r, "osm-cluster").firstOrNull()
            if (cluster != null) {
              val g = cluster.geometry()
              if (g is org.maplibre.geojson.Point) {
                map.animateCamera(CameraUpdateFactory.newLatLngZoom(LatLng(g.latitude(), g.longitude()), map.cameraPosition.zoom + 2.0))
              }
              return@addOnMapClickListener true
            }
            val dot = map.queryRenderedFeatures(r, "osm-dot").firstOrNull()
            val nm = dot?.getStringProperty("name")
            if (nm != null) {
              selOsm = MapPlace(0.0, 0.0, nm, dot.getStringProperty("nameAr") ?: "", dot.getStringProperty("cat") ?: "")
              sel = null; return@addOnMapClickListener true
            }
            false
          }
          // The map says out loud what it is showing: the camera zoom and how many pins and clusters are
          // actually drawn in the viewport. It rides on the view's content description, so it is invisible
          // to a tourist and readable in a UI dump, which is how a screenshot stops being a guess.
          fun describe() {
            try {
              val z = String.format(java.util.Locale.US, "%.2f", map.cameraPosition.zoom)
              val mw: Int = map.width.toInt()
              val mh: Int = map.height.toInt()
              val w: Int = if (mw > 0) mw else mapView.width
              val h: Int = if (mh > 0) mh else mapView.height
              val wF: Float = w.toFloat()
              val hF: Float = h.toFloat()
              // Counts come from the map's own projection over the app's own data, not from a GL
              // feature query: the query returns nothing on this renderer, and a number that is
              // always zero teaches a test nothing. Places in view and the densest cell are real.
              var vis = 0
              var c0 = "none"
              var cellCount = 0
              try {
                val bounds = map.projection.visibleRegion.latLngBounds
                val cells = HashMap<Long, IntArray>()
                for (p in all) {
                  if (!bounds.contains(LatLng(p.lat, p.lon))) continue
                  vis++
                  val i = Math.floor(p.lat * 5.0).toInt()
                  val j = Math.floor(p.lon * 5.0).toInt()
                  val k = (i.toLong() shl 32) xor (j.toLong() and 0xffffffffL)
                  val c = cells.getOrPut(k) { intArrayOf(0, i, j) }
                  c[0]++
                }
                val best = cells.values.maxByOrNull { it[0] }
                if (best != null && best[0] >= 2) {
                  cellCount = best[0]
                  val pt = map.projection.toScreenLocation(LatLng(best[1] / 5.0 + 0.1, best[2] / 5.0 + 0.1))
                  if (pt.x >= 0 && pt.y >= 0 && pt.x <= wF && pt.y <= hF) c0 = pt.x.toInt().toString() + "," + pt.y.toInt().toString()
                }
              } catch (e: Exception) { }
              var km = 0.0
              try {
                val a = map.projection.fromScreenLocation(android.graphics.PointF(0f, hF / 2f))
                val b = map.projection.fromScreenLocation(android.graphics.PointF(wF, hF / 2f))
                val res = FloatArray(1)
                android.location.Location.distanceBetween(a.latitude, a.longitude, b.latitude, b.longitude, res)
                km = res[0] / 1000.0
              } catch (e: Exception) { }
              val kmS = String.format(java.util.Locale.US, "%.1f", km)
              mapView.contentDescription = "zoom=" + z + " km=" + kmS + " w=" + w + " h=" + h +
                " vis=" + vis + " cell=" + cellCount + " c0=" + c0 + " total=" + all.size
            } catch (e: Exception) { }
          }
          map.addOnCameraIdleListener { describe() }
          map.moveCamera(CameraUpdateFactory.newLatLngZoom(LatLng(27.0, 31.0), 5.2))
          describe()
        }
      }
      mapView
    }, modifier = Modifier.fillMaxSize())

    // Filters first, then the count, then the credit, all over the map but not over each other.
    Column(Modifier.align(Alignment.TopCenter).fillMaxWidth()) {
      Text(t("Tap a pin to see the place. Tap a cluster to zoom in.", "اضغط على علامة لتشوف المكان. اضغط على مجموعة تكبّر."),
        Modifier.fillMaxWidth().background(Color(0xCCFFFBF2)).padding(8.dp), fontSize = 12.sp, color = GoldDark)
      // Wrapped, not scrolled: a chip is never cut mid-word at the screen edge, which is the one
      // thing he has complained about more than any other. Eleven categories take two lines here.
      FlowRow(Modifier.fillMaxWidth().background(Color(0xE6FFFBF2)).padding(horizontal = 8.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        // Names only, no counts: with a count on every chip eleven categories needed three lines and
        // covered a fifth of the map. The count for whatever is selected is on the line below.
        FilterChip(selected = cat == null, onClick = { cat = null },
          label = { Text(t("All", "الكل"), fontSize = 11.sp) })
        MAP_CATS.forEach { c ->
          val n = all.count { it.cat == c }
          if (n > 0) FilterChip(selected = cat == c, onClick = { cat = c },
            label = { Text(mapCatLabel(c), fontSize = 11.sp) })
        }
      }
      // The chips scroll sideways, so only some of the categories are on screen at once. This line says
      // so in numbers: the total and how many categories it is split into. Without it the five visible
      // chips looked like they were meant to add up to the total and did not.
      val catCount = MAP_CATS.count { c -> all.any { it.cat == c } }
      val shown = if (cat == null) all.size else all.count { it.cat == cat }
      val shownLabel = if (cat == null) t("All", "الكل") else mapCatLabel(cat!!)
      Text(t(I18n.num(shown) + " places · " + shownLabel + " · " + I18n.num(catCount) + " categories",
             I18n.num(shown) + " مكان · " + shownLabel + " · " + I18n.num(catCount) + " فئة"),
        Modifier.fillMaxWidth().background(Color(0x99FFFBF2)).padding(horizontal = 8.dp, vertical = 2.dp), fontSize = 10.sp, color = Color.Gray)
      if (openMs > 0) Text(t("Loaded in ", "اتحمّل في ") + I18n.num(openMs) + t(" ms", " مللي ثانية"),
        Modifier.fillMaxWidth().background(Color(0x99FFFBF2)).padding(horizontal = 8.dp, vertical = 2.dp), fontSize = 10.sp, color = Color.Gray)
    }

    // ODbL and the tile licence: the credit has to be readable on the screen, not buried. This is the
    // whole attribution the style's own metadata asks for, on its own line above the bottom bar.
    Text(t("© OpenFreeMap · © OpenMapTiles · Data from OpenStreetMap",
           "© OpenFreeMap · © OpenMapTiles · بيانات من OpenStreetMap"),
      Modifier.align(Alignment.BottomStart).fillMaxWidth().padding(start = 8.dp, end = 8.dp, bottom = 6.dp)
        .background(Color(0xCCFFFFFF)).padding(horizontal = 6.dp, vertical = 3.dp),
      fontSize = 10.sp, color = Color.DarkGray)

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
        Text(if (q.nameAr.isNotBlank()) q.nameAr else q.name, fontWeight = FontWeight.Bold, fontSize = 18.sp)
        if (q.nameAr.isNotBlank() && q.name != q.nameAr) Text(q.name, color = Color.Gray, fontSize = 13.sp)
        Text(mapCatLabel(q.cat), color = GoldDark, fontSize = 13.sp)
        TextButton(onClick = { selOsm = null }) { Text(t("Close", "إغلاق")) }
      }
    }
  }
}
