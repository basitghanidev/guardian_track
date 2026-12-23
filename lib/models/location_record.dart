/// Single GPS telemetry sample stored locally in SQLite and synced to Firestore.
class LocationRecord {
  const LocationRecord({
    this.id,
    required this.deviceId,
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.accuracy,
    required this.batteryLevel,
    required this.timestamp,
    this.source = 'gps',
    this.synced = false,
  });

  final int? id;
  final String deviceId;
  final double latitude;
  final double longitude;
  final double speed;
  final double accuracy;
  final int batteryLevel;
  final DateTime timestamp;
  final String source; // 'gps', 'sms', 'sos'
  final bool synced;

  LocationRecord copyWith({
    int? id,
    String? deviceId,
    double? latitude,
    double? longitude,
    double? speed,
    double? accuracy,
    int? batteryLevel,
    DateTime? timestamp,
    String? source,
    bool? synced,
  }) {
    return LocationRecord(
      id: id ?? this.id,
      deviceId: deviceId ?? this.deviceId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speed: speed ?? this.speed,
      accuracy: accuracy ?? this.accuracy,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      timestamp: timestamp ?? this.timestamp,
      source: source ?? this.source,
      synced: synced ?? this.synced,
    );
  }

  Map<String, dynamic> toSqliteMap() => {
        if (id != null) 'id': id,
        'device_id': deviceId,
        'latitude': latitude,
        'longitude': longitude,
        'speed': speed,
        'accuracy': accuracy,
        'battery_level': batteryLevel,
        'timestamp_ms': timestamp.millisecondsSinceEpoch,
        'source': source,
        'synced': synced ? 1 : 0,
      };

  factory LocationRecord.fromSqliteMap(Map<String, Object?> map) {
    return LocationRecord(
      id: map['id'] as int?,
      deviceId: map['device_id'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0.0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      batteryLevel: (map['battery_level'] as num?)?.toInt() ?? -1,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp_ms'] as num?)?.toInt() ?? 0,
      ),
      source: map['source'] as String? ?? 'gps',
      synced: (map['synced'] as int? ?? 0) == 1,
    );
  }

  Map<String, dynamic> toFirestoreMap() => {
        'deviceId': deviceId,
        'latitude': latitude,
        'longitude': longitude,
        'speed': speed,
        'accuracy': accuracy,
        'batteryLevel': batteryLevel,
        'timestampMs': timestamp.millisecondsSinceEpoch,
        'timestampIso': timestamp.toUtc().toIso8601String(),
        'source': source,
      };

  factory LocationRecord.fromFirestoreMap(Map<String, dynamic> map) {
    final tsMs = (map['timestampMs'] as num?)?.toInt();
    final tsIso = map['timestampIso'] as String?;
    final timestamp = tsMs != null
        ? DateTime.fromMillisecondsSinceEpoch(tsMs)
        : (DateTime.tryParse(tsIso ?? '')?.toLocal() ?? DateTime.now());

    return LocationRecord(
      deviceId: map['deviceId'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      speed: (map['speed'] as num?)?.toDouble() ?? 0.0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      batteryLevel: (map['batteryLevel'] as num?)?.toInt() ?? -1,
      timestamp: timestamp,
      source: map['source'] as String? ?? 'gps',
      synced: true,
    );
  }
}
