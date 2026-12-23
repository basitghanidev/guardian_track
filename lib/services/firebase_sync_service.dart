import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/app_constants.dart';
import '../core/security/e2ee_crypto_service.dart';
import '../firebase_options_web.dart';
import '../models/device_status.dart';
import '../models/emergency_message.dart';
import '../models/location_record.dart';
import 'auth_service.dart';

/// Graceful Firebase Firestore sync service with optional client-side
/// AES-256-GCM E2EE and Firebase Auth UID binding.
class FirebaseSyncService {
  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      if (kIsWeb) {
        if (!FirebaseWebOptions.isConfigured) {
          _initialized = false;
          return false;
        }
        await Firebase.initializeApp(options: FirebaseWebOptions.web);
      } else {
        await Firebase.initializeApp();
      }
      _initialized = true;
      await AuthService.instance.ensureSignedIn();
      return true;
    } catch (_) {
      _initialized = false;
      return false;
    }
  }

  FirebaseFirestore? get _firestore {
    if (!_initialized) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  Future<bool> pushDeviceStatus(
    DeviceStatus status, {
    String? secretHex,
    bool useE2ee = false,
  }) async {
    final db = _firestore;
    if (db == null) return false;
    try {
      final uid = AuthService.instance.currentUid;
      final base = status.toFirestoreMap();
      Map<String, dynamic> payload;

      if (useE2ee && secretHex != null && secretHex.length >= 64) {
        final encrypted = await E2eeCryptoService.encryptJson(
          plaintext: base,
          secretHex: secretHex,
        );
        payload = {
          'deviceId': status.deviceId,
          'displayName': status.displayName,
          'lastUpdatedMs': status.lastUpdated.millisecondsSinceEpoch,
          'isOnline': status.isOnline,
          'e2eePayload': encrypted,
          if (uid != null) 'memberUids': FieldValue.arrayUnion([uid]),
        };
      } else {
        payload = {
          ...base,
          if (uid != null) 'memberUids': FieldValue.arrayUnion([uid]),
        };
      }

      await db
          .collection(AppConstants.devicesCollection)
          .doc(status.deviceId)
          .set(payload, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> batchPushHistory(
    String deviceId,
    List<LocationRecord> records, {
    String? secretHex,
    bool useE2ee = false,
  }) async {
    final db = _firestore;
    if (db == null || records.isEmpty) return false;
    try {
      final batch = db.batch();
      final historyRef = db
          .collection(AppConstants.devicesCollection)
          .doc(deviceId)
          .collection(AppConstants.historySubcollection);

      for (final record in records) {
        final docId = '${record.timestamp.millisecondsSinceEpoch}_${record.source}';
        final raw = record.toFirestoreMap();
        if (useE2ee && secretHex != null && secretHex.length >= 64) {
          final encrypted = await E2eeCryptoService.encryptJson(
            plaintext: raw,
            secretHex: secretHex,
          );
          batch.set(historyRef.doc(docId), {
            'deviceId': deviceId,
            'timestampMs': record.timestamp.millisecondsSinceEpoch,
            'source': record.source,
            'e2eePayload': encrypted,
          });
        } else {
          batch.set(historyRef.doc(docId), raw);
        }
      }
      await batch.commit();
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<DeviceStatus?> watchDeviceStatus(
    String deviceId, {
    String? secretHex,
  }) {
    final db = _firestore;
    if (db == null || deviceId.isEmpty) {
      return const Stream.empty();
    }
    return db
        .collection(AppConstants.devicesCollection)
        .doc(deviceId)
        .snapshots()
        .asyncMap((snap) async {
      final data = snap.data();
      if (!snap.exists || data == null) return null;

      final enc = data['e2eePayload'];
      if (enc is Map<String, dynamic> && secretHex != null && secretHex.length >= 64) {
        final decrypted = await E2eeCryptoService.decryptJson(
          envelope: enc,
          secretHex: secretHex,
        );
        if (decrypted != null) {
          return DeviceStatus.fromFirestoreMap(decrypted);
        }
        return null;
      }

      if (data.containsKey('latitude') && data.containsKey('longitude')) {
        return DeviceStatus.fromFirestoreMap(data);
      }
      return null;
    });
  }

  Stream<List<LocationRecord>> watchLocationHistory(
    String deviceId, {
    int limit = 150,
    String? secretHex,
  }) {
    final db = _firestore;
    if (db == null || deviceId.isEmpty) {
      return const Stream.empty();
    }
    return db
        .collection(AppConstants.devicesCollection)
        .doc(deviceId)
        .collection(AppConstants.historySubcollection)
        .orderBy('timestampMs', descending: true)
        .limit(limit)
        .snapshots()
        .asyncMap((query) async {
      final out = <LocationRecord>[];
      for (final doc in query.docs) {
        final data = doc.data();
        final enc = data['e2eePayload'];
        if (enc is Map<String, dynamic> &&
            secretHex != null &&
            secretHex.length >= 64) {
          final decrypted = await E2eeCryptoService.decryptJson(
            envelope: enc,
            secretHex: secretHex,
          );
          if (decrypted != null) {
            out.add(LocationRecord.fromFirestoreMap(decrypted));
          }
        } else if (data.containsKey('latitude')) {
          out.add(LocationRecord.fromFirestoreMap(data));
        }
      }
      return out;
    });
  }

  Future<bool> sendEmergencyMessage(
    EmergencyMessage message, {
    String? secretHex,
    bool useE2ee = false,
  }) async {
    final db = _firestore;
    if (db == null) return false;
    try {
      final raw = message.toFirestoreMap();
      Map<String, dynamic> payload = raw;
      if (useE2ee && secretHex != null && secretHex.length >= 64) {
        final encrypted = await E2eeCryptoService.encryptJson(
          plaintext: raw,
          secretHex: secretHex,
        );
        payload = {
          'id': message.id,
          'deviceId': message.deviceId,
          'senderRole': message.senderRole,
          'timestampMs': message.timestamp.millisecondsSinceEpoch,
          'isUrgent': message.isUrgent,
          'acknowledged': message.acknowledged,
          'e2eePayload': encrypted,
        };
      }
      await db
          .collection(AppConstants.devicesCollection)
          .doc(message.deviceId)
          .collection(AppConstants.messagesSubcollection)
          .doc(message.id)
          .set(payload);
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<List<EmergencyMessage>> watchMessages(
    String deviceId, {
    int limit = 30,
    String? secretHex,
  }) {
    final db = _firestore;
    if (db == null || deviceId.isEmpty) {
      return const Stream.empty();
    }
    return db
        .collection(AppConstants.devicesCollection)
        .doc(deviceId)
        .collection(AppConstants.messagesSubcollection)
        .orderBy('timestampMs', descending: true)
        .limit(limit)
        .snapshots()
        .asyncMap((query) async {
      final out = <EmergencyMessage>[];
      for (final doc in query.docs) {
        final data = doc.data();
        final enc = data['e2eePayload'];
        if (enc is Map<String, dynamic> &&
            secretHex != null &&
            secretHex.length >= 64) {
          final decrypted = await E2eeCryptoService.decryptJson(
            envelope: enc,
            secretHex: secretHex,
          );
          if (decrypted != null) {
            out.add(
              EmergencyMessage.fromFirestoreMap(decrypted, fallbackId: doc.id),
            );
          }
        } else if (data.containsKey('body')) {
          out.add(EmergencyMessage.fromFirestoreMap(data, fallbackId: doc.id));
        }
      }
      return out;
    });
  }

  Future<void> acknowledgeMessage(String deviceId, String messageId) async {
    final db = _firestore;
    if (db == null) return;
    try {
      await db
          .collection(AppConstants.devicesCollection)
          .doc(deviceId)
          .collection(AppConstants.messagesSubcollection)
          .doc(messageId)
          .update({'acknowledged': true});
    } catch (_) {
      // Safe no-op if offline.
    }
  }
}
