import 'app_role.dart';

class TrackedDeviceProfile {
  const TrackedDeviceProfile({
    required this.deviceId,
    required this.displayName,
    this.phoneNumber = '',
    this.sharedSecretHex = '',
  });

  final String deviceId;
  final String displayName;
  final String phoneNumber;
  final String sharedSecretHex;

  TrackedDeviceProfile copyWith({
    String? deviceId,
    String? displayName,
    String? phoneNumber,
    String? sharedSecretHex,
  }) {
    return TrackedDeviceProfile(
      deviceId: deviceId ?? this.deviceId,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      sharedSecretHex: sharedSecretHex ?? this.sharedSecretHex,
    );
  }

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'displayName': displayName,
        'phoneNumber': phoneNumber,
        'sharedSecretHex': sharedSecretHex,
      };

  factory TrackedDeviceProfile.fromJson(Map<String, dynamic> json) {
    return TrackedDeviceProfile(
      deviceId: (json['deviceId'] as String? ?? '').trim(),
      displayName: (json['displayName'] as String? ?? 'Family Device').trim(),
      phoneNumber: (json['phoneNumber'] as String? ?? '').trim(),
      sharedSecretHex: (json['sharedSecretHex'] as String? ?? '').trim(),
    );
  }
}

class AppSettings {
  const AppSettings({
    required this.role,
    required this.deviceId,
    required this.childName,
    required this.parentPhone,
    required this.trackerPhone,
    required this.triggerKeyword,
    required this.consentAccepted,
    required this.trackingEnabled,
    this.sharedSecretHex = '',
    this.strictCryptoSms = false,
    this.e2eeEnabled = false,
  });

  final AppRole role;
  final String deviceId;
  final String childName;
  final String parentPhone;
  final String trackerPhone;
  final String triggerKeyword;
  final bool consentAccepted;
  final bool trackingEnabled;
  final String sharedSecretHex;
  final bool strictCryptoSms;
  final bool e2eeEnabled;

  AppSettings copyWith({
    AppRole? role,
    String? deviceId,
    String? childName,
    String? parentPhone,
    String? trackerPhone,
    String? triggerKeyword,
    bool? consentAccepted,
    bool? trackingEnabled,
    String? sharedSecretHex,
    bool? strictCryptoSms,
    bool? e2eeEnabled,
  }) {
    return AppSettings(
      role: role ?? this.role,
      deviceId: deviceId ?? this.deviceId,
      childName: childName ?? this.childName,
      parentPhone: parentPhone ?? this.parentPhone,
      trackerPhone: trackerPhone ?? this.trackerPhone,
      triggerKeyword: triggerKeyword ?? this.triggerKeyword,
      consentAccepted: consentAccepted ?? this.consentAccepted,
      trackingEnabled: trackingEnabled ?? this.trackingEnabled,
      sharedSecretHex: sharedSecretHex ?? this.sharedSecretHex,
      strictCryptoSms: strictCryptoSms ?? this.strictCryptoSms,
      e2eeEnabled: e2eeEnabled ?? this.e2eeEnabled,
    );
  }
}
