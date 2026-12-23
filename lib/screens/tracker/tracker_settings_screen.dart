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
      const SnackBar(content: Text('Tracker settings saved.')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tracker Settings')),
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
                      labelText: 'Device Display Name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _deviceIdController,
                    decoration: InputDecoration(
                      labelText: 'Pairing Device ID',
                      helperText: 'Enter this exact ID in Parent / Viewer Mode.',
                      prefixIcon: const Icon(Icons.qr_code_rounded),
                      suffixIcon: IconButton(
                        tooltip: 'Copy Device ID',
                        icon: const Icon(Icons.copy_rounded),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _deviceIdController.text.trim()),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Device ID copied to clipboard.'),
                            ),
                          );
                        },
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _parentPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Authorized Guardian Phone',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _keywordController,
                    decoration: const InputDecoration(
                      labelText: 'SMS Trigger Keyword',
                      prefixIcon: Icon(Icons.sms_outlined),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Save Settings'),
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 12),
                  Text(
                    'Cryptography & Privacy (OWASP MASVS)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
                              'Reject unsigned legacy #LOC# messages. Requires QR pairing.',
                            ),
                            value: s?.strictCryptoSms ?? false,
                            onChanged: widget.controller.setStrictCryptoSms,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('End-to-End Encrypt Cloud Data'),
                            subtitle: const Text(
                              'Encrypts coordinates and alerts with AES-256-GCM before Firestore upload.',
                            ),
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
                    'Storage & Maintenance',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await widget.controller.clearLocalCache();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Local offline cache cleared.'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.cleaning_services_outlined),
                    label: const Text('Clear Local Cached History'),
                  ),
                  const SizedBox(height: 12),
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
