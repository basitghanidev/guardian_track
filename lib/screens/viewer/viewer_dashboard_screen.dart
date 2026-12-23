import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../controllers/viewer_controller.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/sms_parser.dart';
import '../../core/utils/time_formatter.dart';
import '../../models/app_settings.dart';
import '../../models/device_status.dart';
import '../../models/location_record.dart';
import '../../widgets/battery_indicator.dart';
import '../../widgets/guardian_brand_mark.dart';
import '../../widgets/map_style_layer.dart';
import '../../widgets/status_badge.dart';
import 'history_timeline_screen.dart';
import 'viewer_settings_screen.dart';

class ViewerDashboardScreen extends StatefulWidget {
  const ViewerDashboardScreen({
    super.key,
    required this.controller,
    required this.onSwitchRole,
    this.onToggleTheme,
    this.isDarkMode = false,
  });

  final ViewerController controller;
  final VoidCallback onSwitchRole;
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;

  @override
  State<ViewerDashboardScreen> createState() => _ViewerDashboardScreenState();
}

class _ViewerDashboardScreenState extends State<ViewerDashboardScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _quickTitleCtrl =
      TextEditingController(text: 'Important Message');
  final TextEditingController _quickBodyCtrl = TextEditingController();
  final TextEditingController _quickSmsPasteCtrl = TextEditingController();

  LatLng? _lastCenteredPoint;
  String? _lastCenteredDeviceId;
  int _selectedTab = 0; // 0 = Overview, 1 = Timeline, 2 = Alerts & SMS
  MapLayerStyle _mapLayer = MapLayerStyle.standard;
  bool _userPickedLayer = false;
  bool _isUrgentAlert = true;
  bool _isPlayingRoute = false;
  Timer? _playbackTimer;

  @override
  void dispose() {
    _playbackTimer?.cancel();
    _quickTitleCtrl.dispose();
    _quickBodyCtrl.dispose();
    _quickSmsPasteCtrl.dispose();
    super.dispose();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'GT';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  void _moveTo(LatLng target, {double? zoom}) {
    try {
      final targetZoom = zoom ?? _mapController.camera.zoom;
      _mapController.move(target, targetZoom);
      _lastCenteredPoint = target;
    } catch (_) {
      // Map may not be mounted yet.
    }
  }

  void _zoomBy(double delta) {
    try {
      final cam = _mapController.camera;
      _mapController.move(cam.center, (cam.zoom + delta).clamp(3.0, 19.0));
    } catch (_) {}
  }

  void _fitRouteBounds(List<LatLng> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      _moveTo(points.first, zoom: 15.5);
      return;
    }
    try {
      final bounds = LatLngBounds.fromPoints(points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(64),
        ),
      );
    } catch (_) {}
  }

  void _togglePlayback() {
    final pts = widget.controller.chronologicalHistory;
    if (pts.length < 2) return;

    if (_isPlayingRoute) {
      _playbackTimer?.cancel();
      setState(() => _isPlayingRoute = false);
      return;
    }

    var current = widget.controller.playbackIndex ?? 0;
    if (current >= pts.length - 1) current = 0;
    widget.controller.setPlaybackIndex(current);
    _moveTo(LatLng(pts[current].latitude, pts[current].longitude), zoom: 15.0);

    setState(() => _isPlayingRoute = true);
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 1100), (t) {
      final list = widget.controller.chronologicalHistory;
      if (!mounted || list.isEmpty) {
        t.cancel();
        return;
      }
      final next = (widget.controller.playbackIndex ?? 0) + 1;
      if (next >= list.length) {
        t.cancel();
        setState(() => _isPlayingRoute = false);
        return;
      }
      widget.controller.setPlaybackIndex(next);
      _moveTo(LatLng(list[next].latitude, list[next].longitude));
    });
  }

  Future<void> _openInExternalMaps(double lat, double lng) async {
    final uri = Uri.parse(SmsParser.buildGoogleMapsUrl(lat, lng));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeLayer =
        _userPickedLayer ? _mapLayer : (isDark ? MapLayerStyle.dark : MapLayerStyle.standard);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final feedback = c.feedbackMessage;
        if (feedback != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(feedback),
                backgroundColor:
                    c.isFeedbackSuccess ? AppTheme.navy : AppTheme.danger,
              ),
            );
            c.clearFeedback();
          });
        }

        final status = c.deviceStatus;
        final activeId = c.activeDevice?.deviceId;
        final livePoint = status != null
            ? LatLng(status.latitude, status.longitude)
            : const LatLng(31.5204, 74.3587);

        if (status != null &&
            (_lastCenteredDeviceId != activeId || _lastCenteredPoint == null)) {
          _lastCenteredDeviceId = activeId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _moveTo(livePoint, zoom: 14.8);
          });
        }

        final chrono = c.chronologicalHistory;
        final routePoints =
            chrono.map((e) => LatLng(e.latitude, e.longitude)).toList();
        final playbackPoint = c.activePlaybackPoint;

        final badgeType = status == null
            ? ConnectionBadgeType.offline
            : status.source == 'sos'
                ? ConnectionBadgeType.sos
                : status.source == 'sms'
                    ? ConnectionBadgeType.sms
                    : status.isRecentlyActive
                        ? ConnectionBadgeType.online
                        : ConnectionBadgeType.offline;

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(62),
            child: _TopCommandBar(
              isDark: isDark,
              isDemo: c.isDemoActive,
              isFirebaseReady: c.isFirebaseReady,
              onDemoTap: c.loadDemoLocation,
              onToggleTheme: () {
                widget.onToggleTheme?.call();
              },
              onHistoryTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => HistoryTimelineScreen(
                      deviceName: c.activeDevice?.displayName ?? 'Family Device',
                      history: c.history,
                    ),
                  ),
                );
              },
              onSettingsTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ViewerSettingsScreen(
                      controller: c,
                      onSwitchRole: () {
                        Navigator.pop(context);
                        widget.onSwitchRole();
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 900;

              final mapCanvas = _buildMapCanvas(
                context: context,
                c: c,
                status: status,
                livePoint: livePoint,
                routePoints: routePoints,
                playbackPoint: playbackPoint,
                badgeType: badgeType,
                activeLayer: activeLayer,
                isDark: isDark,
              );

              final sidebarContent = _buildSidebar(
                context: context,
                c: c,
                status: status,
                badgeType: badgeType,
                chrono: chrono,
                isDark: isDark,
              );

              if (isDesktop) {
                return Row(
                  children: [
                    SizedBox(
                      width: 400,
                      child: sidebarContent,
                    ),
                    VerticalDivider(
                      width: 1,
                      color: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFE2E8F0),
                    ),
                    Expanded(child: mapCanvas),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(flex: 5, child: mapCanvas),
                  Expanded(flex: 6, child: sidebarContent),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildMapCanvas({
    required BuildContext context,
    required ViewerController c,
    required DeviceStatus? status,
    required LatLng livePoint,
    required List<LatLng> routePoints,
    required LocationRecord? playbackPoint,
    required ConnectionBadgeType badgeType,
    required MapLayerStyle activeLayer,
    required bool isDark,
  }) {
    final activePoint = playbackPoint != null
        ? LatLng(playbackPoint.latitude, playbackPoint.longitude)
        : livePoint;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: livePoint,
            initialZoom: status != null ? 14.5 : 12.0,
          ),
          children: [
            TileLayer(
              urlTemplate: activeLayer.urlTemplate,
              subdomains: activeLayer.subdomains,
              userAgentPackageName: AppConstants.osmUserAgentPackage,
            ),
            if (routePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    strokeWidth: 7.0,
                    color: AppTheme.teal.withValues(alpha: 0.25),
                  ),
                  Polyline(
                    points: routePoints,
                    strokeWidth: 4.0,
                    color: AppTheme.teal,
                  ),
                ],
              ),
            if (status != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: livePoint,
                    radius: status.accuracy.clamp(12, 240),
                    useRadiusInMeter: true,
                    color: (status.source == 'sms'
                            ? AppTheme.sky
                            : AppTheme.teal)
                        .withValues(alpha: 0.14),
                    borderColor: status.source == 'sms'
                        ? AppTheme.sky
                        : AppTheme.teal,
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            if (routePoints.length >= 2)
              MarkerLayer(
                markers: [
                  Marker(
                    point: routePoints.first,
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.navy,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            if (status != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: livePoint,
                    width: 72,
                    height: 72,
                    child: PulsingDeviceMarker(
                      initials: _initials(status.displayName),
                      source: status.source,
                      isOnline: status.isRecentlyActive,
                    ),
                  ),
                ],
              ),
            if (playbackPoint != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: activePoint,
                    width: 40,
                    height: 40,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.amber,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.amber.withValues(alpha: 0.45),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),

        // Top-left floating glass HUD card (or Preview banner when empty)
        Positioned(
          top: 16,
          left: 16,
          right: 80,
          child: status == null
              ? _FloatingEmptyBanner(
                  isFirebaseReady: c.isFirebaseReady,
                  onLoadDemo: c.loadDemoLocation,
                  isDark: isDark,
                )
              : Align(
                  alignment: Alignment.topLeft,
                  child: _FloatingHudCard(
                    status: status,
                    playbackPoint: playbackPoint,
                    badgeType: badgeType,
                    isDark: isDark,
                    onCopyCoords: () => _copyText(
                      '${activePoint.latitude.toStringAsFixed(6)}, ${activePoint.longitude.toStringAsFixed(6)}',
                      'Coordinates',
                    ),
                  ),
                ),
        ),

        // Top-right map layer switcher pills
        Positioned(
          top: 16,
          right: 16,
          child: PopupMenuButton<MapLayerStyle>(
            tooltip: 'Switch Map Layer',
            onSelected: (style) {
              setState(() {
                _mapLayer = style;
                _userPickedLayer = true;
              });
            },
            itemBuilder: (_) => MapLayerStyle.values
                .map(
                  (style) => PopupMenuItem(
                    value: style,
                    child: Row(
                      children: [
                        Icon(
                          activeLayer == style
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: activeLayer == style
                              ? AppTheme.teal
                              : Colors.blueGrey,
                        ),
                        const SizedBox(width: 8),
                        Text(style.label),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: _MapIconButton(
              icon: Icons.layers_rounded,
              isDark: isDark,
            ),
          ),
        ),

        // Bottom-right floating map controls
        Positioned(
          right: 16,
          bottom: 20,
          child: Column(
            children: [
              _MapIconButton(
                icon: Icons.add_rounded,
                isDark: isDark,
                onTap: () => _zoomBy(1.0),
              ),
              const SizedBox(height: 8),
              _MapIconButton(
                icon: Icons.remove_rounded,
                isDark: isDark,
                onTap: () => _zoomBy(-1.0),
              ),
              const SizedBox(height: 8),
              if (routePoints.length >= 2) ...[
                _MapIconButton(
                  icon: Icons.zoom_out_map_rounded,
                  isDark: isDark,
                  tooltip: 'Fit Full Route',
                  onTap: () => _fitRouteBounds(routePoints),
                ),
                const SizedBox(height: 8),
              ],
              if (status != null) ...[
                _MapIconButton(
                  icon: Icons.directions_rounded,
                  isDark: isDark,
                  tooltip: 'Open in Google Maps',
                  onTap: () => _openInExternalMaps(
                    activePoint.latitude,
                    activePoint.longitude,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FloatingActionButton.small(
                heroTag: 'recenter_map',
                tooltip: 'Center on Live Pin',
                backgroundColor: AppTheme.teal,
                foregroundColor: Colors.white,
                onPressed: () {
                  c.setPlaybackIndex(null);
                  _moveTo(livePoint, zoom: 15.2);
                },
                child: const Icon(Icons.my_location_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSidebar({
    required BuildContext context,
    required ViewerController c,
    required DeviceStatus? status,
    required ConnectionBadgeType badgeType,
    required List<LocationRecord> chrono,
    required bool isDark,
  }) {
    final bg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    return Container(
      color: bg,
      child: Column(
        children: [
          // Device Selector Cards
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'FAMILY CIRCLE (${c.devices.length})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ViewerSettingsScreen(
                              controller: c,
                              onSwitchRole: widget.onSwitchRole,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add / Pair'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 70,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: c.devices.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final d = c.devices[i];
                      final selected = d.deviceId == c.activeDevice?.deviceId;
                      return _DeviceChipCard(
                        profile: d,
                        initials: _initials(d.displayName),
                        selected: selected,
                        isDark: isDark,
                        status: selected ? status : null,
                        onTap: () {
                          _playbackTimer?.cancel();
                          setState(() => _isPlayingRoute = false);
                          c.selectDevice(d);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Segmented Tab Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _TabPill(
                    label: 'Overview',
                    icon: Icons.dashboard_rounded,
                    active: _selectedTab == 0,
                    onTap: () => setState(() => _selectedTab = 0),
                  ),
                  _TabPill(
                    label: 'Timeline',
                    icon: Icons.route_rounded,
                    active: _selectedTab == 1,
                    onTap: () => setState(() => _selectedTab = 1),
                  ),
                  _TabPill(
                    label: 'Alerts & SMS',
                    icon: Icons.forum_rounded,
                    active: _selectedTab == 2,
                    onTap: () => setState(() => _selectedTab = 2),
                  ),
                ],
              ),
            ),
          ),

          // Tab Body
          Expanded(
            child: switch (_selectedTab) {
              1 => _buildTimelineTab(context, c, isDark),
              2 => _buildAlertsAndSmsTab(context, c, isDark),
              _ => _buildOverviewTab(
                  context,
                  c,
                  status,
                  badgeType,
                  chrono,
                  isDark,
                ),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(
    BuildContext context,
    ViewerController c,
    DeviceStatus? status,
    ConnectionBadgeType badgeType,
    List<LocationRecord> chrono,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final playbackIdx = c.playbackIndex ?? (chrono.isNotEmpty ? chrono.length - 1 : 0);
    final playbackPt = c.activePlaybackPoint;
    final e2eeOn = c.settings?.e2eeEnabled ?? false;
    final signedOn = c.settings?.strictCryptoSms ?? false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
      children: [
        // Live Status Summary Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusBadge(type: badgeType),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status != null
                          ? 'Updated ${TimeFormatter.relative(status.lastUpdated)}'
                          : 'Waiting for first fix',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  BatteryIndicator(level: status?.batteryLevel ?? -1, compact: true),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MiniKpi(
                      label: 'Speed',
                      value: status != null
                          ? '${(status.speed * 3.6).toStringAsFixed(1)} km/h'
                          : '--',
                      icon: Icons.speed_rounded,
                      color: AppTheme.sky,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniKpi(
                      label: 'Accuracy',
                      value: status != null
                          ? '±${status.accuracy.toStringAsFixed(0)} m'
                          : '--',
                      icon: Icons.gps_fixed_rounded,
                      color: AppTheme.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _MiniKpi(
                      label: 'Route Distance',
                      value: '${c.totalRouteDistanceKm.toStringAsFixed(2)} km',
                      icon: Icons.straighten_rounded,
                      color: AppTheme.amber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniKpi(
                      label: 'Avg Speed',
                      value: '${c.averageSpeedKmh.toStringAsFixed(1)} km/h',
                      icon: Icons.timeline_rounded,
                      color: const Color(0xFF6366F1),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Route Playback Scrubber
        if (chrono.length >= 2) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.play_circle_outline_rounded,
                        size: 18, color: AppTheme.teal),
                    const SizedBox(width: 6),
                    const Text(
                      'Route Playback',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      playbackPt != null
                          ? TimeFormatter.shortTime(playbackPt.timestamp)
                          : 'Live',
                      style: const TextStyle(
                        color: AppTheme.teal,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppTheme.teal,
                    thumbColor: AppTheme.teal,
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Slider(
                    min: 0,
                    max: (chrono.length - 1).toDouble(),
                    divisions: chrono.length - 1,
                    value: playbackIdx.clamp(0, chrono.length - 1).toDouble(),
                    onChanged: (v) {
                      final idx = v.round();
                      c.setPlaybackIndex(idx);
                      _moveTo(
                        LatLng(chrono[idx].latitude, chrono[idx].longitude),
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(40),
                        ),
                        onPressed: _togglePlayback,
                        icon: Icon(
                          _isPlayingRoute
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          _isPlayingRoute ? 'Pause Replay' : 'Replay Route',
                        ),
                      ),
                    ),
                    if (c.playbackIndex != null) ...[
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: 'Back to Live',
                        onPressed: () {
                          _playbackTimer?.cancel();
                          setState(() => _isPlayingRoute = false);
                          c.setPlaybackIndex(null);
                          if (status != null) {
                            _moveTo(LatLng(status.latitude, status.longitude));
                          }
                        },
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Primary Actions
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: AppTheme.sky),
          onPressed: c.isSendingSms ? null : c.requestOfflineSmsLocation,
          icon: c.isSendingSms
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.sms_rounded),
          label: const Text(
            kIsWeb
                ? 'Generate Offline SMS Command'
                : 'Request Offline Location (SMS)',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _selectedTab = 2),
                icon: const Icon(Icons.campaign_rounded, size: 18),
                label: const Text('Send Alert'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: chrono.isEmpty
                    ? null
                    : () => _copyText(c.exportHistoryCsv(), 'Route CSV'),
                icon: const Icon(Icons.download_rounded, size: 18),
                label: const Text('Copy CSV'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Security Posture Badges
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _SecurityChip(
              icon: Icons.lock_rounded,
              label: e2eeOn ? 'AES-256-GCM E2EE On' : 'E2EE Optional',
              active: e2eeOn,
            ),
            _SecurityChip(
              icon: Icons.verified_user_rounded,
              label: signedOn ? 'HMAC+TOTP SMS On' : 'Legacy SMS',
              active: signedOn,
            ),
            _SecurityChip(
              icon: Icons.cloud_done_rounded,
              label: c.isDemoActive ? 'Demo Mode' : (c.isFirebaseReady ? 'Cloud Ready' : 'Local Mode'),
              active: c.isFirebaseReady && !c.isDemoActive,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTimelineTab(
    BuildContext context,
    ViewerController c,
    bool isDark,
  ) {
    final items = c.filteredHistory;
    final chrono = c.chronologicalHistory;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in const [
                        ('all', 'All'),
                        ('gps', 'GPS'),
                        ('sms', 'SMS'),
                        ('sos', 'SOS'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(f.$2),
                            selected: c.historyFilter == f.$1,
                            onSelected: (_) => c.setHistoryFilter(f.$1),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Copy Route as CSV',
                icon: const Icon(Icons.download_rounded, size: 20),
                onPressed: chrono.isEmpty
                    ? null
                    : () => _copyText(c.exportHistoryCsv(), 'Route CSV'),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No points for this filter yet. Click Demo in the top bar or wait for incoming fixes.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final p = items[i];
                    final chronoIdx = chrono.indexWhere(
                      (e) =>
                          e.timestamp == p.timestamp &&
                          e.latitude == p.latitude &&
                          e.longitude == p.longitude,
                    );
                    final isSelected = chronoIdx >= 0 && c.playbackIndex == chronoIdx;
                    final color = switch (p.source) {
                      'sos' => AppTheme.danger,
                      'sms' => AppTheme.sky,
                      _ => AppTheme.teal,
                    };

                    return Material(
                      color: isSelected
                          ? color.withValues(alpha: 0.14)
                          : (isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF8FAFC)),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          if (chronoIdx >= 0) c.setPlaybackIndex(chronoIdx);
                          _moveTo(LatLng(p.latitude, p.longitude), zoom: 16.0);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: color.withValues(alpha: 0.16),
                                child: Icon(
                                  p.source == 'sms'
                                      ? Icons.sms_rounded
                                      : p.source == 'sos'
                                          ? Icons.sos_rounded
                                          : Icons.location_on_rounded,
                                  color: color,
                                  size: 16,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '${TimeFormatter.clock(p.timestamp)} • ${(p.speed * 3.6).toStringAsFixed(1)} km/h • ±${p.accuracy.toStringAsFixed(0)}m',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              BatteryIndicator(level: p.batteryLevel, compact: true),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAlertsAndSmsTab(
    BuildContext context,
    ViewerController c,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final cardBorder =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
      children: [
        // Quick Emergency Message Composer
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Send Family Alert',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _quickTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _quickBodyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Message',
                  hintText: 'Please call home when you reach safely.',
                  isDense: true,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Urgent Alert'),
                value: _isUrgentAlert,
                onChanged: (v) => setState(() => _isUrgentAlert = v),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _isUrgentAlert ? AppTheme.danger : AppTheme.navy,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () async {
                  if (_quickBodyCtrl.text.trim().isEmpty) return;
                  final ok = await c.sendEmergencyMessage(
                    title: _quickTitleCtrl.text,
                    body: _quickBodyCtrl.text,
                    isUrgent: _isUrgentAlert,
                  );
                  if (ok && mounted) _quickBodyCtrl.clear();
                },
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text('Send Alert'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Inline Offline SMS Reply Importer
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Offline SMS Helper',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                'Copy a signed SMS command or paste any received LOC: reply to plot it instantly.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: c.requestOfflineSmsLocation,
                icon: const Icon(Icons.key_rounded, size: 18),
                label: const Text('Copy Signed SMS Command'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _quickSmsPasteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Paste LOC:... SMS Reply',
                  hintText: 'LOC:31.520400,74.358700,82%,2026-12-23T11:00:00Z',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                ),
                onPressed: () {
                  if (c.importSmsReplyText(_quickSmsPasteCtrl.text)) {
                    _quickSmsPasteCtrl.clear();
                    setState(() => _selectedTab = 0);
                  }
                },
                icon: const Icon(Icons.pin_drop_rounded, size: 18),
                label: const Text('Plot SMS Coordinates'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Message Feed
        const Text(
          'Recent Activity & Messages',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (c.messages.isEmpty)
          Text(
            'No messages yet.',
            style: theme.textTheme.bodySmall,
          )
        else
          for (final m in c.messages)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: m.isUrgent
                      ? AppTheme.danger.withValues(alpha: 0.08)
                      : cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: m.isUrgent
                        ? AppTheme.danger.withValues(alpha: 0.35)
                        : cardBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          m.senderRole == 'parent'
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded,
                          size: 14,
                          color: m.isUrgent ? AppTheme.danger : AppTheme.teal,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            m.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          TimeFormatter.relative(m.timestamp),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(m.body, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _TopCommandBar extends StatelessWidget {
  const _TopCommandBar({
    required this.isDark,
    required this.isDemo,
    required this.isFirebaseReady,
    required this.onDemoTap,
    required this.onToggleTheme,
    required this.onHistoryTap,
    required this.onSettingsTap,
  });

  final bool isDark;
  final bool isDemo;
  final bool isFirebaseReady;
  final VoidCallback onDemoTap;
  final VoidCallback onToggleTheme;
  final VoidCallback onHistoryTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final border = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);

    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          const GuardianBrandMark(size: 34),
          const SizedBox(width: 10),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GuardianTrack',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: isDark ? Colors.white : AppTheme.navy,
                ),
              ),
              Text(
                kIsWeb ? 'Family Command Web Viewer' : 'Parent / Viewer Mode',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const Spacer(),
          if (MediaQuery.sizeOf(context).width >= 600) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: (isDemo
                        ? AppTheme.amber
                        : isFirebaseReady
                            ? AppTheme.success
                            : AppTheme.sky)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isDemo
                    ? 'Demo Fleet'
                    : (isFirebaseReady ? 'Cloud Connected' : 'Local Preview'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDemo
                      ? AppTheme.amber
                      : isFirebaseReady
                          ? AppTheme.success
                          : AppTheme.sky,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          TextButton.icon(
            onPressed: onDemoTap,
            icon: const Icon(Icons.explore_rounded, size: 18),
            label: const Text('Demo'),
          ),
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: onToggleTheme,
          ),
          IconButton(
            tooltip: 'Full History Log',
            icon: const Icon(Icons.history_rounded),
            onPressed: onHistoryTap,
          ),
          IconButton(
            tooltip: 'Pairing & Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onSettingsTap,
          ),
        ],
      ),
    );
  }
}

class _DeviceChipCard extends StatelessWidget {
  const _DeviceChipCard({
    required this.profile,
    required this.initials,
    required this.selected,
    required this.isDark,
    required this.status,
    required this.onTap,
  });

  final TrackedDeviceProfile profile;
  final String initials;
  final bool selected;
  final bool isDark;
  final DeviceStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBorder = selected ? AppTheme.teal : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));
    final bg = selected
        ? AppTheme.teal.withValues(alpha: isDark ? 0.18 : 0.1)
        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC));

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        width: 176,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: activeBorder, width: selected ? 1.6 : 1),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: selected ? AppTheme.teal : AppTheme.navy,
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    status != null
                        ? '${status!.batteryLevel >= 0 ? '${status!.batteryLevel}% • ' : ''}${status!.isRecentlyActive ? 'Online' : status!.source.toUpperCase()}'
                        : 'Tap to inspect',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: active ? AppTheme.teal : Colors.blueGrey,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? (isDark ? Colors.white : AppTheme.navy)
                        : Colors.blueGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SecurityChip extends StatelessWidget {
  const _SecurityChip({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppTheme.teal : Colors.blueGrey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingHudCard extends StatelessWidget {
  const _FloatingHudCard({
    required this.status,
    required this.playbackPoint,
    required this.badgeType,
    required this.isDark,
    required this.onCopyCoords,
  });

  final DeviceStatus status;
  final LocationRecord? playbackPoint;
  final ConnectionBadgeType badgeType;
  final bool isDark;
  final VoidCallback onCopyCoords;

  @override
  Widget build(BuildContext context) {
    final lat = playbackPoint?.latitude ?? status.latitude;
    final lng = playbackPoint?.longitude ?? status.longitude;
    final speed = (playbackPoint?.speed ?? status.speed) * 3.6;
    final ts = playbackPoint?.timestamp ?? status.lastUpdated;

    return Material(
      color: (isDark ? const Color(0xFF0F172A) : Colors.white)
          .withValues(alpha: 0.92),
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      status.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      type: playbackPoint != null
                          ? ConnectionBadgeType.sms
                          : badgeType,
                      labelOverride:
                          playbackPoint != null ? 'Replay' : null,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}  •  ${speed.toStringAsFixed(1)} km/h  •  ${TimeFormatter.clock(ts)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFF475569),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            IconButton(
              tooltip: 'Copy Coordinates',
              icon: const Icon(Icons.copy_rounded, size: 17),
              onPressed: onCopyCoords,
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingEmptyBanner extends StatelessWidget {
  const _FloatingEmptyBanner({
    required this.isFirebaseReady,
    required this.onLoadDemo,
    required this.isDark,
  });

  final bool isFirebaseReady;
  final VoidCallback onLoadDemo;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: (isDark ? const Color(0xFF0F172A) : Colors.white)
          .withValues(alpha: 0.94),
      elevation: 4,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.radar_rounded, color: AppTheme.teal, size: 22),
            Text(
              isFirebaseReady
                  ? 'Ready for live updates. Pair a device, paste an SMS reply, or explore the 2-device demo.'
                  : 'Connect Firestore or preview the interactive 2-device demo fleet.',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: onLoadDemo,
              icon: const Icon(Icons.play_arrow_rounded, size: 18),
              label: const Text('Load Demo Fleet'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapIconButton extends StatelessWidget {
  const _MapIconButton({
    required this.icon,
    required this.isDark,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final bool isDark;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: (isDark ? const Color(0xFF0F172A) : Colors.white)
          .withValues(alpha: 0.94),
      elevation: 3,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            size: 20,
            color: isDark ? Colors.white : AppTheme.navy,
          ),
        ),
      ),
    );
    if (tooltip != null) return Tooltip(message: tooltip!, child: child);
    return child;
  }
}
