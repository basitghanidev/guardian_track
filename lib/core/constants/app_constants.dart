/// Application-wide constants for GuardianTrack.
library;

abstract final class AppConstants {
  static const String appName = 'GuardianTrack';
  static const String appTagline = 'Transparent family safety, online & offline';

  // Native Platform Channels (matching MainActivity.kt)
  static const String nativeMethodChannel =
      'com.guardiantrack.guardian_track/native';
  static const String smsEventChannel =
      'com.guardiantrack.guardian_track/sms_events';

  // SharedPreferences keys (Flutter adds the `flutter.` prefix on Android,
  // which Kotlin TrackingPreferences.kt reads directly).
  static const String prefRole = 'app_role';
  static const String prefDeviceId = 'device_id';
  static const String prefChildName = 'child_name';
  static const String prefParentPhone = 'parent_phone';
  static const String prefTrackerPhone = 'tracker_phone';
  static const String prefTriggerKeyword = 'trigger_keyword';
  static const String prefConsentAccepted = 'consent_accepted';
  static const String prefTrackingEnabled = 'tracking_enabled';
  static const String prefTrackedDevicesJson = 'tracked_devices_json';
  static const String prefSharedSecretHex = 'shared_secret_hex';
  static const String prefStrictCryptoSms = 'strict_crypto_sms';
  static const String prefE2eeEnabled = 'e2ee_enabled';
  static const String prefLowBatterySent = 'low_battery_beacon_sent';
  static const String prefLastMotionState = 'last_motion_state';

  // Defaults
  static const String defaultTriggerKeyword = '#LOC#';
  static const String defaultChildName = 'Family Device';

  // Sync intervals & adaptive battery thresholds
  static const Duration onlineSyncInterval = Duration(minutes: 2);
  static const Duration stationarySyncInterval = Duration(minutes: 10);
  static const Duration lowBatterySyncInterval = Duration(minutes: 15);
  static const Duration offlineCacheInterval = Duration(minutes: 5);
  static const double significantDistanceMeters = 20.0;
  static const Duration gpsTimeout = Duration(seconds: 15);
  static const int offlineRetentionDays = 7;
  static const int lowBatteryBeaconThreshold = 10;
  static const int lowBatteryResetThreshold = 15;

  // Notification channels & IDs
  static const String foregroundChannelId = 'guardiantrack_foreground';
  static const String foregroundChannelName = 'GuardianTrack Location Sharing';
  static const int foregroundNotificationId = 4101;

  static const String alertsChannelId = 'guardiantrack_family_alerts';
  static const String alertsChannelName = 'Family Messages & Safety Alerts';
  static const int alertNotificationId = 4104;

  // Firestore collections
  static const String devicesCollection = 'devices';
  static const String historySubcollection = 'history';
  static const String messagesSubcollection = 'messages';
  static const String sosSubcollection = 'sos_alerts';
  static const String eventsSubcollection = 'events';

  // OpenStreetMap tile server
  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmUserAgentPackage = 'com.guardiantrack.guardian_track';
}
