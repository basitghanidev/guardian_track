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
    final p = context.palette;
    final accent = message.isUrgent ? p.danger : p.sms;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      title: Row(
        children: [
          Icon(
            message.isUrgent
                ? Icons.notification_important_rounded
                : Icons.message_outlined,
            color: accent,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.body,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Text(
            'From guardian, ${TimeFormatter.clock(message.timestamp)}',
            style: AppTypography.numeric(
              Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
              color: p.inkMuted,
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: onAcknowledge,
          child: const Text('Mark as read'),
        ),
      ],
    );
  }
}
