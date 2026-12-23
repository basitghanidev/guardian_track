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
    final p = context.palette;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text('$deviceName history')),
      body: history.isEmpty
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.x2l),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.route_outlined, size: 36, color: p.inkMuted),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'No location history yet',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Online sync points and offline SMS fixes will appear here once received.',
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
                constraints: const BoxConstraints(maxWidth: 720),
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
                          for (var i = 0; i < history.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: p.border),
                            Builder(
                              builder: (ctx) {
                                final item = history[i];
                                final badgeType = switch (item.source) {
                                  'sms' => ConnectionBadgeType.sms,
                                  'sos' => ConnectionBadgeType.sos,
                                  _ => ConnectionBadgeType.online,
                                };

                                return ListTile(
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
                                          style: AppTypography.numeric(
                                            theme.textTheme.titleSmall ??
                                                const TextStyle(),
                                            color: p.ink,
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
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        StatusBadge(type: badgeType),
                                        Text(
                                          '${TimeFormatter.clock(item.timestamp)}, ±${item.accuracy.toStringAsFixed(0)} m',
                                          style: AppTypography.numeric(
                                            theme.textTheme.bodySmall ??
                                                const TextStyle(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: IconButton(
                                    tooltip: 'Open in external maps',
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () => _openMaps(
                                      item.latitude,
                                      item.longitude,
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
  }
}
