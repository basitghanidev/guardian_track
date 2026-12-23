/// Client-side privacy-preserving safe zone (evaluated locally on the tracked device).
class SafeZone {
  const SafeZone({
    this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 200.0,
    this.enabled = true,
    this.lastInside,
  });

  final int? id;
  final String name;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final bool enabled;
  final bool? lastInside;

  SafeZone copyWith({
    int? id,
    String? name,
    double? latitude,
    double? longitude,
    double? radiusMeters,
    bool? enabled,
    bool? lastInside,
  }) {
    return SafeZone(
      id: id ?? this.id,
      name: name ?? this.name,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      enabled: enabled ?? this.enabled,
      lastInside: lastInside ?? this.lastInside,
    );
  }

  Map<String, dynamic> toSqliteMap() => {
        if (id != null) 'id': id,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'radius_meters': radiusMeters,
        'enabled': enabled ? 1 : 0,
        'last_inside': lastInside == null ? null : (lastInside! ? 1 : 0),
      };

  factory SafeZone.fromSqliteMap(Map<String, Object?> map) {
    final lastInsideRaw = map['last_inside'] as int?;
    return SafeZone(
      id: map['id'] as int?,
      name: map['name'] as String? ?? 'Safe Zone',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      radiusMeters: (map['radius_meters'] as num?)?.toDouble() ?? 200.0,
      enabled: (map['enabled'] as int? ?? 1) == 1,
      lastInside: lastInsideRaw == null ? null : lastInsideRaw == 1,
    );
  }
}
