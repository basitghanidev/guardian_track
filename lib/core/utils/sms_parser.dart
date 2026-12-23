/// Parsed result of an incoming offline SMS reply.
class ParsedSmsLocation {
  const ParsedSmsLocation({
    required this.latitude,
    required this.longitude,
    required this.batteryLevel,
    required this.timestamp,
    required this.rawMessage,
  });

  final double latitude;
  final double longitude;
  final int? batteryLevel;
  final DateTime timestamp;
  final String rawMessage;

  String get googleMapsUrl => SmsParser.buildGoogleMapsUrl(latitude, longitude);
}

/// Formatter and parser for compact offline SMS location replies.
///
/// Format:
/// `LOC:<lat>,<lng>,<battery>%,<isoTimestamp>`
/// `https://maps.google.com/?q=<lat>,<lng>`
abstract final class SmsParser {
  static String buildGoogleMapsUrl(double lat, double lng) {
    final fLat = lat.toStringAsFixed(6);
    final fLng = lng.toStringAsFixed(6);
    return 'https://maps.google.com/?q=$fLat,$fLng';
  }

  static String formatLocationReply({
    required double latitude,
    required double longitude,
    required int batteryLevel,
    DateTime? timestamp,
  }) {
    final ts = (timestamp ?? DateTime.now()).toUtc().toIso8601String();
    final lat = latitude.toStringAsFixed(6);
    final lng = longitude.toStringAsFixed(6);
    final battery = batteryLevel >= 0 ? '$batteryLevel%' : 'N/A';
    return 'LOC:$lat,$lng,$battery,$ts\n${buildGoogleMapsUrl(latitude, longitude)}';
  }

  static ParsedSmsLocation? parseLocationReply(String rawMessage) {
    final trimmed = rawMessage.trim();
    if (trimmed.isEmpty) return null;

    final locIndex = trimmed.toUpperCase().indexOf('LOC:');
    if (locIndex == -1) return null;

    final afterPrefix = trimmed.substring(locIndex + 4).split('\n').first.trim();
    final parts = afterPrefix.split(',');
    if (parts.length < 2) return null;

    final lat = double.tryParse(parts[0].trim());
    final lng = double.tryParse(parts[1].trim());
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;

    int? battery;
    if (parts.length >= 3) {
      final rawBattery = parts[2].trim().replaceAll('%', '');
      final parsedBattery = int.tryParse(rawBattery);
      if (parsedBattery != null && parsedBattery >= 0 && parsedBattery <= 100) {
        battery = parsedBattery;
      }
    }

    DateTime timestamp = DateTime.now();
    if (parts.length >= 4) {
      final rawTs = parts.sublist(3).join(',').trim();
      final parsedTs = DateTime.tryParse(rawTs);
      if (parsedTs != null) {
        timestamp = parsedTs.toLocal();
      }
    }

    return ParsedSmsLocation(
      latitude: lat,
      longitude: lng,
      batteryLevel: battery,
      timestamp: timestamp,
      rawMessage: trimmed,
    );
  }
}
