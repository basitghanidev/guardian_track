/// Emergency or important message sent between Parent and Child devices.
class EmergencyMessage {
  const EmergencyMessage({
    required this.id,
    required this.deviceId,
    required this.senderRole,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isUrgent = true,
    this.acknowledged = false,
  });

  final String id;
  final String deviceId;
  final String senderRole; // 'parent' or 'child'
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isUrgent;
  final bool acknowledged;

  Map<String, dynamic> toFirestoreMap() => {
        'id': id,
        'deviceId': deviceId,
        'senderRole': senderRole,
        'title': title,
        'body': body,
        'timestampMs': timestamp.millisecondsSinceEpoch,
        'timestampIso': timestamp.toUtc().toIso8601String(),
        'isUrgent': isUrgent,
        'acknowledged': acknowledged,
      };

  factory EmergencyMessage.fromFirestoreMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
    final tsMs = (map['timestampMs'] as num?)?.toInt();
    final tsIso = map['timestampIso'] as String?;
    final timestamp = tsMs != null
        ? DateTime.fromMillisecondsSinceEpoch(tsMs)
        : (DateTime.tryParse(tsIso ?? '')?.toLocal() ?? DateTime.now());

    return EmergencyMessage(
      id: map['id'] as String? ?? fallbackId ?? '',
      deviceId: map['deviceId'] as String? ?? '',
      senderRole: map['senderRole'] as String? ?? 'parent',
      title: map['title'] as String? ?? 'Family Alert',
      body: map['body'] as String? ?? '',
      timestamp: timestamp,
      isUrgent: map['isUrgent'] as bool? ?? true,
      acknowledged: map['acknowledged'] as bool? ?? false,
    );
  }
}
