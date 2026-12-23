import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'sms_crypto.dart';

/// Client-side End-to-End Encryption (AES-256-GCM) for cloud-relayed location
/// coordinates and emergency messages (OWASP MASVS-CRYPTO).
class E2eeCryptoService {
  static final AesGcm _cipher = AesGcm.with256bits();

  static Future<SecretKey?> _deriveKey(String secretHex) async {
    final bytes = SmsCrypto.decodeHex(secretHex);
    if (bytes == null || bytes.length != 32) return null;
    return SecretKey(bytes);
  }

  /// Encrypts a JSON map into a compact Base64 envelope containing nonce, mac, and ciphertext.
  static Future<Map<String, dynamic>?> encryptJson({
    required Map<String, dynamic> plaintext,
    required String secretHex,
  }) async {
    final key = await _deriveKey(secretHex);
    if (key == null) return null;

    final nonce = _cipher.newNonce();
    final clearBytes = utf8.encode(jsonEncode(plaintext));
    final secretBox = await _cipher.encrypt(
      clearBytes,
      secretKey: key,
      nonce: nonce,
    );

    return {
      'e2ee': true,
      'alg': 'AES-256-GCM',
      'nonce': base64Encode(secretBox.nonce),
      'ct': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };
  }

  /// Decrypts an envelope produced by [encryptJson].
  static Future<Map<String, dynamic>?> decryptJson({
    required Map<String, dynamic> envelope,
    required String secretHex,
  }) async {
    if (envelope['e2ee'] != true) return null;
    final key = await _deriveKey(secretHex);
    if (key == null) return null;

    try {
      final box = SecretBox(
        base64Decode(envelope['ct'] as String),
        nonce: base64Decode(envelope['nonce'] as String),
        mac: Mac(base64Decode(envelope['mac'] as String)),
      );
      final clearBytes = await _cipher.decrypt(box, secretKey: key);
      final decoded = jsonDecode(utf8.decode(clearBytes));
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }
}
