import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/time_formatter.dart';
import '../models/audit_log_entry.dart';
import '../models/device_status.dart';
import '../models/emergency_message.dart';
import '../models/location_record.dart';
import 'device_info_service.dart';
import 'firebase_sync_service.dart';
import 'geofence_evaluator.dart';
import 'local_db_service.dart';
import 'location_service.dart';
import 'notification_service.dart';
import 'preferences_service.dart';

/// Manages the transparent foreground tracking service running on the Child device.
class BackgroundTrackerService {
  BackgroundTrackerService._();
  static final BackgroundTrackerService instance = BackgroundTrackerService._();

  final FlutterBackgroundService _service = FlutterBackgroundService();
  bool _configured = false;

  Future<void> configure() async {
    if (_configured) return;
    await NotificationService.instance.initialize();

    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onTrackerServiceStart,
        autoStart: false,
        autoStartOnBoot: true,
        isForegroundMode: true,
        notificationChannelId: AppConstants.foregroundChannelId,
        initialNotificationTitle: 'GuardianTrack Location Sharing Active',
        initialNotificationContent:
            'Transparent family safety service is running.',
        foregroundServiceNotificationId: AppConstants.foregroundNotificationId,
        foregroundServiceTypes: [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );
    _configured = true;
  }

  Future<bool> isRunning() => _service.isRunning();

  Future<void> start() async {
    if (!_configured) await configure();
    await _service.startService();
  }

  Future<void> stop() async {
    _service.invoke('stopService');
  }

  void triggerImmediateSync() {
    _service.invoke('syncNow');
  }
}

