import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../sms/bank_sms_parser.dart';

class AndroidFlavorInfo {
  final String flavor;
  final bool directSmsSupported;
  final int sdkInt;

  const AndroidFlavorInfo({
    required this.flavor,
    required this.directSmsSupported,
    required this.sdkInt,
  });
}

class AndroidSmsPermissionState {
  final bool supported;
  final bool granted;
  final bool shouldShowRationale;

  const AndroidSmsPermissionState({
    required this.supported,
    required this.granted,
    required this.shouldShowRationale,
  });
}

class AndroidNativeBridge {
  static const MethodChannel _channel = MethodChannel('app.taraz.taraz/native');

  bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void setCallbacks({
    VoidCallback? onNewBackgroundSms,
    ValueChanged<String>? onSharedText,
  }) {
    if (!isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onNewBackgroundSms') {
        onNewBackgroundSms?.call();
      } else if (call.method == 'onSharedText' && call.arguments is String) {
        onSharedText?.call(call.arguments as String);
      }
    });
  }

  Future<AndroidFlavorInfo> getFlavorInfo() async {
    if (!isAndroid) {
      return const AndroidFlavorInfo(flavor: 'web', directSmsSupported: false, sdkInt: 0);
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getFlavorInfo');
      return AndroidFlavorInfo(
        flavor: (res?['flavor'] as String?) ?? 'direct',
        directSmsSupported: (res?['directSmsSupported'] as bool?) ?? false,
        sdkInt: (res?['sdkInt'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const AndroidFlavorInfo(flavor: 'android', directSmsSupported: false, sdkInt: 0);
    }
  }

  Future<String?> consumeSharedText() async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('consumeSharedText');
    } catch (_) {
      return null;
    }
  }

  Future<List<RawCapturedMessage>> drainBackgroundSms() async {
    if (!isAndroid) return const <RawCapturedMessage>[];
    try {
      final rawList = await _channel.invokeListMethod<dynamic>('drainBackgroundSms');
      if (rawList == null) return const <RawCapturedMessage>[];
      return rawList.whereType<Map<dynamic, dynamic>>().map((m) {
        return RawCapturedMessage(
          nativeId: m['nativeId']?.toString(),
          sender: m['sender']?.toString() ?? '',
          rawText: m['rawText']?.toString() ?? '',
          channel: m['channel']?.toString() ?? 'sms_direct',
          receivedAtMs: (m['receivedAtMs'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return const <RawCapturedMessage>[];
    }
  }

  Future<void> ackBackgroundSms(List<String> ids) async {
    if (!isAndroid || ids.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>('ackBackgroundSms', <String, dynamic>{'ids': ids});
    } catch (_) {}
  }

  Future<AndroidSmsPermissionState> getSmsPermissionState() async {
    if (!isAndroid) {
      return const AndroidSmsPermissionState(supported: false, granted: false, shouldShowRationale: false);
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getSmsPermissionState');
      return AndroidSmsPermissionState(
        supported: (res?['supported'] as bool?) ?? false,
        granted: (res?['granted'] as bool?) ?? false,
        shouldShowRationale: (res?['shouldShowRationale'] as bool?) ?? false,
      );
    } catch (_) {
      return const AndroidSmsPermissionState(supported: false, granted: false, shouldShowRationale: false);
    }
  }

  Future<bool> requestSmsPermissions() async {
    if (!isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('requestSmsPermissions')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<RawCapturedMessage>> scanInboxSms({int daysBack = 30}) async {
    if (!isAndroid) return const <RawCapturedMessage>[];
    try {
      final rawList = await _channel.invokeListMethod<dynamic>(
        'scanInboxSms',
        <String, dynamic>{'daysBack': daysBack},
      );
      if (rawList == null) return const <RawCapturedMessage>[];
      return rawList.whereType<Map<dynamic, dynamic>>().map((m) {
        return RawCapturedMessage(
          sender: m['sender']?.toString() ?? '',
          rawText: m['rawText']?.toString() ?? '',
          channel: 'sms_direct',
          receivedAtMs: (m['receivedAtMs'] as num?)?.toInt() ?? 0,
        );
      }).toList();
    } catch (_) {
      return const <RawCapturedMessage>[];
    }
  }

  Future<bool> isNotificationAccessEnabled() async {
    if (!isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('isNotificationAccessEnabled')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNotificationAccessSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openNotificationAccessSettings');
    } catch (_) {}
  }

  Future<void> openAppSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } catch (_) {}
  }

  Future<void> setSecureScreen(bool enabled) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setSecureScreen', <String, dynamic>{'enabled': enabled});
    } catch (_) {}
  }

  Future<void> postLocalNotification(String title, String body) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('postLocalNotification', <String, dynamic>{
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }
}
