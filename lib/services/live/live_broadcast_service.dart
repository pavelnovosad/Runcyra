import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/live/live_runner_state.dart';
import '../privacy/privacy_geofence_service.dart';
import 'live_notification_service.dart';

/// Service responsible for broadcasting live running telemetry from the active runner's phone.
class LiveBroadcastService extends ChangeNotifier {
  static final LiveBroadcastService _instance =
      LiveBroadcastService._internal();
  static LiveBroadcastService get instance => _instance;

  LiveBroadcastService._internal();

  static const String _prefPrivacyKey = 'live_run_sharing_privacy';

  LiveSharingPrivacy _privacy = LiveSharingPrivacy.off;
  bool _isBroadcasting = false;
  String? _currentUserId;
  String? _currentUserName;
  String? _currentUserAvatar;
  String _currentWorkoutName = 'Trénink';

  Timer? _heartbeatTimer;

  static const int maxBreadcrumbs = 240;
  static const double _minCoordDeltaDegrees = 1e-6;

  LiveRunnerState? _latestState;
  final List<LiveRoutePoint> _accumulatedBreadcrumbs = [];
  List<LiveRoutePoint> _cachedBreadcrumbsSnapshot = const [];
  final StreamController<LiveCheerEvent> _cheerStreamController =
      StreamController<LiveCheerEvent>.broadcast();
  bool _hasInitializedGeofenceSession = false;

  // Getters
  LiveSharingPrivacy get privacy => _privacy;
  bool get isBroadcasting => _isBroadcasting;
  LiveRunnerState? get latestState => _latestState;
  Stream<LiveCheerEvent> get onCheerReceived => _cheerStreamController.stream;

