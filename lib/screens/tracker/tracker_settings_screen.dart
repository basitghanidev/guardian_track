import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';

class TrackerSettingsScreen extends StatefulWidget {
  const TrackerSettingsScreen({
    super.key,
    required this.controller,
    required this.onSwitchRole,
  });

  final TrackerController controller;
  final VoidCallback onSwitchRole;

  @override
  State<TrackerSettingsScreen> createState() => _TrackerSettingsScreenState();
}

class _TrackerSettingsScreenState extends State<TrackerSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _deviceIdController;
  late final TextEditingController _parentPhoneController;
  late final TextEditingController _keywordController;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _nameController = TextEditingController(text: s?.childName ?? '');
    _deviceIdController = TextEditingController(text: s?.deviceId ?? '');
    _parentPhoneController = TextEditingController(text: s?.parentPhone ?? '');
    _keywordController = TextEditingController(text: s?.triggerKeyword ?? '#LOC#');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _deviceIdController.dispose();
    _parentPhoneController.dispose();
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.controller.updateSettings(
      childName: _nameController.text.trim(),
      deviceId: _deviceIdController.text.trim(),
      parentPhone: _parentPhoneController.text.trim(),
      triggerKeyword: _keywordController.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Settings saved')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tracker settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Device pairing', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _nameController,
                    decoration:
                        const InputDecoration(labelText: 'Device display name'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _deviceIdController,
                    decoration: InputDecoration(
                      labelText: 'Pairing device ID',
                      helperText: 'Enter this exact ID in Parent / Viewer Mode.',
                      suffixIcon: IconButton(
                        tooltip: 'Copy device ID',
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _deviceIdController.text.trim()),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Device ID copied')),
                          );
                        },
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _parentPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Authorized guardian phone',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _keywordController,
                    decoration:
                        const InputDecoration(labelText: 'SMS trigger keyword'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _save,
                    child: const Text('Save settings'),
                  ),
                  const SizedBox(height: AppSpacing.x2l),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Security and privacy',
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.xs),
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final s = widget.controller.settings;
                      return Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Strict HMAC-SHA256 + TOTP SMS'),
                            subtitle: const Text(
                              'Reject unsigned legacy #LOC# pings. Requires QR pairing.',
                            ),
                            value: s?.strictCryptoSms ?? false,
                            onChanged: widget.controller.setStrictCryptoSms,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('End-to-end encrypt cloud data'),
                            subtitle: const Text(
                              'Encrypts coordinates and alerts with AES-256-GCM before upload.',
                            ),
                            value: s?.e2eeEnabled ?? false,
                            onChanged: widget.controller.setE2eeEnabled,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Storage and role', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: () async {
                      await widget.controller.clearLocalCache();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Local history cache cleared'),
                        ),
                      );
                    },
                    child: const Text('Clear local cached history'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.danger,
                      side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
                    ),
                    onPressed: widget.onSwitchRole,
                    child: const Text('Switch device role'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
