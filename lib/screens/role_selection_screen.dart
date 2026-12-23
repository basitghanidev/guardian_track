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
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 960 : 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const GuardianBrandMark(size: 42),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppConstants.appName,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              Text(
                                AppConstants.appTagline,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: AspectRatio(
                          aspectRatio: isWide ? 16 / 6.5 : 16 / 10,
                          child: Container(
                            color: const Color(0xFFF1F5F9),
                            child: Image.asset(
                              'assets/images/family_safety_hero.jpg',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Center(
                                child: GuardianBrandMark(size: 72),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Choose this device’s role',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'One app powers both devices. Pick how this phone will be used in your family circle.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _RoleCard(
                                title: 'Parent / Viewer Mode',
                                subtitle:
                                    'View live map, battery, history path, send emergency alerts, and request offline SMS location.',
                                icon: Icons.map_rounded,
                                accent: AppTheme.sky,
                                badge: 'Guardian Phone',
                                features: const [
                                  'Interactive OpenStreetMap',
                                  'Offline SMS Ping (#LOC#)',
                                  'Emergency Family Alerts',
                                ],
                                onTap: () => onRoleSelected(AppRole.parent),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _RoleCard(
                                title: 'Child / Tracker Mode',
                                subtitle:
                                    'Transparently share location with a visible notification, offline SQLite cache, SOS button, and SMS reply.',
                                icon: Icons.phonelink_lock_rounded,
                                accent: AppTheme.teal,
                                badge: 'Family Phone',
                                features: const [
                                  'Visible sharing notification',
                                  '7-day auto-cleaned cache',
                                  'Vivo / Funtouch OS checklist',
                                ],
                                onTap: () => onRoleSelected(AppRole.child),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _RoleCard(
                          title: 'Parent / Viewer Mode',
                          subtitle:
                              'View live map, battery, history path, send emergency alerts, and request offline SMS location.',
                          icon: Icons.map_rounded,
                          accent: AppTheme.sky,
                          badge: 'Guardian Phone',
                          features: const [
                            'Interactive OpenStreetMap',
                            'Offline SMS Ping (#LOC#)',
                            'Emergency Family Alerts',
                          ],
                          onTap: () => onRoleSelected(AppRole.parent),
                        ),
                        const SizedBox(height: 14),
                        _RoleCard(
                          title: 'Child / Tracker Mode',
                          subtitle:
                              'Transparently share location with a visible notification, offline SQLite cache, SOS button, and SMS reply.',
                          icon: Icons.phonelink_lock_rounded,
                          accent: AppTheme.teal,
                          badge: 'Family Phone',
                          features: const [
                            'Visible sharing notification',
                            '7-day auto-cleaned cache',
                            'Vivo / Funtouch OS checklist',
                          ],
                          onTap: () => onRoleSelected(AppRole.child),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.teal.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.teal.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              color: AppTheme.teal,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Transparent by design: GuardianTrack always shows its app icon and an active notification while sharing location, and requires consent on the tracked device.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.badge,
    required this.features,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String badge;
  final List<String> features;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: theme.cardTheme.color ?? Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? const Color(0xFF1F2937) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: accent, size: 26),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              for (final f in features) ...[
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 15, color: accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Continue',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 16, color: accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
