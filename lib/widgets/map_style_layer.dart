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

/// Smooth animated pulsing radar marker for live tracked devices.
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
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = switch (widget.source) {
      'sos' => AppTheme.danger,
      'sms' => AppTheme.sky,
      _ => widget.isOnline ? AppTheme.teal : AppTheme.amber,
    };

    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, _) {
        final t = _pulseController.value;
        final ringSize = 36.0 + (t * 34.0);
        final ringAlpha = (1.0 - t).clamp(0.0, 1.0) * 0.45;

        return SizedBox(
          width: 72,
          height: 72,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: ringSize,
                height: ringSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: ringAlpha),
                  border: Border.all(
                    color: color.withValues(alpha: ringAlpha * 1.4),
                    width: 1.5,
                  ),
                ),
              ),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color, color.withValues(alpha: 0.8)],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.45),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: widget.source == 'sos'
                    ? const Icon(
                        Icons.sos_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : widget.source == 'sms'
                        ? const Icon(
                            Icons.sms_rounded,
                            color: Colors.white,
                            size: 17,
                          )
                        : Text(
                            widget.initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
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
