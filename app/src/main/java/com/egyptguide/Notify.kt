/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegaemrat@gmail.com
 */

package com.egyptguide

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/**
 * Notifications for the two things a tourist and a guide need to hear without opening the app: the
 * guide answered a request, and a new request came in.
 *
 * There is no push service behind this and no account to keep: the phone asks the database for the
 * user's own bookings (the same two calls the trips screen already makes) and compares each booking's
 * status with the last one it saw. A change is what raises the notification. That costs nothing, needs
 * no key of ours, and cannot leak anyone else's data, because every call is scoped to the user's own
 * key. The price is timing: the background check runs every 15 minutes, which is the shortest interval
 * Android allows for periodic work, plus once whenever the app is opened.
 */
object Notify {
  const val CHANNEL = "trips"

  fun channel(ctx: Context) {
    if (Build.VERSION.SDK_INT < 26) return
    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    if (nm.getNotificationChannel(CHANNEL) == null) {
      nm.createNotificationChannel(NotificationChannel(CHANNEL, I18n.tr("Trips and requests", "الطلبات والرحلات"), NotificationManager.IMPORTANCE_DEFAULT))
    }
  }

  fun can(ctx: Context): Boolean = Build.VERSION.SDK_INT < 33 ||
    ContextCompat.checkSelfPermission(ctx, "android.permission.POST_NOTIFICATIONS") == PackageManager.PERMISSION_GRANTED

  fun show(ctx: Context, id: String, title: String, body: String) {
    if (!can(ctx)) return
    channel(ctx)
    val n = NotificationCompat.Builder(ctx, CHANNEL)
      .setSmallIcon(android.R.drawable.ic_dialog_info)
      .setContentTitle(title)
      .setContentText(body)
      .setStyle(NotificationCompat.BigTextStyle().bigText(body))
      .setAutoCancel(true)
      .build()
    try { (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id.hashCode(), n) } catch (e: Exception) { }
  }
}

object StatusCheck {
  private fun prefs(ctx: Context) = ctx.getSharedPreferences("eg", Context.MODE_PRIVATE)

  private fun words(status: String): String = when (status) {
    "accepted" -> I18n.tr("Your guide accepted. You can see their phone in My trips.", "مرشدك قبل الطلب. تقدر تشوف تليفونه في رحلاتي.")
    "declined" -> I18n.tr("Your guide could not take this trip.", "المرشد مش هيقدر ياخد الرحلة دي.")
    "completed" -> I18n.tr("Trip completed. Rate your guide when you can.", "الرحلة خلصت. قيّم مرشدك لما تقدر.")
    "requested" -> I18n.tr("New trip request.", "فيه طلب رحلة جديد.")
    else -> status
  }

  /** One pass over the user's own bookings. Returns how many notifications it raised. */
  suspend fun run(ctx: Context): Int {
    val p = prefs(ctx)
    var posted = 0
    val tkey = p.getString("tkey", null)
    if (tkey != null) {
      try {
        for (b in Api.myBookings(tkey)) {
          val seen = p.getString("st_" + b.id, null)
          if (seen != null && seen != b.status) {
            Notify.show(ctx, b.id, I18n.tr("Your trip", "رحلتك") + (if (b.guideName.isNotBlank()) " · " + b.guideName else ""), words(b.status))
            posted++
          }
          p.edit().putString("st_" + b.id, b.status).apply()
        }
      } catch (e: Exception) { }
    }
    val gid = p.getString("gid", "") ?: ""
    val gkey = p.getString("gkey", "") ?: ""
    if (gid.isNotBlank() && gkey.isNotBlank()) {
      try {
        for (b in Api.guideRequests(gid, gkey)) {
          val seen = p.getString("gst_" + b.id, null)
          if (seen != null && seen != b.status) {
            Notify.show(ctx, "g" + b.id, I18n.tr("Trip request", "طلب رحلة"), words(b.status) + (if (b.tourist.isNotBlank()) " · " + b.tourist else ""))
            posted++
          }
          p.edit().putString("gst_" + b.id, b.status).apply()
        }
      } catch (e: Exception) { }
    }
    return posted
  }

  /** The first pass only remembers what is already there, so installing the app raises nothing. */
  fun seedIfNeeded(ctx: Context) {
    val p = prefs(ctx)
    if (p.getBoolean("st_seeded", false)) return
    p.edit().putBoolean("st_seeded", true).apply()
  }
}

class StatusWorker(ctx: Context, params: WorkerParameters) : CoroutineWorker(ctx, params) {
  override suspend fun doWork(): Result {
    try {
      // The worker can start in a process where nothing has set the language yet, so the notification
      // would come out in English on an Arabic phone. It reads the same preference the app reads.
      I18n.init(applicationContext, Prefs(applicationContext).lang)
      StatusCheck.run(applicationContext)
    } catch (e: Exception) { }
    return Result.success()
  }
}

fun scheduleStatusCheck(ctx: Context) {
  try {
    val req = PeriodicWorkRequestBuilder<StatusWorker>(15, TimeUnit.MINUTES).build()
    WorkManager.getInstance(ctx).enqueueUniquePeriodicWork("eg-status", ExistingPeriodicWorkPolicy.KEEP, req)
  } catch (e: Exception) { }
}
