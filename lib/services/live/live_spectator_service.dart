import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../models/live/live_runner_state.dart';
import '../haptic_service.dart';

/// Service managing real-time spectator feeds and presence of active runners.
class LiveSpectatorService extends ChangeNotifier {
  static final LiveSpectatorService _instance =
      LiveSpectatorService._internal();
  static LiveSpectatorService get instance => _instance;

  LiveSpectatorService._internal() {
    _initializePresenceListener();
  }

  final Map<String, LiveRunnerSummary> _realActiveRunners = {};
  final List<LiveRunnerSummary> _demoRunners = [];

  // Disabled by default so real users never see fake data unless explicitly turned on
  bool _isDemoModeEnabled = false;

  final StreamController<List<LiveRunnerSummary>> _runnersStreamController =
      StreamController<List<LiveRunnerSummary>>.broadcast();

  // Active runner state streams per runnerId
  final Map<String, StreamController<LiveRunnerState>> _runnerStateControllers =
      {};
  final Map<String, Timer> _activeSimulations = {};
  final Map<String, List<LiveRoutePoint>> _cachedBreadcrumbs = {};

  /// Current list of active runners currently training
  List<LiveRunnerSummary> get activeRunners {
    if (_realActiveRunners.isNotEmpty) {
      return _realActiveRunners.values.toList();
    }
    return _isDemoModeEnabled ? List.unmodifiable(_demoRunners) : const [];
  }

  /// Number of friends currently training (X in `Live Training (X)`)
  int get activeRunnerCount => activeRunners.length;

  /// Stream of active runners updating when presence changes
  Stream<List<LiveRunnerSummary>> get activeRunnersStream =>
      _runnersStreamController.stream;

  bool get isDemoModeEnabled => _isDemoModeEnabled;
  void setDemoMode(bool enabled) {
    if (enabled && _demoRunners.isEmpty) {
      seedDemoRunnersForTesting();
      return;
    }
    _isDemoModeEnabled = enabled;
    _emitRunners();
  }

  /// Initialize presence listener in local/demo mode.
  void _initializePresenceListener() {
    _emitRunners();
  }

  void _emitRunners() {
    _runnersStreamController.add(activeRunners);
    notifyListeners();
  }

  /// Subscribe to a specific runner's live broadcast feed.
  ///
  /// Returns a stream of [LiveRunnerState] that yields whenever the runner
  /// broadcasts a new location packet (every 5–8 seconds).
  Stream<LiveRunnerState> subscribeToRunner(String runnerId) {
    if (_runnerStateControllers.containsKey(runnerId)) {
      return _runnerStateControllers[runnerId]!.stream;
    }

    final controller = StreamController<LiveRunnerState>.broadcast(
      onCancel: () {
        _cleanupSpectatorSubscription(runnerId);
      },
    );
    _runnerStateControllers[runnerId] = controller;
    _cachedBreadcrumbs[runnerId] = [];

    if (_isDemoRunnerId(runnerId)) {
      // Start realistic simulation for track/trail demo runner
      _startRunnerSimulation(runnerId, controller);
    }

    return controller.stream;
  }

  bool _isDemoRunnerId(String runnerId) {
    return runnerId.startsWith('demo_');
  }

  /// Sends a real-time cheer to the runner.
  Future<bool> sendCheer({
    required String runnerId,
    required LiveCheerType type,
    required String senderId,
    required String senderName,
    String? message,
  }) async {
    if (!_isDemoRunnerId(runnerId)) {
      debugPrint(
        '[LiveSpectatorService] Cheer skipped: backend not wired for $runnerId',
      );
      return false;
    }
    HapticService.selection();

    debugPrint(
      '[LiveSpectatorService] Cheer simulated -> ${type.emoji} to $runnerId',
    );
    return true;
  }

  void _cleanupSpectatorSubscription(String runnerId) {
    _activeSimulations[runnerId]?.cancel();
    _activeSimulations.remove(runnerId);

    _runnerStateControllers[runnerId]?.close();
    _runnerStateControllers.remove(runnerId);
    _cachedBreadcrumbs.remove(runnerId);
  }

  // ===========================================================================
  // REALISTIC RUNNER SIMULATION (STADIUM 400M OVAL & TRAIL)
  // ===========================================================================

