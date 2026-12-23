package com.guardiantrack.guardian_track

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Telephony
import android.telephony.SmsManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.atomic.AtomicBoolean

class SmsBroadcastReceiver : BroadcastReceiver() {

    companion object {
        private const val GPS_TIMEOUT_MS = 15_000L
        private const val SMS_CHANNEL_ID = "guardiantrack_sms_alerts"
        private const val SMS_NOTIFICATION_ID = 4102
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        val sender = messages.firstOrNull()?.originatingAddress ?: return
        val fullBody = messages.joinToString(separator = "") { it.messageBody ?: "" }.trim()
        val nowMs = System.currentTimeMillis()

        // Parent / Viewer Mode: capture incoming LOC: replies for map plotting.
        if (fullBody.contains("LOC:", ignoreCase = true)) {
            TrackingPreferences.saveLastSmsReply(context, sender, fullBody)
            SmsEventBus.emitSmsEvent(sender, fullBody, nowMs)
            return
        }

        // Child / Tracker Mode: respond only when role is child, consent is accepted,
        // sender matches the authorized parent number, and message contains the trigger keyword.
        val role = TrackingPreferences.getRole(context)
        if (role != "child") return
        if (!TrackingPreferences.isConsentAccepted(context)) return

        val authorizedParent = TrackingPreferences.getParentPhone(context)
        val triggerKeyword = TrackingPreferences.getTriggerKeyword(context)
        val sharedSecretHex = TrackingPreferences.getSharedSecretHex(context)
        val strictCrypto = TrackingPreferences.isStrictCryptoSms(context)

        if (authorizedParent.isEmpty()) return
        if (!TrackingPreferences.phoneNumbersMatch(sender, authorizedParent)) return

        val isSigned = SmsCommandAuth.isSignedCommand(fullBody)
        val matchesLegacy = fullBody.contains(triggerKeyword, ignoreCase = true)

        if (!isSigned && !matchesLegacy) return

        val authMethod: String
        if (isSigned) {
            val result = SmsCommandAuth.verifySignedCommand(
                body = fullBody,
                secretHex = sharedSecretHex,
                nowEpochSec = nowMs / 1000L,
                seenTokens = TrackingPreferences.getSeenSmsTokens(context),
            )
            if (!result.isValid) {
                TrackingPreferences.appendPendingAudit(
                    context = context,
                    eventType = "sms_rejected",
                    detail = "Rejected signed SMS from authorized sender (${result.reason}).",
                    timestampMs = nowMs,
                )
                return
            }
            result.token?.let { TrackingPreferences.recordSeenSmsToken(context, it) }
            authMethod = "HMAC-SHA256 + TOTP"
        } else {
            if (strictCrypto && sharedSecretHex.isNotEmpty()) {
                TrackingPreferences.appendPendingAudit(
                    context = context,
                    eventType = "sms_rejected",
                    detail = "Rejected unsigned legacy SMS because strict cryptographic mode is enabled.",
                    timestampMs = nowMs,
                )
                return
            }
            authMethod = "Legacy Keyword"
        }

        if (!TrackingPreferences.canHandleSmsTrigger(context, nowMs)) {
            TrackingPreferences.appendPendingAudit(
                context = context,
                eventType = "sms_rate_limited",
                detail = "SMS ping ignored due to 60-second cooldown.",
                timestampMs = nowMs,
            )
            return
        }

        TrackingPreferences.appendPendingAudit(
            context = context,
            eventType = "sms_location_shared",
            detail = "Shared GPS via SMS ($authMethod).",
            timestampMs = nowMs,
        )

        // Show a clear, transparent notification on the child device whenever location is shared.
        showTransparentSmsNotification(
            context = context,
            title = "Location Request Answered",
            message = "GuardianTrack is sharing your GPS location with your authorized guardian via SMS.",
        )

        val pendingResult = goAsync()
        val finished = AtomicBoolean(false)

        val wakeLock = (context.getSystemService(Context.POWER_SERVICE) as? PowerManager)
            ?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "GuardianTrack::SmsLocationLock")
        wakeLock?.acquire(20_000L)

        fun finishOnce() {
            if (finished.compareAndSet(false, true)) {
                try {
                    if (wakeLock?.isHeld == true) wakeLock.release()
                } catch (_: Exception) {
                }
                pendingResult.finish()
            }
        }

