/// Joint-oversight transparency log recording SMS pings, geofence events,
/// low-battery beacons, and emergency messages on the tracked device.
class AuditLogEntry {
  const AuditLogEntry({
    this.id,
    required this.eventType,
    required this.detail,
    required this.timestamp,
  });

  final int? id;
  final String eventType;
  final String detail;
  final DateTime timestamp;

  Map<String, dynamic> toSqliteMap() => {
        if (id != null) 'id': id,
        'event_type': eventType,
        'detail': detail,
        'timestamp_ms': timestamp.millisecondsSinceEpoch,
      };

  factory AuditLogEntry.fromSqliteMap(Map<String, Object?> map) {
    return AuditLogEntry(
      id: map['id'] as int?,
      eventType: map['event_type'] as String? ?? 'event',
      detail: map['detail'] as String? ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp_ms'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}
