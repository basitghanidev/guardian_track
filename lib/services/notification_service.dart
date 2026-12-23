import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/constants/app_constants.dart';

/// Handles visible, transparent local notifications (foreground channel setup
/// and incoming family emergency alerts).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    try {
      await _plugin.initialize(settings: initSettings);
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          AppConstants.foregroundChannelId,
          AppConstants.foregroundChannelName,
          description:
              'Shows clearly when GuardianTrack location sharing is active.',
          importance: Importance.low,
        ),
      );

      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          AppConstants.alertsChannelId,
          AppConstants.alertsChannelName,
          description:
              'Important and emergency messages sent between family devices.',
          importance: Importance.high,
        ),
      );

      _initialized = true;
    } catch (_) {
      // Safe fallback in headless tests or unsupported hosts.
    }
  }

  Future<void> showEmergencyAlert({
    required String title,
    required String body,
    int id = AppConstants.alertNotificationId,
  }) async {
    if (!_initialized) await initialize();
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            AppConstants.alertsChannelId,
            AppConstants.alertsChannelName,
            channelDescription: 'Important family alerts and messages.',
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
      );
    } catch (_) {
      // Safe no-op in non-Android environments.
    }
  }
}
