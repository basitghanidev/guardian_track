import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum ConnectionBadgeType { online, offline, sms, sos }

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.type,
    this.labelOverride,
  });

  final ConnectionBadgeType type;
  final String? labelOverride;

  @override
  Widget build(BuildContext context) {
    final (Color color, String label, IconData icon) = switch (type) {
      ConnectionBadgeType.online => (
          AppTheme.success,
          labelOverride ?? 'Online',
          Icons.wifi_rounded,
        ),
      ConnectionBadgeType.offline => (
          AppTheme.amber,
          labelOverride ?? 'Offline',
          Icons.wifi_off_rounded,
        ),
      ConnectionBadgeType.sms => (
          AppTheme.sky,
          labelOverride ?? 'SMS Fix',
          Icons.sms_rounded,
        ),
      ConnectionBadgeType.sos => (
          AppTheme.danger,
          labelOverride ?? 'SOS Alert',
          Icons.warning_amber_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
