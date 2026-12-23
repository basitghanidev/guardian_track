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
      TextEditingController(text: 'Important message');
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
    } catch (_) {}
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
      SnackBar(content: Text('$label copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeLayer = _userPickedLayer
        ? _mapLayer
        : (isDark ? MapLayerStyle.dark : MapLayerStyle.standard);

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
                backgroundColor: c.isFeedbackSuccess ? null : p.danger,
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
            preferredSize: const Size.fromHeight(56),
            child: _TopCommandBar(
              isDark: isDark,
              isDemo: c.isDemoActive,
              isFirebaseReady: c.isFirebaseReady,
              onDemoTap: c.loadDemoLocation,
              onToggleTheme: () => widget.onToggleTheme?.call(),
              onHistoryTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => HistoryTimelineScreen(
                    deviceName: c.activeDevice?.displayName ?? 'Family device',
                    history: c.history,
                  ),
                ),
              ),
              onSettingsTap: () => Navigator.push(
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
              ),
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
              );

              final sidebarContent = _buildSidebar(
                context: context,
                c: c,
                status: status,
                badgeType: badgeType,
                chrono: chrono,
              );

              if (isDesktop) {
                return Row(
                  children: [
                    SizedBox(width: 368, child: sidebarContent),
                    VerticalDivider(width: 1, color: p.border),
                    Expanded(child: mapCanvas),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(flex: 5, child: mapCanvas),
                  Divider(height: 1, color: p.border),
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
  }) {
    final p = context.palette;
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
              tileBuilder: activeLayer.applyDarkFilter
                  ? (context, tileWidget, tile) => ColorFiltered(
                        colorFilter: MapLayerStyle.darkTileFilter,
                        child: tileWidget,
                      )
                  : null,
            ),
            if (routePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    strokeWidth: 3.5,
                    color: p.accent,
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
                    color: (status.source == 'sms' ? p.sms : p.accent)
                        .withValues(alpha: 0.12),
                    borderColor: status.source == 'sms' ? p.sms : p.accent,
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            if (routePoints.length >= 2)
              MarkerLayer(
                markers: [
                  Marker(
                    point: routePoints.first,
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.ink,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        size: 11,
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
                    width: 68,
                    height: 68,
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
                    width: 30,
                    height: 30,
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.offline,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),

        // Solid opaque HUD strip (top-left) — zero glassmorphism
        Positioned(
          top: AppSpacing.md,
          left: AppSpacing.md,
          right: 68,
          child: status == null
              ? _EmptyMapStrip(
                  isFirebaseReady: c.isFirebaseReady,
                  onLoadDemo: c.loadDemoLocation,
                )
              : Align(
                  alignment: Alignment.topLeft,
                  child: _HudStrip(
                    status: status,
                    playbackPoint: playbackPoint,
                    badgeType: badgeType,
                    onCopyCoords: () => _copyText(
                      '${activePoint.latitude.toStringAsFixed(6)}, ${activePoint.longitude.toStringAsFixed(6)}',
                      'Coordinates',
                    ),
                  ),
                ),
        ),

        // Map layer switcher (top-right)
        Positioned(
          top: AppSpacing.md,
          right: AppSpacing.md,
          child: PopupMenuButton<MapLayerStyle>(
            tooltip: 'Map layer',
            onSelected: (style) => setState(() {
              _mapLayer = style;
              _userPickedLayer = true;
            }),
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
                          size: 17,
                          color: activeLayer == style ? p.accent : p.inkMuted,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(style.label),
                      ],
                    ),
                  ),
                )
                .toList(),
            child: const _MapControlButton(icon: Icons.layers_outlined),
          ),
        ),

        // Bottom-right compact control stack
        Positioned(
          right: AppSpacing.md,
          bottom: AppSpacing.lg,
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: AppRadii.smAll,
              border: Border.all(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MapStackAction(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom in',
                  onTap: () => _zoomBy(1.0),
                ),
                Divider(height: 1, color: p.border),
                _MapStackAction(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom out',
                  onTap: () => _zoomBy(-1.0),
                ),
                if (routePoints.length >= 2) ...[
                  Divider(height: 1, color: p.border),
                  _MapStackAction(
                    icon: Icons.fit_screen_outlined,
                    tooltip: 'Fit route',
                    onTap: () => _fitRouteBounds(routePoints),
                  ),
                ],
                if (status != null) ...[
                  Divider(height: 1, color: p.border),
                  _MapStackAction(
                    icon: Icons.open_in_new_rounded,
                    tooltip: 'Open in external maps',
                    onTap: () => _openInExternalMaps(
                      activePoint.latitude,
                      activePoint.longitude,
                    ),
                  ),
                ],
                Divider(height: 1, color: p.border),
                _MapStackAction(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Center on live pin',
                  iconColor: p.accent,
                  onTap: () {
                    c.setPlaybackIndex(null);
                    _moveTo(livePoint, zoom: 15.2);
                  },
                ),
              ],
            ),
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
  }) {
    final p = context.palette;
    final theme = Theme.of(context);

    return Container(
      color: p.surface,
      child: Column(
        children: [
          // Family devices hairline list
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Text(
                  'Family devices (${c.devices.length})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: p.inkSecondary,
                  ),
                ),
                const Spacer(),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ViewerSettingsScreen(
                        controller: c,
                        onSwitchRole: widget.onSwitchRole,
                      ),
                    ),
                  ),
                  child: const Text('Add or pair'),
                ),
              ],
            ),
          ),
          Column(
            children: [
              for (var i = 0; i < c.devices.length; i++) ...[
                if (i > 0) Divider(height: 1, color: p.border),
                _DeviceRow(
                  profile: c.devices[i],
                  initials: _initials(c.devices[i].displayName),
                  selected: c.devices[i].deviceId == c.activeDevice?.deviceId,
                  status: c.devices[i].deviceId == c.activeDevice?.deviceId
                      ? status
                      : null,
                  onTap: () {
                    _playbackTimer?.cancel();
                    setState(() => _isPlayingRoute = false);
                    c.selectDevice(c.devices[i]);
                  },
                ),
              ],
            ],
          ),
          Divider(height: 1, color: p.border),

          // Underline navigation tabs (clean, editorial)
          Row(
            children: [
              _UnderlineTab(
                label: 'Overview',
                active: _selectedTab == 0,
                onTap: () => setState(() => _selectedTab = 0),
              ),
              _UnderlineTab(
                label: 'Timeline',
                active: _selectedTab == 1,
                onTap: () => setState(() => _selectedTab = 1),
              ),
              _UnderlineTab(
                label: 'Alerts and SMS',
                active: _selectedTab == 2,
                onTap: () => setState(() => _selectedTab = 2),
              ),
            ],
          ),
          Divider(height: 1, color: p.border),

          // Tab Content
          Expanded(
            child: switch (_selectedTab) {
              1 => _buildTimelineTab(context, c),
              2 => _buildAlertsAndSmsTab(context, c),
              _ => _buildOverviewTab(context, c, status, badgeType, chrono),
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
  ) {
    final p = context.palette;
    final theme = Theme.of(context);
    final playbackIdx =
        c.playbackIndex ?? (chrono.isNotEmpty ? chrono.length - 1 : 0);
    final playbackPt = c.activePlaybackPoint;
    final e2eeOn = c.settings?.e2eeEnabled ?? false;
    final signedOn = c.settings?.strictCryptoSms ?? false;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // Active status lead row
        Row(
          children: [
            StatusBadge(type: badgeType),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                status != null
                    ? TimeFormatter.relative(status.lastUpdated)
                    : 'No fix yet',
                style: AppTypography.numeric(
                  theme.textTheme.bodySmall ?? const TextStyle(),
                ),
              ),
            ),
            BatteryIndicator(level: status?.batteryLevel ?? -1, compact: true),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Crisp 2x2 hairline telemetry ledger
        Container(
          decoration: BoxDecoration(
            color: p.canvas,
            borderRadius: AppRadii.smAll,
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _LedgerCell(
                        label: 'Speed',
                        value: status != null
                            ? '${(status.speed * 3.6).toStringAsFixed(1)} km/h'
                            : '--',
                      ),
                    ),
                    VerticalDivider(width: 1, color: p.border),
                    Expanded(
                      child: _LedgerCell(
                        label: 'Accuracy',
                        value: status != null
                            ? '±${status.accuracy.toStringAsFixed(0)} m'
                            : '--',
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _LedgerCell(
                        label: 'Route distance',
                        value: '${c.totalRouteDistanceKm.toStringAsFixed(2)} km',
                      ),
                    ),
                    VerticalDivider(width: 1, color: p.border),
                    Expanded(
                      child: _LedgerCell(
                        label: 'Average speed',
                        value: '${c.averageSpeedKmh.toStringAsFixed(1)} km/h',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Route playback scrubber
        if (chrono.length >= 2) ...[
          Row(
            children: [
              Text('Route playback', style: theme.textTheme.titleSmall),
              const Spacer(),
              Text(
                playbackPt != null
                    ? TimeFormatter.shortTime(playbackPt.timestamp)
                    : 'Live',
                style: AppTypography.numeric(
                  TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: p.accent,
              inactiveTrackColor: p.border,
              thumbColor: p.accent,
              trackHeight: 3,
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
                _moveTo(LatLng(chrono[idx].latitude, chrono[idx].longitude));
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _togglePlayback,
                  icon: Icon(
                    _isPlayingRoute
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _isPlayingRoute ? 'Pause replay' : 'Replay route',
                  ),
                ),
              ),
              if (c.playbackIndex != null) ...[
                const SizedBox(width: AppSpacing.sm),
                IconButton.outlined(
                  tooltip: 'Jump to live pin',
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.smAll,
                    ),
                    side: BorderSide(color: p.borderStrong),
                  ),
                  onPressed: () {
                    _playbackTimer?.cancel();
                    setState(() => _isPlayingRoute = false);
                    c.setPlaybackIndex(null);
                    if (status != null) {
                      _moveTo(LatLng(status.latitude, status.longitude));
                    }
                  },
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Divider(height: 1, color: p.border),
          const SizedBox(height: AppSpacing.lg),
        ],

        // Primary actions
        FilledButton.icon(
          onPressed: c.isSendingSms ? null : c.requestOfflineSmsLocation,
          icon: c.isSendingSms
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.onAccent,
                  ),
                )
              : const Icon(Icons.sms_outlined, size: 18),
          label: const Text(
            kIsWeb
                ? 'Generate offline SMS command'
                : 'Request offline location (SMS)',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _selectedTab = 2),
                child: const Text('Send alert'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: OutlinedButton(
                onPressed: chrono.isEmpty
                    ? null
                    : () => _copyText(c.exportHistoryCsv(), 'Route CSV'),
                child: const Text('Copy CSV'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Quiet security posture line
        Text(
          'Security: ${e2eeOn ? 'AES-256-GCM E2EE on' : 'E2EE off'}, ${signedOn ? 'HMAC+TOTP SMS on' : 'legacy SMS keyword'}, ${c.isDemoActive ? 'demo data' : (c.isFirebaseReady ? 'cloud connected' : 'local mode')}.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildTimelineTab(BuildContext context, ViewerController c) {
    final p = context.palette;
    final theme = Theme.of(context);
    final items = c.filteredHistory;
    final chrono = c.chronologicalHistory;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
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
                tooltip: 'Copy route as CSV',
                icon: const Icon(Icons.download_outlined, size: 19),
                onPressed: chrono.isEmpty
                    ? null
                    : () => _copyText(c.exportHistoryCsv(), 'Route CSV'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.border),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.x2l),
                    child: Text(
                      'No points match this filter. Choose Demo in the top bar or wait for updates.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: p.border),
                  itemBuilder: (ctx, i) {
                    final pt = items[i];
                    final chronoIdx = chrono.indexWhere(
                      (e) =>
                          e.timestamp == pt.timestamp &&
                          e.latitude == pt.latitude &&
                          e.longitude == pt.longitude,
                    );
                    final isSelected =
                        chronoIdx >= 0 && c.playbackIndex == chronoIdx;
                    final color = switch (pt.source) {
                      'sos' => p.danger,
                      'sms' => p.sms,
                      _ => p.accent,
                    };

                    return InkWell(
                      onTap: () {
                        if (chronoIdx >= 0) c.setPlaybackIndex(chronoIdx);
                        _moveTo(LatLng(pt.latitude, pt.longitude), zoom: 16.0);
                      },
                      child: Container(
                        color: isSelected ? p.accentSoft : Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${pt.latitude.toStringAsFixed(5)}, ${pt.longitude.toStringAsFixed(5)}',
                                    style: AppTypography.numeric(
                                      theme.textTheme.titleSmall ??
                                          const TextStyle(),
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${TimeFormatter.clock(pt.timestamp)}, ${(pt.speed * 3.6).toStringAsFixed(1)} km/h, ±${pt.accuracy.toStringAsFixed(0)} m',
                                    style: AppTypography.numeric(
                                      theme.textTheme.bodySmall ??
                                          const TextStyle(),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            BatteryIndicator(
                              level: pt.batteryLevel,
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAlertsAndSmsTab(BuildContext context, ViewerController c) {
    final p = context.palette;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text('Send family alert', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _quickTitleCtrl,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _quickBodyCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Message',
            hintText: 'Please call home when you arrive.',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Mark as urgent alert'),
          value: _isUrgentAlert,
          onChanged: (v) => setState(() => _isUrgentAlert = v),
        ),
        FilledButton(
          style: _isUrgentAlert
              ? FilledButton.styleFrom(
                  backgroundColor: p.danger,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () async {
            if (_quickBodyCtrl.text.trim().isEmpty) return;
            final ok = await c.sendEmergencyMessage(
              title: _quickTitleCtrl.text,
              body: _quickBodyCtrl.text,
              isUrgent: _isUrgentAlert,
            );
            if (ok && mounted) _quickBodyCtrl.clear();
          },
          child: const Text('Send alert'),
        ),
        const SizedBox(height: AppSpacing.xl),
        Divider(height: 1, color: p.border),
        const SizedBox(height: AppSpacing.lg),
        Text('Offline SMS helper', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Generate a signed command or paste a received LOC: reply to plot coordinates immediately.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: c.requestOfflineSmsLocation,
          child: const Text('Copy signed SMS command'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _quickSmsPasteCtrl,
          decoration: const InputDecoration(
            labelText: 'Paste LOC:... SMS reply',
            hintText: 'LOC:31.520400,74.358700,82%,2026-12-23T11:00:00Z',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: () {
            if (c.importSmsReplyText(_quickSmsPasteCtrl.text)) {
              _quickSmsPasteCtrl.clear();
              setState(() => _selectedTab = 0);
            }
          },
          child: const Text('Plot SMS coordinates'),
        ),
        const SizedBox(height: AppSpacing.xl),
        Divider(height: 1, color: p.border),
        const SizedBox(height: AppSpacing.lg),
        Text('Activity and messages', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        if (c.messages.isEmpty)
          Text(
            'No messages yet.',
            style: theme.textTheme.bodySmall,
          )
        else
          for (var i = 0; i < c.messages.length; i++) ...[
            if (i > 0) Divider(height: 1, color: p.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.messages[i].title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: c.messages[i].isUrgent ? p.danger : p.ink,
                          ),
                        ),
                      ),
                      Text(
                        TimeFormatter.relative(c.messages[i].timestamp),
                        style: AppTypography.numeric(
                          theme.textTheme.labelSmall ?? const TextStyle(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(c.messages[i].body, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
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
    final p = context.palette;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          const GuardianBrandMark(size: 30),
          const SizedBox(width: 10),
          Text(
            'GuardianTrack',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: p.ink,
            ),
          ),
          if (MediaQuery.sizeOf(context).width >= 640) ...[
            const SizedBox(width: AppSpacing.md),
            StatusBadge(
              type: isDemo
                  ? ConnectionBadgeType.offline
                  : isFirebaseReady
                      ? ConnectionBadgeType.online
                      : ConnectionBadgeType.sms,
              labelOverride: isDemo
                  ? 'Demo fleet'
                  : (isFirebaseReady ? 'Cloud ready' : 'Local preview'),
            ),
          ],
          const Spacer(),
          TextButton(
            onPressed: onDemoTap,
            child: const Text('Demo'),
          ),
          IconButton(
            tooltip: isDark ? 'Light mode' : 'Dark mode',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
            ),
            onPressed: onToggleTheme,
          ),
          IconButton(
            tooltip: 'Full history',
            icon: const Icon(Icons.history_rounded, size: 20),
            onPressed: onHistoryTap,
          ),
          IconButton(
            tooltip: 'Pairing and settings',
            icon: const Icon(Icons.settings_outlined, size: 20),
            onPressed: onSettingsTap,
          ),
        ],
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.profile,
    required this.initials,
    required this.selected,
    required this.status,
    required this.onTap,
  });

  final TrackedDeviceProfile profile;
  final String initials;
  final bool selected;
  final DeviceStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return InkWell(
      onTap: onTap,
      hoverColor: p.sunken,
      child: Container(
        color: selected ? p.accentSoft : Colors.transparent,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 3,
                color: selected ? p.accent : Colors.transparent,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: selected ? p.accent : p.sunken,
                          borderRadius: BorderRadius.circular(AppRadii.sm),
                          border: Border.all(
                            color: selected ? p.accent : p.borderStrong,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: TextStyle(
                            color: selected ? p.onAccent : p.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                color: p.ink,
                              ),
                            ),
                            Text(
                              status != null
                                  ? '${status!.batteryLevel >= 0 ? '${status!.batteryLevel}%, ' : ''}${status!.isRecentlyActive ? 'online' : status!.source}'
                                  : 'Select to inspect',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.numeric(
                                TextStyle(fontSize: 11.5, color: p.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _UnderlineTab extends StatelessWidget {
  const _UnderlineTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        hoverColor: p.sunken,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? p.accent : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? p.ink : p.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgerCell extends StatelessWidget {
  const _LedgerCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: p.inkMuted),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: AppTypography.numeric(
              TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.ink,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudStrip extends StatelessWidget {
  const _HudStrip({
    required this.status,
    required this.playbackPoint,
    required this.badgeType,
    required this.onCopyCoords,
  });

  final DeviceStatus status;
  final LocationRecord? playbackPoint;
  final ConnectionBadgeType badgeType;
  final VoidCallback onCopyCoords;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lat = playbackPoint?.latitude ?? status.latitude;
    final lng = playbackPoint?.longitude ?? status.longitude;
    final speed = (playbackPoint?.speed ?? status.speed) * 3.6;
    final ts = playbackPoint?.timestamp ?? status.lastUpdated;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      status.displayName,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: p.ink,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge(
                      type: playbackPoint != null
                          ? ConnectionBadgeType.sms
                          : badgeType,
                      labelOverride: playbackPoint != null ? 'Replay' : null,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}  ${speed.toStringAsFixed(1)} km/h  ${TimeFormatter.clock(ts)}',
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.numeric(
                    TextStyle(fontSize: 11.5, color: p.inkSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: 'Copy coordinates',
            icon: const Icon(Icons.copy_rounded, size: 16),
            onPressed: onCopyCoords,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _EmptyMapStrip extends StatelessWidget {
  const _EmptyMapStrip({
    required this.isFirebaseReady,
    required this.onLoadDemo,
  });

  final bool isFirebaseReady;
  final VoidCallback onLoadDemo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: p.border),
      ),
      child: Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            isFirebaseReady
                ? 'Pair a device, paste an SMS reply, or preview the demo fleet.'
                : 'Preview the interactive 2-device demo fleet or connect Firestore.',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: p.ink,
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
            onPressed: onLoadDemo,
            child: const Text('Load demo fleet'),
          ),
        ],
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadii.smAll,
        border: Border.all(color: p.border),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 19, color: p.ink),
    );
  }
}

class _MapStackAction extends StatelessWidget {
  const _MapStackAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        hoverColor: p.sunken,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: 19, color: iconColor ?? p.ink),
        ),
      ),
    );
  }
}
