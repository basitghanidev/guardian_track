import 'dart:convert';

/// Out-of-band family device pairing payload encoded inside a QR code or shareable string.
class PairingPayload {
  const PairingPayload({
    required this.deviceId,
    required this.displayName,
    required this.sharedSecretHex,
    this.phoneNumber = '',
    this.triggerKeyword = '#LOC#',
  });

  final String deviceId;
  final String displayName;
  final String sharedSecretHex;
  final String phoneNumber;
  final String triggerKeyword;

  static const String schemePrefix = 'guardiantrack://pair?data=';

  String encode() {
    final jsonMap = {
      'v': 1,
      'id': deviceId,
      'name': displayName,
      'key': sharedSecretHex,
      'phone': phoneNumber,
      'kw': triggerKeyword,
    };
    final b64 = base64UrlEncode(utf8.encode(jsonEncode(jsonMap)));
    return '$schemePrefix$b64';
  }

  static PairingPayload? decode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    try {
      final encoded = trimmed.startsWith(schemePrefix)
          ? trimmed.substring(schemePrefix.length)
          : trimmed;
      final jsonStr = utf8.decode(base64Url.decode(base64Url.normalize(encoded)));
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final id = (map['id'] as String? ?? '').trim();
      final key = (map['key'] as String? ?? '').trim();
      if (id.isEmpty || key.length < 32) return null;

      return PairingPayload(
        deviceId: id,
        displayName: (map['name'] as String? ?? 'Family Device').trim(),
        sharedSecretHex: key,
        phoneNumber: (map['phone'] as String? ?? '').trim(),
        triggerKeyword: (map['kw'] as String? ?? '#LOC#').trim(),
      );
    } catch (_) {
      return null;
    }
  }
}
