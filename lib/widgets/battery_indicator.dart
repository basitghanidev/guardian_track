import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class BatteryIndicator extends StatelessWidget {
  const BatteryIndicator({
    super.key,
    required this.level,
    this.compact = false,
  });

  final int level;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final valid = level >= 0 && level <= 100;
    final color = !valid
        ? p.inkMuted
        : level <= 20
            ? p.danger
            : level <= 40
                ? p.offline
                : p.online;

    final icon = !valid
        ? Icons.battery_unknown_rounded
        : level <= 15
            ? Icons.battery_alert_rounded
            : level <= 30
                ? Icons.battery_2_bar_rounded
                : level <= 60
                    ? Icons.battery_4_bar_rounded
                    : level <= 85
                        ? Icons.battery_6_bar_rounded
                        : Icons.battery_full_rounded;

    final text = valid ? '$level%' : 'N/A';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 16 : 18, color: color),
        const SizedBox(width: 3),
        Text(
          text,
          style: AppTypography.numeric(
            Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
            fontWeight: FontWeight.w600,
            fontSize: compact ? 12 : 13,
            color: p.ink,
          ),
        ),
      ],
    );
  }
}
