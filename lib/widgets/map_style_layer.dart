import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Free, keyless map tile layers (no Carto/Google/Mapbox API keys required).
enum MapLayerStyle {
  standard(
    'Street',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    false,
  ),
  dark(
    'Dark',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    true,
  ),
  satellite(
    'Satellite',
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    false,
  ),
  topo(
    'Terrain',
    'https://tile.opentopomap.org/{z}/{x}/{y}.png',
    false,
  );

  const MapLayerStyle(this.label, this.urlTemplate, this.applyDarkFilter);
  final String label;
  final String urlTemplate;
  final bool applyDarkFilter;

  List<String> get subdomains => const [];

  /// Transforms standard OSM tiles into a matte dark cartographic layer
  /// matching the Precision Field Instrument dark palette (#0E1110).
  static const ColorFilter darkTileFilter = ColorFilter.matrix(<double>[
    -0.82, 0.00, 0.00, 0.00, 224.0,
    0.00, -0.78, 0.00, 0.00, 224.0,
    0.00, 0.00, -0.80, 0.00, 224.0,
    0.00, 0.00, 0.00, 1.00, 0.00,
  ]);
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
