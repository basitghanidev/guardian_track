import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/sms_parser.dart';
import '../../core/utils/time_formatter.dart';
import '../../models/location_record.dart';
import '../../widgets/battery_indicator.dart';
import '../../widgets/status_badge.dart';

class HistoryTimelineScreen extends StatelessWidget {
  const HistoryTimelineScreen({
    super.key,
    required this.deviceName,
    required this.history,
  });

  final String deviceName;
  final List<LocationRecord> history;

  Future<void> _openMaps(double lat, double lng) async {
    final uri = Uri.parse(SmsParser.buildGoogleMapsUrl(lat, lng));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('$deviceName • History')),
      body: history.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.route_rounded,
                      size: 56,
                      color: theme.colorScheme.onSurfaceVariant
                          .withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No location history yet',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Online sync points and offline SMS fixes will appear here.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = history[index];
                    final badgeType = switch (item.source) {
                      'sms' => ConnectionBadgeType.sms,
                      'sos' => ConnectionBadgeType.sos,
                      _ => ConnectionBadgeType.online,
                    };

                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: (item.source == 'sos'
                                  ? AppTheme.danger
                                  : item.source == 'sms'
                                      ? AppTheme.sky
                                      : AppTheme.teal)
                              .withValues(alpha: 0.14),
                          child: Icon(
                            item.source == 'sms'
                                ? Icons.sms_rounded
                                : item.source == 'sos'
                                    ? Icons.sos_rounded
                                    : Icons.location_on_rounded,
                            color: item.source == 'sos'
                                ? AppTheme.danger
                                : item.source == 'sms'
                                    ? AppTheme.sky
                                    : AppTheme.teal,
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            BatteryIndicator(
                              level: item.batteryLevel,
                              compact: true,
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusBadge(type: badgeType),
                              Text(
                                '${TimeFormatter.clock(item.timestamp)} • ±${item.accuracy.toStringAsFixed(0)}m',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: 'Open in Maps',
                          icon: const Icon(Icons.open_in_new_rounded),
                          onPressed: () =>
                              _openMaps(item.latitude, item.longitude),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
