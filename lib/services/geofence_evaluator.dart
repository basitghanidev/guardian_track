import '../core/utils/time_formatter.dart';
import '../models/safe_zone.dart';

enum GeofenceTransitionType { entered, exited }

class GeofenceTransition {
  const GeofenceTransition({
    required this.zone,
    required this.type,
    required this.distanceMeters,
  });

  final SafeZone zone;
  final GeofenceTransitionType type;
  final double distanceMeters;

  String get eventLabel =>
      type == GeofenceTransitionType.entered ? 'ENTERED' : 'EXITED';

  String get humanMessage => type == GeofenceTransitionType.entered
      ? 'Entered safe zone "${zone.name}"'
      : 'Exited safe zone "${zone.name}"';
}

/// Evaluates client-side safe zones without streaming raw coordinates to a server.
abstract final class GeofenceEvaluator {
  static List<GeofenceTransition> evaluate({
    required List<SafeZone> zones,
    required double latitude,
    required double longitude,
  }) {
    final transitions = <GeofenceTransition>[];

    for (final zone in zones) {
      if (!zone.enabled) continue;
      final distance = TimeFormatter.distanceMeters(
        latitude,
        longitude,
        zone.latitude,
        zone.longitude,
      );
      final isInsideNow = distance <= zone.radiusMeters;
      final previous = zone.lastInside;

      if (previous != null && previous != isInsideNow) {
        transitions.add(
          GeofenceTransition(
            zone: zone.copyWith(lastInside: isInsideNow),
            type: isInsideNow
                ? GeofenceTransitionType.entered
                : GeofenceTransitionType.exited,
            distanceMeters: distance,
          ),
        );
      } else if (previous == null) {
        // Initialize baseline silently without spurious alert.
        transitions.add(
          GeofenceTransition(
            zone: zone.copyWith(lastInside: isInsideNow),
            type: isInsideNow
                ? GeofenceTransitionType.entered
                : GeofenceTransitionType.exited,
            distanceMeters: distance,
          ),
        );
      }
    }
    return transitions;
  }

  static bool isInsideZone(SafeZone zone, double latitude, double longitude) {
    final distance = TimeFormatter.distanceMeters(
      latitude,
      longitude,
      zone.latitude,
      zone.longitude,
    );
    return distance <= zone.radiusMeters;
  }
}
