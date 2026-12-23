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
    final p = context.palette;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final payload = controller.buildPairingPayload();
        final encoded = payload?.encode() ?? '';
        final settings = controller.settings;

        return Scaffold(
          appBar: AppBar(title: const Text('Pair guardian with QR')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.x2l),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: AppRadii.mdAll,
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        children: [
                          if (encoded.isNotEmpty)
                            QrImageView(
                              data: encoded,
                              version: QrVersions.auto,
                              size: 210,
                              backgroundColor: Colors.white,
                            ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            settings?.childName ?? 'Family device',
                            style: const TextStyle(
                              color: Color(0xFF111613),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            settings?.deviceId ?? '--',
                            style: AppTypography.numeric(
                              const TextStyle(
                                color: Color(0xFF4C554F),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'This code transfers your device ID and 256-bit key for HMAC-SHA256 + TOTP signed SMS commands and optional AES-256-GCM cloud encryption. Share only with your authorized guardian.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.lg),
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
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy pairing code'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await controller.rotateSharedSecret();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Rotate 256-bit key'),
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
