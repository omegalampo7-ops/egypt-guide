/*
 * Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
 * This file is part of Egypt Guide (مرشد مصر), proprietary software.
 * Copying, modification or distribution without written permission is prohibited.
 * See the LICENSE file in the repository root. Contact: omegasong9@gmail.com
 */

package com.omega.huntbot

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * The run notification: ongoing and non-dismissable, with a STOP action, so the run can be
 * started and stopped with no window of ours on screen. A notification is not a window, so it
 * can never appear in a capture.
 */
class RunNotification(private val ctx: Context) {
    companion object {
        const val CHANNEL = "huntbot_run"
        const val ID = 4242
        const val ACTION_STOP = "com.omega.huntbot.STOP"
        const val ACTION_GONE = "com.omega.huntbot.NOTIF_GONE"
    }

    private val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun channel() {
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "HuntBot run", NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) }
            )
        }
    }

    fun allowed(): Boolean = nm.areNotificationsEnabled()

    /** Posts the notification. Returns false if the system will not show it. */
    fun show(p: Progress): Boolean {
        if (!allowed()) return false
        return try { nm.notify(ID, build(p)); true } catch (_: Throwable) { false }
    }

    fun update(p: Progress) { if (allowed()) try { nm.notify(ID, build(p)) } catch (_: Throwable) {} }

    fun cancel() { try { nm.cancel(ID) } catch (_: Throwable) {} }

    private fun build(p: Progress): Notification {
        val stop = PendingIntent.getBroadcast(
            ctx, 1, Intent(ACTION_STOP).setPackage(ctx.packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val gone = PendingIntent.getBroadcast(
            ctx, 2, Intent(ACTION_GONE).setPackage(ctx.packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (android.os.Build.VERSION.SDK_INT >= 26)
            Notification.Builder(ctx, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(ctx)
        return b
            .setSmallIcon(android.R.drawable.stat_notify_sync)
            .setContentTitle("HuntBot شغال")
            .setContentText("لقطات " + p.captures + " • لمسات " + p.taps + " • الشاشة: " + p.stage)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setDeleteIntent(gone)
            .addAction(Notification.Action.Builder(null, "STOP", stop).build())
            .build()
    }
}
