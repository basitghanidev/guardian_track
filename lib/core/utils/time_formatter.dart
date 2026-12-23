import 'dart:math' as math;

import 'package:intl/intl.dart';

abstract final class TimeFormatter {
  static String relative(DateTime? dateTime) {
    if (dateTime == null) return 'Never';
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, HH:mm').format(dateTime);
  }

  static String clock(DateTime? dateTime) {
    if (dateTime == null) return '--:--';
    return DateFormat('MMM d, HH:mm:ss').format(dateTime);
  }

  static String shortTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  /// Haversine distance in meters between two WGS84 coordinates.
  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _toRadians(double degrees) => degrees * (math.pi / 180.0);
}
