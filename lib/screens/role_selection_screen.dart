import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../models/app_role.dart';
import '../widgets/guardian_brand_mark.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({
    super.key,
    required this.onRoleSelected,
  });

  final ValueChanged<AppRole> onRoleSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 780;

            final header = Row(
              children: [
                const GuardianBrandMark(size: 36),
                const SizedBox(width: AppSpacing.md),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.titleLarge,
                ),
              ],
            );

            final heroFrame = Container(
              decoration: BoxDecoration(
                color: p.sunken,
                borderRadius: AppRadii.mdAll,
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: isWide ? 4 / 3 : 16 / 9,
                child: Image.asset(
                  'assets/images/family_safety_hero.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Center(
                    child: GuardianBrandMark(size: 64),
                  ),
                ),
              ),
            );

            final selectorColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose how this device will be used',
                  style: theme.textTheme.displaySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'One app supports both roles. Location sharing stays visible with a clear notification and consent check.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.x2l),
                Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: AppRadii.mdAll,
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    children: [
                      _RoleOptionRow(
                        title: 'Parent / Viewer Mode',
                        subtitle:
                            'Follow live map coordinates, battery, trip playback, alerts, and offline SMS pings.',
                        icon: Icons.map_outlined,
                        accent: p.sms,
                        roleTag: 'Guardian device',
                        onTap: () => onRoleSelected(AppRole.parent),
                      ),
                      Divider(height: 1, color: p.border),
                      _RoleOptionRow(
                        title: 'Child / Tracker Mode',
                        subtitle:
                            'Share GPS transparently with offline SQLite caching, safe zones, SOS, and Vivo setup checklist.',
                        icon: Icons.phonelink_lock_outlined,
                        accent: p.accent,
                        roleTag: 'Tracked device',
                        onTap: () => onRoleSelected(AppRole.child),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_user_outlined, size: 16, color: p.accent),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Visible app icon, ongoing sharing notification, and full access audit log are always active on the tracked phone.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            );

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1040 : 540),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: AppSpacing.x2l,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: AppSpacing.x2l),
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(flex: 6, child: selectorColumn),
                            const SizedBox(width: AppSpacing.x3l),
                            Expanded(flex: 5, child: heroFrame),
                          ],
                        )
                      else ...[
                        heroFrame,
                        const SizedBox(height: AppSpacing.x2l),
                        selectorColumn,
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoleOptionRow extends StatelessWidget {
  const _RoleOptionRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.roleTag,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String roleTag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      hoverColor: p.sunken,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        roleTag,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.chevron_right_rounded,
                color: p.inkMuted,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
