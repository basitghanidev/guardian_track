import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../core/security/pairing_payload.dart';
import '../core/security/sms_crypto.dart';
import '../core/utils/sms_parser.dart';
import '../core/utils/time_formatter.dart';
import '../models/app_settings.dart';
import '../models/device_status.dart';
import '../models/emergency_message.dart';
import '../models/location_record.dart';
import '../services/firebase_sync_service.dart';
import '../services/native_platform_service.dart';
import '../services/permission_service.dart';
import '../services/preferences_service.dart';

class ViewerController extends ChangeNotifier {
  ViewerController({
    required PreferencesService prefsService,
    required FirebaseSyncService firebaseSyncService,
    required NativePlatformService nativeService,
    required PermissionService permissionService,
  })  : _prefs = prefsService,
        _firebase = firebaseSyncService,
        _native = nativeService,
        _permissions = permissionService;

  final PreferencesService _prefs;
  final FirebaseSyncService _firebase;
  final NativePlatformService _native;
  final PermissionService _permissions;

  StreamSubscription<DeviceStatus?>? _statusSub;
  StreamSubscription<List<LocationRecord>>? _historySub;
  StreamSubscription<List<EmergencyMessage>>? _messagesSub;
  StreamSubscription<IncomingSmsEvent>? _smsSub;

  AppSettings? _settings;
  AppSettings? get settings => _settings;

  List<TrackedDeviceProfile> _devices = const [];
  List<TrackedDeviceProfile> get devices => _devices;

  TrackedDeviceProfile? _activeDevice;
  TrackedDeviceProfile? get activeDevice => _activeDevice;

  DeviceStatus? _deviceStatus;
  DeviceStatus? get deviceStatus => _deviceStatus;

  List<LocationRecord> _history = const [];
  List<LocationRecord> get history => _history;

  List<EmergencyMessage> _messages = const [];
  List<EmergencyMessage> get messages => _messages;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isSendingSms = false;
  bool get isSendingSms => _isSendingSms;

  bool _smsReplyReceivedFlag = false;
  bool get smsReplyReceivedFlag => _smsReplyReceivedFlag;

  String? _feedbackMessage;
  String? get feedbackMessage => _feedbackMessage;

  bool _isFeedbackSuccess = true;
  bool get isFeedbackSuccess => _isFeedbackSuccess;

  bool get isFirebaseReady => FirebaseSyncService.isInitialized;

  // Demo cache & rich dashboard state
  final Map<String, (DeviceStatus, List<LocationRecord>, List<EmergencyMessage>)>
      _demoData = {};
  bool _isDemoActive = false;
  bool get isDemoActive => _isDemoActive;

  String _historyFilter = 'all'; // 'all', 'gps', 'sms', 'sos'
  String get historyFilter => _historyFilter;

  int? _playbackIndex; // Index into chronological (oldest -> newest) history
  int? get playbackIndex => _playbackIndex;

  List<LocationRecord> get chronologicalHistory =>
      _history.reversed.toList(growable: false);

  List<LocationRecord> get filteredHistory {
    if (_historyFilter == 'all') return _history;
    return _history.where((e) => e.source == _historyFilter).toList();
  }

  LocationRecord? get activePlaybackPoint {
    final list = chronologicalHistory;
    final idx = _playbackIndex;
    if (idx == null || idx < 0 || idx >= list.length) return null;
    return list[idx];
  }

  double get totalRouteDistanceKm {
    final pts = chronologicalHistory;
    if (pts.length < 2) return 0.0;
    var meters = 0.0;
    for (var i = 1; i < pts.length; i++) {
      meters += TimeFormatter.distanceMeters(
        pts[i - 1].latitude,
        pts[i - 1].longitude,
        pts[i].latitude,
        pts[i].longitude,
      );
    }
    return meters / 1000.0;
  }

