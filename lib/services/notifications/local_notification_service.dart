import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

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

  static const NotificationDetails _defaultDetails = NotificationDetails(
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

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _tzInitialized = false;
  bool _permissionGranted = false;
  bool get isInitialized => _initialized;
  bool get hasPermission => _permissionGranted;
  void Function(NotificationResponse)? _onResponse;

  void setResponseHandler(void Function(NotificationResponse)? handler) {
    _onResponse = handler;
  }

  void _ensureTimeZones() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }

  Future<void> initialize({
    void Function(NotificationResponse)? onDidReceiveNotificationResponse,
  }) async {
    if (onDidReceiveNotificationResponse != null) {
      _onResponse = onDidReceiveNotificationResponse;
    }
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }

    _ensureTimeZones();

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
      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (response) {
          _onResponse?.call(response);
        },
      );
      _initialized = true;
    } on MissingPluginException {
      _initialized = false;
    } catch (e) {
      debugPrint('[LocalNotificationService] initialize failed: $e');
      _initialized = false;
    }
  }

  /// Checks the current OS notification permission status without prompting.
  Future<bool> checkPermissions() async {
    if (kIsWeb) return false;
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final opts = await ios.checkPermissions();
        _permissionGranted = opts?.isEnabled ?? false;
        return _permissionGranted;
      }

      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macos != null) {
        final opts = await macos.checkPermissions();
        _permissionGranted = opts?.isEnabled ?? false;
        return _permissionGranted;
      }

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        _permissionGranted = await android.areNotificationsEnabled() ?? false;
        return _permissionGranted;
      }
      return false;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[LocalNotificationService] checkPermissions failed: $e');
      return false;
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
        _permissionGranted =
            await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
        return _permissionGranted;
      }

      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macos != null) {
        _permissionGranted =
            await macos.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
        return _permissionGranted;
      }

      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        _permissionGranted =
            await android.requestNotificationsPermission() ?? false;
        return _permissionGranted;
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

    try {
      await _plugin.show(id, title, body, _defaultDetails, payload: payload);
    } on MissingPluginException {
      // No-op in test environments without native plugin bindings.
    } catch (e) {
      debugPrint('[LocalNotificationService] showReminder failed: $e');
    }
  }

  /// Schedules a local notification at [scheduledAt] (converted to UTC) using
  /// `zonedSchedule`. Safely returns `false` inside headless test environments
  /// without native plugin bindings.
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    bool repeatsDaily = false,
    String? payload,
  }) async {
    if (kIsWeb) return false;
    if (!_initialized) {
      await initialize();
      if (!_initialized) return false;
    }
    _ensureTimeZones();

    if (!_permissionGranted) {
      _permissionGranted = await requestPermissions();
      if (!_permissionGranted) {
        return false;
      }
    }

    final targetUtc = scheduledAt.toUtc();
    if (!repeatsDaily && !targetUtc.isAfter(DateTime.now().toUtc())) {
      return false;
    }
    final tzScheduled = tz.TZDateTime.from(targetUtc, tz.UTC);

    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tzScheduled,
        _defaultDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: repeatsDaily ? DateTimeComponents.time : null,
        payload: payload,
      );
      return true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[LocalNotificationService] scheduleReminder failed: $e');
      return false;
    }
  }

  /// Returns the notification payload that launched the app on a cold start,
  /// or `null` if the app was opened normally or no native plugin is attached.
  Future<String?> getLaunchNotificationPayload() async {
    if (kIsWeb) return null;
    if (!_initialized) {
      await initialize();
      if (!_initialized) return null;
    }
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) {
        return null;
      }
      final payload = details.notificationResponse?.payload;
      if (payload == null || payload.isEmpty) {
        return null;
      }
      return payload;
    } on MissingPluginException {
      return null;
    } catch (e) {
      debugPrint(
        '[LocalNotificationService] getLaunchNotificationPayload failed: $e',
      );
      return null;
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
    _permissionGranted = false;
  }
}
