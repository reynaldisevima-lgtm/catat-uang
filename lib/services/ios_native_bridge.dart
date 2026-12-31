import 'dart:convert';

import 'package:flutter/services.dart';

class RawCapturedNotif {
  const RawCapturedNotif({
    required this.packageName,
    required this.title,
    required this.text,
    required this.timestamp,
  });

  final String packageName;
  final String title;
  final String text;
  final DateTime timestamp;
}

class IosNativeBridge {
  static const MethodChannel _channel = MethodChannel('catatuang/native');

  /// Opens camera or photo library and runs on-device OCR (Apple Vision / Android ML Kit).
  /// Returns null if user canceled.
  static Future<String?> scanReceipt({required String source}) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'scanReceipt',
        {'source': source},
      );
      return result;
    } on MissingPluginException {
      throw const NativeBridgeUnavailableException(
        'Kamera/OCR native aktif saat aplikasi dijalankan di iPhone atau Android.',
      );
    } on PlatformException catch (e) {
      throw NativeBridgeException(e.message ?? 'Gagal membaca nota.');
    }
  }

  /// Launches native browser auth session (iOS ASWebAuthenticationSession / Android Chrome Custom Tabs).
  static Future<String?> startWebAuth({
    required String url,
    String callbackScheme = 'catatuang',
  }) async {
    try {
      return await _channel.invokeMethod<String>(
        'startWebAuth',
        {
          'url': url,
          'callbackScheme': callbackScheme,
        },
      );
    } on MissingPluginException {
      throw const NativeBridgeUnavailableException(
        'Login Google native aktif saat aplikasi dijalankan di iPhone atau Android.',
      );
    } on PlatformException catch (e) {
      throw NativeBridgeException(e.message ?? 'Gagal masuk dengan Google.');
    }
  }

  /// Returns true if Android NotificationListenerService access is granted.
  static Future<bool> isNotifListenerEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isNotifListenerEnabled') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android Notification Access system settings.
  static Future<bool> openNotifListenerSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openNotifListenerSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Drains queued bank/e-wallet notifications captured by Android listener or iOS Shortcuts deep link.
  static Future<List<RawCapturedNotif>> drainCapturedBankNotifs() async {
    try {
      final raw =
          await _channel.invokeMethod<String>('getCapturedBankNotifs') ?? '[]';
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = <RawCapturedNotif>[];
      for (final item in decoded.whereType<Map<String, dynamic>>()) {
        final ms = (item['timestampMs'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        list.add(
          RawCapturedNotif(
            packageName: item['packageName'] as String? ?? '',
            title: item['title'] as String? ?? '',
            text: item['text'] as String? ?? '',
            timestamp: DateTime.fromMillisecondsSinceEpoch(ms),
          ),
        );
      }
      if (list.isNotEmpty) {
        await _channel.invokeMethod<bool>('clearCapturedBankNotifs');
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  /// Syncs allowed Android bank/e-wallet package names to native NotificationListenerService.
  static Future<void> setAllowedBankPackages(List<String> packages) async {
    try {
      await _channel.invokeMethod<bool>(
        'setAllowedBankPackages',
        {'packages': packages},
      );
    } catch (_) {}
  }

  static VoidCallback? _onBankNotifCallback;
  static void Function(String)? _onVoicePartialCallback;

  static void _ensureMethodCallHandler() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onBankNotifReceived') {
        _onBankNotifCallback?.call();
      } else if (call.method == 'onVoicePartial') {
        final text = call.arguments as String? ?? '';
        if (text.isNotEmpty) {
          _onVoicePartialCallback?.call(text);
        }
      }
    });
  }

  /// Registers live foreground callback when native captures a new bank notification.
  static void setOnBankNotifReceived(VoidCallback? callback) {
    _onBankNotifCallback = callback;
    _ensureMethodCallHandler();
  }

  /// Registers live partial speech-to-text callback (used on iOS Apple Speech).
  static void setOnVoicePartial(void Function(String)? callback) {
    _onVoicePartialCallback = callback;
    _ensureMethodCallHandler();
  }

  /// Starts native speech-to-text recognition (iOS Apple Speech / Android Google Voice).
  /// Returns the recognized Indonesian text, or null if canceled / silent.
  static Future<String?> startVoiceInput({String locale = 'id-ID'}) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'startVoiceInput',
        {'locale': locale},
      );
      final trimmed = result?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      throw const NativeBridgeUnavailableException(
        'Catat via suara native aktif saat aplikasi dijalankan di iPhone atau Android.',
      );
    } on PlatformException catch (e) {
      throw NativeBridgeException(e.message ?? 'Gagal mengenali suara.');
    }
  }

  /// Stops an active native voice recognition session (iOS).
  static Future<void> stopVoiceInput() async {
    try {
      await _channel.invokeMethod<bool>('stopVoiceInput');
    } catch (_) {}
  }

  /// Requests OS notification permission (iOS UNUserNotificationCenter / Android 13+ POST_NOTIFICATIONS).
  static Future<bool> requestReminderPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestReminderPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules or cancels the daily local reminder notification.
  static Future<bool> scheduleDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
    String title = 'CatatUang',
    String body = 'Sudah catat transaksi hari ini?',
  }) async {
    try {
      return await _channel.invokeMethod<bool>('scheduleDailyReminder', {
            'enabled': enabled,
            'hour': hour,
            'minute': minute,
            'title': title,
            'body': body,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules upcoming one-shot due-date reminders (recurring H-1 & debt H-1).
  static Future<bool> scheduleOneShotReminders(
    List<ScheduledReminderItem> items,
  ) async {
    try {
      return await _channel.invokeMethod<bool>('scheduleOneShotReminders', {
            'items': items.map((e) => e.toJson()).toList(),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Cancels all scheduled daily and one-shot reminders.
  static Future<bool> cancelAllReminders() async {
    try {
      return await _channel.invokeMethod<bool>('cancelAllReminders') ?? false;
    } catch (_) {
      return false;
    }
  }
}

class ScheduledReminderItem {
  const ScheduledReminderItem({
    required this.id,
    required this.title,
    required this.body,
    required this.triggerEpochMs,
  });

  final String id;
  final String title;
  final String body;
  final int triggerEpochMs;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'triggerEpochMs': triggerEpochMs,
      };
}

class NativeBridgeUnavailableException implements Exception {
  const NativeBridgeUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

class NativeBridgeException implements Exception {
  const NativeBridgeException(this.message);
  final String message;

  @override
  String toString() => message;
}
