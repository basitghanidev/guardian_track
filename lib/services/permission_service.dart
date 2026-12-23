import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionSnapshot {
  const PermissionSnapshot({
    required this.locationWhenInUse,
    required this.locationAlways,
    required this.sms,
    required this.notifications,
  });

  final bool locationWhenInUse;
  final bool locationAlways;
  final bool sms;
  final bool notifications;

  bool get hasMinimumTracking => locationWhenInUse;
  bool get allGranted =>
      locationWhenInUse && locationAlways && sms && notifications;
}

class PermissionService {
  Future<PermissionSnapshot> checkAll() async {
    if (kIsWeb) {
      return const PermissionSnapshot(
        locationWhenInUse: false,
        locationAlways: false,
        sms: false,
        notifications: false,
      );
    }
    final loc = await Permission.locationWhenInUse.status;
    final bgLoc = await Permission.locationAlways.status;
    final sms = await Permission.sms.status;
    final notif = await Permission.notification.status;

    return PermissionSnapshot(
      locationWhenInUse: loc.isGranted,
      locationAlways: bgLoc.isGranted,
      sms: sms.isGranted,
      notifications: notif.isGranted,
    );
  }

  Future<PermissionSnapshot> requestTrackerPermissions() async {
    if (kIsWeb) return checkAll();
    // Request in Android-compliant order: notifications -> foreground location -> background location -> SMS.
    await Permission.notification.request();
    final fgLoc = await Permission.locationWhenInUse.request();
    if (fgLoc.isGranted) {
      await Permission.locationAlways.request();
    }
    await Permission.sms.request();
    return checkAll();
  }

  Future<bool> requestSmsPermission() async {
    if (kIsWeb) return false;
    final status = await Permission.sms.request();
    return status.isGranted;
  }

  Future<bool> requestNotificationPermission() async {
    if (kIsWeb) return false;
    final status = await Permission.notification.request();
    return status.isGranted;
  }
}
