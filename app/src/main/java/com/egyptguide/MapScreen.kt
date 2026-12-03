package com.egyptguide

import android.view.ViewGroup
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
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
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapView

data class Place(val name: String, val nameAr: String, val city: String, val lat: Double, val lon: Double, val about: String)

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

@Composable
fun MapScreen(onFindGuides: (String) -> Unit) {
  val ctx = LocalContext.current
  var sel by remember { mutableStateOf<Place?>(null) }
  val owner = LocalLifecycleOwner.current
  val mapView = remember { MapLibre.getInstance(ctx); MapView(ctx) }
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
      mapView.getMapAsync { map ->
        map.setStyle("https://tiles.openfreemap.org/styles/liberty") { style ->
          val fc = org.maplibre.geojson.FeatureCollection.fromFeatures(PLACES.map {
            val f = org.maplibre.geojson.Feature.fromGeometry(org.maplibre.geojson.Point.fromLngLat(it.lon, it.lat))
            f.addStringProperty("name", it.name); f
          })
          style.addSource(org.maplibre.android.style.sources.GeoJsonSource("places", fc))
          style.addLayer(org.maplibre.android.style.layers.CircleLayer("places-halo", "places").withProperties(
            org.maplibre.android.style.layers.PropertyFactory.circleRadius(13f),
            org.maplibre.android.style.layers.PropertyFactory.circleColor("#FFFFFF")))
          style.addLayer(org.maplibre.android.style.layers.CircleLayer("places-dot", "places").withProperties(
            org.maplibre.android.style.layers.PropertyFactory.circleRadius(9f),
            org.maplibre.android.style.layers.PropertyFactory.circleColor("#B8860B"),
            org.maplibre.android.style.layers.PropertyFactory.circleStrokeColor("#5C4300"),
            org.maplibre.android.style.layers.PropertyFactory.circleStrokeWidth(2f)))
          map.addOnMapClickListener { ll ->
            val pt = map.projection.toScreenLocation(ll)
            val r = android.graphics.RectF(pt.x - 40f, pt.y - 40f, pt.x + 40f, pt.y + 40f)
            val hit = map.queryRenderedFeatures(r, "places-dot").firstOrNull()?.getStringProperty("name")
            if (hit != null) { sel = PLACES.firstOrNull { it.name == hit }; true } else false
          }
          map.moveCamera(CameraUpdateFactory.newLatLngZoom(LatLng(27.0, 31.0), 5.2))
        }
      }
      mapView
    }, modifier = Modifier.fillMaxSize())
    Text(t("Tap a pin to see the place and find guides near it.", "اضغط على علامة لتشوف المكان وتلاقي مرشدين جنبه."),
      Modifier.align(Alignment.TopCenter).fillMaxWidth().background(Color(0xCCFFFBF2)).padding(8.dp), fontSize = 13.sp, color = GoldDark)
    Text("© OpenStreetMap contributors · Tiles: OpenFreeMap · MapLibre",
      Modifier.align(Alignment.BottomStart).background(Color(0x99FFFFFF)).padding(horizontal = 6.dp, vertical = 2.dp), fontSize = 10.sp, color = Color.DarkGray)
    val p = sel
    if (p != null) Card(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(12.dp), colors = CardDefaults.cardColors(containerColor = Color.White), elevation = CardDefaults.cardElevation(6.dp)) {
      Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(t(p.name, p.nameAr), fontWeight = FontWeight.Bold, fontSize = 18.sp)
        Text(cityName(p.city), color = GoldDark, fontSize = 13.sp)
        Text(t(p.about, p.about))
        Button(onClick = { onFindGuides(p.city) }) { Text(t("Find guides in ", "دوّر على مرشدين في ") + cityName(p.city)) }
      }
    }
  }
}
