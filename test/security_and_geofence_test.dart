import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_track/core/security/e2ee_crypto_service.dart';
import 'package:guardian_track/core/security/pairing_payload.dart';
import 'package:guardian_track/core/security/sms_crypto.dart';
import 'package:guardian_track/models/safe_zone.dart';
import 'package:guardian_track/services/geofence_evaluator.dart';

void main() {
  group('SmsCrypto (HMAC-SHA256 + RFC 6238 TOTP)', () {
    test('builds and verifies valid signed SMS command within window', () {
      final secret = SmsCrypto.generateSharedSecretHex();
      expect(secret.length, 64);

      const nowSec = 1797879600;
      final cmd = SmsCrypto.buildSignedLocationCommand(
        secretHex: secret,
        epochSeconds: nowSec,
      );
      expect(cmd, startsWith('CMD:LOC:$nowSec:'));

      expect(
        SmsCrypto.verifySignedCommand(
          command: cmd,
          secretHex: secret,
          nowEpochSeconds: nowSec + 20,
        ),
        isTrue,
      );
    });

    test('rejects replayed, expired, tampered, or wrong-key commands', () {
      final secret = SmsCrypto.generateSharedSecretHex();
      final otherSecret = SmsCrypto.generateSharedSecretHex();
      const nowSec = 1797879600;

      final cmd = SmsCrypto.buildSignedLocationCommand(
        secretHex: secret,
        epochSeconds: nowSec,
      );
      final parts = cmd.split(':');
      final token = '${parts[2]}:${parts[3]}:${parts[4]}';

      // Replayed token
      expect(
        SmsCrypto.verifySignedCommand(
          command: cmd,
          secretHex: secret,
          nowEpochSeconds: nowSec,
          seenTokens: {token},
        ),
        isFalse,
      );

      // Expired timestamp (> 120s)
      expect(
        SmsCrypto.verifySignedCommand(
          command: cmd,
          secretHex: secret,
          nowEpochSeconds: nowSec + 180,
        ),
        isFalse,
      );

      // Tampered HMAC
      final tampered = '${parts[0]}:${parts[1]}:${parts[2]}:${parts[3]}:deadbeef';
      expect(
        SmsCrypto.verifySignedCommand(
          command: tampered,
          secretHex: secret,
          nowEpochSeconds: nowSec,
        ),
        isFalse,
      );

      // Wrong key
      expect(
        SmsCrypto.verifySignedCommand(
          command: cmd,
          secretHex: otherSecret,
          nowEpochSeconds: nowSec,
        ),
        isFalse,
      );
    });
  });

  group('E2eeCryptoService (AES-256-GCM)', () {
    test('round-trips encrypted JSON and rejects wrong key', () async {
      final key = SmsCrypto.generateSharedSecretHex();
      final wrongKey = SmsCrypto.generateSharedSecretHex();
      final original = {
        'latitude': 31.520412,
        'longitude': 74.358745,
        'batteryLevel': 74,
      };

      final env = await E2eeCryptoService.encryptJson(
        plaintext: original,
        secretHex: key,
      );
      expect(env, isNotNull);
      expect(env!['e2ee'], isTrue);
      expect(env['alg'], 'AES-256-GCM');

      final decrypted = await E2eeCryptoService.decryptJson(
        envelope: env,
        secretHex: key,
      );
      expect(decrypted, isNotNull);
      expect(decrypted!['latitude'], 31.520412);
      expect(decrypted['batteryLevel'], 74);

      final failed = await E2eeCryptoService.decryptJson(
        envelope: env,
        secretHex: wrongKey,
      );
      expect(failed, isNull);
    });
  });

  group('PairingPayload', () {
    test('encodes and decodes QR pairing URI cleanly', () {
      final secret = SmsCrypto.generateSharedSecretHex();
      final payload = PairingPayload(
        deviceId: 'fam-abc123',
        displayName: 'Brother Vivo',
        sharedSecretHex: secret,
        phoneNumber: '+923001234567',
        triggerKeyword: '#LOC#',
      );
      final encoded = payload.encode();
      expect(encoded, startsWith('guardiantrack://pair?data='));

      final decoded = PairingPayload.decode(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.deviceId, 'fam-abc123');
      expect(decoded.sharedSecretHex, secret);
      expect(decoded.phoneNumber, '+923001234567');
      expect(PairingPayload.decode('not-valid'), isNull);
    });
  });

  group('GeofenceEvaluator', () {
    test('detects inside and outside safe zone accurately', () {
      const home = SafeZone(
        id: 1,
        name: 'Home',
        latitude: 31.5204,
        longitude: 74.3587,
        radiusMeters: 200,
        lastInside: true,
      );

      expect(GeofenceEvaluator.isInsideZone(home, 31.5205, 74.3588), isTrue);
      expect(GeofenceEvaluator.isInsideZone(home, 31.5300, 74.3700), isFalse);

      final transitions = GeofenceEvaluator.evaluate(
        zones: const [home],
        latitude: 31.5300,
        longitude: 74.3700,
      );
      expect(transitions.length, 1);
      expect(transitions.first.eventLabel, 'EXITED');
    });
  });
}
