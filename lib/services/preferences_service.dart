import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/security/sms_crypto.dart';
import '../models/app_role.dart';
import '../models/app_settings.dart';

class PreferencesService {
  PreferencesService._(this._prefs);
  final SharedPreferences _prefs;

  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService._(prefs);
  }

  Future<AppSettings> loadSettings() async {
    var deviceId = _prefs.getString(AppConstants.prefDeviceId) ?? '';
    if (deviceId.isEmpty) {
      deviceId = 'fam-${const Uuid().v4().substring(0, 8)}';
      await _prefs.setString(AppConstants.prefDeviceId, deviceId);
    }

    var sharedSecret = _prefs.getString(AppConstants.prefSharedSecretHex) ?? '';
    if (sharedSecret.isEmpty) {
      sharedSecret = SmsCrypto.generateSharedSecretHex();
      await _prefs.setString(AppConstants.prefSharedSecretHex, sharedSecret);
    }

    return AppSettings(
      role: AppRole.fromString(_prefs.getString(AppConstants.prefRole)),
      deviceId: deviceId,
      childName: _prefs.getString(AppConstants.prefChildName) ??
          AppConstants.defaultChildName,
      parentPhone: _prefs.getString(AppConstants.prefParentPhone) ?? '',
      trackerPhone: _prefs.getString(AppConstants.prefTrackerPhone) ?? '',
      triggerKeyword: _prefs.getString(AppConstants.prefTriggerKeyword) ??
          AppConstants.defaultTriggerKeyword,
      consentAccepted: _prefs.getBool(AppConstants.prefConsentAccepted) ?? false,
      trackingEnabled: _prefs.getBool(AppConstants.prefTrackingEnabled) ?? false,
      sharedSecretHex: sharedSecret,
      strictCryptoSms: _prefs.getBool(AppConstants.prefStrictCryptoSms) ?? false,
      e2eeEnabled: _prefs.getBool(AppConstants.prefE2eeEnabled) ?? false,
    );
  }

  Future<void> setRole(AppRole role) =>
      _prefs.setString(AppConstants.prefRole, role.value);

  Future<void> setDeviceId(String deviceId) =>
      _prefs.setString(AppConstants.prefDeviceId, deviceId.trim());

  Future<void> setChildName(String name) =>
      _prefs.setString(AppConstants.prefChildName, name.trim());

  Future<void> setParentPhone(String phone) =>
      _prefs.setString(AppConstants.prefParentPhone, phone.trim());

  Future<void> setTrackerPhone(String phone) =>
      _prefs.setString(AppConstants.prefTrackerPhone, phone.trim());

  Future<void> setTriggerKeyword(String keyword) {
    final normalized = keyword.trim().isEmpty
        ? AppConstants.defaultTriggerKeyword
        : keyword.trim();
    return _prefs.setString(AppConstants.prefTriggerKeyword, normalized);
  }

  Future<void> setConsentAccepted(bool accepted) =>
      _prefs.setBool(AppConstants.prefConsentAccepted, accepted);

  Future<void> setTrackingEnabled(bool enabled) =>
      _prefs.setBool(AppConstants.prefTrackingEnabled, enabled);

  Future<void> setSharedSecretHex(String secretHex) =>
      _prefs.setString(AppConstants.prefSharedSecretHex, secretHex.trim());

  Future<void> setStrictCryptoSms(bool enabled) =>
      _prefs.setBool(AppConstants.prefStrictCryptoSms, enabled);

  Future<void> setE2eeEnabled(bool enabled) =>
      _prefs.setBool(AppConstants.prefE2eeEnabled, enabled);

  bool getLowBatteryBeaconSent() =>
      _prefs.getBool(AppConstants.prefLowBatterySent) ?? false;

  Future<void> setLowBatteryBeaconSent(bool sent) =>
      _prefs.setBool(AppConstants.prefLowBatterySent, sent);

  Future<List<TrackedDeviceProfile>> loadTrackedDevices(
    String fallbackDeviceId,
    String fallbackPhone,
    String fallbackName,
  ) async {
    final raw = _prefs.getString(AppConstants.prefTrackedDevicesJson);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final devices = decoded
            .map((e) => TrackedDeviceProfile.fromJson(e as Map<String, dynamic>))
            .where((d) => d.deviceId.isNotEmpty)
            .toList();
        if (devices.isNotEmpty) return devices;
      } catch (_) {
        // Fall through to default entry.
      }
    }
    return [
      TrackedDeviceProfile(
        deviceId: fallbackDeviceId,
        displayName: fallbackName,
        phoneNumber: fallbackPhone,
      ),
    ];
  }

  Future<void> saveTrackedDevices(List<TrackedDeviceProfile> devices) {
    final encoded = jsonEncode(devices.map((d) => d.toJson()).toList());
    return _prefs.setString(AppConstants.prefTrackedDevicesJson, encoded);
  }

  Future<void> reload() => _prefs.reload();
}
