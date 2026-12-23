import 'package:flutter/material.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

class ChildConsentScreen extends StatefulWidget {
  const ChildConsentScreen({
    super.key,
    required this.controller,
    required this.onBackToRoles,
  });

  final TrackerController controller;
  final VoidCallback onBackToRoles;

  @override
  State<ChildConsentScreen> createState() => _ChildConsentScreenState();
}

class _ChildConsentScreenState extends State<ChildConsentScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _parentPhoneController;
  late final TextEditingController _keywordController;
  bool _consentChecked = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final settings = widget.controller.settings;
    _nameController = TextEditingController(
      text: settings?.childName ?? AppConstants.defaultChildName,
    );
    _parentPhoneController = TextEditingController(
      text: settings?.parentPhone ?? '',
    );
    _keywordController = TextEditingController(
      text: settings?.triggerKeyword ?? AppConstants.defaultTriggerKeyword,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _parentPhoneController.dispose();
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_consentChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please confirm the transparent location-sharing acknowledgment.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    await widget.controller.acceptConsentAndSetup(
      childName: _nameController.text.trim(),
      parentPhone: _parentPhoneController.text.trim(),
      triggerKeyword: _keywordController.text.trim(),
    );
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deviceId = widget.controller.settings?.deviceId ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Child / Tracker Setup'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.onBackToRoles,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.teal.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppTheme.teal.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            color: AppTheme.teal,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Transparent Family Safety Notice',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'This device will visibly show a notification whenever location sharing is active or when an SMS location request from the authorized guardian is answered. You can pause sharing at any time.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Device Display Name',
                        hintText: 'e.g., Ali’s Vivo Phone',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a display name'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _parentPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Authorized Guardian Phone Number',
                        hintText: '+923001234567',
                        helperText:
                            'Only this number can trigger the offline SMS location reply.',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (v) {
                        final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                        if (digits.length < 7) {
                          return 'Enter a valid guardian phone number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _keywordController,
                      decoration: const InputDecoration(
                        labelText: 'SMS Trigger Keyword',
                        hintText: '#LOC#',
                        helperText:
                            'Default is #LOC#. Works with cellular signal and zero internet.',
                        prefixIcon: Icon(Icons.sms_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a trigger keyword'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.cardTheme.color,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFCBD5E1).withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.qr_code_rounded, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pairing Device ID',
                                  style: theme.textTheme.labelSmall,
                                ),
                                Text(
                                  deviceId,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      value: _consentChecked,
                      onChanged: (val) =>
                          setState(() => _consentChecked = val ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        'I understand and agree that this phone will share its location, battery level, and SMS location replies with the authorized guardian listed above.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Grant Permissions & Continue'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
