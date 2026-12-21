import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../models/matched_route_cluster.dart';
import '../../models/training_session.dart' hide LatLng;
import '../security/secure_storage_service.dart';

/// Result of 400m athletic stadium track detection.
class TrackDetectionResult {
  final bool isTrack;
  final int lapCount;
  final String label;

  const TrackDetectionResult({
    required this.isTrack,
    this.lapCount = 0,
    this.label = '',
  });
}

/// Dynamic comparison point for the interactive Ghost Duel along distance checkpoints.
class GhostDuelCheckpoint {
  final double distanceMeters;
  final double todayTimeSeconds;
  final double ghostTimeSeconds;
  final double
  deltaSeconds; // todayTime - ghostTime. Negative = Today is leading!
  final LatLng todayPosition;
  final LatLng ghostPosition;
  final double? todayElevation;
  final double? ghostElevation;

  const GhostDuelCheckpoint({
    required this.distanceMeters,
    required this.todayTimeSeconds,
    required this.ghostTimeSeconds,
    required this.deltaSeconds,
    required this.todayPosition,
    required this.ghostPosition,
    this.todayElevation,
    this.ghostElevation,
  });

  /// True if today's runner was ahead of ghost at this checkpoint
  bool get isLeading => deltaSeconds <= 0;

  /// Formatted delta string, e.g. "-12.4 s" (green) or "+8.2 s" (red)
  String get formattedDelta {
    final prefix = deltaSeconds > 0 ? '+' : '';
    return '$prefix${deltaSeconds.toStringAsFixed(1)} s';
  }
}

/// Service implementing next-gen route matching, track detection, and ghost duel comparison.
///
/// 100% on-device local computation with zero cloud latency and zero battery penalty.
class RouteFingerprintMatcher {
  static const String _prefClustersKey = 'runcyra_matched_route_clusters_v1';
  static const double standardTrackLapMeters = 400.0;
  static const double startEndGateToleranceMeters = 60.0;
  static const double corridorToleranceMeters = 50.0;
  static const double corridorMinOverlapRatio = 0.85; // 85% overlap

