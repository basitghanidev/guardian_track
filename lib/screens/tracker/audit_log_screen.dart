import 'package:flutter/material.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/time_formatter.dart';

class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({
    super.key,
    required this.controller,
  });

  final TrackerController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final logs = controller.auditLogs;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Access audit log'),
            actions: [
              if (logs.isNotEmpty)
                TextButton(
                  onPressed: controller.clearAuditLogs,
                  child: const Text('Clear log'),
                ),
            ],
          ),
          body: logs.isEmpty
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.x2l),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fact_check_outlined,
                              size: 36, color: p.inkMuted),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No events recorded yet',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Every SMS request (accepted, rejected, or rate-limited), safe-zone change, low-battery beacon, and security setting update is recorded here.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: AppRadii.mdAll,
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < logs.length; i++) ...[
                                if (i > 0) Divider(height: 1, color: p.border),
                                Builder(
                                  builder: (ctx) {
                                    final entry = logs[i];
                                    final (IconData icon, Color color) =
                                        switch (entry.eventType) {
                                      'sms_rejected' => (
                                          Icons.gpp_bad_outlined,
                                          p.danger,
                                        ),
                                      'sms_rate_limited' => (
                                          Icons.hourglass_top_rounded,
                                          p.offline,
                                        ),
                                      'sms_location_shared' => (
                                          Icons.verified_user_outlined,
                                          p.sms,
                                        ),
                                      'low_battery_beacon' => (
                                          Icons.battery_alert_rounded,
                                          p.danger,
                                        ),
                                      'geofence_enter' || 'geofence_exit' => (
                                          Icons.fence_outlined,
                                          p.accent,
                                        ),
                                      _ => (Icons.shield_outlined, p.inkMuted),
                                    };

                                    return ListTile(
                                      leading:
                                          Icon(icon, color: color, size: 20),
                                      title: Text(entry.detail),
                                      subtitle: Text(
                                        '${entry.eventType.replaceAll('_', ' ')} at ${TimeFormatter.clock(entry.timestamp)}',
                                        style: AppTypography.numeric(
                                          theme.textTheme.bodySmall ??
                                              const TextStyle(),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
