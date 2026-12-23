/// Latest live state for a tracked family device.
class DeviceStatus {
  const DeviceStatus({
    required this.deviceId,
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.speed,
    required this.batteryLevel,
    required this.lastUpdated,
    required this.isOnline,
    this.source = 'gps',
  });

  final String deviceId;
  final String displayName;
  final double latitude;
  final double longitude;
  final double accuracy;
  final double speed;
  final int batteryLevel;
  final DateTime lastUpdated;
  final bool isOnline;
  final String source; // 'gps', 'sms', 'sos'

  bool get isRecentlyActive =>
      isOnline && DateTime.now().difference(lastUpdated).inMinutes < 10;

  Map<String, dynamic> toFirestoreMap() => {
        'deviceId': deviceId,
        'displayName': displayName,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'speed': speed,
        'batteryLevel': batteryLevel,
        'lastUpdatedMs': lastUpdated.millisecondsSinceEpoch,
        'lastUpdatedIso': lastUpdated.toUtc().toIso8601String(),
        'isOnline': isOnline,
        'source': source,
      };

  factory DeviceStatus.fromFirestoreMap(Map<String, dynamic> map) {
    final tsMs = (map['lastUpdatedMs'] as num?)?.toInt();
    final tsIso = map['lastUpdatedIso'] as String?;
    final lastUpdated = tsMs != null
        ? DateTime.fromMillisecondsSinceEpoch(tsMs)
        : (DateTime.tryParse(tsIso ?? '')?.toLocal() ?? DateTime.now());

    return DeviceStatus(
      deviceId: map['deviceId'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Family Device',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0.0,
      batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? -1,
      lastUpdated: lastUpdated,
      isOnline: map['isOnline'] as bool? ?? false,
      source: map['source'] as String? ?? 'gps',
    );
  }
}