  double get averageSpeedKmh {
    if (_history.isEmpty) return 0.0;
    final valid = _history.where((e) => e.speed >= 0).toList();
    if (valid.isEmpty) return 0.0;
    final avgMs = valid.map((e) => e.speed).reduce((a, b) => a + b) / valid.length;
    return avgMs * 3.6;
  }

  String get currentSmsCommandPreview {
    final secretHex = (_activeDevice?.sharedSecretHex.isNotEmpty == true)
        ? _activeDevice!.sharedSecretHex
        : (_settings?.sharedSecretHex ?? '');
    final useSigned =
        (_settings?.strictCryptoSms ?? false) && secretHex.length >= 32;
    if (useSigned) {
      return SmsCrypto.buildSignedLocationCommand(secretHex: secretHex);
    }
    return _settings?.triggerKeyword ?? '#LOC#';
  }

  void setHistoryFilter(String filter) {
    _historyFilter = filter;
    notifyListeners();
  }

  void setPlaybackIndex(int? index) {
    _playbackIndex = index;
    notifyListeners();
  }

  String exportHistoryCsv() {
    final buf = StringBuffer(
      'timestamp_iso,latitude,longitude,accuracy_m,speed_kmh,battery_pct,source\n',
    );
    for (final p in chronologicalHistory) {
      buf.writeln(
        '${p.timestamp.toUtc().toIso8601String()},'
        '${p.latitude.toStringAsFixed(6)},'
        '${p.longitude.toStringAsFixed(6)},'
        '${p.accuracy.toStringAsFixed(1)},'
        '${(p.speed * 3.6).toStringAsFixed(1)},'
        '${p.batteryLevel},'
        '${p.source}',
      );
    }
    return buf.toString();
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _prefs.reload();
    _settings = await _prefs.loadSettings();
    _devices = await _prefs.loadTrackedDevices(
      _settings!.deviceId,
      _settings!.trackerPhone,
      _settings!.childName,
    );
    _activeDevice = _devices.first;

    _attachDeviceStreams();
    _attachSmsListener();
    await _checkPendingSmsReply();

    _isLoading = false;
    notifyListeners();
  }

  void _attachDeviceStreams() {
    _statusSub?.cancel();
    _historySub?.cancel();
    _messagesSub?.cancel();

    final deviceId = _activeDevice?.deviceId ?? '';
    final secretHex = (_activeDevice?.sharedSecretHex.isNotEmpty == true)
        ? _activeDevice!.sharedSecretHex
        : (_settings?.sharedSecretHex ?? '');
    if (deviceId.isEmpty || !FirebaseSyncService.isInitialized) return;

    _statusSub = _firebase
        .watchDeviceStatus(deviceId, secretHex: secretHex)
        .listen((status) {
      if (status != null) {
        _deviceStatus = status;
        notifyListeners();
      }
    });

    _historySub = _firebase
        .watchLocationHistory(deviceId, secretHex: secretHex)
        .listen((records) {
      _history = records;
      notifyListeners();
    });

    _messagesSub = _firebase
        .watchMessages(deviceId, secretHex: secretHex)
        .listen((msgs) {
      _messages = msgs;
      notifyListeners();
    });
  }

  void _attachSmsListener() {
    _smsSub?.cancel();
    _smsSub = _native.smsEvents.listen((event) {
      if (event.body.contains('LOC:')) {
        if (_applyIncomingSmsReply(event.body)) {
          // Clear persisted pending reply so app restarts don't re-notify it.
          unawaited(_native.clearPendingSmsReply());
        }
      }
    });
  }

  Future<void> _checkPendingSmsReply() async {
    final pending = await _native.getPendingSmsReply();
    if (pending != null && pending.body.contains('LOC:')) {
      _applyIncomingSmsReply(pending.body);
      await _native.clearPendingSmsReply();
    }
  }

