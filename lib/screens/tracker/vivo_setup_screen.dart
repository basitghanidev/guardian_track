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
    final p = context.palette;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Vivo / Funtouch OS setup')),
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
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: AppRadii.mdAll,
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.smartphone_outlined,
                          color: isVivo ? p.accent : p.sms,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isVivo
                                    ? 'Vivo / iQOO device detected'
                                    : 'Detected manufacturer: ${c.manufacturer}',
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Complete these standard system settings so background optimization does not stop the visible safety service.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: AppRadii.mdAll,
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: [
                        _StepRow(
                          number: '1',
                          title: 'Grant core permissions',
                          description:
                              'Allow location ("All the time"), SMS, and notifications for online sync and offline SMS fallback.',
                          completed: perms?.allGranted ?? false,
                          buttonLabel: perms?.allGranted == true
                              ? 'Permissions active'
                              : 'Request permissions',
                          onPressed: c.requestAllPermissions,
                        ),
                        Divider(height: 1, color: p.border),
                        _StepRow(
                          number: '2',
                          title: 'Allow restricted settings (Android 13–15)',
                          description:
                              'For sideloaded APKs: open App Info, tap the top-right menu, and select "Allow restricted settings".',
                          completed: perms?.sms ?? false,
                          buttonLabel: 'Open app info',
                          onPressed: c.openAppInfo,
                        ),
                        Divider(height: 1, color: p.border),
                        _StepRow(
                          number: '3',
                          title: 'Disable battery optimization',
                          description:
                              'Exempt GuardianTrack from Doze limits so sync intervals and GPS wakeups run reliably on standby.',
                          completed: c.isIgnoringBatteryOpt,
                          buttonLabel: c.isIgnoringBatteryOpt
                              ? 'Exemption active'
                              : 'Request exemption',
                          onPressed: c.openBatteryOptimization,
                        ),
                        Divider(height: 1, color: p.border),
                        _StepRow(
                          number: '4',
                          title: 'Enable Autostart in Vivo iManager',
                          description:
                              'Toggle GuardianTrack ON inside iManager or Settings, Apps, Autostart so it resumes cleanly after reboots.',
                          completed: false,
                          note: 'Manual step inside Vivo iManager',
                          buttonLabel: 'Open Autostart',
                          onPressed: c.openVivoAutostart,
                        ),
                        Divider(height: 1, color: p.border),
                        _StepRow(
                          number: '5',
                          title: 'Set high background power usage',
                          description:
                              'Under App Info, Battery, select "High background power consumption" or "Unrestricted".',
                          completed: false,
                          note: 'Manual step inside App Info, Battery',
                          buttonLabel: 'Open battery info',
                          onPressed: c.openAppInfo,
                        ),
                        Divider(height: 1, color: p.border),
                        _StepRow(
                          number: '6',
                          title: 'Lock app in Recent Apps',
                          description:
                              'Open Recent Apps, tap the menu arrow on GuardianTrack, and tap the lock icon so clearing RAM does not close it.',
                          completed: false,
                          note: 'Manual gesture in Recent Apps switcher',
                        ),
                      ],
                    ),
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

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.description,
    required this.completed,
    this.note,
    this.buttonLabel,
    this.onPressed,
  });

  final String number;
  final String title;
  final String description;
  final bool completed;
  final String? note;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    final markerColor = completed ? p.online : p.accent;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: completed ? p.online.withValues(alpha: 0.12) : p.sunken,
              borderRadius: BorderRadius.circular(AppRadii.xs),
              border: Border.all(
                color: completed ? p.online : p.borderStrong,
              ),
            ),
            alignment: Alignment.center,
            child: completed
                ? Icon(Icons.check_rounded, size: 15, color: p.online)
                : Text(
                    number,
                    style: AppTypography.numeric(
                      const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      color: markerColor,
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(description, style: theme.textTheme.bodySmall),
                if (note != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    note!,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: p.offline,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (buttonLabel != null && onPressed != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                      ),
                      onPressed: onPressed,
                      child: Text(buttonLabel!),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
