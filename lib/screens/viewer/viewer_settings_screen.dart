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
      text: active?.displayName ?? s?.childName ?? 'Family Device',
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
      const SnackBar(content: Text('Viewer settings saved.')),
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
        title: const Text('Add Family Device'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name (e.g., Brother’s Vivo)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: idCtrl,
              decoration: const InputDecoration(
                labelText: 'Pairing Device ID',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone Number (for Offline SMS)',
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
                      ? 'Family Device'
                      : nameCtrl.text.trim(),
                  phoneNumber: phoneCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Add'),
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Viewer & Pairing Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Tracked Device Name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _deviceIdController,
                    decoration: const InputDecoration(
                      labelText: 'Tracker Pairing Device ID',
                      helperText: 'Copy this from Tracker Mode on the family phone.',
                      prefixIcon: Icon(Icons.qr_code_rounded),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Tracker Phone Number',
                      hintText: '+923001234567',
                      helperText: 'Used when pressing "Request Offline Location (SMS)".',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _keywordController,
                    decoration: const InputDecoration(
                      labelText: 'Secret Trigger Keyword',
                      prefixIcon: Icon(Icons.key_rounded),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Save Active Device'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _showAddFamilyMemberDialog,
                    icon: const Icon(Icons.person_add_alt_rounded),
                    label: const Text('Add Another Family Member'),
                  ),
                  const SizedBox(height: 22),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    'Secure QR Pairing & Cryptography',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pairingCodeController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Paste Secure Pairing Code (guardiantrack://...)',
                      helperText:
                          'Imports Device ID + 256-bit key and enables HMAC+TOTP SMS & E2EE.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await widget.controller
                          .importPairingCode(_pairingCodeController.text);
                      if (ok && context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Import Pairing Code'),
                  ),
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) {
                      final s = widget.controller.settings;
                      return Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Sign SMS Pings (HMAC + TOTP)'),
                            value: s?.strictCryptoSms ?? false,
                            onChanged: widget.controller.setStrictCryptoSms,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Encrypt Alerts with AES-256-GCM'),
                            value: s?.e2eeEnabled ?? false,
                            onChanged: widget.controller.setE2eeEnabled,
                          ),
                        ],
                      );
                    },
                  ),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    'Manual SMS Import & Preview Tools',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pasteSmsController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Paste LOC:... SMS reply',
                      hintText: 'LOC:31.520400,74.358700,82%,2026-12-21T18:00:00Z',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      final ok = widget.controller
                          .importSmsReplyText(_pasteSmsController.text);
                      if (ok && mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.pin_drop_outlined),
                    label: const Text('Plot Pasted SMS Reply'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      widget.controller.loadDemoLocation();
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.explore_outlined),
                    label: const Text('Load Demo Location & Route'),
                  ),
                  if (!kIsWeb) ...[
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        side: BorderSide(
                          color: AppTheme.danger.withValues(alpha: 0.4),
                        ),
                      ),
                      onPressed: widget.onSwitchRole,
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Switch Device Role'),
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