  bool _applyIncomingSmsReply(String body) {
    final parsed = SmsParser.parseLocationReply(body);
    if (parsed == null) return false;

    final device = _activeDevice;
    final deviceId = device?.deviceId ?? _settings?.deviceId ?? 'sms-device';
    final displayName = device?.displayName ?? 'Family Device';

    _deviceStatus = DeviceStatus(
      deviceId: deviceId,
      displayName: displayName,
      latitude: parsed.latitude,
      longitude: parsed.longitude,
      accuracy: 25.0,
      speed: 0.0,
      batteryLevel: parsed.batteryLevel ?? -1,
      lastUpdated: parsed.timestamp,
      isOnline: false,
      source: 'sms',
    );

    final record = LocationRecord(
      deviceId: deviceId,
      latitude: parsed.latitude,
      longitude: parsed.longitude,
      speed: 0.0,
      accuracy: 25.0,
      batteryLevel: parsed.batteryLevel ?? -1,
      timestamp: parsed.timestamp,
      source: 'sms',
      synced: true,
    );

    _history = [record, ..._history];
    _smsReplyReceivedFlag = true;
    _isFeedbackSuccess = true;
    _feedbackMessage = 'Offline SMS Location Received';
    notifyListeners();
    return true;
  }

  /// Manually paste/parse an SMS reply (handy for testing or dual-SIM edge cases).
  bool importSmsReplyText(String smsBody) {
    final ok = _applyIncomingSmsReply(smsBody);
    if (!ok) {
      _isFeedbackSuccess = false;
      _feedbackMessage = 'Could not find valid LOC:lat,lng data in that text.';
      notifyListeners();
    }
    return ok;
  }

  Future<void> selectDevice(TrackedDeviceProfile device) async {
    _activeDevice = device;
    _playbackIndex = null;
    if (_demoData.containsKey(device.deviceId)) {
      final entry = _demoData[device.deviceId]!;
      _deviceStatus = entry.$1;
      _history = entry.$2;
      _messages = entry.$3;
      notifyListeners();
      return;
    }
    _deviceStatus = null;
    _history = const [];
    _messages = const [];
    _attachDeviceStreams();
    notifyListeners();
  }

  Future<void> addOrUpdateDevice(TrackedDeviceProfile profile) async {
    final index = _devices.indexWhere((d) => d.deviceId == profile.deviceId);
    final updated = [..._devices];
    if (index >= 0) {
      updated[index] = profile;
    } else {
      updated.add(profile);
    }
    _devices = updated;
    await _prefs.saveTrackedDevices(updated);

    if (profile.phoneNumber.isNotEmpty) {
      await _prefs.setTrackerPhone(profile.phoneNumber);
    }
    await _prefs.setDeviceId(profile.deviceId);
    await _prefs.setChildName(profile.displayName);
    _settings = await _prefs.loadSettings();

    await selectDevice(profile);
  }

  Future<void> updateViewerSettings({
    required String deviceId,
    required String childName,
    required String trackerPhone,
    required String triggerKeyword,
  }) async {
    await _prefs.setDeviceId(deviceId);
    await _prefs.setChildName(childName);
    await _prefs.setTrackerPhone(trackerPhone);
    await _prefs.setTriggerKeyword(triggerKeyword);
    _settings = await _prefs.loadSettings();

    final profile = TrackedDeviceProfile(
      deviceId: deviceId.trim(),
      displayName: childName.trim().isEmpty ? 'Family Device' : childName.trim(),
      phoneNumber: trackerPhone.trim(),
      sharedSecretHex: _activeDevice?.sharedSecretHex ??
          _settings?.sharedSecretHex ??
          '',
    );
    await addOrUpdateDevice(profile);
  }

