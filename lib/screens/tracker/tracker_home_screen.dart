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

        return Scaffold(
          appBar: AppBar(
            title: const Text('GuardianTrack • Tracker'),
            actions: [
              IconButton(
                tooltip: 'Vivo Setup Checklist',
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
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Primary Sharing Status Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: c.isTrackingActive
                                ? [AppTheme.navy, const Color(0xFF134E4A)]
                                : [AppTheme.navy, AppTheme.navyLight],
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  type: c.isOnline
                                      ? ConnectionBadgeType.online
                                      : ConnectionBadgeType.offline,
                                ),
                                const Spacer(),
                                BatteryIndicator(
                                  level: c.batteryLevel,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              c.isTrackingActive
                                  ? 'Location Sharing Active'
                                  : 'Location Sharing Paused',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Sharing transparently with your authorized guardian (${settings?.parentPhone.isNotEmpty == true ? settings!.parentPhone : 'not set'}). Visible notification stays active while running.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: c.isTrackingActive
                                          ? Colors.white.withValues(alpha: 0.16)
                                          : AppTheme.tealBright,
                                      foregroundColor: c.isTrackingActive
                                          ? Colors.white
                                          : AppTheme.navy,
                                    ),
                                    onPressed: c.isBusy
                                        ? null
                                        : () => c.toggleTracking(
                                            !c.isTrackingActive),
                                    icon: Icon(
                                      c.isTrackingActive
                                          ? Icons.pause_circle_outline_rounded
                                          : Icons.play_arrow_rounded,
                                    ),
                                    label: Text(
                                      c.isTrackingActive
                                          ? 'Pause Sharing'
                                          : 'Start Sharing',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton.filledTonal(
                                  tooltip: 'Sync Location Now',
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.14),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(50, 50),
                                  ),
                                  onPressed: c.isBusy ? null : () => c.syncNow(),
                                  icon: const Icon(Icons.my_location_rounded),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Pairing ID quick copy banner
                      Card(
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: AppTheme.sky.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.qr_code_2_rounded,
                              color: AppTheme.sky,
                            ),
                          ),
                          title: Text(
                            settings?.deviceId ?? '--',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            'SMS Keyword: ${settings?.triggerKeyword ?? '#LOC#'} • ${c.isFirebaseReady ? 'Cloud Connected' : 'Local / SMS Mode'}',
                            style: theme.textTheme.bodySmall,
                          ),
                          trailing: IconButton(
                            tooltip: 'Copy Device ID',
                            icon: const Icon(Icons.copy_rounded),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: settings?.deviceId ?? ''),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Device ID copied.'),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Telemetry grid
                      Row(
                        children: [
                          Expanded(
                            child: MetricTile(
                              icon: Icons.schedule_rounded,
                              label: 'Last Fix',
                              value: TimeFormatter.relative(last?.timestamp),
                              accentColor: AppTheme.teal,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MetricTile(
                              icon: Icons.cloud_upload_outlined,
                              label: 'Offline Queue',
                              value: '${c.offlineQueueCount} pts',
                              accentColor: c.offlineQueueCount > 0
                                  ? AppTheme.amber
                                  : AppTheme.success,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: MetricTile(
                              icon: Icons.gps_fixed_rounded,
                              label: 'Accuracy',
                              value: last != null
                                  ? '${last.accuracy.toStringAsFixed(0)} m'
                                  : '--',
                              accentColor: AppTheme.sky,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MetricTile(
                              icon: Icons.auto_delete_outlined,
                              label: 'Auto-Clean',
                              value: '7 days',
                              accentColor: Colors.blueGrey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // SOS & Check-In actions
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.danger,
                              ),
                              onPressed: c.isBusy
                                  ? null
                                  : () => c.sendSosCheckIn(isSos: true),
                              icon: const Icon(Icons.sos_rounded),
                              label: const Text('Send SOS Alert'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: c.isBusy
                                  ? null
                                  : () => c.sendSosCheckIn(isSos: false),
                              icon: const Icon(Icons.check_circle_outline_rounded),
                              label: const Text('I’m Safe Check-in'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Vivo Checklist Card
                      Card(
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: AppTheme.amber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.battery_saver_rounded,
                              color: AppTheme.amber,
                            ),
                          ),
                          title: const Text(
                            'Vivo / Funtouch OS Reliability Checklist',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            c.isIgnoringBatteryOpt
                                ? 'Battery optimization disabled. Check Autostart & tray lock.'
                                : 'Tap to configure battery, Autostart & restricted settings.',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => VivoSetupScreen(controller: c),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Security & Joint Oversight quick actions
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        QrPairingScreen(controller: c),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                              label: const Text('Pair QR'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        SafeZonesScreen(controller: c),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.fence_rounded, size: 18),
                              label: Text('Zones (${c.safeZones.length})'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        AuditLogScreen(controller: c),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.fact_check_outlined,
                                size: 18,
                              ),
                              label: const Text('Audit'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Parent Messages section
                      Text(
                        'Messages from Guardian',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (c.messages.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.inbox_outlined,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    c.isFirebaseReady
                                        ? 'No messages yet. Urgent family alerts from your guardian will appear here immediately.'
                                        : 'Drop in google-services.json to enable live cloud messages. SMS alerts already work.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        for (final msg in c.messages.take(10))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              child: ListTile(
                                leading: Icon(
                                  msg.isUrgent
                                      ? Icons.priority_high_rounded
                                      : Icons.message_outlined,
                                  color: msg.isUrgent
                                      ? AppTheme.danger
                                      : AppTheme.sky,
                                ),
                                title: Text(
                                  msg.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${msg.body}\n${TimeFormatter.relative(msg.timestamp)}',
                                ),
                                isThreeLine: true,
                                trailing: msg.senderRole == 'parent' &&
                                        !msg.acknowledged
                                    ? TextButton(
                                        onPressed: () =>
                                            c.acknowledgeMessage(msg),
                                        child: const Text('Got it'),
                                      )
                                    : const Icon(
                                        Icons.done_all_rounded,
                                        color: AppTheme.success,
                                        size: 18,
                                      ),
                              ),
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
