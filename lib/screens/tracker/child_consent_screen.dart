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
            'Confirm the location-sharing notice before continuing.',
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
    final p = context.palette;
    final theme = Theme.of(context);
    final deviceId = widget.controller.settings?.deviceId ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Child / Tracker setup'),
        leading: IconButton(
          tooltip: 'Back to role selection',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.onBackToRoles,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Flat left-accent notice strip
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: AppRadii.mdAll,
                        border: Border.all(color: p.border),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 3,
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Transparent sharing notice',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'This phone displays a visible notification while sharing location and whenever an SMS location request from the guardian number is answered. You can pause sharing anytime.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.x2l),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Device display name',
                        hintText: 'Ali Vivo phone',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a display name'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextFormField(
                      controller: _parentPhoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Authorized guardian phone number',
                        hintText: '+923001234567',
                        helperText:
                            'Only this number can trigger offline SMS replies.',
                      ),
                      validator: (v) {
                        final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                        if (digits.length < 7) {
                          return 'Enter a valid guardian phone number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextFormField(
                      controller: _keywordController,
                      decoration: const InputDecoration(
                        labelText: 'Offline SMS trigger keyword',
                        hintText: '#LOC#',
                        helperText:
                            'Works with cellular signal and no internet. Can be upgraded to signed HMAC+TOTP after pairing.',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a trigger keyword'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: p.sunken,
                        borderRadius: AppRadii.smAll,
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Pairing device ID',
                            style: theme.textTheme.bodySmall,
                          ),
                          const Spacer(),
                          Text(
                            deviceId,
                            style: AppTypography.numeric(
                              theme.textTheme.titleSmall ?? const TextStyle(),
                              color: p.ink,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CheckboxListTile(
                      value: _consentChecked,
                      onChanged: (val) =>
                          setState(() => _consentChecked = val ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        'I understand this device will share GPS coordinates, battery level, and SMS replies with the authorized guardian listed above.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.onAccent,
                              ),
                            )
                          : const Text('Grant permissions and continue'),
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