@pragma('vm:entry-point')
void onTrackerServiceStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  WidgetsFlutterBinding.ensureInitialized();

  final prefsService = await PreferencesService.create();
  final localDb = LocalDbService();
  final locationService = LocationService();
  final deviceInfo = DeviceInfoService();
  final firebaseSync = FirebaseSyncService();
  await NotificationService.instance.initialize();
  await FirebaseSyncService.initialize();

  double? lastLat;
  double? lastLng;
  DateTime? lastOfflineSave;
  DateTime? lastCycleAt;
  bool isRunningCycle = false;
  StreamSubscription<List<EmergencyMessage>>? messageSub;
  String? watchedDeviceId;
  String? lastAlertedMessageId;

  void ensureMessageWatcher(String deviceId, String secretHex) {
    if (!FirebaseSyncService.isInitialized || deviceId.isEmpty) return;
    if (watchedDeviceId == deviceId && messageSub != null) return;
    messageSub?.cancel();
    watchedDeviceId = deviceId;
    messageSub = firebaseSync
        .watchMessages(deviceId, limit: 10, secretHex: secretHex)
        .listen((msgs) {
      final unread = msgs.where(
        (m) => m.senderRole == 'parent' && !m.acknowledged,
      );
      if (unread.isEmpty) return;
      final latest = unread.first;
      if (latest.id == lastAlertedMessageId) return;
      lastAlertedMessageId = latest.id;
      unawaited(
        NotificationService.instance.showEmergencyAlert(
          title: latest.title,
          body: latest.body,
        ),
      );
    });
  }

  Future<void> runTrackingCycle({String source = 'gps', bool force = false}) async {
    if (isRunningCycle) return;
    isRunningCycle = true;
    try {
      await prefsService.reload();
      final settings = await prefsService.loadSettings();
      if (!settings.consentAccepted || !settings.trackingEnabled) {
        await messageSub?.cancel();
        service.stopSelf();
        return;
      }
      ensureMessageWatcher(settings.deviceId, settings.sharedSecretHex);

      final battery = await deviceInfo.getBatteryLevel();
      final now = DateTime.now();

      // Adaptive battery-aware polling: slow down on low battery when not forced.
      if (!force && lastCycleAt != null && battery >= 0 && battery < 20) {
        if (now.difference(lastCycleAt!) < AppConstants.lowBatterySyncInterval) {
          return;
        }
      }

      final position = await locationService.getCurrentPositionWithFallback();
      final isOnline = await deviceInfo.hasInternetConnection();

      if (position == null) {
        if (service is AndroidServiceInstance) {
          await service.setForegroundNotificationInfo(
            title: 'GuardianTrack Location Sharing Active',
            content:
                'Waiting for GPS fix • Battery ${battery >= 0 ? '$battery%' : 'N/A'}',
          );
        }
        return;
      }

      lastCycleAt = now;

      final movedMeters = (lastLat != null && lastLng != null)
          ? TimeFormatter.distanceMeters(
              lastLat!,
              lastLng!,
              position.latitude,
              position.longitude,
            )
          : double.infinity;

      // Client-side privacy-preserving geofence evaluation.
      final zones = await localDb.getSafeZones();
      for (final zone in zones) {
        if (!zone.enabled || zone.id == null) continue;
        final insideNow = GeofenceEvaluator.isInsideZone(
          zone,
          position.latitude,
          position.longitude,
        );
        if (zone.lastInside == null) {
          await localDb.updateSafeZoneState(zone.id!, insideNow);
        } else if (zone.lastInside != insideNow) {
          await localDb.updateSafeZoneState(zone.id!, insideNow);
          final label = insideNow ? 'Entered' : 'Exited';
          final text = '$label safe zone "${zone.name}"';
          await localDb.insertAuditLog(
            AuditLogEntry(
              eventType: insideNow ? 'geofence_enter' : 'geofence_exit',
              detail: text,
              timestamp: now,
            ),
          );
          if (isOnline && FirebaseSyncService.isInitialized) {
            await firebaseSync.sendEmergencyMessage(
              EmergencyMessage(
                id: const Uuid().v4(),
                deviceId: settings.deviceId,
                senderRole: 'child',
                title: 'Safe Zone Update',
                body: '${settings.childName}: $text',
                timestamp: now,
                isUrgent: false,
              ),
              secretHex: settings.sharedSecretHex,
              useE2ee: settings.e2eeEnabled,
            );
          }
        }
      }

      // "Last Breath" low-battery emergency beacon (fires once at <=10%, resets >15%).
      final alreadySentLowBattery = prefsService.getLowBatteryBeaconSent();
      if (battery >= 0 &&
          battery <= AppConstants.lowBatteryBeaconThreshold &&
          !alreadySentLowBattery) {
        await prefsService.setLowBatteryBeaconSent(true);
        await localDb.insertAuditLog(
          AuditLogEntry(
            eventType: 'low_battery_beacon',
            detail:
                'Last-Breath beacon triggered at $battery% battery.',
            timestamp: now,
          ),
        );
        if (isOnline && FirebaseSyncService.isInitialized) {
          await firebaseSync.sendEmergencyMessage(
            EmergencyMessage(
              id: const Uuid().v4(),
              deviceId: settings.deviceId,
              senderRole: 'child',
              title: 'Low Battery Beacon ($battery%)',
              body:
                  '${settings.childName} battery is critically low ($battery%). Last known GPS: ${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}',
              timestamp: now,
              isUrgent: true,
            ),
            secretHex: settings.sharedSecretHex,
            useE2ee: settings.e2eeEnabled,
          );
        }
      } else if (battery > AppConstants.lowBatteryResetThreshold &&
          alreadySentLowBattery) {
        await prefsService.setLowBatteryBeaconSent(false);
      }

      final record = LocationRecord(
        deviceId: settings.deviceId,
        latitude: position.latitude,
        longitude: position.longitude,
        speed: position.speed,
        accuracy: position.accuracy,
        batteryLevel: battery,
        timestamp: now,
        source: source,
        synced: false,
      );

      if (isOnline) {
        await FirebaseSyncService.initialize();
        final status = DeviceStatus(
          deviceId: settings.deviceId,
          displayName: settings.childName,
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          speed: position.speed,
          batteryLevel: battery,
          lastUpdated: now,
          isOnline: true,
          source: source,
        );

        final statusPushed = await firebaseSync.pushDeviceStatus(
          status,
          secretHex: settings.sharedSecretHex,
          useE2ee: settings.e2eeEnabled,
        );
        final shouldLogHistory =
            movedMeters >= AppConstants.significantDistanceMeters ||
                source != 'gps' ||
                lastLat == null;
        final flushed = await _flushOfflineQueue(
          localDb: localDb,
          firebaseSync: firebaseSync,
          deviceId: settings.deviceId,
          currentRecord: record,
          shouldLogHistory: shouldLogHistory,
          secretHex: settings.sharedSecretHex,
          useE2ee: settings.e2eeEnabled,
        );

        await localDb.pruneOlderThan(
          retentionDays: AppConstants.offlineRetentionDays,
        );

        if (!flushed || (!statusPushed && !FirebaseSyncService.isInitialized)) {
          await localDb.insertLocation(record);
        }
      } else {
        final shouldCache = lastOfflineSave == null ||
            now.difference(lastOfflineSave!) >= AppConstants.offlineCacheInterval ||
            movedMeters >= AppConstants.significantDistanceMeters * 2;
        if (shouldCache) {
          await localDb.insertLocation(record);
          lastOfflineSave = now;
        }
        await localDb.pruneOlderThan(
          retentionDays: AppConstants.offlineRetentionDays,
        );
      }

      lastLat = position.latitude;
      lastLng = position.longitude;

      if (service is AndroidServiceInstance) {
        final modeLabel = isOnline
            ? (settings.e2eeEnabled ? 'Online E2EE' : 'Online')
            : 'Offline Cache';
        await service.setForegroundNotificationInfo(
          title: 'GuardianTrack Location Sharing Active',
          content:
              '$modeLabel • Battery ${battery >= 0 ? '$battery%' : 'N/A'} • ${TimeFormatter.shortTime(now)}',
        );
      }
    } catch (_) {
      // Never crash background isolate; next cycle retries cleanly.
    } finally {
      isRunningCycle = false;
    }
  }

  service.on('stopService').listen((_) async {
    await messageSub?.cancel();
    service.stopSelf();
  });

  service.on('syncNow').listen((_) {
    unawaited(runTrackingCycle(source: 'gps', force: true));
  });

  unawaited(runTrackingCycle(force: true));

  Timer.periodic(AppConstants.onlineSyncInterval, (_) {
    unawaited(runTrackingCycle());
  });
}

Future<bool> _flushOfflineQueue({
  required LocalDbService localDb,
  required FirebaseSyncService firebaseSync,
  required String deviceId,
  required LocationRecord currentRecord,
  required bool shouldLogHistory,
  required String secretHex,
  required bool useE2ee,
}) async {
  if (!FirebaseSyncService.isInitialized) return false;

  final queued = await localDb.getUnsyncedLocations(limit: 200);
  final toUpload = <LocationRecord>[
    ...queued,
    if (shouldLogHistory) currentRecord,
  ];

  if (toUpload.isEmpty) return true;

  final ok = await firebaseSync.batchPushHistory(
    deviceId,
    toUpload,
    secretHex: secretHex,
    useE2ee: useE2ee,
  );
  if (ok) {
    final ids = queued.map((e) => e.id).whereType<int>().toList();
    await localDb.markSynced(ids);
    await localDb.deleteSyncedRecords();
  }
  return ok;
}
