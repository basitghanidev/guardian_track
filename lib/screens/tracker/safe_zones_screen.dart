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
        title: const Text('Add Client-Side Safe Zone'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Zone Name (e.g., Home, School)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: latCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Latitude'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: lngCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Longitude'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: radiusCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Radius (meters)'),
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
            child: const Text('Save Zone'),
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
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final zones = widget.controller.safeZones;

        return Scaffold(
          appBar: AppBar(title: const Text('Safe Zones (Local Geofences)')),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppTheme.teal,
            foregroundColor: Colors.white,
            onPressed: _showAddZoneDialog,
            icon: const Icon(Icons.add_location_alt_rounded),
            label: const Text('Add Zone'),
          ),
          body: zones.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Safe zones are evaluated privately right on this device. Add "Home" or "School" to emit simple enter/exit events instead of relying on server-side tracking.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: zones.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final z = zones[idx];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.teal.withValues(alpha: 0.14),
                              child: const Icon(
                                Icons.fence_rounded,
                                color: AppTheme.teal,
                              ),
                            ),
                            title: Text(
                              z.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${z.latitude.toStringAsFixed(5)}, ${z.longitude.toStringAsFixed(5)} • ${z.radiusMeters.toStringAsFixed(0)}m radius',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Switch(
                                  value: z.enabled,
                                  onChanged: z.id == null
                                      ? null
                                      : (v) => widget.controller
                                          .toggleSafeZone(z.id!, v),
                                ),
                                IconButton(
                                  tooltip: 'Delete Zone',
                                  icon: const Icon(Icons.delete_outline_rounded),
                                  onPressed: z.id == null
                                      ? null
                                      : () => widget.controller
                                          .deleteSafeZone(z.id!),
                                ),
                              ],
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
