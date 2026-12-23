import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';

class QrPairingScreen extends StatelessWidget {
  const QrPairingScreen({
    super.key,
    required this.controller,
  });

  final TrackerController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final payload = controller.buildPairingPayload();
        final encoded = payload?.encode() ?? '';
        final settings = controller.settings;

        return Scaffold(
          appBar: AppBar(title: const Text('Secure QR Pairing')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          if (encoded.isNotEmpty)
                            QrImageView(
                              data: encoded,
                              version: QrVersions.auto,
                              size: 220,
                              backgroundColor: Colors.white,
                            ),
                          const SizedBox(height: 14),
                          Text(
                            settings?.childName ?? 'Family Device',
                            style: const TextStyle(
                              color: AppTheme.navy,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ID: ${settings?.deviceId ?? '--'}',
                            style: const TextStyle(
                              color: Color(0xFF475569),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.teal.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.teal.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        'This pairing code securely shares your Device ID and 256-bit key for HMAC-SHA256 + TOTP signed SMS commands and optional AES-256-GCM end-to-end cloud encryption. Only share it with your authorized guardian.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: encoded.isEmpty
                          ? null
                          : () {
                              Clipboard.setData(ClipboardData(text: encoded));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Pairing code copied. Paste it in Parent Viewer Settings.',
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy Secure Pairing Code'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await controller.rotateSharedSecret();
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Rotate 256-bit Shared Key'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
