/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.geojson.Feature
import org.maplibre.geojson.FeatureCollection
import org.maplibre.geojson.Point

/**
 * The point a place request was dropped on, at a size that fits in a card. Nothing to press: it is
 * there so the owner can see where the person meant before deciding.
 */
@Composable
fun MiniMap(lat: Double, lon: Double, heightDp: Int = 150) {
  val ctx = LocalContext.current
  val owner = LocalLifecycleOwner.current
  val mapView = remember { MapLibre.getInstance(ctx); MapView(ctx, MapLibreMapOptions.createFromAttributes(ctx).textureMode(true)) }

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
    mapView.getMapAsync { map ->
      map.cameraPosition = CameraPosition.Builder().target(LatLng(lat, lon)).zoom(12.0).build()
      map.uiSettings.isAttributionEnabled = false
      map.uiSettings.isLogoEnabled = false
      map.setStyle("https://tiles.openfreemap.org/styles/liberty") { style ->
        if (style.getSource("req") == null) {
          style.addSource(org.maplibre.android.style.sources.GeoJsonSource("req",
            FeatureCollection.fromFeatures(listOf(Feature.fromGeometry(Point.fromLngLat(lon, lat))))))
          style.addLayer(org.maplibre.android.style.layers.CircleLayer("req-dot", "req").withProperties(
            org.maplibre.android.style.layers.PropertyFactory.circleColor("#B00020"),
            org.maplibre.android.style.layers.PropertyFactory.circleRadius(7f),
            org.maplibre.android.style.layers.PropertyFactory.circleStrokeColor("#FFFFFF"),
            org.maplibre.android.style.layers.PropertyFactory.circleStrokeWidth(2f)))
        }
      }
    }
    onDispose { owner.lifecycle.removeObserver(obs); mapView.onPause(); mapView.onStop(); mapView.onDestroy() }
  }

  AndroidView(factory = { mapView }, modifier = Modifier.fillMaxWidth().height(heightDp.dp))
}
