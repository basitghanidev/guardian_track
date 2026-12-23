import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_track/models/device_status.dart';
import 'package:guardian_track/models/emergency_message.dart';
import 'package:guardian_track/models/location_record.dart';

void main() {
  test('LocationRecord round-trips SQLite and Firestore maps', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1797878000000);
    final record = LocationRecord(
      id: 7,
      deviceId: 'fam-1234',
      latitude: 31.5204,
      longitude: 74.3587,
      speed: 2.5,
      accuracy: 12.0,
      batteryLevel: 88,
      timestamp: now,
      source: 'sms',
      synced: true,
    );

    final fromSql = LocationRecord.fromSqliteMap(record.toSqliteMap());
    expect(fromSql.id, 7);
    expect(fromSql.deviceId, 'fam-1234');
    expect(fromSql.latitude, 31.5204);
    expect(fromSql.batteryLevel, 88);
    expect(fromSql.source, 'sms');
    expect(fromSql.synced, isTrue);

    final fromFs = LocationRecord.fromFirestoreMap(record.toFirestoreMap());
    expect(fromFs.deviceId, 'fam-1234');
    expect(fromFs.longitude, 74.3587);
    expect(fromFs.timestamp.millisecondsSinceEpoch, now.millisecondsSinceEpoch);
  });

  test('DeviceStatus and EmergencyMessage serialize cleanly', () {
    final now = DateTime.now();
    final status = DeviceStatus(
      deviceId: 'fam-99',
      displayName: 'Ali Vivo',
      latitude: 31.5,
      longitude: 74.3,
      accuracy: 10,
      speed: 0,
      batteryLevel: 65,
      lastUpdated: now,
      isOnline: true,
    );
    final roundTripStatus = DeviceStatus.fromFirestoreMap(status.toFirestoreMap());
    expect(roundTripStatus.displayName, 'Ali Vivo');
    expect(roundTripStatus.isRecentlyActive, isTrue);

    final msg = EmergencyMessage(
      id: 'm1',
      deviceId: 'fam-99',
      senderRole: 'parent',
      title: 'Call Home',
      body: 'Please call once you arrive.',
      timestamp: now,
    );
    final roundTripMsg = EmergencyMessage.fromFirestoreMap(msg.toFirestoreMap());
    expect(roundTripMsg.title, 'Call Home');
    expect(roundTripMsg.isUrgent, isTrue);
    expect(roundTripMsg.acknowledged, isFalse);
  });
}
