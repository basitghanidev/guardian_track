import 'package:flutter/material.dart';

import '../../controllers/tracker_controller.dart';
import '../../core/theme/app_theme.dart';

class VivoSetupScreen extends StatefulWidget {
  const VivoSetupScreen({
    super.key,
    required this.controller,
  });

  final TrackerController controller;

  @override
  State<VivoSetupScreen> createState() => _VivoSetupScreenState();
}

class _VivoSetupScreenState extends State<VivoSetupScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.refreshSystemStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refreshSystemStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vivo / Funtouch OS Setup'),
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final c = widget.controller;
          final perms = c.permissionSnapshot;
          final isVivo = c.manufacturer.toLowerCase().contains('vivo') ||
              c.manufacturer.toLowerCase().contains('iqoo');

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: (isVivo ? AppTheme.teal : AppTheme.sky)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (isVivo ? AppTheme.teal : AppTheme.sky)
                            .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.smartphone_rounded,
                          color: isVivo ? AppTheme.teal : AppTheme.sky,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isVivo
                                    ? 'Vivo / iQOO Device Detected'
                                    : 'Detected Manufacturer: ${c.manufacturer}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Complete these standard Android settings so Funtouch OS does not pause the visible family safety service in the background.',
                                style: TextStyle(fontSize: 12.5, height: 1.35),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SetupStepCard(
                    stepNumber: '1',
                    title: 'Grant Core Permissions',
                    description:
                        'Enable Location ("Allow all the time"), SMS, and Notifications so online sync and offline SMS fallback work reliably.',
                    completed: perms?.allGranted ?? false,
                    buttonLabel: perms?.allGranted == true
                        ? 'Permissions Active'
                        : 'Request Permissions',
                    onPressed: c.requestAllPermissions,
                  ),
                  const SizedBox(height: 12),
                  _SetupStepCard(
                    stepNumber: '2',
                    title: 'Allow Restricted Settings (Android 13–15)',
                    description:
                        'For sideloaded APKs: open App Info → tap the three dots (⋮) in the top-right → tap "Allow restricted settings" so SMS permissions stay enabled.',
                    completed: perms?.sms ?? false,
                    buttonLabel: 'Open App Info Settings',
                    onPressed: c.openAppInfo,
                  ),
                  const SizedBox(height: 12),
                  _SetupStepCard(
                    stepNumber: '3',
                    title: 'Disable Battery Optimization',
                    description:
                        'Allow GuardianTrack to ignore aggressive Doze limits so 2-minute sync cycles and GPS wakeups work on standby.',
                    completed: c.isIgnoringBatteryOpt,
                    buttonLabel: c.isIgnoringBatteryOpt
                        ? 'Optimization Ignored'
                        : 'Request Battery Exemption',
                    onPressed: c.openBatteryOptimization,
                  ),
                  const SizedBox(height: 12),
                  _SetupStepCard(
                    stepNumber: '4',
                    title: 'Enable Autostart in Vivo iManager',
                    description:
                        'Open Vivo iManager (or Settings → Apps → Autostart) and toggle ON GuardianTrack so it resumes smoothly after reboots.',
                    completed: false,
                    manualHint: 'Manual step inside Vivo iManager',
                    buttonLabel: 'Open Autostart Settings',
                    onPressed: c.openVivoAutostart,
                  ),
                  const SizedBox(height: 12),
                  _SetupStepCard(
                    stepNumber: '5',
                    title: 'High Background Power Usage',
                    description:
                        'Inside App Info → Battery → select "High background power consumption" / "Unrestricted" so Funtouch OS does not kill the service when the screen is off.',
                    completed: false,
                    manualHint: 'Manual step inside App Info → Battery',
                    buttonLabel: 'Open App Info → Battery',
                    onPressed: c.openAppInfo,
                  ),
                  const SizedBox(height: 12),
                  const _StaticInstructionCard(
                    stepNumber: '6',
                    title: 'Lock App in Recent Apps Tray',
                    description:
                        'Open the Recent Apps switcher, swipe/tap the arrow on GuardianTrack’s card, and tap the Lock icon so clearing recent apps keeps sharing active.',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SetupStepCard extends StatelessWidget {
  const _SetupStepCard({
    required this.stepNumber,
    required this.title,
    required this.description,
    required this.completed,
    required this.buttonLabel,
    required this.onPressed,
    this.manualHint,
  });

  final String stepNumber;
  final String title;
  final String description;
  final bool completed;
  final String buttonLabel;
  final VoidCallback onPressed;
  final String? manualHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = completed ? AppTheme.success : AppTheme.teal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: accent.withValues(alpha: 0.16),
                  child: completed
                      ? const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: AppTheme.success,
                        )
                      : Text(
                          stepNumber,
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            if (manualHint != null) ...[
              const SizedBox(height: 6),
              Text(
                manualHint!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppTheme.amber,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(
                completed ? Icons.verified_rounded : Icons.open_in_new_rounded,
                size: 18,
              ),
              label: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _StaticInstructionCard extends StatelessWidget {
  const _StaticInstructionCard({
    required this.stepNumber,
    required this.title,
    required this.description,
  });

  final String stepNumber;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: AppTheme.sky.withValues(alpha: 0.16),
              child: Text(
                stepNumber,
                style: const TextStyle(
                  color: AppTheme.sky,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
