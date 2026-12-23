import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/security/pairing_payload.dart';
import '../core/security/sms_crypto.dart';
import '../models/app_settings.dart';
import '../models/audit_log_entry.dart';
import '../models/device_status.dart';
import '../models/emergency_message.dart';
import '../models/location_record.dart';
import '../models/safe_zone.dart';
import '../services/background_tracker_service.dart';
import '../services/device_info_service.dart';
import '../services/firebase_sync_service.dart';
import '../services/local_db_service.dart';
import '../services/location_service.dart';
import '../services/native_platform_service.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../services/preferences_service.dart';

class TrackerController extends ChangeNotifier {
  TrackerController({
    required PreferencesService prefsService,
    required LocalDbService localDbService,
    required FirebaseSyncService firebaseSyncService,
    required LocationService locationService,
    required DeviceInfoService deviceInfoService,
    required NativePlatformService nativeService,
    required PermissionService permissionService,
  })  : _prefs = prefsService,
        _localDb = localDbService,
        _firebase = firebaseSyncService,
        _location = locationService,
        _deviceInfo = deviceInfoService,
        _native = nativeService,
        _permissions = permissionService;

  final PreferencesService _prefs;
  final LocalDbService _localDb;
  final FirebaseSyncService _firebase;
  final LocationService _location;
  final DeviceInfoService _deviceInfo;
  final NativePlatformService _native;
  final PermissionService _permissions;

  StreamSubscription<bool>? _onlineSub;
  StreamSubscription<List<EmergencyMessage>>? _messagesSub;
  StreamSubscription<IncomingSmsEvent>? _smsSub;
  String? _lastAlertedMessageId;

  AppSettings? _settings;
  AppSettings? get settings => _settings;

  PermissionSnapshot? _permissionSnapshot;
  PermissionSnapshot? get permissionSnapshot => _permissionSnapshot;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isOnline = false;
  bool get isOnline => _isOnline;

  bool _isTrackingActive = false;
  bool get isTrackingActive => _isTrackingActive;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  bool _isIgnoringBatteryOpt = false;
  bool get isIgnoringBatteryOpt => _isIgnoringBatteryOpt;

  String _manufacturer = 'Android';
  String get manufacturer => _manufacturer;

  int _batteryLevel = -1;
  int get batteryLevel => _batteryLevel;

  int _offlineQueueCount = 0;
  int get offlineQueueCount => _offlineQueueCount;

  LocationRecord? _lastRecord;
  LocationRecord? get lastRecord => _lastRecord;

  List<EmergencyMessage> _messages = const [];
  List<EmergencyMessage> get messages => _messages;

  List<SafeZone> _safeZones = const [];
  List<SafeZone> get safeZones => _safeZones;

  List<AuditLogEntry> _auditLogs = const [];
  List<AuditLogEntry> get auditLogs => _auditLogs;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  EmergencyMessage? _pendingAlert;
  EmergencyMessage? get pendingAlert => _pendingAlert;

  bool get isFirebaseReady => FirebaseSyncService.isInitialized;

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _prefs.reload();
    _settings = await _prefs.loadSettings();
    _permissionSnapshot = await _permissions.checkAll();
    _isOnline = await _deviceInfo.hasInternetConnection();
    _batteryLevel = await _deviceInfo.getBatteryLevel();
    _isIgnoringBatteryOpt = await _native.isIgnoringBatteryOptimizations();
    _manufacturer = await _native.getDeviceManufacturer();
    _offlineQueueCount = await _localDb.countUnsyncedLocations();
    _isTrackingActive = _settings?.trackingEnabled ?? false;
    await _drainNativeAuditsAndReloadExtras();

    final recent = await _localDb.getRecentHistory(
      deviceId: _settings?.deviceId,
      limit: 1,
    );
    if (recent.isNotEmpty) {
      _lastRecord = recent.first;
    }

    _onlineSub?.cancel();
    _onlineSub = _deviceInfo.onlineStream.listen((online) {
      _isOnline = online;
      notifyListeners();
      if (online && _isTrackingActive) {
        unawaited(syncNow());
      }
    });

    _smsSub?.cancel();
    _smsSub = _native.smsEvents.listen((event) {
      if (event.body.startsWith('TRIGGER_ANSWERED:')) {
        _statusMessage = 'Shared GPS via SMS with authorized guardian.';
        unawaited(_drainNativeAuditsAndReloadExtras());
        notifyListeners();
      }
    });

