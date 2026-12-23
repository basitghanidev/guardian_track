import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum MapLayerStyle {
  standard('Street', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
  dark(
    'Dark',
    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
  ),
  light(
    'Minimal',
    'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
  ),
  topo('Terrain', 'https://tile.opentopomap.org/{z}/{x}/{y}.png');

  const MapLayerStyle(this.label, this.urlTemplate);
  final String label;
  final String urlTemplate;

  List<String> get subdomains => switch (this) {
        MapLayerStyle.dark || MapLayerStyle.light => const ['a', 'b', 'c', 'd'],
        _ => const [],
      };
}

/// Single focal motion element on the map: pulsing radar ring for the live pin.
class PulsingDeviceMarker extends StatefulWidget {
  const PulsingDeviceMarker({
    super.key,
    required this.initials,
    required this.source,
    required this.isOnline,
  });

  final String initials;
  final String source;
  final bool isOnline;

  @override
  State<PulsingDeviceMarker> createState() => _PulsingDeviceMarkerState();
}

class _PulsingDeviceMarkerState extends State<PulsingDeviceMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = switch (widget.source) {
      'sos' => p.danger,
      'sms' => p.sms,
      _ => widget.isOnline ? p.accent : p.offline,
    };

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final t = _pulseController.value;
        final ringSize = 34.0 + (t * 32.0);
        final ringAlpha = (1.0 - t).clamp(0.0, 1.0) * 0.4;

        return SizedBox(
          width: 68,
          height: 68,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: ringSize,
                height: ringSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: color.withValues(alpha: ringAlpha),
                    width: 2,
                  ),
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
                alignment: Alignment.center,
                child: widget.source == 'sos'
                    ? const Icon(
                        Icons.sos_rounded,
                        color: Colors.white,
                        size: 16,
                      )
                    : widget.source == 'sms'
                        ? const Icon(
                            Icons.sms_rounded,
                            color: Colors.white,
                            size: 15,
                          )
                        : Text(
                            widget.initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
