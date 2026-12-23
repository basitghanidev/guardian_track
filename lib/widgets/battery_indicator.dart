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
    final valid = level >= 0 && level <= 100;
    final color = !valid
        ? Colors.blueGrey
        : level <= 20
            ? AppTheme.danger
            : level <= 40
                ? AppTheme.amber
                : AppTheme.success;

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

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: color,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
