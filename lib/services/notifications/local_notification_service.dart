import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Singleton service wrapping [FlutterLocalNotificationsPlugin] for training,
/// hydration, and recovery reminders.
///
/// All platform channel calls are guarded against [MissingPluginException] so the
/// service remains safe inside headless unit and widget tests.
class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  static const String _channelId = 'runcyra_reminders';
  static const String _channelName = 'RUNCYRA Reminders';
  static const String _channelDescription =
      'Training, recovery, and hydration reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open RUNCYRA',
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    try {
      await _plugin.initialize(settings);
      _initialized = true;
    } on MissingPluginException {
      _initialized = false;
    } catch (e) {
      debugPrint('[LocalNotificationService] initialize failed: $e');
      _initialized = false;
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }

      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macos != null) {
        return await macos.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      return false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[LocalNotificationService] requestPermissions failed: $e');
      return false;
    }
  }

  Future<void> showReminder({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) {
      await initialize();
      if (!_initialized) return;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      macOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    try {
      await _plugin.show(id, title, body, details, payload: payload);
    } on MissingPluginException {
      // No-op in test environments without native plugin bindings.
    } catch (e) {
      debugPrint('[LocalNotificationService] showReminder failed: $e');
    }
  }

  Future<void> cancel(int id) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(id);
    } on MissingPluginException {
      // No-op in tests.
    } catch (e) {
      debugPrint('[LocalNotificationService] cancel failed: $e');
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } on MissingPluginException {
      // No-op in tests.
    } catch (e) {
      debugPrint('[LocalNotificationService] cancelAll failed: $e');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _initialized = false;
  }
}