  void _startRunnerSimulation(
    String runnerId,
    StreamController<LiveRunnerState> controller,
  ) {
    _activeSimulations[runnerId]?.cancel();

    // Find demo summary
    final demoSummary = _demoRunners.firstWhere(
      (r) => r.userId == runnerId,
      orElse: () => _demoRunners.first,
    );

    final isTrackRunner = runnerId == 'demo_petr' || runnerId == 'demo_jakub';

    // Stadium center: Stadion Přátelství, Strahov, Praha
    const trackCenterLat = 50.07925;
    const trackCenterLng = 14.38885;

    // Trail center: Stromovka Park, Praha
    const trailCenterLat = 50.10540;
    const trailCenterLng = 14.41780;

    double lapDistanceMeters = 0.0;
    int tickCount = 0;
    int stepIndex = isTrackRunner ? 3 : 1; // 4. úsek (index 3)
    final planSteps = isTrackRunner
        ? _buildTrackPlanSteps()
        : _buildTrailPlanSteps();

    // Pre-populate realistic historical breadcrumbs so the track already has a trail!
    final breadcrumbs = <LiveRoutePoint>[];
    final historySteps = 30;
    for (int i = historySteps; i >= 1; i--) {
      final histDist = (historySteps - i) * 22.0;
      final coords = isTrackRunner
          ? _getTrackOvalCoordinates(trackCenterLat, trackCenterLng, histDist)
          : _getTrailCoordinates(trailCenterLat, trailCenterLng, histDist);
      final isWork = (histDist % 600) < 400;
      breadcrumbs.add(
        LiveRoutePoint(
          latitude: coords.latitude,
          longitude: coords.longitude,
          isFastInterval: isWork,
          paceSecondsPerKm: isWork ? 232.0 : 330.0,
          heartRate: isWork ? 168 : 138,
          timestamp: DateTime.now().subtract(Duration(seconds: i * 5)),
        ),
      );
    }
    _cachedBreadcrumbs[runnerId] = breadcrumbs;

    // Emit initial packet
    final initialCoords = breadcrumbs.isNotEmpty
        ? LatLng(breadcrumbs.last.latitude, breadcrumbs.last.longitude)
        : (isTrackRunner
              ? const LatLng(trackCenterLat, trackCenterLng)
              : const LatLng(trailCenterLat, trailCenterLng));

    controller.add(
      LiveRunnerState(
        userId: demoSummary.userId,
        userName: demoSummary.userName,
        avatarUrl: demoSummary.avatarUrl,
        latitude: initialCoords.latitude,
        longitude: initialCoords.longitude,
        altitude: 235.0,
        bearing: 85.0,
        speedKmh: 15.5,
        paceSecondsPerKm: 232.0, // 3:52/km
        heartRate: 168,
        cadence: 184,
        currentStepName: planSteps[stepIndex].name,
        currentStepIndex: stepIndex,
        totalSteps: planSteps.length,
        stepRemainingMeters: 420.0,
        stepRemainingSeconds: null,
        totalDistanceMeters: 4580.0,
        elapsedSeconds: 1140, // 19:00
        batteryLevel: 84,
        isFastInterval: true,
        workoutName: isTrackRunner ? 'Intervaly 6×1000m' : 'Tempový běh 8km',
        planSteps: planSteps,
        recentBreadcrumbs: List.unmodifiable(breadcrumbs),
        timestamp: DateTime.now(),
      ),
    );

    // Periodic live simulation updates every 4 seconds
    _activeSimulations[runnerId] = Timer.periodic(const Duration(seconds: 4), (
      timer,
    ) {
      if (controller.isClosed) {
        timer.cancel();
        return;
      }
      tickCount++;
      lapDistanceMeters += 24.0; // ~4:00/km pace (6 m/s * 4s = 24m)

      final currentStep = planSteps[stepIndex];
      final isFast = currentStep.isWork;
      final paceSec = isFast ? (230.0 + (math.sin(tickCount) * 4.0)) : 330.0;
      final hr = isFast ? (166 + (tickCount % 6)) : 138;

      final currentCoords = isTrackRunner
          ? _getTrackOvalCoordinates(
              trackCenterLat,
              trackCenterLng,
              (historySteps * 22.0) + lapDistanceMeters,
            )
          : _getTrailCoordinates(
              trailCenterLat,
              trailCenterLng,
              (historySteps * 22.0) + lapDistanceMeters,
            );

      final nextCoords = isTrackRunner
          ? _getTrackOvalCoordinates(
              trackCenterLat,
              trackCenterLng,
              (historySteps * 22.0) + lapDistanceMeters + 1.0,
            )
          : _getTrailCoordinates(
              trailCenterLat,
              trailCenterLng,
              (historySteps * 22.0) + lapDistanceMeters + 1.0,
            );

      final bearing = _calculateBearing(
        currentCoords.latitude,
        currentCoords.longitude,
        nextCoords.latitude,
        nextCoords.longitude,
      );

      final newPoint = LiveRoutePoint(
        latitude: currentCoords.latitude,
        longitude: currentCoords.longitude,
        isFastInterval: isFast,
        paceSecondsPerKm: paceSec,
        heartRate: hr,
        timestamp: DateTime.now(),
      );
      breadcrumbs.add(newPoint);
      if (breadcrumbs.length > 600) {
        breadcrumbs.removeRange(0, breadcrumbs.length - 600);
      }

      double remainingMeters = math.max(0.0, 420.0 - (tickCount * 24.0));
      if (remainingMeters <= 0 && stepIndex < planSteps.length - 1) {
        stepIndex++;
        remainingMeters = planSteps[stepIndex].targetDistanceMeters ?? 500.0;
      }

      final updatedState = LiveRunnerState(
        userId: demoSummary.userId,
        userName: demoSummary.userName,
        avatarUrl: demoSummary.avatarUrl,
        latitude: currentCoords.latitude,
        longitude: currentCoords.longitude,
        altitude: 235.0 + math.sin(tickCount * 0.1) * 3,
        bearing: bearing,
        speedKmh: (1000.0 / paceSec) * 3.6,
        paceSecondsPerKm: paceSec,
        heartRate: hr,
        cadence: isFast ? 184 : 172,
        currentStepName: planSteps[stepIndex].name,
        currentStepIndex: stepIndex,
        totalSteps: planSteps.length,
        stepRemainingMeters: remainingMeters,
        stepRemainingSeconds: null,
        totalDistanceMeters: 4580.0 + lapDistanceMeters,
        elapsedSeconds: 1140 + (tickCount * 4),
        batteryLevel: math.max(10, 84 - (tickCount ~/ 15)),
        isFastInterval: isFast,
        workoutName: isTrackRunner ? 'Intervaly 6×1000m' : 'Tempový běh 8km',
        planSteps: planSteps,
        recentBreadcrumbs: List.unmodifiable(breadcrumbs),
        timestamp: DateTime.now(),
      );

      controller.add(updatedState);
    });
  }

