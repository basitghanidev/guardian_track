import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/time_formatter.dart';
import '../models/emergency_message.dart';

class EmergencyAlertDialog extends StatelessWidget {
  const EmergencyAlertDialog({
    super.key,
    required this.message,
    required this.onAcknowledge,
  });

  final EmergencyMessage message;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final accent = message.isUrgent ? AppTheme.danger : AppTheme.sky;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      icon: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(
          message.isUrgent
              ? Icons.notification_important_rounded
              : Icons.message_rounded,
          color: accent,
          size: 30,
        ),
      ),
      title: Text(
        message.title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message.body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'From Guardian • ${TimeFormatter.clock(message.timestamp)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
      actions: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: onAcknowledge,
          icon: const Icon(Icons.check_circle_outline_rounded),
          label: const Text('I Read This Message'),
        ),
      ],
    );
  }
}
