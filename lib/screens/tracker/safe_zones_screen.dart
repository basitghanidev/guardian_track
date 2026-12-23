import 'package:flutter/material.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';

class SafeZonesScreen extends StatefulWidget {
  const SafeZonesScreen({
    super.key,
    required this.controller,
  });

  final TrackerController controller;

  @override
  State<SafeZonesScreen> createState() => _SafeZonesScreenState();
}

class _SafeZonesScreenState extends State<SafeZonesScreen> {
  Future<void> _showAddZoneDialog() async {
    final last = widget.controller.lastRecord;
    final nameCtrl = TextEditingController(text: 'Home');
    final latCtrl = TextEditingController(
      text: last != null ? last.latitude.toStringAsFixed(6) : '',
    );
    final lngCtrl = TextEditingController(
      text: last != null ? last.longitude.toStringAsFixed(6) : '',
    );
    final radiusCtrl = TextEditingController(text: '200');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add safe zone'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Zone name (Home, School)',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: latCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Latitude'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: lngCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Longitude'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: radiusCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Radius (meters)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save zone'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final lat = double.tryParse(latCtrl.text.trim());
      final lng = double.tryParse(lngCtrl.text.trim());
      final radius = double.tryParse(radiusCtrl.text.trim()) ?? 200.0;
      if (lat != null && lng != null && nameCtrl.text.trim().isNotEmpty) {
        await widget.controller.addSafeZone(
          name: nameCtrl.text.trim(),
          latitude: lat,
          longitude: lng,
          radiusMeters: radius.clamp(50.0, 5000.0),
        );
      }
    }

    nameCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
    radiusCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final zones = widget.controller.safeZones;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Safe zones'),
            actions: [
              TextButton.icon(
                onPressed: _showAddZoneDialog,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add zone'),
              ),
            ],
          ),
          body: zones.isEmpty
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.x2l),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fence_outlined,
                              size: 36, color: p.inkMuted),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No safe zones yet',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Safe zones are checked locally on this phone so enter and exit events work privately.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          FilledButton(
                            onPressed: _showAddZoneDialog,
                            child: const Text('Add first zone'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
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
                              for (var i = 0; i < zones.length; i++) ...[
                                if (i > 0) Divider(height: 1, color: p.border),
                                ListTile(
                                  leading: Icon(Icons.fence_outlined,
                                      color: p.accent, size: 20),
                                  title: Text(zones[i].name),
                                  subtitle: Text(
                                    '${zones[i].latitude.toStringAsFixed(5)}, ${zones[i].longitude.toStringAsFixed(5)} (${zones[i].radiusMeters.toStringAsFixed(0)} m)',
                                    style: AppTypography.numeric(
                                      theme.textTheme.bodySmall ??
                                          const TextStyle(),
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Switch(
                                        value: zones[i].enabled,
                                        onChanged: zones[i].id == null
                                            ? null
                                            : (v) => widget.controller
                                                .toggleSafeZone(
                                                    zones[i].id!, v),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete zone',
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                        ),
                                        onPressed: zones[i].id == null
                                            ? null
                                            : () => widget.controller
                                                .deleteSafeZone(zones[i].id!),
                                      ),
                                    ],
                                  ),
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