  /// Calculates mathematically accurate 400m athletics oval coordinates.
  ///
  /// Track geometry:
  /// - Two straightaways of 84.39m (East-West alignment)
  /// - Two semicircles of radius 36.50m (circumference 2 * pi * 36.5 = 229.34m)
  /// - Total track lap = 84.39 * 2 + 229.34 = 398.12m (~400m standard)
  static LatLng _getTrackOvalCoordinates(
    double centerLat,
    double centerLng,
    double distanceAlongLap,
  ) {
    const straightLength = 84.39;
    const curveRadius = 36.50;
    const halfStraight = straightLength / 2.0;
    const curveLength = math.pi * curveRadius;
    const totalLap = (straightLength * 2) + (curveLength * 2);

    final normalized = distanceAlongLap % totalLap;

    double x = 0.0; // East-West meters
    double y = 0.0; // North-South meters

    if (normalized < straightLength) {
      // 1. South straightaway (running West to East)
      final progress = normalized / straightLength;
      x = -halfStraight + (progress * straightLength);
      y = -curveRadius;
    } else if (normalized < straightLength + curveLength) {
      // 2. East curve (semicircle curving North)
      final progress = (normalized - straightLength) / curveLength;
      final angle = -math.pi / 2.0 + (progress * math.pi);
      x = halfStraight + (math.cos(angle) * curveRadius);
      y = math.sin(angle) * curveRadius;
    } else if (normalized < (straightLength * 2) + curveLength) {
      // 3. North straightaway (running East to West)
      final progress =
          (normalized - straightLength - curveLength) / straightLength;
      x = halfStraight - (progress * straightLength);
      y = curveRadius;
    } else {
      // 4. West curve (semicircle curving South back to start)
      final progress =
          (normalized - (straightLength * 2) - curveLength) / curveLength;
      final angle = math.pi / 2.0 + (progress * math.pi);
      x = -halfStraight + (math.cos(angle) * curveRadius);
      y = math.sin(angle) * curveRadius;
    }

    // Convert local meter offsets to latitude/longitude
    // 1 meter lat = 1 / 111320 degrees
    // 1 meter lng = 1 / (111320 * cos(lat)) degrees
    final latOffset = y / 111320.0;
    final lngOffset = x / (111320.0 * math.cos(centerLat * math.pi / 180.0));

    return LatLng(centerLat + latOffset, centerLng + lngOffset);
  }

  /// Calculates smooth park / trail route coordinates with natural turns.
  static LatLng _getTrailCoordinates(
    double centerLat,
    double centerLng,
    double distanceMeters,
  ) {
    final t = distanceMeters * 0.0025;
    // Elegant Lissajous loop simulation for park trails
    final x = (math.sin(t) * 320.0) + (math.sin(t * 2.3) * 80.0);
    final y = (math.cos(t * 0.8) * 260.0) + (math.cos(t * 1.7) * 60.0);

    final latOffset = y / 111320.0;
    final lngOffset = x / (111320.0 * math.cos(centerLat * math.pi / 180.0));

    return LatLng(centerLat + latOffset, centerLng + lngOffset);
  }

