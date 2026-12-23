import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Service managing Apple ActivityKit Live Activities and Dynamic Island
/// for active running workouts.
///
/// Communicates with native iOS Runner via MethodChannel `runcyra/live_activity`.
class LiveActivityService {
  LiveActivityService._({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('runcyra/live_activity');

  static final LiveActivityService instance = LiveActivityService._();

  @visibleForTesting
  static LiveActivityService createForTesting(MethodChannel testChannel) {
    return LiveActivityService._(channel: testChannel);
  }

  final MethodChannel _channel;

  bool _isActive = false;
  String? _currentActivityId;
  DateTime? _activityStartTime;
  double _lastDistanceKm = 0.0;
  String _lastPace = '--:--';
  int _lastHeartRate = 0;
  int _lastHeartRateZone = 1;
  bool _isPaused = false;
  bool _updateChannelUnavailable = false;

  /// Whether a Live Activity is currently active on the Lock Screen / Dynamic Island.
  bool get isActive => _isActive;

  /// ID returned by native ActivityKit if available.
  String? get currentActivityId => _currentActivityId;

  DateTime? get activityStartTime => _activityStartTime;
  double get lastDistanceKm => _lastDistanceKm;
  String get lastPace => _lastPace;
  int get lastHeartRate => _lastHeartRate;
  int get lastHeartRateZone => _lastHeartRateZone;
  bool get isPaused => _isPaused;

  bool get _isIOS {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Checks if Live Activities are supported and enabled on the current device.
  Future<bool> isSupported() async {
    if (!_isIOS) return false;
    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      return supported ?? false;
    } on PlatformException catch (e) {
      debugPrint('[LiveActivityService] isSupported failed: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Starts a Live Activity for a running session.
  ///
  /// Displays running metrics on the Lock Screen banner and Dynamic Island.
  Future<bool> startRunningActivity({
    required String activityType,
    required double distanceKm,
    required String pace,
    required int heartRateZone,
    required int heartRate,
    required DateTime startTime,
    double? targetPaceSeconds,
    String? athleteName,
    String? currentIntervalLabel,
    String? latestCheer,
  }) async {
    _activityStartTime = startTime;
    _lastDistanceKm = distanceKm;
    _lastPace = pace;
    _lastHeartRateZone = heartRateZone.clamp(1, 5);
    _lastHeartRate = heartRate;
    _isPaused = false;

    if (!_isIOS) {
      _isActive = true;
      return true;
    }

    try {
      final result = await _channel
          .invokeMethod<Map<Object?, Object?>>('startRunningActivity', {
            'activityType': activityType,
            'athleteName': athleteName ?? 'RunCyra Runner',
            'distanceKm': distanceKm,
            'pace': pace,
            'heartRateZone': _lastHeartRateZone,
            'heartRate': heartRate,
            'startTimeEpochMs': startTime.millisecondsSinceEpoch,
            'isPaused': false,
            'targetPaceSeconds': targetPaceSeconds,
            'currentIntervalLabel': ?currentIntervalLabel,
            'latestCheer': ?latestCheer,
          });

      final success = result?['success'] as bool? ?? false;
      _currentActivityId = result?['activityId'] as String?;
      _isActive = success;
      debugPrint(
        '[LiveActivityService] Started Live Activity: id=$_currentActivityId success=$success',
      );
      return success;
    } on PlatformException catch (e) {
      debugPrint(
        '[LiveActivityService] Failed to start Live Activity: ${e.message}',
      );
      _isActive = false;
      return false;
    } on MissingPluginException {
      debugPrint(
        '[LiveActivityService] Native plugin not available (mock mode enabled)',
      );
      _isActive = true;
      return true;
    } catch (e) {
      debugPrint(
        '[LiveActivityService] Unexpected error starting activity: $e',
      );
      _isActive = false;
      return false;
    }
  }

  /// Updates real-time workout telemetry on the Lock Screen and Dynamic Island.
  Future<bool> updateRunningActivity({
    required double distanceKm,
    required String pace,
    required int heartRateZone,
    required int heartRate,
    required String formattedDuration,
    required bool isPaused,
    double? targetPaceSeconds,
    String? currentIntervalLabel,
    String? latestCheer,
  }) async {
    _lastDistanceKm = distanceKm;
    _lastPace = pace;
    _lastHeartRateZone = heartRateZone.clamp(1, 5);
    _lastHeartRate = heartRate;
    _isPaused = isPaused;

    if (!_isActive) return false;
    if (_updateChannelUnavailable) return false;
    if (!_isIOS) return true;

    try {
      final success = await _channel
          .invokeMethod<bool>('updateRunningActivity', {
            'activityId': _currentActivityId,
            'distanceKm': distanceKm,
            'pace': pace,
            'heartRateZone': _lastHeartRateZone,
            'heartRate': heartRate,
            'formattedDuration': formattedDuration,
            'isPaused': isPaused,
            'targetPaceSeconds': targetPaceSeconds,
            'currentIntervalLabel': ?currentIntervalLabel,
            'latestCheer': ?latestCheer,
          });
      return success ?? false;
    } on PlatformException catch (e) {
      debugPrint(
        '[LiveActivityService] Failed to update Live Activity: ${e.message}',
      );
      return false;
    } on MissingPluginException {
      _updateChannelUnavailable = true;
      return false;
    } catch (e) {
      debugPrint(
        '[LiveActivityService] Unexpected error updating activity: $e',
      );
      return false;
    }
  }

  /// Terminates the current Live Activity with a chosen dismissal policy.
  ///
  /// [dismissalPolicy] can be 'default' (retained on Lock Screen briefly) or 'immediate'.
  Future<bool> stopRunningActivity({
    String dismissalPolicy = 'default',
    double? finalDistanceKm,
    String? finalDuration,
    String? finalAveragePace,
    bool forceDismiss = false,
  }) async {
    if (!_isActive && !forceDismiss) return true;

    final wasActive = _isActive;
    _isActive = false;

    if (!_isIOS) {
      _currentActivityId = null;
      return wasActive || forceDismiss;
    }

    try {
      final success = await _channel.invokeMethod<bool>('stopRunningActivity', {
        'activityId': _currentActivityId,
        'dismissalPolicy': dismissalPolicy,
        'finalDistanceKm': finalDistanceKm ?? _lastDistanceKm,
        'finalDuration': finalDuration,
        'finalAveragePace': finalAveragePace ?? _lastPace,
      });
      _currentActivityId = null;
      debugPrint('[LiveActivityService] Ended Live Activity');
      return success ?? true;
    } on PlatformException catch (e) {
      debugPrint(
        '[LiveActivityService] Failed to stop Live Activity: ${e.message}',
      );
      _currentActivityId = null;
      return false;
    } on MissingPluginException {
      _currentActivityId = null;
      return true;
    } catch (e) {
      debugPrint(
        '[LiveActivityService] Unexpected error stopping activity: $e',
      );
      _currentActivityId = null;
      return false;
    }
  }

  /// Synchronously resets cached Live Activity state on sign-out.
  void clearCache() {
    _isActive = false;
    _currentActivityId = null;
    _activityStartTime = null;
    _lastDistanceKm = 0.0;
    _lastPace = '--:--';
    _lastHeartRate = 0;
    _lastHeartRateZone = 1;
    _isPaused = false;
  }

  /// Ends any running Live Activity and clears cached state for sign-out.
  /// Always dispatches native dismissal on iOS even if [clearCache] ran first.
  Future<void> resetForSignOut() async {
    await stopRunningActivity(dismissalPolicy: 'immediate', forceDismiss: true);
    clearCache();
  }

  /// Resolves an appropriate Heart Rate zone (1 to 5) given current BPM and estimated Max HR.
  static int calculateHeartRateZone(int currentBpm, {int maxHr = 190}) {
    if (currentBpm <= 0) return 1;
    final percentage = currentBpm / maxHr;
    if (percentage < 0.60) return 1;
    if (percentage < 0.70) return 2;
    if (percentage < 0.80) return 3;
    if (percentage < 0.90) return 4;
    return 5;
  }
}