  Future<bool> importPairingCode(String raw) async {
    final parsed = PairingPayload.decode(raw);
    if (parsed == null) {
      _isFeedbackSuccess = false;
      _feedbackMessage = 'Invalid GuardianTrack pairing code.';
      notifyListeners();
      return false;
    }

    await _prefs.setSharedSecretHex(parsed.sharedSecretHex);
    await _prefs.setTriggerKeyword(parsed.triggerKeyword);
    await _prefs.setStrictCryptoSms(true);
    await _prefs.setE2eeEnabled(true);
    if (parsed.phoneNumber.isNotEmpty) {
      await _prefs.setTrackerPhone(parsed.phoneNumber);
    }

    final profile = TrackedDeviceProfile(
      deviceId: parsed.deviceId,
      displayName: parsed.displayName,
      phoneNumber: parsed.phoneNumber,
      sharedSecretHex: parsed.sharedSecretHex,
    );
    await addOrUpdateDevice(profile);
    _isFeedbackSuccess = true;
    _feedbackMessage =
        'Paired "${parsed.displayName}" with HMAC-SHA256 + TOTP & E2EE.';
    notifyListeners();
    return true;
  }

  Future<void> setStrictCryptoSms(bool enabled) async {
    await _prefs.setStrictCryptoSms(enabled);
    _settings = await _prefs.loadSettings();
    notifyListeners();
  }

  Future<void> setE2eeEnabled(bool enabled) async {
    await _prefs.setE2eeEnabled(enabled);
    _settings = await _prefs.loadSettings();
    notifyListeners();
  }

  Future<void> requestOfflineSmsLocation() async {
    final phone = _activeDevice?.phoneNumber.isNotEmpty == true
        ? _activeDevice!.phoneNumber
        : (_settings?.trackerPhone ?? '');
    final keyword = _settings?.triggerKeyword ?? '#LOC#';
    final secretHex = (_activeDevice?.sharedSecretHex.isNotEmpty == true)
        ? _activeDevice!.sharedSecretHex
        : (_settings?.sharedSecretHex ?? '');
    final useSigned = (_settings?.strictCryptoSms ?? false) &&
        secretHex.length >= 32;

    if (phone.trim().isEmpty) {
      _isFeedbackSuccess = false;
      _feedbackMessage = 'Add the Tracker phone number in Viewer Settings first.';
      notifyListeners();
      return;
    }

    _isSendingSms = true;
    notifyListeners();

    try {
      final smsPayload = useSigned
          ? SmsCrypto.buildSignedLocationCommand(secretHex: secretHex)
          : keyword;

      if (kIsWeb) {
        await Clipboard.setData(ClipboardData(text: smsPayload));
        final smsUri = Uri(
          scheme: 'sms',
          path: phone.trim(),
          queryParameters: {'body': smsPayload},
        );
        final launched = await canLaunchUrl(smsUri)
            ? await launchUrl(smsUri, mode: LaunchMode.externalApplication)
            : false;
        _isFeedbackSuccess = true;
        _feedbackMessage = launched
            ? 'SMS command copied & opened in SMS app. Paste the LOC: reply in Settings to plot it.'
            : 'SMS command copied to clipboard ($smsPayload). Send to $phone, then paste the LOC: reply in Settings.';
        return;
      }

      final granted = await _permissions.requestSmsPermission();
      if (!granted) {
        _isFeedbackSuccess = false;
        _feedbackMessage = 'SMS permission is required to send the offline ping.';
        return;
      }

      final sent = await _native.sendSms(
        phoneNumber: phone.trim(),
        message: smsPayload,
      );
      _isFeedbackSuccess = sent;
      _feedbackMessage = sent
          ? (useSigned
              ? 'Signed HMAC+TOTP SMS ping sent to $phone. Waiting for reply...'
              : 'Offline SMS ping ($keyword) sent to $phone. Waiting for reply...')
          : 'Failed to send SMS ping.';
    } catch (e) {
      _isFeedbackSuccess = false;
      _feedbackMessage = 'Could not send SMS: $e';
    } finally {
      _isSendingSms = false;
      notifyListeners();
    }
  }