  static double _calculateBearing(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    if (lat1 == lat2 && lon1 == lon2) return 0.0;
    final phi1 = lat1 * (math.pi / 180.0);
    final phi2 = lat2 * (math.pi / 180.0);
    final deltaLambda = (lon2 - lon1) * (math.pi / 180.0);

    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x =
        math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final theta = math.atan2(y, x);
    return (theta * (180.0 / math.pi) + 360.0) % 360.0;
  }

  @visibleForTesting
  void seedDemoRunnersForTesting() {
    _demoRunners.clear();
    _demoRunners.addAll([
      LiveRunnerSummary(
        userId: 'demo_petr',
        userName: 'Petr Svoboda',
        avatarUrl: null,
        paceFormatted: '3:52/km',
        planPhase: '4. úsek 6×1km',
        startedAt: DateTime.now().subtract(const Duration(minutes: 24)),
        heartRate: 168,
        isFastInterval: true,
        latitude: 50.07925,
        longitude: 14.38885,
      ),
      LiveRunnerSummary(
        userId: 'demo_tereza',
        userName: 'Tereza Dvořáková',
        avatarUrl: null,
        paceFormatted: '4:18/km',
        planPhase: 'Tempový běh 8km',
        startedAt: DateTime.now().subtract(const Duration(minutes: 32)),
        heartRate: 154,
        isFastInterval: false,
        latitude: 50.10540,
        longitude: 14.41780,
      ),
      LiveRunnerSummary(
        userId: 'demo_jakub',
        userName: 'Jakub Král',
        avatarUrl: null,
        paceFormatted: '3:35/km',
        planPhase: '200m úseky na oválu',
        startedAt: DateTime.now().subtract(const Duration(minutes: 15)),
        heartRate: 174,
        isFastInterval: true,
        latitude: 50.07925,
        longitude: 14.38885,
      ),
    ]);
    _isDemoModeEnabled = true;
    _emitRunners();
  }

  static List<LiveWorkoutStepSummary> _buildTrackPlanSteps() {
    return const [
      LiveWorkoutStepSummary(
        id: 's0',
        name: 'Rozklus 2km',
        shortLabel: 'Rozklus',
        isWork: false,
        targetDistanceMeters: 2000.0,
      ),
      LiveWorkoutStepSummary(
        id: 's1',
        name: '1. úsek (1000m)',
        shortLabel: '1.',
        isWork: true,
        targetDistanceMeters: 1000.0,
        targetPace: '3:50/km',
      ),
      LiveWorkoutStepSummary(
        id: 's2',
        name: 'Meziklus 90s',
        shortLabel: 'Meziklus',
        isWork: false,
        targetDurationSeconds: 90,
      ),
      LiveWorkoutStepSummary(
        id: 's3',
        name: '2. úsek (1000m)',
        shortLabel: '2. ÚSEK',
        isWork: true,
        targetDistanceMeters: 1000.0,
        targetPace: '3:50/km',
      ),
      LiveWorkoutStepSummary(
        id: 's4',
        name: '3. úsek (1000m)',
        shortLabel: '3.',
        isWork: true,
        targetDistanceMeters: 1000.0,
      ),
      LiveWorkoutStepSummary(
        id: 's5',
        name: '4. úsek (1000m)',
        shortLabel: '4.',
        isWork: true,
        targetDistanceMeters: 1000.0,
      ),
      LiveWorkoutStepSummary(
        id: 's6',
        name: '5. úsek (1000m)',
        shortLabel: '5.',
        isWork: true,
        targetDistanceMeters: 1000.0,
      ),
      LiveWorkoutStepSummary(
        id: 's7',
        name: 'Výklus 1.5km',
        shortLabel: 'Výklus',
        isWork: false,
        targetDistanceMeters: 1500.0,
      ),
    ];
  }

  static List<LiveWorkoutStepSummary> _buildTrailPlanSteps() {
    return const [
      LiveWorkoutStepSummary(
        id: 't0',
        name: 'Zahřátí 1km',
        shortLabel: 'Zahřátí',
        isWork: false,
        targetDistanceMeters: 1000.0,
      ),
      LiveWorkoutStepSummary(
        id: 't1',
        name: 'Tempový blok 6km',
        shortLabel: 'Tempo',
        isWork: true,
        targetDistanceMeters: 6000.0,
        targetPace: '4:15/km',
      ),
      LiveWorkoutStepSummary(
        id: 't2',
        name: 'Zklidnění 1km',
        shortLabel: 'Výklus',
        isWork: false,
        targetDistanceMeters: 1000.0,
      ),
    ];
  }

  @override
  void dispose() {
    for (final timer in _activeSimulations.values) {
      timer.cancel();
    }
    _activeSimulations.clear();
    for (final controller in _runnerStateControllers.values) {
      controller.close();
    }
    _runnerStateControllers.clear();
    _runnersStreamController.close();
    super.dispose();
  }
}