        fetchLocationWithFallback(context) { location ->
            val reply = formatReplyMessage(context, location)
            sendSmsReply(context, sender, reply)
            SmsEventBus.emitSmsEvent(sender, "TRIGGER_ANSWERED:$reply", System.currentTimeMillis())
            finishOnce()
        }
    }

    private fun fetchLocationWithFallback(context: Context, onResult: (Location?) -> Unit) {
        val hasFine = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED

        if (!hasFine && !hasCoarse) {
            onResult(null)
            return
        }

        val locationManager =
            context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (locationManager == null) {
            onResult(null)
            return
        }

        val mainHandler = Handler(Looper.getMainLooper())
        val delivered = AtomicBoolean(false)

        lateinit var listener: LocationListener
        val timeoutRunnable = Runnable {
            if (delivered.compareAndSet(false, true)) {
                try {
                    locationManager.removeUpdates(listener)
                } catch (_: Exception) {
                }
                onResult(getBestLastKnownLocation(locationManager, hasFine))
            }
        }

        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (delivered.compareAndSet(false, true)) {
                    mainHandler.removeCallbacks(timeoutRunnable)
                    try {
                        locationManager.removeUpdates(this)
                    } catch (_: Exception) {
                    }
                    onResult(location)
                }
            }

            @Deprecated("Deprecated in Android API 29")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        try {
            val providers = mutableListOf<String>()
            if (hasFine && locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                providers.add(LocationManager.GPS_PROVIDER)
            }
            if (locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                providers.add(LocationManager.NETWORK_PROVIDER)
            }

            if (providers.isEmpty()) {
                onResult(getBestLastKnownLocation(locationManager, hasFine))
                return
            }

            for (provider in providers) {
                locationManager.requestLocationUpdates(
                    provider,
                    0L,
                    0f,
                    listener,
                    Looper.getMainLooper(),
                )
            }
            mainHandler.postDelayed(timeoutRunnable, GPS_TIMEOUT_MS)
        } catch (_: SecurityException) {
            onResult(getBestLastKnownLocation(locationManager, hasFine))
        } catch (_: Exception) {
            onResult(getBestLastKnownLocation(locationManager, hasFine))
        }
    }

    private fun getBestLastKnownLocation(
        locationManager: LocationManager,
        hasFine: Boolean,
    ): Location? {
        val candidates = mutableListOf<Location>()
        try {
            if (hasFine) {
                locationManager.getLastKnownLocation(LocationManager.GPS_PROVIDER)
                    ?.let { candidates.add(it) }
            }
            locationManager.getLastKnownLocation(LocationManager.NETWORK_PROVIDER)
                ?.let { candidates.add(it) }
            locationManager.getLastKnownLocation(LocationManager.PASSIVE_PROVIDER)
                ?.let { candidates.add(it) }
        } catch (_: SecurityException) {
            return null
        }
        return candidates.maxByOrNull { it.time }
    }

    private fun getBatteryPercent(context: Context): Int {
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
        val level = bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY) ?: -1
        return if (level in 0..100) level else -1
    }

    private fun formatReplyMessage(context: Context, location: Location?): String {
        val battery = getBatteryPercent(context)
        val batteryText = if (battery >= 0) "$battery%" else "N/A"
        val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val timestamp = formatter.format(Date())

        return if (location != null) {
            val lat = String.format(Locale.US, "%.6f", location.latitude)
            val lng = String.format(Locale.US, "%.6f", location.longitude)
            "LOC:$lat,$lng,$batteryText,$timestamp\nhttps://maps.google.com/?q=$lat,$lng"
        } else {
            "LOC:UNAVAILABLE,UNAVAILABLE,$batteryText,$timestamp"
        }
    }

    private fun sendSmsReply(context: Context, recipient: String, message: String) {
        val hasSendSms = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.SEND_SMS,
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasSendSms) return

        try {
            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                context.getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
            val parts = smsManager.divideMessage(message)
            if (parts.size > 1) {
                smsManager.sendMultipartTextMessage(recipient, null, parts, null, null)
            } else {
                smsManager.sendTextMessage(recipient, null, message, null, null)
            }
        } catch (_: Exception) {
            // Leave visible notification so user knows attempt occurred.
        }
    }

    private fun showTransparentSmsNotification(
        context: Context,
        title: String,
        message: String,
    ) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                SMS_CHANNEL_ID,
                "SMS Location Sharing Alerts",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Visible notifications when an authorized guardian requests location via SMS."
            }
            manager.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(context, SMS_CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .build()

        manager.notify(SMS_NOTIFICATION_ID, notification)
    }
}
