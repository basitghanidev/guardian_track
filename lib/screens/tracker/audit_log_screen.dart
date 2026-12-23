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
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final logs = controller.auditLogs;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Safety & Access Audit Log'),
            actions: [
              if (logs.isNotEmpty)
                IconButton(
                  tooltip: 'Clear Audit Log',
                  icon: const Icon(Icons.delete_sweep_outlined),
                  onPressed: controller.clearAuditLogs,
                ),
            ],
          ),
          body: logs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Every SMS location request (accepted, rejected, or rate-limited), safe-zone event, low-battery beacon, and security change appears here transparently.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: logs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final entry = logs[idx];
                        final (IconData icon, Color color) =
                            switch (entry.eventType) {
                          'sms_rejected' => (
                              Icons.gpp_bad_rounded,
                              AppTheme.danger,
                            ),
                          'sms_rate_limited' => (
                              Icons.hourglass_top_rounded,
                              AppTheme.amber,
                            ),
                          'sms_location_shared' => (
                              Icons.verified_user_rounded,
                              AppTheme.sky,
                            ),
                          'low_battery_beacon' => (
                              Icons.battery_alert_rounded,
                              AppTheme.danger,
                            ),
                          'geofence_enter' || 'geofence_exit' => (
                              Icons.fence_rounded,
                              AppTheme.teal,
                            ),
                          _ => (Icons.shield_outlined, Colors.blueGrey),
                        };

                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: color.withValues(alpha: 0.14),
                              child: Icon(icon, color: color, size: 20),
                            ),
                            title: Text(
                              entry.detail,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              '${entry.eventType} • ${TimeFormatter.clock(entry.timestamp)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
        );
      },
    );
  }
}