  Future<bool> sendEmergencyMessage({
    required String title,
    required String body,
    bool isUrgent = true,
  }) async {
    final deviceId = _activeDevice?.deviceId ?? _settings?.deviceId ?? '';
    if (deviceId.isEmpty || body.trim().isEmpty) return false;

    final message = EmergencyMessage(
      id: const Uuid().v4(),
      deviceId: deviceId,
      senderRole: 'parent',
      title: title.trim().isEmpty ? 'Important Family Message' : title.trim(),
      body: body.trim(),
      timestamp: DateTime.now(),
      isUrgent: isUrgent,
    );

    if (FirebaseSyncService.isInitialized) {
      final secretHex = (_activeDevice?.sharedSecretHex.isNotEmpty == true)
          ? _activeDevice!.sharedSecretHex
          : (_settings?.sharedSecretHex ?? '');
      final ok = await _firebase.sendEmergencyMessage(
        message,
        secretHex: secretHex,
        useE2ee: _settings?.e2eeEnabled ?? false,
      );
      _isFeedbackSuccess = ok;
      _feedbackMessage = ok
          ? 'Alert delivered to ${_activeDevice?.displayName ?? 'device'}.'
          : 'Failed to send alert via Firebase.';
      notifyListeners();
      return ok;
    } else {
      // Fallback: offer SMS delivery if phone number exists.
      final phone = _activeDevice?.phoneNumber.isNotEmpty == true
          ? _activeDevice!.phoneNumber
          : (_settings?.trackerPhone ?? '');
      if (phone.isNotEmpty) {
        try {
          final granted = await _permissions.requestSmsPermission();
          if (granted) {
            final ok = await _native.sendSms(
              phoneNumber: phone,
              message: '[GuardianTrack Alert] ${message.title}: ${message.body}',
            );
            _isFeedbackSuccess = ok;
            _feedbackMessage = ok
                ? 'Firebase not set up — alert sent by SMS instead!'
                : 'SMS delivery failed.';
            notifyListeners();
            return ok;
          }
        } catch (_) {}
      }
      _isFeedbackSuccess = false;
      _feedbackMessage = 'Configure Firebase (google-services.json) or add phone for SMS alerts.';
      notifyListeners();
      return false;
    }
  }