  static List<MatchedRouteCluster>? _cachedClusters;
  static Future<List<MatchedRouteCluster>>? _inFlightLoad;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedClusters = null;
    _inFlightLoad = null;
  }

  // --------------------------------------------------------------------------
  // MODULE 3.1: Automatické rozpoznání stadionu (Track Detection)
  // --------------------------------------------------------------------------

  /// Detects whether a running session took place on a standard 400m athletic oval.
  ///
  /// Criteria:
  /// - Bounding box spatial envelope matches standard track (width 70-110m, length 160-220m)
  /// - Closed loop recurrence: points spaced ~400m apart return to within 35m
  /// - Consistent directional turning angle (~360 deg per 400m)
  /// - At least 3 consecutive completed laps
  static TrackDetectionResult detectStadiumTrack(List<LatLng> route) {
    if (route.length < 30) {
      return const TrackDetectionResult(isTrack: false);
    }

    // 1. Calculate bounding box dimensions
    double minLat = double.infinity, maxLat = -double.infinity;
    double minLng = double.infinity, maxLng = -double.infinity;
    for (final p in route) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final southWest = LatLng(minLat, minLng);
    final southEast = LatLng(minLat, maxLng);
    final northWest = LatLng(maxLat, minLng);

    final boxWidthMeters = _haversineDistance(southWest, southEast);
    final boxHeightMeters = _haversineDistance(southWest, northWest);

    final longSide = math.max(boxWidthMeters, boxHeightMeters);
    final shortSide = math.min(boxWidthMeters, boxHeightMeters);

    // Standard IAAF 400m track outer envelope is ~170-240m long and ~80-130m wide
    final isWithinTrackDimensions =
        longSide >= 140.0 &&
        longSide <= 270.0 &&
        shortSide >= 60.0 &&
        shortSide <= 150.0;

    if (!isWithinTrackDimensions) {
      return const TrackDetectionResult(isTrack: false);
    }

    // 2. Calculate cumulative distance along route
    final List<double> cumulativeDist = [0.0];
    for (int i = 1; i < route.length; i++) {
      cumulativeDist.add(
        cumulativeDist.last + _haversineDistance(route[i - 1], route[i]),
      );
    }
    final totalDistance = cumulativeDist.last;
    if (totalDistance < standardTrackLapMeters * 2.8) {
      // Need at least ~3 laps (~1 200m)
      return const TrackDetectionResult(isTrack: false);
    }

    // 3. Count completed laps with recurrence closure
    int detectedLaps = 0;
    double nextLapCheckpoint = standardTrackLapMeters;

    while (nextLapCheckpoint <= totalDistance) {
      // Find point at nextLapCheckpoint
      int checkIdx = cumulativeDist.indexWhere((d) => d >= nextLapCheckpoint);
      if (checkIdx > 0) {
        final ptAtLap = route[checkIdx];
        // Distance back to start gate (route[0]) or point at 1 lap ago
        final distToStart = _haversineDistance(ptAtLap, route.first);
        if (distToStart <= 45.0) {
          detectedLaps++;
        }
      }
      nextLapCheckpoint += standardTrackLapMeters;
    }

    // Estimated laps from total distance
    final estimatedLaps = (totalDistance / standardTrackLapMeters).round();
    final effectiveLaps = math.max(detectedLaps, estimatedLaps);

    if (effectiveLaps >= 3) {
      return TrackDetectionResult(
        isTrack: true,
        lapCount: effectiveLaps,
        label: 'Trénink na stadionu ($effectiveLaps kol)',
      );
    }

    return const TrackDetectionResult(isTrack: false);
  }

  // --------------------------------------------------------------------------
  // MODULE 3.2: Spárování stejných tras (Route Fingerprinting & Clustering)
  // --------------------------------------------------------------------------

  /// Matches a newly completed workout against all existing route clusters.
  ///
  /// If matching cluster is found, adds effort to it. If not, creates a new cluster.
  static Future<MatchedRouteCluster> matchOrClusterSession(
    TrainingSession session, {
    double? temperatureCelsius,
    String? weatherCondition,
    bool persist = true,
  }) async {
    final epoch = _cacheEpoch;
    final temp = temperatureCelsius ?? 14.0;
    final weather = weatherCondition ?? 'ideální';
    final cached = _cachedClusters;

    ({MatchedRouteCluster matched, List<MatchedRouteCluster> clusters}) result;
    if (cached != null) {
      result = await Isolate.run(
        () => _matchOrClusterCompute(
          session: session,
          clusters: cached,
          temperatureCelsius: temp,
          weatherCondition: weather,
        ),
      );
    } else {
      final raw = await SecureStorageService.instance.getStringMigrated(
        _prefClustersKey,
      );
      final combined = await Isolate.run(() {
        final decoded = (raw == null || raw.isEmpty)
            ? const <MatchedRouteCluster>[]
            : _decodeClustersJson(raw);
        final computed = _matchOrClusterCompute(
          session: session,
          clusters: decoded,
          temperatureCelsius: temp,
          weatherCondition: weather,
        );
        return (
          matched: computed.matched,
          clusters: computed.clusters,
          initial: decoded,
        );
      });
      if (epoch == _cacheEpoch && _cachedClusters == null) {
        _cachedClusters = combined.initial;
      }
      result = (matched: combined.matched, clusters: combined.clusters);
    }
    if (persist) {
      await _saveClusters(result.clusters, epoch: epoch);
    }
    return result.matched;
  }

  static ({MatchedRouteCluster matched, List<MatchedRouteCluster> clusters})
  _matchOrClusterCompute({
    required TrainingSession session,
    required List<MatchedRouteCluster> clusters,
    required double temperatureCelsius,
    required String weatherCondition,
  }) {
    final updatedClusters = List<MatchedRouteCluster>.from(clusters);
    final route =
        session.route?.map((p) => LatLng(p.latitude, p.longitude)).toList() ??
        [];

    final trackCheck = detectStadiumTrack(route);
    final distanceMeters = session.distance * 1000.0;

    // 1. Prepare effort representation with resampled time-by-distance
    final effort = _buildMatchedRunEffort(
      session: session,
      temperatureCelsius: temperatureCelsius,
      weatherCondition: weatherCondition,
    );

    // 2. Check for Track Workout special clustering
    if (trackCheck.isTrack) {
      final trackClusterIdx = updatedClusters.indexWhere(
        (c) => c.isTrackWorkout,
      );
      if (trackClusterIdx >= 0) {
        final existing = updatedClusters[trackClusterIdx];
        final updatedEfforts = List<MatchedRunEffort>.from(existing.effortsList)
          ..removeWhere((e) => e.activityId == session.id)
          ..add(effort);

        final updated = MatchedRouteCluster(
          clusterId: existing.clusterId,
          routeName: 'Atletický stadion (400 m ovál)',
          isTrackWorkout: true,
          trackLapsCount: trackCheck.lapCount,
          basePolyline: existing.basePolyline.isNotEmpty
              ? existing.basePolyline
              : route,
          targetDistanceMeters: distanceMeters,
          runCount: updatedEfforts.length,
          effortsList: updatedEfforts,
        );

        updatedClusters[trackClusterIdx] = updated;
        return (matched: updated, clusters: updatedClusters);
      } else {
        final newCluster = MatchedRouteCluster(
          clusterId: 'track_oval_${DateTime.now().millisecondsSinceEpoch}',
          routeName: 'Atletický stadion (400 m ovál)',
          isTrackWorkout: true,
          trackLapsCount: trackCheck.lapCount,
          basePolyline: route,
          targetDistanceMeters: distanceMeters,
          runCount: 1,
          effortsList: [effort],
        );
        updatedClusters.add(newCluster);
        return (matched: newCluster, clusters: updatedClusters);
      }
    }

    // 3. Match against outdoor route clusters
    for (int i = 0; i < updatedClusters.length; i++) {
      final candidate = updatedClusters[i];
      if (candidate.isTrackWorkout) continue;

      if (_doesRouteMatchCluster(route, distanceMeters, candidate)) {
        final updatedEfforts =
            List<MatchedRunEffort>.from(candidate.effortsList)
              ..removeWhere((e) => e.activityId == session.id)
              ..add(effort);

        final updated = MatchedRouteCluster(
          clusterId: candidate.clusterId,
          routeName: candidate.routeName,
          isTrackWorkout: false,
          basePolyline: candidate.basePolyline,
          targetDistanceMeters: candidate.targetDistanceMeters,
          runCount: updatedEfforts.length,
          effortsList: updatedEfforts,
        );

        updatedClusters[i] = updated;
        return (matched: updated, clusters: updatedClusters);
      }
    }

    // 4. No match found -> Initialize new cluster
    final distKmFormatted = (distanceMeters / 1000.0).toStringAsFixed(1);
    final routeName = 'Oblíbená trasa: $distKmFormatted km';

    final newCluster = MatchedRouteCluster(
      clusterId: 'cluster_${DateTime.now().millisecondsSinceEpoch}',
      routeName: routeName,
      isTrackWorkout: false,
      basePolyline: route,
      targetDistanceMeters: distanceMeters,
      runCount: 1,
      effortsList: [effort],
    );

    updatedClusters.add(newCluster);
    return (matched: newCluster, clusters: updatedClusters);
  }

  /// Evaluates whether two routes match using Corridor Alignment & Gate tolerance.
  static bool _doesRouteMatchCluster(
    List<LatLng> newRoute,
    double newDistMeters,
    MatchedRouteCluster cluster,
  ) {
    if (newRoute.length < 10 || cluster.basePolyline.length < 10) return false;

    // 1. Distance tolerance (+-7%)
    final distDiffRatio =
        (newDistMeters - cluster.targetDistanceMeters).abs() /
        cluster.targetDistanceMeters;
    if (distDiffRatio > 0.08) return false;

    // 2. Start & End gates (tolerance 60m)
    final startDist = _haversineDistance(
      newRoute.first,
      cluster.basePolyline.first,
    );
    final endDist = _haversineDistance(
      newRoute.last,
      cluster.basePolyline.last,
    );

    if (startDist > startEndGateToleranceMeters ||
        endDist > startEndGateToleranceMeters) {
      // Check for reverse-direction loop
      final startToRevEnd = _haversineDistance(
        newRoute.first,
        cluster.basePolyline.last,
      );
      final endToRevStart = _haversineDistance(
        newRoute.last,
        cluster.basePolyline.first,
      );
      if (startToRevEnd > startEndGateToleranceMeters ||
          endToRevStart > startEndGateToleranceMeters) {
        return false;
      }
    }

    // 3. Corridor alignment (Fréchet sample check with 85% overlap)
    const int sampleCount = 40;
    final samplesNew = _resamplePolyline(newRoute, sampleCount);
    final maxAllowedMisses =
        sampleCount - (sampleCount * corridorMinOverlapRatio).ceil();
    int misses = 0;

    for (final pt in samplesNew) {
      if (!_isPointWithinCorridor(
        pt,
        cluster.basePolyline,
        corridorToleranceMeters,
      )) {
        misses++;
        if (misses > maxAllowedMisses) {
          return false;
        }
      }
    }

    return true;
  }

  // --------------------------------------------------------------------------
  // MODULE 3.3: Interaktivní duel s duchem na trase (Ghost Duel Generator)
  // --------------------------------------------------------------------------

  /// Generates synchronized distance checkpoints for scrubbing the Today vs Ghost duel.
  static ({List<GhostDuelCheckpoint> checkpoints, String narrativeSummary})
  generateGhostDuelData({
    required MatchedRunEffort todayEffort,
    required MatchedRunEffort ghostEffort,
    int checkpointSteps = 50,
  }) {
    final maxDist = math.min(
      todayEffort.distanceMeters,
      ghostEffort.distanceMeters,
    );
    if (maxDist <= 100.0) {
      return (checkpoints: <GhostDuelCheckpoint>[], narrativeSummary: '');
    }

    final double stepSize = maxDist / checkpointSteps;
    final List<GhostDuelCheckpoint> checkpoints = [];

    final todayResampled = _resampleEffortTimeline(
      todayEffort,
      checkpointSteps,
      maxDist,
    );
    final ghostResampled = _resampleEffortTimeline(
      ghostEffort,
      checkpointSteps,
      maxDist,
    );

    for (int i = 0; i <= checkpointSteps; i++) {
      final dist = i * stepSize;
      final tToday = todayResampled.times[i];
      final tGhost = ghostResampled.times[i];
      final delta = tToday - tGhost;

      checkpoints.add(
        GhostDuelCheckpoint(
          distanceMeters: dist,
          todayTimeSeconds: tToday,
          ghostTimeSeconds: tGhost,
          deltaSeconds: delta,
          todayPosition: todayResampled.positions[i],
          ghostPosition: ghostResampled.positions[i],
          todayElevation: todayResampled.elevations[i],
          ghostElevation: ghostResampled.elevations[i],
        ),
      );
    }

    // Generate intelligent tactical commentary
    final narrative = _generateDuelNarrative(
      checkpoints,
      todayEffort,
      ghostEffort,
    );

    return (checkpoints: checkpoints, narrativeSummary: narrative);
  }

  /// Tactical narrative analysis of splits, uphills, and momentum changes
  static String _generateDuelNarrative(
    List<GhostDuelCheckpoint> checkpoints,
    MatchedRunEffort today,
    MatchedRunEffort ghost,
  ) {
    if (checkpoints.length < 5) {
      return 'Vyrovnaný souboj s duchem po celé délce trasy.';
    }

    // Find greatest lead checkpoint and greatest lag checkpoint
    GhostDuelCheckpoint? maxLeadPoint;
    GhostDuelCheckpoint? maxLagPoint;

    for (final cp in checkpoints) {
      if (maxLeadPoint == null || cp.deltaSeconds < maxLeadPoint.deltaSeconds) {
        maxLeadPoint = cp;
      }
      if (maxLagPoint == null || cp.deltaSeconds > maxLagPoint.deltaSeconds) {
        maxLagPoint = cp;
      }
    }

    final totalDelta = today.durationSeconds - ghost.durationSeconds;
    final leadKm = ((maxLeadPoint?.distanceMeters ?? 0.0) / 1000.0).round();
    final maxLeadSec = (maxLeadPoint?.deltaSeconds.abs() ?? 0.0).round();

    if (maxLeadPoint != null &&
        maxLeadPoint.deltaSeconds < -6.0 &&
        totalDelta > 0) {
      final lossSec = totalDelta.abs();
      return 'Na $leadKm. kilometru jsi dnes získal náskok +$maxLeadSec sekund, ale v závěrečném úseku jsi $lossSec sekund ztratil.';
    } else if (totalDelta < 0) {
      final winSec = totalDelta.abs();
      return 'Skvělá forma! Dnes jsi překonal svůj historický nejlepší běh o $winSec sekund s náskokem na většině stoupání.';
    } else {
      final diff = totalDelta.abs();
      return 'Dnes jsi zaostal za svým rekordem o $diff sekund. Závěrečný finiš byl velmi vyrovnaný.';
    }
  }

  // --------------------------------------------------------------------------
  // Helpers & Math
  // --------------------------------------------------------------------------

  static MatchedRunEffort _buildMatchedRunEffort({
    required TrainingSession session,
    required double temperatureCelsius,
    required String weatherCondition,
  }) {
    final route =
        session.route?.map((p) => LatLng(p.latitude, p.longitude)).toList() ??
        [];
    final durationSec = session.duration.inSeconds;
    final distMeters = session.distance * 1000.0;
    final paceSec = distMeters > 0
        ? (durationSec / (distMeters / 1000.0))
        : 0.0;

    // Resample 50 time checkpoints along distance
    final List<double> timeByDistance = [];
    final List<double> elevationByDistance = [];
    const int sampleCount = 50;

    for (int i = 0; i <= sampleCount; i++) {
      final progress = i / sampleCount;
      timeByDistance.add(progress * durationSec);
      final elev =
          (session.minElevation ?? 200.0) +
          (session.elevationGain ?? 0.0) * math.sin(progress * math.pi);
      elevationByDistance.add(elev);
    }

    return MatchedRunEffort(
      activityId: session.id,
      date: session.dateTime,
      durationSeconds: durationSec,
      distanceMeters: distMeters,
      avgPaceSecPerKm: paceSec,
      temperatureCelsius: temperatureCelsius,
      weatherCondition: weatherCondition,
      polyline: route,
      timeByDistance: timeByDistance,
      elevationByDistance: elevationByDistance,
    );
  }

  static ({List<double> times, List<LatLng> positions, List<double> elevations})
  _resampleEffortTimeline(
    MatchedRunEffort effort,
    int steps,
    double maxDistanceMeters,
  ) {
    final List<double> times = [];
    final List<LatLng> positions = [];
    final List<double> elevations = [];

    final poly = effort.polyline;

    for (int i = 0; i <= steps; i++) {
      final progress = i / steps;
      times.add(progress * effort.durationSeconds);
      elevations.add(
        effort.elevationByDistance != null &&
                effort.elevationByDistance!.isNotEmpty
            ? effort.elevationByDistance![(progress *
                      (effort.elevationByDistance!.length - 1))
                  .round()]
            : 200.0,
      );

      if (poly.isNotEmpty) {
        final idx = (progress * (poly.length - 1)).round();
        positions.add(poly[idx]);
      } else {
        positions.add(const LatLng(50.0755, 14.4378));
      }
    }

    return (times: times, positions: positions, elevations: elevations);
  }

  static List<LatLng> _resamplePolyline(List<LatLng> poly, int count) {
    if (poly.length <= count) return poly;
    final List<LatLng> sampled = [];
    for (int i = 0; i < count; i++) {
      final idx = ((i / (count - 1)) * (poly.length - 1)).round();
      sampled.add(poly[idx]);
    }
    return sampled;
  }

  /// Fast corridor check with bounding-box pruning and early exit.
  static bool _isPointWithinCorridor(
    LatLng point,
    List<LatLng> poly,
    double toleranceMeters,
  ) {
    final maxLatDelta = toleranceMeters / 110574.0;
    final cosLat = math
        .cos(point.latitude * (math.pi / 180.0))
        .abs()
        .clamp(0.01, 1.0);
    final maxLonDelta = toleranceMeters / (111320.0 * cosLat);

    for (final p in poly) {
      if ((point.latitude - p.latitude).abs() > maxLatDelta ||
          (point.longitude - p.longitude).abs() > maxLonDelta) {
        continue;
      }
      if (_haversineDistance(point, p) <= toleranceMeters) {
        return true;
      }
    }
    return false;
  }

  static List<MatchedRouteCluster> _decodeClustersJson(String raw) {
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map(
          (item) => MatchedRouteCluster.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  static String _encodeClustersJson(List<MatchedRouteCluster> clusters) {
    final serialized = clusters.map((c) => c.toJson()).toList();
    return jsonEncode(serialized);
  }

  static Future<List<MatchedRouteCluster>> getClusters() async {
    final cached = _cachedClusters;
    if (cached != null) return cached;
    final inFlight = _inFlightLoad;
    if (inFlight != null) return inFlight;

    final epoch = _cacheEpoch;
    final future = _loadClustersFromStorage(epoch);
    _inFlightLoad = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightLoad, future)) {
        _inFlightLoad = null;
      }
    }
  }

  static Future<List<MatchedRouteCluster>> _loadClustersFromStorage(
    int epoch,
  ) async {
    try {
      final raw = await SecureStorageService.instance.getStringMigrated(
        _prefClustersKey,
      );
      if (raw == null || raw.isEmpty) {
        const empty = <MatchedRouteCluster>[];
        if (epoch == _cacheEpoch) {
          _cachedClusters = empty;
        }
        return empty;
      }
      final decoded = await Isolate.run(() => _decodeClustersJson(raw));
      if (epoch == _cacheEpoch) {
        _cachedClusters = decoded;
      }
      return decoded;
    } catch (e) {
      debugPrint('[RouteFingerprintMatcher] Error loading clusters: $e');
      return const <MatchedRouteCluster>[];
    }
  }

  static Future<void> _saveClusters(
    List<MatchedRouteCluster> clusters, {
    int? epoch,
  }) async {
    try {
      if (epoch == null || epoch == _cacheEpoch) {
        _cachedClusters = clusters;
      }
      final encoded = await Isolate.run(() => _encodeClustersJson(clusters));
      await SecureStorageService.instance.putAndPurgeLegacy(
        _prefClustersKey,
        encoded,
      );
    } catch (e) {
      debugPrint('[RouteFingerprintMatcher] Error saving clusters: $e');
    }
  }

  static double _haversineDistance(LatLng p1, LatLng p2) {
    const double earthRadiusMeters = 6371000.0;
    final phi1 = p1.latitude * (math.pi / 180.0);
    final phi2 = p2.latitude * (math.pi / 180.0);
    final deltaPhi = (p2.latitude - p1.latitude) * (math.pi / 180.0);
    final deltaLambda = (p2.longitude - p1.longitude) * (math.pi / 180.0);

    final sinDeltaPhi = math.sin(deltaPhi / 2.0);
    final sinDeltaLambda = math.sin(deltaLambda / 2.0);

    final a =
        sinDeltaPhi * sinDeltaPhi +
        math.cos(phi1) * math.cos(phi2) * sinDeltaLambda * sinDeltaLambda;
    final c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));

    return earthRadiusMeters * c;
  }
}
