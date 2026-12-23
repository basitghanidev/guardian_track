package com.guardiantrack.guardian_track

import java.nio.ByteBuffer
import java.security.MessageDigest
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec
import kotlin.math.abs

/**
 * Cryptographic SMS command verifier matching Dart `SmsCrypto`:
 * Format: `CMD:LOC:<epochSec>:<totp6>:<hmac8>`
 * - Uses HMAC-SHA256 for both TOTP (30s step, ±1 drift window) and message authentication.
 * - Rejects stale commands beyond ±120 seconds and exact replayed tokens.
 * - Uses constant-time equality (`MessageDigest.isEqual`) to prevent timing side-channels.
 */
object SmsCommandAuth {
    private const val TOTP_STEP_SECONDS = 30L
    private const val MAX_CLOCK_SKEW_SECONDS = 120L

    data class VerificationResult(
        val isValid: Boolean,
        val token: String? = null,
        val reason: String = "ok",
    )

    fun isSignedCommand(body: String): Boolean =
        body.trim().startsWith("CMD:LOC:", ignoreCase = true)

    fun verifySignedCommand(
        body: String,
        secretHex: String,
        nowEpochSec: Long,
        seenTokens: Set<String>,
    ): VerificationResult {
        val secretBytes = decodeHex(secretHex)
            ?: return VerificationResult(false, reason = "missing_or_invalid_secret")
        if (secretBytes.size < 16) {
            return VerificationResult(false, reason = "secret_too_short")
        }

        val trimmed = body.trim()
        val parts = trimmed.split(":")
        if (parts.size != 5) {
            return VerificationResult(false, reason = "malformed_command")
        }

        if (!parts[0].equals("CMD", ignoreCase = true) ||
            !parts[1].equals("LOC", ignoreCase = true)
        ) {
            return VerificationResult(false, reason = "invalid_prefix")
        }

        val epochSec = parts[2].toLongOrNull()
            ?: return VerificationResult(false, reason = "invalid_epoch")
        val receivedTotp = parts[3]
        val receivedHmac = parts[4].lowercase()

        if (receivedTotp.length != 6 || receivedTotp.any { !it.isDigit() }) {
            return VerificationResult(false, reason = "invalid_totp_format")
        }
        if (receivedHmac.length != 8) {
            return VerificationResult(false, reason = "invalid_hmac_format")
        }

        if (abs(nowEpochSec - epochSec) > MAX_CLOCK_SKEW_SECONDS) {
            return VerificationResult(false, reason = "expired_timestamp")
        }

        val token = "$epochSec:$receivedTotp:$receivedHmac"
        if (seenTokens.contains(token)) {
            return VerificationResult(false, reason = "replayed_token")
        }

        val payload = "CMD:LOC:$epochSec:$receivedTotp"
        val expectedHmac = hmacSha256Hex(secretBytes, payload.toByteArray(Charsets.UTF_8)).take(8)
        if (!MessageDigest.isEqual(
                expectedHmac.toByteArray(Charsets.UTF_8),
                receivedHmac.toByteArray(Charsets.UTF_8),
            )
        ) {
            return VerificationResult(false, reason = "invalid_hmac")
        }

        val baseStep = nowEpochSec / TOTP_STEP_SECONDS
        val totpMatches = listOf(baseStep - 1, baseStep, baseStep + 1).any { step ->
            val candidate = generateTotp(secretBytes, step)
            MessageDigest.isEqual(
                candidate.toByteArray(Charsets.UTF_8),
                receivedTotp.toByteArray(Charsets.UTF_8),
            )
        }
        if (!totpMatches) {
            return VerificationResult(false, reason = "invalid_totp")
        }

        return VerificationResult(true, token = token, reason = "verified_hmac_totp")
    }

    private fun generateTotp(secretBytes: ByteArray, stepCounter: Long): String {
        val counterBytes = ByteBuffer.allocate(8).putLong(stepCounter).array()
        val digest = hmacSha256(secretBytes, counterBytes)
        val offset = digest.last().toInt() and 0x0F
        val binary =
            ((digest[offset].toInt() and 0x7F) shl 24) or
                ((digest[offset + 1].toInt() and 0xFF) shl 16) or
                ((digest[offset + 2].toInt() and 0xFF) shl 8) or
                (digest[offset + 3].toInt() and 0xFF)
        val otp = binary % 1_000_000
        return otp.toString().padStart(6, '0')
    }

    private fun hmacSha256(key: ByteArray, data: ByteArray): ByteArray {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(key, "HmacSHA256"))
        return mac.doFinal(data)
    }

    private fun hmacSha256Hex(key: ByteArray, data: ByteArray): String =
        hmacSha256(key, data).joinToString("") { "%02x".format(it) }

    private fun decodeHex(raw: String): ByteArray? {
        val hex = raw.trim()
        if (hex.isEmpty() || hex.length % 2 != 0) return null
        return try {
            ByteArray(hex.length / 2) { i ->
                hex.substring(i * 2, i * 2 + 2).toInt(16).toByte()
            }
        } catch (_: NumberFormatException) {
            null
        }
    }
}