    _attachMessageStream();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _drainNativeAuditsAndReloadExtras() async {
    final pending = await _native.drainPendingNativeAudits();
    for (final item in pending) {
      final tsMs = (item['timestampMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch;
      await _localDb.insertAuditLog(
        AuditLogEntry(
          eventType: item['eventType'] as String? ?? 'sms_event',
          detail: item['detail'] as String? ?? '',
          timestamp: DateTime.fromMillisecondsSinceEpoch(tsMs),
        ),
      );
    }
    _safeZones = await _localDb.getSafeZones();
    _auditLogs = await _localDb.getAuditLogs(limit: 100);
  }

  PairingPayload? buildPairingPayload() {
    final s = _settings;
    if (s == null || s.sharedSecretHex.isEmpty) return null;
    return PairingPayload(
      deviceId: s.deviceId,
      displayName: s.childName,
      sharedSecretHex: s.sharedSecretHex,
      phoneNumber: s.trackerPhone,
      triggerKeyword: s.triggerKeyword,
    );
  }

  Future<void> setStrictCryptoSms(bool enabled) async {
    await _prefs.setStrictCryptoSms(enabled);
    _settings = await _prefs.loadSettings();
    await _localDb.insertAuditLog(
      AuditLogEntry(
        eventType: 'security_config',
        detail: enabled
            ? 'Enabled strict HMAC-SHA256 + TOTP SMS command verification.'
            : 'Disabled strict SMS crypto mode (legacy keyword allowed).',
        timestamp: DateTime.now(),
      ),
    );
    _auditLogs = await _localDb.getAuditLogs(limit: 100);
    notifyListeners();
  }

  Future<void> setE2eeEnabled(bool enabled) async {
    await _prefs.setE2eeEnabled(enabled);
    _settings = await _prefs.loadSettings();
    await _localDb.insertAuditLog(
      AuditLogEntry(
        eventType: 'security_config',
        detail: enabled
            ? 'Enabled AES-256-GCM end-to-end cloud encryption.'
            : 'Disabled AES-256-GCM cloud encryption.',
        timestamp: DateTime.now(),
      ),
    );
    _auditLogs = await _localDb.getAuditLogs(limit: 100);
    notifyListeners();
  }

  Future<void> rotateSharedSecret() async {
    final fresh = SmsCrypto.generateSharedSecretHex();
    await _prefs.setSharedSecretHex(fresh);
    _settings = await _prefs.loadSettings();
    await _localDb.insertAuditLog(
      AuditLogEntry(
        eventType: 'security_config',
        detail: 'Rotated 256-bit shared pairing key. Re-pair parent device.',
        timestamp: DateTime.now(),
      ),
    );
    _auditLogs = await _localDb.getAuditLogs(limit: 100);
    _statusMessage = 'Shared key rotated. Share the new QR code with guardian.';
    notifyListeners();
  }

  Future<void> addSafeZone({
    required String name,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  }) async {
    await _localDb.insertSafeZone(
      SafeZone(
        name: name.trim(),
        latitude: latitude,
        longitude: longitude,
        radiusMeters: radiusMeters,
      ),
    );
    _safeZones = await _localDb.getSafeZones();
    notifyListeners();
  }

  Future<void> toggleSafeZone(int id, bool enabled) async {
    await _localDb.toggleSafeZone(id, enabled);
    _safeZones = await _localDb.getSafeZones();
    notifyListeners();
  }

  Future<void> deleteSafeZone(int id) async {
    await _localDb.deleteSafeZone(id);
    _safeZones = await _localDb.getSafeZones();
    notifyListeners();
  }

  Future<void> clearAuditLogs() async {
    await _localDb.clearAuditLogs();
    _auditLogs = const [];
    notifyListeners();
  }

  void _attachMessageStream() {
    _messagesSub?.cancel();
    final deviceId = _settings?.deviceId ?? '';
    if (deviceId.isEmpty || !FirebaseSyncService.isInitialized) return;

    _messagesSub = _firebase
        .watchMessages(
          deviceId,
          secretHex: _settings?.sharedSecretHex,
        )
        .listen((incoming) {
      _messages = incoming;
      final newestParentAlert = incoming.cast<EmergencyMessage?>().firstWhere(
            (m) => m != null && m.senderRole == 'parent' && !m.acknowledged,
            orElse: () => null,
          );
      if (newestParentAlert != null &&
          newestParentAlert.id != _lastAlertedMessageId) {
        _lastAlertedMessageId = newestParentAlert.id;
        _pendingAlert = newestParentAlert;
        unawaited(
          NotificationService.instance.showEmergencyAlert(
            title: newestParentAlert.title,
            body: newestParentAlert.body,
          ),
        );
      }
      notifyListeners();
    });
  }

  void clearPendingAlert() {
    _pendingAlert = null;
    notifyListeners();
  }

  Future<void> acknowledgeMessage(EmergencyMessage message) async {
    final deviceId = _settings?.deviceId ?? '';
    if (deviceId.isNotEmpty) {
      await _firebase.acknowledgeMessage(deviceId, message.id);
    }
    if (_pendingAlert?.id == message.id) {
      _pendingAlert = null;
    }
    notifyListeners();
  }

  Future<void> acceptConsentAndSetup({
    required String childName,
    required String parentPhone,
    required String triggerKeyword,
  }) async {
    await _prefs.setChildName(childName);
    await _prefs.setParentPhone(parentPhone);
    await _prefs.setTriggerKeyword(triggerKeyword);
    await _prefs.setConsentAccepted(true);
    _settings = await _prefs.loadSettings();
    await requestAllPermissions();
    notifyListeners();
  }

  Future<void> updateSettings({
    required String childName,
    required String deviceId,
    required String parentPhone,
    required String triggerKeyword,
  }) async {
    await _prefs.setChildName(childName);
    if (deviceId.trim().isNotEmpty) {
      await _prefs.setDeviceId(deviceId);
    }
    await _prefs.setParentPhone(parentPhone);
    await _prefs.setTriggerKeyword(triggerKeyword);
    _settings = await _prefs.loadSettings();
    _attachMessageStream();
    notifyListeners();
  }

  Future<void> requestAllPermissions() async {
    _permissionSnapshot = await _permissions.requestTrackerPermissions();
    _isIgnoringBatteryOpt = await _native.isIgnoringBatteryOptimizations();
    notifyListeners();
  }

  Future<void> refreshSystemStatus() async {
    _permissionSnapshot = await _permissions.checkAll();
    _isIgnoringBatteryOpt = await _native.isIgnoringBatteryOptimizations();
    _batteryLevel = await _deviceInfo.getBatteryLevel();
    _isOnline = await _deviceInfo.hasInternetConnection();
    _offlineQueueCount = await _localDb.countUnsyncedLocations();
    await _drainNativeAuditsAndReloadExtras();
    notifyListeners();
  }

  Future<void> toggleTracking(bool enabled) async {
    if (_settings == null) return;
    _isBusy = true;
    notifyListeners();

    try {
      if (enabled) {
        final perms = await _permissions.requestTrackerPermissions();
        _permissionSnapshot = perms;
        if (!perms.hasMinimumTracking) {
          _statusMessage =
              'Location permission is required to start transparent sharing.';
          return;
        }
        await _prefs.setTrackingEnabled(true);
        _settings = _settings!.copyWith(trackingEnabled: true);
        await BackgroundTrackerService.instance.start();
        _isTrackingActive = true;
        _statusMessage = 'Transparent location sharing started.';
        await syncNow();
      } else {
        await _prefs.setTrackingEnabled(false);
        _settings = _settings!.copyWith(trackingEnabled: false);
        await BackgroundTrackerService.instance.stop();
        _isTrackingActive = false;
        _statusMessage = 'Location sharing paused.';
      }
    } catch (e) {
      _statusMessage = 'Could not update tracking service: $e';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> syncNow({String source = 'gps'}) async {
    final currentSettings = _settings;
    if (currentSettings == null) return;

    _isBusy = true;
    notifyListeners();

    try {
      final pos = await _location.getCurrentPositionWithFallback();
      _batteryLevel = await _deviceInfo.getBatteryLevel();
      _isOnline = await _deviceInfo.hasInternetConnection();

      if (pos == null) {
        _statusMessage = 'Unable to get GPS fix. Check location toggle.';
        return;
      }

      final now = DateTime.now();
      final record = LocationRecord(
        deviceId: currentSettings.deviceId,
        latitude: pos.latitude,
        longitude: pos.longitude,
        speed: pos.speed,
        accuracy: pos.accuracy,
        batteryLevel: _batteryLevel,
        timestamp: now,
        source: source,
      );

      _lastRecord = record;

      if (_isOnline && FirebaseSyncService.isInitialized) {
        final status = DeviceStatus(
          deviceId: currentSettings.deviceId,
          displayName: currentSettings.childName,
          latitude: pos.latitude,
          longitude: pos.longitude,
          accuracy: pos.accuracy,
          speed: pos.speed,
          batteryLevel: _batteryLevel,
          lastUpdated: now,
          isOnline: true,
          source: source,
        );
        await _firebase.pushDeviceStatus(
          status,
          secretHex: currentSettings.sharedSecretHex,
          useE2ee: currentSettings.e2eeEnabled,
        );

        final queued = await _localDb.getUnsyncedLocations(limit: 200);
        final pushed = await _firebase.batchPushHistory(
          currentSettings.deviceId,
          [...queued, record],
          secretHex: currentSettings.sharedSecretHex,
          useE2ee: currentSettings.e2eeEnabled,
        );
        if (pushed) {
          final ids = queued.map((e) => e.id).whereType<int>().toList();
          await _localDb.markSynced(ids);
          await _localDb.deleteSyncedRecords();
          _statusMessage = queued.isNotEmpty
              ? 'Synced live location + ${queued.length} queued offline points.'
              : 'Live location synced online.';
        } else {
          await _localDb.insertLocation(record);
          _statusMessage = 'Cloud unavailable; saved location locally.';
        }
      } else {
        await _localDb.insertLocation(record);
        _statusMessage = _isOnline
            ? 'Firebase not configured yet; cached location locally.'
            : 'Offline — saved location to local queue.';
      }

      await _localDb.pruneOlderThan(
        retentionDays: AppConstants.offlineRetentionDays,
      );
      _offlineQueueCount = await _localDb.countUnsyncedLocations();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Lets the child device send an instant SOS / Check-in alert to the guardian.
  Future<bool> sendSosCheckIn({required bool isSos, String? note}) async {
    final currentSettings = _settings;
    if (currentSettings == null) return false;

    _isBusy = true;
    notifyListeners();

    try {
      await syncNow(source: isSos ? 'sos' : 'gps');
      final msg = EmergencyMessage(
        id: const Uuid().v4(),
        deviceId: currentSettings.deviceId,
        senderRole: 'child',
        title: isSos ? 'SOS Emergency Alert' : 'Safety Check-in',
        body: note?.trim().isNotEmpty == true
            ? note!.trim()
            : (isSos
                ? '${currentSettings.childName} triggered an SOS alert!'
                : '${currentSettings.childName} checked in safely.'),
        timestamp: DateTime.now(),
        isUrgent: isSos,
      );

      var sentAny = false;
      if (_isOnline && FirebaseSyncService.isInitialized) {
        sentAny = await _firebase.sendEmergencyMessage(
          msg,
          secretHex: currentSettings.sharedSecretHex,
          useE2ee: currentSettings.e2eeEnabled,
        );
      }

      if (isSos && currentSettings.parentPhone.isNotEmpty && _lastRecord != null) {
        final rec = _lastRecord!;
        final smsBody =
            'SOS from ${currentSettings.childName}! LOC:${rec.latitude.toStringAsFixed(6)},${rec.longitude.toStringAsFixed(6)},${_batteryLevel >= 0 ? '$_batteryLevel%' : 'N/A'},${rec.timestamp.toUtc().toIso8601String()}\nhttps://maps.google.com/?q=${rec.latitude.toStringAsFixed(6)},${rec.longitude.toStringAsFixed(6)}';
        try {
          sentAny = await _native.sendSms(
                phoneNumber: currentSettings.parentPhone,
                message: smsBody,
              ) ||
              sentAny;
        } catch (_) {
          // SMS fallback attempted silently when permission granted.
        }
      }

      _statusMessage = sentAny
          ? (isSos
              ? 'SOS alert sent to your guardian.'
              : 'Safety check-in sent.')
          : 'Alert queued locally (configure Firebase or grant SMS).';
      return sentAny;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> clearLocalCache() async {
    await _localDb.pruneOlderThan(retentionDays: 0);
    _offlineQueueCount = await _localDb.countUnsyncedLocations();
    _statusMessage = 'Cleared local cached location history.';
    notifyListeners();
  }

  Future<void> openBatteryOptimization() async {
    await _native.openBatteryOptimizationSettings();
    await refreshSystemStatus();
  }

  Future<void> openVivoAutostart() => _native.openVivoAutostartSettings();

  Future<void> openAppInfo() => _native.openAppInfoSettings();

  void clearStatusMessage() {
    _statusMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _onlineSub?.cancel();
    _messagesSub?.cancel();
    _smsSub?.cancel();
    super.dispose();
  }
}
