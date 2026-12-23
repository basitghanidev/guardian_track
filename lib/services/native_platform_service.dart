import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';

class IncomingSmsEvent {
  const IncomingSmsEvent({
    required this.sender,
    required this.body,
    required this.timestampMs,
  });

  final String sender;
  final String body;
  final int timestampMs;

  factory IncomingSmsEvent.fromMap(Map<dynamic, dynamic> map) {
    return IncomingSmsEvent(
      sender: map['sender'] as String? ?? '',
      body: map['body'] as String? ?? '',
      timestampMs: (map['timestampMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}

/// Bridge to native Kotlin `MainActivity.kt` for SMS send/receive and
/// Android / Vivo Funtouch OS settings intents.
class NativePlatformService {
  static const MethodChannel _channel =
      MethodChannel(AppConstants.nativeMethodChannel);
  static const EventChannel _smsEventChannel =
      EventChannel(AppConstants.smsEventChannel);

  Stream<IncomingSmsEvent>? _smsStream;

  Stream<IncomingSmsEvent> get smsEvents {
    if (kIsWeb) return const Stream.empty();
    _smsStream ??= _smsEventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => IncomingSmsEvent.fromMap(event as Map<dynamic, dynamic>));
    return _smsStream!;
  }

  Future<bool> sendSms({
    required String phoneNumber,
    required String message,
  }) async {
    if (kIsWeb) return false;
    final result = await _channel.invokeMethod<bool>('sendSms', {
      'phone': phoneNumber,
      'message': message,
    });
    return result ?? false;
  }

  Future<IncomingSmsEvent?> getPendingSmsReply() async {
    if (kIsWeb) return null;
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getPendingSmsReply');
      if (result == null) return null;
      return IncomingSmsEvent.fromMap(result);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPendingSmsReply() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('clearPendingSmsReply');
    } catch (_) {
      // Safe no-op on non-Android platforms or tests.
    }
  }

  Future<List<Map<String, dynamic>>> drainPendingNativeAudits() async {
    if (kIsWeb) return const [];
    try {
      final result =
          await _channel.invokeListMethod<dynamic>('drainPendingNativeAudits');
      if (result == null) return const [];
      return result
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openBatteryOptimizationSettings() async {
    if (kIsWeb) return false;
    try {
      return await _channel
              .invokeMethod<bool>('openBatteryOptimizationSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppInfoSettings() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('openAppInfoSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openVivoAutostartSettings() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('openVivoAutostartSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String> getDeviceManufacturer() async {
    if (kIsWeb) return 'Web Browser';
    try {
      return await _channel.invokeMethod<String>('getDeviceManufacturer') ??
          'Android';
    } catch (_) {
      return 'Android';
    }
  }
}