  /// Loads a rich multi-device demo fleet for previewing the command dashboard.
  void loadDemoLocation() {
    final now = DateTime.now();
    _isDemoActive = true;
    _playbackIndex = null;

    const brother = TrackedDeviceProfile(
      deviceId: 'fam-brother-demo',
      displayName: 'Brother Vivo',
      phoneNumber: '+923001112233',
    );
    const sister = TrackedDeviceProfile(
      deviceId: 'fam-sister-demo',
      displayName: 'Aisha Phone',
      phoneNumber: '+923004445566',
    );

    final brotherPts = [
      (31.5150, 74.3490, 91, 48, 1.4, 'gps'),
      (31.5172, 74.3525, 89, 42, 4.8, 'gps'),
      (31.5198, 74.3562, 86, 36, 5.6, 'gps'),
      (31.5224, 74.3595, 84, 28, 3.2, 'sms'),
      (31.5256, 74.3640, 81, 20, 4.1, 'gps'),
      (31.5289, 74.3675, 79, 12, 3.7, 'gps'),
      (31.5315, 74.3698, 78, 3, 2.2, 'gps'),
      (31.5331, 74.3712, 77, 1, 1.1, 'gps'),
    ];
    final brotherHistory = brotherPts.reversed
        .map(
          (p) => LocationRecord(
            deviceId: brother.deviceId,
            latitude: p.$1,
            longitude: p.$2,
            speed: p.$5,
            accuracy: p.$6 == 'sms' ? 28.0 : 14.0,
            batteryLevel: p.$3,
            timestamp: now.subtract(Duration(minutes: p.$4)),
            source: p.$6,
            synced: true,
          ),
        )
        .toList();
    final bLatest = brotherHistory.first;
    final brotherStatus = DeviceStatus(
      deviceId: brother.deviceId,
      displayName: brother.displayName,
      latitude: bLatest.latitude,
      longitude: bLatest.longitude,
      accuracy: bLatest.accuracy,
      speed: bLatest.speed,
      batteryLevel: bLatest.batteryLevel,
      lastUpdated: bLatest.timestamp,
      isOnline: true,
      source: 'gps',
    );
    final brotherMsgs = [
      EmergencyMessage(
        id: 'demo-b1',
        deviceId: brother.deviceId,
        senderRole: 'child',
        title: 'Safe Zone Update',
        body: 'Brother Vivo: Entered safe zone "University Gate"',
        timestamp: now.subtract(const Duration(minutes: 4)),
        isUrgent: false,
        acknowledged: true,
      ),
      EmergencyMessage(
        id: 'demo-b2',
        deviceId: brother.deviceId,
        senderRole: 'parent',
        title: 'Reach Home Safely',
        body: 'Message once you leave campus, traffic is heavy near Canal Road.',
        timestamp: now.subtract(const Duration(minutes: 22)),
        isUrgent: false,
        acknowledged: true,
      ),
      EmergencyMessage(
        id: 'demo-b3',
        deviceId: brother.deviceId,
        senderRole: 'child',
        title: 'SMS Fallback Verified',
        body: 'Answered signed HMAC-SHA256 + TOTP ping over cellular.',
        timestamp: now.subtract(const Duration(minutes: 28)),
        isUrgent: false,
        acknowledged: true,
      ),
    ];

    final sisterPts = [
      (31.5045, 74.3310, 62, 55, 0.2, 'gps'),
      (31.5060, 74.3340, 58, 40, 2.8, 'gps'),
      (31.5082, 74.3368, 49, 25, 3.1, 'sms'),
      (31.5101, 74.3392, 41, 14, 0.4, 'gps'),
    ];
    final sisterHistory = sisterPts.reversed
        .map(
          (p) => LocationRecord(
            deviceId: sister.deviceId,
            latitude: p.$1,
            longitude: p.$2,
            speed: p.$5,
            accuracy: p.$6 == 'sms' ? 32.0 : 18.0,
            batteryLevel: p.$3,
            timestamp: now.subtract(Duration(minutes: p.$4)),
            source: p.$6,
            synced: true,
          ),
        )
        .toList();
    final sLatest = sisterHistory.first;
    final sisterStatus = DeviceStatus(
      deviceId: sister.deviceId,
      displayName: sister.displayName,
      latitude: sLatest.latitude,
      longitude: sLatest.longitude,
      accuracy: sLatest.accuracy,
      speed: sLatest.speed,
      batteryLevel: sLatest.batteryLevel,
      lastUpdated: sLatest.timestamp,
      isOnline: false,
      source: 'sms',
    );
    final sisterMsgs = [
      EmergencyMessage(
        id: 'demo-s1',
        deviceId: sister.deviceId,
        senderRole: 'child',
        title: 'Safety Check-in',
        body: 'Reached coaching center, mobile data turned off to save battery.',
        timestamp: now.subtract(const Duration(minutes: 15)),
        isUrgent: false,
        acknowledged: true,
      ),
    ];

    _demoData
      ..clear()
      ..[brother.deviceId] = (brotherStatus, brotherHistory, brotherMsgs)
      ..[sister.deviceId] = (sisterStatus, sisterHistory, sisterMsgs);

    _devices = [brother, sister];
    _activeDevice = brother;
    _deviceStatus = brotherStatus;
    _history = brotherHistory;
    _messages = brotherMsgs;
    _isFeedbackSuccess = true;
    _feedbackMessage = 'Loaded interactive demo fleet (2 devices + route playback).';
    notifyListeners();
  }

  void clearFeedback() {
    _feedbackMessage = null;
    _smsReplyReceivedFlag = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _historySub?.cancel();
    _messagesSub?.cancel();
    _smsSub?.cancel();
    super.dispose();
  }
}
