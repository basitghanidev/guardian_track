import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'controllers/tracker_controller.dart';
import 'controllers/viewer_controller.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'models/app_role.dart';
import 'screens/role_selection_screen.dart';
import 'screens/tracker/child_consent_screen.dart';
import 'screens/tracker/tracker_home_screen.dart';
import 'screens/viewer/viewer_dashboard_screen.dart';
import 'services/background_tracker_service.dart';
import 'services/device_info_service.dart';
import 'services/firebase_sync_service.dart';
import 'services/local_db_service.dart';
import 'services/location_service.dart';
import 'services/native_platform_service.dart';
import 'services/notification_service.dart';
import 'services/permission_service.dart';
import 'services/preferences_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await NotificationService.instance.initialize();
  }
  await FirebaseSyncService.initialize();
  if (!kIsWeb) {
    await BackgroundTrackerService.instance.configure();
  }

  final prefs = await PreferencesService.create();
  runApp(GuardianTrackApp(prefsService: prefs));
}

class GuardianTrackApp extends StatefulWidget {
  const GuardianTrackApp({
    super.key,
    required this.prefsService,
  });

  final PreferencesService prefsService;

  @override
  State<GuardianTrackApp> createState() => _GuardianTrackAppState();
}

class _GuardianTrackAppState extends State<GuardianTrackApp> {
  final ValueNotifier<ThemeMode> _themeMode = ValueNotifier(ThemeMode.system);

  @override
  void dispose() {
    _themeMode.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    final current = _themeMode.value;
    if (current == ThemeMode.dark) {
      _themeMode.value = ThemeMode.light;
    } else {
      _themeMode.value = ThemeMode.dark;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          home: _AppRoot(
            prefsService: widget.prefsService,
            onToggleTheme: _toggleTheme,
            isDarkMode: mode == ThemeMode.dark,
          ),
        );
      },
    );
  }
}

class _AppRoot extends StatefulWidget {
  const _AppRoot({
    required this.prefsService,
    required this.onToggleTheme,
    required this.isDarkMode,
  });

  final PreferencesService prefsService;
  final VoidCallback onToggleTheme;
  final bool isDarkMode;

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  AppRole _role = AppRole.unset;
  bool _loading = true;
  TrackerController? _trackerController;
  ViewerController? _viewerController;

  @override
  void initState() {
    super.initState();
    _bootstrapRole();
  }

  Future<void> _bootstrapRole() async {
    if (kIsWeb) {
      // Web serves as the Parent / Viewer dashboard directly.
      await _activateRole(AppRole.parent, persist: false);
    } else {
      final settings = await widget.prefsService.loadSettings();
      await _activateRole(settings.role, persist: false);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _activateRole(AppRole role, {bool persist = true}) async {
    if (persist) {
      await widget.prefsService.setRole(role);
    }

    _trackerController?.dispose();
    _trackerController = null;
    _viewerController?.dispose();
    _viewerController = null;

    if (role == AppRole.child) {
      final controller = TrackerController(
        prefsService: widget.prefsService,
        localDbService: LocalDbService(),
        firebaseSyncService: FirebaseSyncService(),
        locationService: LocationService(),
        deviceInfoService: DeviceInfoService(),
        nativeService: NativePlatformService(),
        permissionService: PermissionService(),
      );
      await controller.initialize();
      _trackerController = controller;
    } else if (role == AppRole.parent) {
      final controller = ViewerController(
        prefsService: widget.prefsService,
        firebaseSyncService: FirebaseSyncService(),
        nativeService: NativePlatformService(),
        permissionService: PermissionService(),
      );
      await controller.initialize();
      _viewerController = controller;
    }

    if (mounted) {
      setState(() => _role = role);
    } else {
      _role = role;
    }
  }

  Future<void> _switchRole() async {
    if (_trackerController?.isTrackingActive == true) {
      await _trackerController?.toggleTracking(false);
    }
    await _activateRole(AppRole.unset, persist: true);
  }

  @override
  void dispose() {
    _trackerController?.dispose();
    _viewerController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return switch (_role) {
      AppRole.unset => RoleSelectionScreen(
          onRoleSelected: (role) => _activateRole(role),
        ),
      AppRole.parent => ViewerDashboardScreen(
          controller: _viewerController!,
          onSwitchRole: _switchRole,
          onToggleTheme: widget.onToggleTheme,
          isDarkMode: widget.isDarkMode,
        ),
      AppRole.child => ListenableBuilder(
          listenable: _trackerController!,
          builder: (context, _) {
            final accepted =
                _trackerController!.settings?.consentAccepted ?? false;
            if (!accepted) {
              return ChildConsentScreen(
                controller: _trackerController!,
                onBackToRoles: _switchRole,
              );
            }
            return TrackerHomeScreen(
              controller: _trackerController!,
              onSwitchRole: _switchRole,
            );
          },
        ),
    };
  }
}
