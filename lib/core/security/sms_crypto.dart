import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Cryptographic SMS command builder & verifier matching native `SmsCommandAuth.kt`.
///
/// Format: `CMD:LOC:<epochSec>:<totp6>:<hmac8>`
abstract final class SmsCrypto {
  static const int totpStepSeconds = 30;
  static const int maxClockSkewSeconds = 120;

  /// Generates a 256-bit cryptographically secure shared secret as 64 lowercase hex chars.
  static String generateSharedSecretHex({int byteLength = 32}) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return bytesToHex(bytes);
  }

  /// Builds a signed, replay-resistant SMS location command.
  static String buildSignedLocationCommand({
    required String secretHex,
    int? epochSeconds,
  }) {
    final secretBytes = decodeHex(secretHex);
    if (secretBytes == null || secretBytes.length < 16) {
      throw ArgumentError('Shared secret must be at least 16 bytes of valid hex.');
    }

    final nowSec =
        epochSeconds ?? (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000);
    final step = nowSec ~/ totpStepSeconds;
    final totp = generateTotp(secretBytes, step);
    final payload = 'CMD:LOC:$nowSec:$totp';
    final hmac8 =
        hmacSha256Hex(secretBytes, utf8.encode(payload)).substring(0, 8);
    return '$payload:$hmac8';
  }

  /// Verifies a signed command (useful for unit tests and diagnostics).
  static bool verifySignedCommand({
    required String command,
    required String secretHex,
    int? nowEpochSeconds,
    Set<String> seenTokens = const {},
  }) {
    final secretBytes = decodeHex(secretHex);
    if (secretBytes == null || secretBytes.length < 16) return false;

    final parts = command.trim().split(':');
    if (parts.length != 5) return false;
    if (parts[0].toUpperCase() != 'CMD' || parts[1].toUpperCase() != 'LOC') {
      return false;
    }

    final epochSec = int.tryParse(parts[2]);
    if (epochSec == null) return false;

    final receivedTotp = parts[3];
    final receivedHmac = parts[4].toLowerCase();
    if (receivedTotp.length != 6 || int.tryParse(receivedTotp) == null) {
      return false;
    }
    if (receivedHmac.length != 8) return false;

    final nowSec = nowEpochSeconds ??
        (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000);
    if ((nowSec - epochSec).abs() > maxClockSkewSeconds) return false;

    final token = '$epochSec:$receivedTotp:$receivedHmac';
    if (seenTokens.contains(token)) return false;

    final payload = 'CMD:LOC:$epochSec:$receivedTotp';
    final expectedHmac =
        hmacSha256Hex(secretBytes, utf8.encode(payload)).substring(0, 8);
    if (!constantTimeEquals(expectedHmac, receivedHmac)) return false;

    final baseStep = nowSec ~/ totpStepSeconds;
    return [baseStep - 1, baseStep, baseStep + 1].any(
      (step) => constantTimeEquals(generateTotp(secretBytes, step), receivedTotp),
    );
  }

  static String generateTotp(List<int> secretBytes, int stepCounter) {
    final bd = ByteData(8)..setInt64(0, stepCounter, Endian.big);
    final digest = Hmac(sha256, secretBytes)
        .convert(bd.buffer.asUint8List())
        .bytes;
    final offset = digest.last & 0x0F;
    final binary = ((digest[offset] & 0x7F) << 24) |
        ((digest[offset + 1] & 0xFF) << 16) |
        ((digest[offset + 2] & 0xFF) << 8) |
        (digest[offset + 3] & 0xFF);
    return (binary % 1000000).toString().padLeft(6, '0');
  }

  static String hmacSha256Hex(List<int> key, List<int> data) {
    return Hmac(sha256, key).convert(data).toString().toLowerCase();
  }

  static bool constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static String bytesToHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static List<int>? decodeHex(String raw) {
    final hex = raw.trim();
    if (hex.isEmpty || hex.length.isOdd) return null;
    final out = <int>[];
    for (var i = 0; i < hex.length; i += 2) {
      final parsed = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (parsed == null) return null;
      out.add(parsed);
    }
    return out;
  }
}
