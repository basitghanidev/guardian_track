package com.guardiantrack.guardian_track

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

class BootCompletedReceiver : BroadcastReceiver() {

    companion object {
        private const val CHANNEL_ID = "guardiantrack_boot"
        private const val NOTIFICATION_ID = 4103
    }

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }

        val role = TrackingPreferences.getRole(context)
        if (role != "child") return
        if (!TrackingPreferences.isConsentAccepted(context)) return
        if (!TrackingPreferences.isTrackingEnabled(context)) return

        // On Android 14/15+, starting a `location` foreground service directly from
        // BOOT_COMPLETED may throw ForegroundServiceStartNotAllowedException.
        // Try starting the service cleanly, and fall back to a clear tap-to-resume notification.
        try {
            val serviceIntent = Intent(
                context,
                Class.forName("id.flutter.flutter_background_service.BackgroundService"),
            )
            ContextCompat.startForegroundService(context, serviceIntent)
        } catch (_: Throwable) {
            postResumeNotification(context)
        }
    }

    private fun postResumeNotification(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "GuardianTrack Service Status",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Reminds you to resume GuardianTrack location sharing after a reboot."
            }
            manager.createNotificationChannel(channel)
        }

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle("GuardianTrack Ready After Reboot")
            .setContentText("Tap to resume transparent family location sharing.")
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .build()

        manager.notify(NOTIFICATION_ID, notification)
    }
}