  /// Initialize privacy preference from storage
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefPrivacyKey);
      if (saved != null) {
        _privacy = LiveSharingPrivacy.fromString(saved);
      }
    } catch (e) {
      debugPrint('[LiveBroadcastService] Error loading privacy: $e');
    }
  }

  /// Change live sharing privacy setting
  Future<void> setPrivacy(LiveSharingPrivacy privacy) async {
    _privacy = privacy;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefPrivacyKey, privacy.name);
    } catch (e) {
      debugPrint('[LiveBroadcastService] Error saving privacy: $e');
    }
  }

  /// Start live broadcasting for the current workout session.
  ///
  /// If privacy is set to [LiveSharingPrivacy.off], live streaming is suppressed.
  Future<bool> startBroadcast({
    required String userId,
    required String userName,
    String? avatarUrl,
    String workoutName = 'Trénink',
    List<LiveWorkoutStepSummary> planSteps = const [],
    int batteryLevel = 90,
  }) async {
    if (_privacy == LiveSharingPrivacy.off) {
      debugPrint('[LiveBroadcastService] Broadcast skipped: privacy is OFF');
      return false;
    }

    _currentUserId = userId;
    _currentUserName = userName;
    _currentUserAvatar = avatarUrl;
    _currentWorkoutName = workoutName;
    _accumulatedBreadcrumbs.clear();
    _cachedBreadcrumbsSnapshot = const [];
    _hasInitializedGeofenceSession = false;
    await PrivacyGeofenceService.instance.init();

    _isBroadcasting = true;
    notifyListeners();

    // 1. Send silent push notification to friends/coach
    unawaited(
      LiveNotificationService.instance.notifyFriendsRunStarted(
        runnerId: userId,
        runnerName: userName,
        workoutName: workoutName,
        privacy: _privacy,
      ),
    );

    // 2. Setup periodic heartbeat (every 6 seconds) to ensure fresh packets
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (_isBroadcasting && _latestState != null) {
        _dispatchBroadcastPacket(_latestState!);
      }
    });

    return true;
  }

  /// Update telemetry and send a lightweight JSON payload over WebSocket.
  void updateTelemetry({
    required double latitude,
    required double longitude,
    double? altitude,
    double speedKmh = 0.0,
    required double paceSecondsPerKm,
    int? heartRate,
    int? cadence,
    required String currentStepName,
    int currentStepIndex = 0,
    int totalSteps = 1,
    double? stepRemainingMeters,
    int? stepRemainingSeconds,
    double totalDistanceMeters = 0.0,
    int elapsedSeconds = 0,
    bool isFastInterval = false,
    int batteryLevel = 88,
    List<LiveWorkoutStepSummary> planSteps = const [],
  }) {
    if (!_isBroadcasting || _currentUserId == null) return;

    // 1. Initialize privacy geofence on first GPS fix of this session
    if (!_hasInitializedGeofenceSession) {
      PrivacyGeofenceService.instance.resetBroadcastSession(
        initialLat: latitude,
        initialLng: longitude,
      );
      _hasInitializedGeofenceSession = true;
    }

    // 2. Evaluate geofence privacy check
    final geofenceCheck = PrivacyGeofenceService.instance.processLiveCoordinate(
      latitude: latitude,
      longitude: longitude,
    );

    // End-of-run protection: Disconnect stream immediately when returning home!
    if (geofenceCheck.shouldAutoStopBroadcast) {
      debugPrint(
        '[LiveBroadcastService] Runner returned into safe home perimeter (<100m). Auto-stopping broadcast.',
      );
      unawaited(stopBroadcast());
      return;
    }

    // Privacy suppression: Mask coordinates while inside 100m safe perimeter
    if (!geofenceCheck.canBroadcastCoordinate) {
      final maskedState = LiveRunnerState(
        userId: _currentUserId!,
        userName: _currentUserName ?? 'Běžec',
        avatarUrl: _currentUserAvatar,
        latitude: 0.0,
        longitude: 0.0,
        altitude: altitude,
        bearing: 0.0,
        speedKmh: speedKmh,
        paceSecondsPerKm: paceSecondsPerKm,
        heartRate: heartRate,
        cadence: cadence,
        currentStepName: currentStepName,
        currentStepIndex: currentStepIndex,
        totalSteps: totalSteps,
        stepRemainingMeters: stepRemainingMeters,
        stepRemainingSeconds: stepRemainingSeconds,
        totalDistanceMeters: totalDistanceMeters,
        elapsedSeconds: elapsedSeconds,
        batteryLevel: batteryLevel,
        isFastInterval: isFastInterval,
        workoutName: _currentWorkoutName,
        planSteps: planSteps,
        recentBreadcrumbs: const [],
        timestamp: DateTime.now(),
        isInPrivacyZone: true,
        privacyZoneMessage:
            geofenceCheck.displayMessage ??
            '🔴 Běžec vyrazil na trénink (čeká se na opuštění bezpečné zóny)...',
      );

      _latestState = maskedState;
      _dispatchBroadcastPacket(maskedState);
      notifyListeners();
      return;
    }

    // Calculate heading bearing from previous point if available
    double bearing = 0.0;
    if (_latestState != null && _latestState!.latitude != 0.0) {
      bearing = _calculateBearing(
        _latestState!.latitude,
        _latestState!.longitude,
        latitude,
        longitude,
      );
    }

    final lastPoint = _accumulatedBreadcrumbs.isNotEmpty
        ? _accumulatedBreadcrumbs.last
        : null;
    final moved =
        lastPoint == null ||
        (lastPoint.latitude - latitude).abs() >= _minCoordDeltaDegrees ||
        (lastPoint.longitude - longitude).abs() >= _minCoordDeltaDegrees;
    if (moved) {
      final point = LiveRoutePoint(
        latitude: latitude,
        longitude: longitude,
        isFastInterval: isFastInterval,
        paceSecondsPerKm: paceSecondsPerKm,
        heartRate: heartRate,
        timestamp: DateTime.now(),
      );
      _accumulatedBreadcrumbs.add(point);
      if (_accumulatedBreadcrumbs.length > maxBreadcrumbs) {
        _accumulatedBreadcrumbs.removeRange(
          0,
          _accumulatedBreadcrumbs.length - maxBreadcrumbs,
        );
      }
      _cachedBreadcrumbsSnapshot = List.unmodifiable(_accumulatedBreadcrumbs);
    }

    final state = LiveRunnerState(
      userId: _currentUserId!,
      userName: _currentUserName ?? 'Běžec',
      avatarUrl: _currentUserAvatar,
      latitude: latitude,
      longitude: longitude,
      altitude: altitude,
      bearing: bearing,
      speedKmh: speedKmh,
      paceSecondsPerKm: paceSecondsPerKm,
      heartRate: heartRate,
      cadence: cadence,
      currentStepName: currentStepName,
      currentStepIndex: currentStepIndex,
      totalSteps: totalSteps,
      stepRemainingMeters: stepRemainingMeters,
      stepRemainingSeconds: stepRemainingSeconds,
      totalDistanceMeters: totalDistanceMeters,
      elapsedSeconds: elapsedSeconds,
      batteryLevel: batteryLevel,
      isFastInterval: isFastInterval,
      workoutName: _currentWorkoutName,
      planSteps: planSteps,
      recentBreadcrumbs: _cachedBreadcrumbsSnapshot,
      timestamp: DateTime.now(),
    );

    _latestState = state;
    _dispatchBroadcastPacket(state);
    notifyListeners();
  }

  /// Dispatches the live telemetry packet in local broadcast mode.
  void _dispatchBroadcastPacket(LiveRunnerState state) {
    // Local broadcast state is kept in _latestState and exposed to listeners.
  }

  /// Synchronously cancels timers and clears active broadcast state on sign-out.
  void clearCache() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _isBroadcasting = false;
    _hasInitializedGeofenceSession = false;
    _latestState = null;
    _accumulatedBreadcrumbs.clear();
    _cachedBreadcrumbsSnapshot = const [];
    _currentUserId = null;
    notifyListeners();
  }

  /// Stops active broadcasts and clears all live breadcrumbs for sign-out.
  Future<void> resetForSignOut() async {
    clearCache();
  }

  /// Stop broadcasting immediately when workout is saved or discarded.
  ///
  /// Clears all broadcast resources.
  Future<void> stopBroadcast() async {
    if (!_isBroadcasting) return;

    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _isBroadcasting = false;

    _latestState = null;
    _accumulatedBreadcrumbs.clear();
    _cachedBreadcrumbsSnapshot = const [];
    _currentUserId = null;

    notifyListeners();
    debugPrint(
      '[LiveBroadcastService] Broadcast safely stopped. Zero data shared.',
    );
  }

  /// Calculates navigational bearing in degrees (0..360) between two coordinates
  double _calculateBearing(double lat1, double lon1, double lat2, double lon2) {
    if (lat1 == lat2 && lon1 == lon2) return 0.0;
    final phi1 = lat1 * (math.pi / 180.0);
    final phi2 = lat2 * (math.pi / 180.0);
    final deltaLambda = (lon2 - lon1) * (math.pi / 180.0);

    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x =
        math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final theta = math.atan2(y, x);
    final bearing = (theta * (180.0 / math.pi) + 360.0) % 360.0;
    return bearing;
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _cheerStreamController.close();
    super.dispose();
  }
}
