package com.guardiantrack.guardian_track

import android.content.Context
import android.content.SharedPreferences

object TrackingPreferences {
    private const val PREFS_NAME = "FlutterSharedPreferences"

    private const val KEY_ROLE = "flutter.app_role"
    private const val KEY_PARENT_PHONE = "flutter.parent_phone"
    private const val KEY_TRIGGER_KEYWORD = "flutter.trigger_keyword"
    private const val KEY_CONSENT_ACCEPTED = "flutter.consent_accepted"
    private const val KEY_TRACKING_ENABLED = "flutter.tracking_enabled"
    private const val KEY_LAST_SMS_REPLY = "flutter.last_sms_reply"
    private const val KEY_LAST_SMS_REPLY_SENDER = "flutter.last_sms_reply_sender"
    private const val KEY_LAST_SMS_REPLY_TIME = "flutter.last_sms_reply_time"
    private const val KEY_LAST_SMS_TRIGGER_MS = "flutter.last_sms_trigger_ms"
    private const val KEY_SHARED_SECRET_HEX = "flutter.shared_secret_hex"
    private const val KEY_STRICT_CRYPTO_SMS = "flutter.strict_crypto_sms"
    private const val KEY_SEEN_SMS_TOKENS = "flutter.seen_sms_tokens"
    private const val KEY_PENDING_NATIVE_AUDITS = "flutter.pending_native_audit_logs"

    const val DEFAULT_TRIGGER_KEYWORD = "#LOC#"
    const val SMS_TRIGGER_COOLDOWN_MS = 60_000L
    private const val MAX_SEEN_TOKENS = 20
    private const val MAX_PENDING_AUDITS = 50

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun getRole(context: Context): String =
        prefs(context).getString(KEY_ROLE, "unset") ?: "unset"

    fun getParentPhone(context: Context): String =
        prefs(context).getString(KEY_PARENT_PHONE, "")?.trim() ?: ""

    fun getTriggerKeyword(context: Context): String {
        val raw = prefs(context).getString(KEY_TRIGGER_KEYWORD, DEFAULT_TRIGGER_KEYWORD)?.trim()
        return if (raw.isNullOrEmpty()) DEFAULT_TRIGGER_KEYWORD else raw
    }

    fun isConsentAccepted(context: Context): Boolean =
        prefs(context).getBoolean(KEY_CONSENT_ACCEPTED, false)

    fun isTrackingEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_TRACKING_ENABLED, false)

    fun saveLastSmsReply(context: Context, sender: String, body: String) {
        prefs(context).edit()
            .putString(KEY_LAST_SMS_REPLY, body)
            .putString(KEY_LAST_SMS_REPLY_SENDER, sender)
            .putLong(KEY_LAST_SMS_REPLY_TIME, System.currentTimeMillis())
            .apply()
    }

    fun getLastSmsReply(context: Context): Map<String, Any>? {
        val body = prefs(context).getString(KEY_LAST_SMS_REPLY, null) ?: return null
        val sender = prefs(context).getString(KEY_LAST_SMS_REPLY_SENDER, "") ?: ""
        val time = prefs(context).getLong(KEY_LAST_SMS_REPLY_TIME, 0L)
        return mapOf(
            "sender" to sender,
            "body" to body,
            "timestampMs" to time,
        )
    }

    fun clearLastSmsReply(context: Context) {
        prefs(context).edit()
            .remove(KEY_LAST_SMS_REPLY)
            .remove(KEY_LAST_SMS_REPLY_SENDER)
            .remove(KEY_LAST_SMS_REPLY_TIME)
            .apply()
    }

    fun canHandleSmsTrigger(context: Context, nowMs: Long): Boolean {
        val lastMs = prefs(context).getLong(KEY_LAST_SMS_TRIGGER_MS, 0L)
        if (nowMs - lastMs < SMS_TRIGGER_COOLDOWN_MS) return false
        prefs(context).edit().putLong(KEY_LAST_SMS_TRIGGER_MS, nowMs).apply()
        return true
    }

    fun getSharedSecretHex(context: Context): String =
        prefs(context).getString(KEY_SHARED_SECRET_HEX, "")?.trim() ?: ""

    fun isStrictCryptoSms(context: Context): Boolean =
        prefs(context).getBoolean(KEY_STRICT_CRYPTO_SMS, false)

    fun getSeenSmsTokens(context: Context): Set<String> {
        val raw = prefs(context).getString(KEY_SEEN_SMS_TOKENS, "") ?: ""
        if (raw.isBlank()) return emptySet()
        return raw.split(",").map { it.trim() }.filter { it.isNotEmpty() }.toSet()
    }

    fun recordSeenSmsToken(context: Context, token: String) {
        val current = getSeenSmsTokens(context).toMutableList()
        current.add(token)
        val trimmed = if (current.size > MAX_SEEN_TOKENS) {
            current.takeLast(MAX_SEEN_TOKENS)
        } else {
            current
        }
        prefs(context).edit()
            .putString(KEY_SEEN_SMS_TOKENS, trimmed.joinToString(","))
            .apply()
    }

    fun appendPendingAudit(
        context: Context,
        eventType: String,
        detail: String,
        timestampMs: Long,
    ) {
        val existing = prefs(context).getString(KEY_PENDING_NATIVE_AUDITS, "") ?: ""
        val lines = existing.split("\n").filter { it.isNotBlank() }.toMutableList()
        val safeDetail = detail.replace("|", "/").replace("\n", " ").take(160)
        lines.add("$timestampMs|$eventType|$safeDetail")
        val trimmed = if (lines.size > MAX_PENDING_AUDITS) {
            lines.takeLast(MAX_PENDING_AUDITS)
        } else {
            lines
        }
        prefs(context).edit()
            .putString(KEY_PENDING_NATIVE_AUDITS, trimmed.joinToString("\n"))
            .apply()
    }

    fun drainPendingAudits(context: Context): List<Map<String, Any>> {
        val existing = prefs(context).getString(KEY_PENDING_NATIVE_AUDITS, "") ?: ""
        if (existing.isBlank()) return emptyList()
        prefs(context).edit().remove(KEY_PENDING_NATIVE_AUDITS).apply()
        return existing.split("\n").mapNotNull { line ->
            val parts = line.split("|", limit = 3)
            if (parts.size != 3) return@mapNotNull null
            val ts = parts[0].toLongOrNull() ?: return@mapNotNull null
            mapOf(
                "timestampMs" to ts,
                "eventType" to parts[1],
                "detail" to parts[2],
            )
        }
    }

    fun normalizeDigits(phone: String): String = phone.filter { it.isDigit() }

    fun phoneNumbersMatch(a: String, b: String): Boolean {
        val digitsA = normalizeDigits(a)
        val digitsB = normalizeDigits(b)
        if (digitsA.isEmpty() || digitsB.isEmpty()) return false
        if (digitsA == digitsB) return true
        val compareLen = minOf(digitsA.length, digitsB.length, 10)
        if (compareLen < 7) return false
        return digitsA.takeLast(compareLen) == digitsB.takeLast(compareLen)
    }
}
