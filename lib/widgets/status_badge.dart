import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum ConnectionBadgeType { online, offline, sms, sos }

/// Compact status label pairing a dot indicator with accessible text (never color alone).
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
    final p = context.palette;
    final (Color color, String label) = switch (type) {
      ConnectionBadgeType.online => (p.online, labelOverride ?? 'Online'),
      ConnectionBadgeType.offline => (p.offline, labelOverride ?? 'Offline'),
      ConnectionBadgeType.sms => (p.sms, labelOverride ?? 'SMS fix'),
      ConnectionBadgeType.sos => (p.danger, labelOverride ?? 'SOS alert'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.05,
            ),
          ),
        ],
      ),
    );
  }
}
