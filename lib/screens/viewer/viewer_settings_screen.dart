import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../controllers/viewer_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_settings.dart';

class ViewerSettingsScreen extends StatefulWidget {
  const ViewerSettingsScreen({
    super.key,
    required this.controller,
    required this.onSwitchRole,
  });

  final ViewerController controller;
  final VoidCallback onSwitchRole;

  @override
  State<ViewerSettingsScreen> createState() => _ViewerSettingsScreenState();
}

class _ViewerSettingsScreenState extends State<ViewerSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _deviceIdController;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  final TextEditingController _keywordController = TextEditingController();
  final TextEditingController _pasteSmsController = TextEditingController();
  final TextEditingController _pairingCodeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final active = widget.controller.activeDevice;
    final s = widget.controller.settings;
    _deviceIdController = TextEditingController(
      text: active?.deviceId ?? s?.deviceId ?? '',
    );
    _nameController = TextEditingController(
      text: active?.displayName ?? s?.childName ?? 'Family device',
    );
    _phoneController = TextEditingController(
      text: active?.phoneNumber ?? s?.trackerPhone ?? '',
    );
    _keywordController.text = s?.triggerKeyword ?? '#LOC#';
  }

  @override
  void dispose() {
    _deviceIdController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _keywordController.dispose();
    _pasteSmsController.dispose();
    _pairingCodeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await widget.controller.updateViewerSettings(
      deviceId: _deviceIdController.text.trim(),
      childName: _nameController.text.trim(),
      trackerPhone: _phoneController.text.trim(),
      triggerKeyword: _keywordController.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Device settings saved')),
    );
    Navigator.pop(context);
  }

  Future<void> _showAddFamilyMemberDialog() async {
    final idCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    final created = await showDialog<TrackedDeviceProfile>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add family device'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration:
                  const InputDecoration(labelText: 'Name (Brother Vivo)'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: idCtrl,
              decoration:
                  const InputDecoration(labelText: 'Pairing device ID'),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number for offline SMS',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (idCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                TrackedDeviceProfile(
                  deviceId: idCtrl.text.trim(),
                  displayName: nameCtrl.text.trim().isEmpty
                      ? 'Family device'
                      : nameCtrl.text.trim(),
                  phoneNumber: phoneCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Add device'),
          ),
        ],
      ),
    );

    idCtrl.dispose();
    nameCtrl.dispose();
    phoneCtrl.dispose();

    if (created != null) {
      await widget.controller.addOrUpdateDevice(created);
      if (mounted) {
        _deviceIdController.text = created.deviceId;
        _nameController.text = created.displayName;
        _phoneController.text = created.phoneNumber;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pairing and settings')),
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
                  Text('Active device', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _nameController,
                    decoration:
                        const InputDecoration(labelText: 'Tracked device name'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _deviceIdController,
                    decoration: const InputDecoration(
                      labelText: 'Tracker pairing device ID',
                      helperText:
                          'Matches the ID shown in Child / Tracker Mode.',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Tracker phone number',
                      hintText: '+923001234567',
                      helperText: 'Used for offline SMS location requests.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _keywordController,
                    decoration: const InputDecoration(
                      labelText: 'Legacy SMS keyword',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _save,
                    child: const Text('Save active device'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: _showAddFamilyMemberDialog,
                    child: const Text('Add another family device'),
                  ),
                  const SizedBox(height: AppSpacing.x2l),
                  Divider(height: 1, color: p.border),
                  const SizedBox(height: AppSpacing.lg),
                  Text('QR pairing and encryption',
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _pairingCodeController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Paste pairing code (guardiantrack://...)',
                      helperText:
                          'Imports device ID and 256-bit key, enabling signed SMS and E2EE.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () async {
                      final ok = await widget.controller
                          .importPairingCode(_pairingCodeController.text);
                      if (ok && context.mounted) Navigator.pop(context);
                    },
                    child: const Text('Import pairing code'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final s = widget.controller.settings;
                      return Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Sign SMS commands (HMAC + TOTP)'),
                            value: s?.strictCryptoSms ?? false,
                            onChanged: widget.controller.setStrictCryptoSms,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Encrypt alerts with AES-256-GCM'),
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
                  Text('Offline SMS and preview',
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _pasteSmsController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Paste LOC:... SMS reply',
                      hintText:
                          'LOC:31.520400,74.358700,82%,2026-12-23T11:00:00Z',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () {
                      final ok = widget.controller
                          .importSmsReplyText(_pasteSmsController.text);
                      if (ok && mounted) Navigator.pop(context);
                    },
                    child: const Text('Plot pasted SMS reply'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () {
                      widget.controller.loadDemoLocation();
                      Navigator.pop(context);
                    },
                    child: const Text('Load demo fleet'),
                  ),
                  if (!kIsWeb) ...[
                    const SizedBox(height: AppSpacing.x2l),
                    Divider(height: 1, color: p.border),
                    const SizedBox(height: AppSpacing.lg),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.danger,
                        side:
                            BorderSide(color: p.danger.withValues(alpha: 0.4)),
                      ),
                      onPressed: widget.onSwitchRole,
                      child: const Text('Switch device role'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
