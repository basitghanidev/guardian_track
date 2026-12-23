import 'package:flutter_test/flutter_test.dart';
import 'package:guardian_track/core/utils/sms_parser.dart';
import 'package:guardian_track/core/utils/time_formatter.dart';

void main() {
  group('SmsParser', () {
    test('formats compact SMS reply with valid Google Maps URL', () {
      final ts = DateTime.utc(2026, 12, 21, 18, 30, 0);
      final msg = SmsParser.formatLocationReply(
        latitude: 31.520412,
        longitude: 74.358745,
        batteryLevel: 76,
        timestamp: ts,
      );

      expect(msg, contains('LOC:31.520412,74.358745,76%,2026-12-21T18:30:00.000Z'));
      expect(
        msg,
        contains('https://maps.google.com/?q=31.520412,74.358745'),
      );
    });

    test('parses valid reply with battery and ISO timestamp', () {
      const sample =
          'LOC:31.520412,74.358745,84%,2026-12-21T18:30:00Z\nhttps://maps.google.com/?q=31.520412,74.358745';
      final parsed = SmsParser.parseLocationReply(sample);

      expect(parsed, isNotNull);
      expect(parsed!.latitude, closeTo(31.520412, 0.000001));
      expect(parsed.longitude, closeTo(74.358745, 0.000001));
      expect(parsed.batteryLevel, 84);
      expect(parsed.googleMapsUrl, 'https://maps.google.com/?q=31.520412,74.358745');
    });

    test('rejects invalid coordinates or unrelated SMS', () {
      expect(SmsParser.parseLocationReply('Hello world'), isNull);
      expect(SmsParser.parseLocationReply('LOC:UNAVAILABLE,UNAVAILABLE,50%'), isNull);
      expect(SmsParser.parseLocationReply('LOC:120.0,74.0,50%'), isNull);
    });
  });

  group('TimeFormatter.distanceMeters', () {
    test('returns ~0 for identical points and reasonable value for moved points', () {
      expect(
        TimeFormatter.distanceMeters(31.5204, 74.3587, 31.5204, 74.3587),
        closeTo(0.0, 0.01),
      );
      final moved = TimeFormatter.distanceMeters(
        31.5204,
        74.3587,
        31.5207,
        74.3587,
      );
      expect(moved, greaterThan(20.0));
      expect(moved, lessThan(50.0));
    });
  });
}
