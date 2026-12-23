import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/time_formatter.dart';
import '../../widgets/battery_indicator.dart';
import '../../widgets/emergency_alert_dialog.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/status_badge.dart';
import 'audit_log_screen.dart';
import 'qr_pairing_screen.dart';
import 'safe_zones_screen.dart';
import 'tracker_settings_screen.dart';
import 'vivo_setup_screen.dart';

class TrackerHomeScreen extends StatefulWidget {
  const TrackerHomeScreen({
    super.key,
    required this.controller,
    required this.onSwitchRole,
  });

  final TrackerController controller;
  final VoidCallback onSwitchRole;

  @override
  State<TrackerHomeScreen> createState() => _TrackerHomeScreenState();
}

class _TrackerHomeScreenState extends State<TrackerHomeScreen> {
  String? _shownAlertId;

  void _maybeShowPendingAlert() {
    final alert = widget.controller.pendingAlert;
    if (alert == null || alert.id == _shownAlertId || !mounted) return;
    _shownAlertId = alert.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => EmergencyAlertDialog(
          message: alert,
          onAcknowledge: () async {
            Navigator.of(ctx).pop();
            await widget.controller.acknowledgeMessage(alert);
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        _maybeShowPendingAlert();

        final statusMsg = c.statusMessage;
        if (statusMsg != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(statusMsg)),
            );
            c.clearStatusMessage();
          });
        }

        final settings = c.settings;
        final last = c.lastRecord;
        final activeColor = c.isTrackingActive ? p.accent : p.offline;

        return Scaffold(
          appBar: AppBar(
            title: const Text('GuardianTrack'),
            actions: [
              IconButton(
                tooltip: 'Vivo setup checklist',
                icon: const Icon(Icons.checklist_rounded),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => VivoSetupScreen(controller: c),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TrackerSettingsScreen(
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
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: c.refreshSystemStatus,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      // Flat Instrument Status Panel (4px semantic left stripe, zero gradient)
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: AppRadii.mdAll,
                          border: Border.all(color: p.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(width: 4, color: activeColor),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(AppSpacing.lg),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              StatusBadge(
                                                type: c.isOnline
                                                    ? ConnectionBadgeType.online
                                                    : ConnectionBadgeType
                                                        .offline,
                                              ),
                                              const Spacer(),
                                              BatteryIndicator(
                                                level: c.batteryLevel,
                                                compact: true,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Text(
                                            c.isTrackingActive
                                                ? 'Location sharing active'
                                                : 'Location sharing paused',
                                            style:
                                                theme.textTheme.headlineSmall,
                                          ),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            settings?.parentPhone.isNotEmpty ==
                                                    true
                                                ? 'Authorized guardian ${settings!.parentPhone}. Visible notification stays on while active.'
                                                : 'Set an authorized guardian phone in Settings. Visible notification stays on while active.',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          const SizedBox(height: AppSpacing.lg),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: FilledButton.icon(
                                                  style: c.isTrackingActive
                                                      ? FilledButton.styleFrom(
                                                          backgroundColor: p.ink,
                                                          foregroundColor:
                                                              p.surface,
                                                        )
                                                      : null,
                                                  onPressed: c.isBusy
                                                      ? null
                                                      : () => c.toggleTracking(
                                                          !c.isTrackingActive),
                                                  icon: Icon(
                                                    c.isTrackingActive
                                                        ? Icons.pause_rounded
                                                        : Icons
                                                            .play_arrow_rounded,
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    c.isTrackingActive
                                                        ? 'Pause sharing'
                                                        : 'Start sharing',
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(
                                                  width: AppSpacing.sm),
                                              OutlinedButton(
                                                style: OutlinedButton.styleFrom(
                                                  minimumSize:
                                                      const Size(44, 44),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 14,
                                                  ),
                                                ),
                                                onPressed: c.isBusy
                                                    ? null
                                                    : () => c.syncNow(),
                                                child: const Text('Sync now'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Divider(height: 1, color: p.border),
                            // Inline 4-cell hairline telemetry ledger
                            IntrinsicHeight(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: MetricTile(
                                      icon: Icons.schedule_outlined,
                                      label: 'Last fix',
                                      value: TimeFormatter.relative(
                                          last?.timestamp),
                                    ),
                                  ),
                                  VerticalDivider(width: 1, color: p.border),
                                  Expanded(
                                    child: MetricTile(
                                      icon: Icons.cloud_upload_outlined,
                                      label: 'Queue',
                                      value: '${c.offlineQueueCount}',
                                      accentColor: c.offlineQueueCount > 0
                                          ? p.offline
                                          : p.online,
                                    ),
                                  ),
                                  VerticalDivider(width: 1, color: p.border),
                                  Expanded(
                                    child: MetricTile(
                                      icon: Icons.gps_fixed_rounded,
                                      label: 'Accuracy',
                                      value: last != null
                                          ? '${last.accuracy.toStringAsFixed(0)} m'
                                          : '--',
                                    ),
                                  ),
                                  VerticalDivider(width: 1, color: p.border),
                                  const Expanded(
                                    child: MetricTile(
                                      icon: Icons.auto_delete_outlined,
                                      label: 'Retention',
                                      value: '7 d',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Safety actions row
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: p.danger,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: c.isBusy
                                  ? null
                                  : () => c.sendSosCheckIn(isSos: true),
                              icon: const Icon(Icons.sos_rounded, size: 18),
                              label: const Text('Send SOS alert'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: c.isBusy
                                  ? null
                                  : () => c.sendSosCheckIn(isSos: false),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Send check-in'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Controls & Tools section (single hairline-divided panel)
                      Text('Device setup and tools',
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: AppRadii.mdAll,
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.qr_code_2_rounded,
                                  size: 20),
                              title: Text(
                                settings?.deviceId ?? '--',
                                style: AppTypography.numeric(
                                  theme.textTheme.titleSmall ??
                                      const TextStyle(),
                                ),
                              ),
                              subtitle: Text(
                                'Keyword ${settings?.triggerKeyword ?? '#LOC#'}, ${c.isFirebaseReady ? 'cloud ready' : 'local/SMS mode'}',
                              ),
                              trailing: IconButton(
                                tooltip: 'Copy device ID',
                                icon: const Icon(Icons.copy_rounded, size: 18),
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                        text: settings?.deviceId ?? ''),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Device ID copied'),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Divider(height: 1, color: p.border),
                            ListTile(
                              leading: Icon(
                                Icons.battery_saver_outlined,
                                size: 20,
                                color: c.isIgnoringBatteryOpt
                                    ? p.online
                                    : p.offline,
                              ),
                              title: const Text('Vivo / Funtouch OS checklist'),
                              subtitle: Text(
                                c.isIgnoringBatteryOpt
                                    ? 'Battery exemption active. Review Autostart and tray lock.'
                                    : 'Configure battery, Autostart, and restricted settings.',
                              ),
                              trailing:
                                  const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      VivoSetupScreen(controller: c),
                                ),
                              ),
                            ),
                            Divider(height: 1, color: p.border),
                            ListTile(
                              leading:
                                  const Icon(Icons.qr_code_rounded, size: 20),
                              title: const Text('Pair guardian with QR'),
                              subtitle: const Text(
                                'Share pairing code and 256-bit key for E2EE and signed SMS.',
                              ),
                              trailing:
                                  const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      QrPairingScreen(controller: c),
                                ),
                              ),
                            ),
                            Divider(height: 1, color: p.border),
                            ListTile(
                              leading:
                                  const Icon(Icons.fence_outlined, size: 20),
                              title: Text(
                                  'Safe zones (${c.safeZones.length})'),
                              subtitle: const Text(
                                'Local geofences evaluated privately on this phone.',
                              ),
                              trailing:
                                  const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      SafeZonesScreen(controller: c),
                                ),
                              ),
                            ),
                            Divider(height: 1, color: p.border),
                            ListTile(
                              leading: const Icon(
                                Icons.fact_check_outlined,
                                size: 20,
                              ),
                              title: const Text('Access audit log'),
                              subtitle: Text(
                                '${c.auditLogs.length} recorded SMS, safe-zone, and security events.',
                              ),
                              trailing:
                                  const Icon(Icons.chevron_right_rounded),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      AuditLogScreen(controller: c),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Guardian Messages
                      Text('Messages from guardian',
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: AppRadii.mdAll,
                          border: Border.all(color: p.border),
                        ),
                        child: c.messages.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Text(
                                  c.isFirebaseReady
                                      ? 'No messages yet. Alerts sent by your guardian will appear here.'
                                      : 'Configure Firebase to receive live cloud messages. SMS alerts already work.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              )
                            : Column(
                                children: [
                                  for (var i = 0;
                                      i < c.messages.take(10).length;
                                      i++) ...[
                                    if (i > 0)
                                      Divider(height: 1, color: p.border),
                                    ListTile(
                                      leading: Icon(
                                        c.messages[i].isUrgent
                                            ? Icons.priority_high_rounded
                                            : Icons.message_outlined,
                                        color: c.messages[i].isUrgent
                                            ? p.danger
                                            : p.sms,
                                        size: 20,
                                      ),
                                      title: Text(c.messages[i].title),
                                      subtitle: Text(
                                        '${c.messages[i].body}\n${TimeFormatter.relative(c.messages[i].timestamp)}',
                                      ),
                                      isThreeLine: true,
                                      trailing:
                                          c.messages[i].senderRole ==
                                                      'parent' &&
                                                  !c.messages[i].acknowledged
                                              ? TextButton(
                                                  onPressed: () =>
                                                      c.acknowledgeMessage(
                                                          c.messages[i]),
                                                  child:
                                                      const Text('Mark read'),
                                                )
                                              : Icon(
                                                  Icons.done_all_rounded,
                                                  color: p.online,
                                                  size: 18,
                                                ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
