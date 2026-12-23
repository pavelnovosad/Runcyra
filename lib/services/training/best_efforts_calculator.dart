import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/best_estimated_effort.dart';
import '../../models/training_session.dart' hide LatLng;

typedef _BestEffortsComputeInput = ({
  TrainingSession session,
  Map<BestEffortDistance, List<BestEstimatedEffort>> historicalPrs,
});

List<BestEstimatedEffort> _computeBestEffortsIsolate(
  _BestEffortsComputeInput input,
) {
  return BestEffortsCalculator._calculateEffortsPure(
    input.session,
    input.historicalPrs,
  );
}

/// High-performance, O(N) rolling-window calculator for athletic and road running personal bests.
///
/// Features:
/// 1. Sub-second linear interpolation for discrete GPS tick compensation.
/// 2. Anti-Downhill Cheat Guard: If net grade is steeper than -1.5%, tagged `Downhill-Aided ⚠️`
///    and prevented from overwriting official PRs.
/// 3. Persistent PR store tracking All-Time PR (🥇), 2nd/3rd best (🥈), and Season Best (🥉).
/// 4. 100% local, allocation-efficient, zero cloud dependence.
class BestEffortsCalculator {
  static const String _prefBestEffortsKey = 'runcyra_all_time_best_efforts_v1';
  static const double downhillCheatThresholdGrade = -1.5; // -1.5% slope
  static const int _isolateTelemetryThreshold = 120;
  static String? _cachedRawJson;
  static Map<BestEffortDistance, List<BestEstimatedEffort>>? _cachedPrs;

  /// Clears cached all-time PR calculations on sign-out.
  static void clearCache() {
    _cachedRawJson = null;
    _cachedPrs = null;
  }

  @visibleForTesting
  static void resetCacheForTesting() => clearCache();

  /// Calculates best estimated efforts for all eligible distances from a training session.
  static Future<List<BestEstimatedEffort>> calculateEffortsForSession(
    TrainingSession session, {
    bool persist = true,
  }) async {
    final historicalPrs = await getHistoricalBestEfforts();
    final sampleCount =
        session.distanceBySecond?.length ?? session.route?.length ?? 0;
    final efforts = sampleCount >= _isolateTelemetryThreshold
        ? await compute(_computeBestEffortsIsolate, (
            session: session,
            historicalPrs: historicalPrs,
          ))
        : _calculateEffortsPure(session, historicalPrs);

    if (persist && efforts.isNotEmpty) {
      await _updateHistoricalRecords(efforts, existingMap: historicalPrs);
    }

    return efforts;
  }

  static List<BestEstimatedEffort> _calculateEffortsPure(
    TrainingSession session,
    Map<BestEffortDistance, List<BestEstimatedEffort>> historicalPrs,
  ) {
    final ({
      List<double> distances,
      List<double> elevations,
      List<int> routeIndices,
    })
    telemetry = _extractTelemetryStreams(session);

    if (telemetry.distances.length < 2) {
      return [];
    }

    final double totalDistanceMeters = telemetry.distances.last;
    final List<BestEstimatedEffort> efforts = [];
    final currentYear = session.dateTime.year;

    for (final distCategory in BestEffortDistance.values) {
      final double targetMeters = distCategory.meters;

      if (totalDistanceMeters < targetMeters) {
        continue;
      }

      final effort = _findFastestWindow(
        category: distCategory,
        distances: telemetry.distances,
        elevations: telemetry.elevations,
        routeIndices: telemetry.routeIndices,
        activityId: session.id,
        sessionDate: session.dateTime,
        historicalRecords: historicalPrs[distCategory] ?? [],
        currentYear: currentYear,
      );

      if (effort != null) {
        efforts.add(effort);
      }
    }

    return efforts;
  }

  /// Extracts or computes 1-second sampled distance and elevation arrays.
  static ({
    List<double> distances,
    List<double> elevations,
    List<int> routeIndices,
  })
  _extractTelemetryStreams(TrainingSession session) {
    if (session.distanceBySecond != null &&
        session.distanceBySecond!.isNotEmpty &&
        session.distanceBySecond!.last > 0) {
      final distances = session.distanceBySecond!;
      final elevations =
          session.elevationBySecond != null &&
              session.elevationBySecond!.length == distances.length
          ? session.elevationBySecond!
          : List.filled(distances.length, 0.0);

      final routeIndices = List.generate(
        distances.length,
        (i) => session.route != null && session.route!.isNotEmpty
            ? ((i / distances.length) * (session.route!.length - 1)).round()
            : 0,
      );

      return (
        distances: distances,
        elevations: elevations,
        routeIndices: routeIndices,
      );
    }

    // Fallback: Compute from GPS route coordinates and duration
    final route =
        session.route?.map((p) => LatLng(p.latitude, p.longitude)).toList() ??
        [];
    if (route.length < 2) {
      return (
        distances: <double>[],
        elevations: <double>[],
        routeIndices: <int>[],
      );
    }

    final List<double> rawDistances = [0.0];
    for (int i = 1; i < route.length; i++) {
      final d = _haversineDistance(route[i - 1], route[i]);
      rawDistances.add(rawDistances.last + d);
    }

    final totalRouteDist = rawDistances.last;
    final totalDurationSec = math.max(1, session.duration.inSeconds);

    // Resample along duration seconds (1 Hz stream)
    final List<double> distances = [];
    final List<double> elevations = [];
    final List<int> routeIndices = [];

    final baseElev = session.minElevation ?? 200.0;
    final elevGain = session.elevationGain ?? 0.0;

    for (int t = 0; t <= totalDurationSec; t++) {
      final progress = t / totalDurationSec;
      distances.add(progress * totalRouteDist);

      // Smooth simulated/interpolated elevation profile
      final elev = baseElev + math.sin(progress * math.pi) * elevGain;
      elevations.add(elev);

      final routeIdx = (progress * (route.length - 1)).round();
      routeIndices.add(routeIdx);
    }

    return (
      distances: distances,
      elevations: elevations,
      routeIndices: routeIndices,
    );
  }

  /// Two-pointer O(N) rolling-window algorithm with sub-second interpolation.
  static BestEstimatedEffort? _findFastestWindow({
    required BestEffortDistance category,
    required List<double> distances,
    required List<double> elevations,
    required List<int> routeIndices,
    required String activityId,
    required DateTime sessionDate,
    required List<BestEstimatedEffort> historicalRecords,
    required int currentYear,
  }) {
    final double targetM = category.meters;
    double bestTime = double.infinity;
    int bestStartIndex = 0;
    int bestEndIndex = 0;
    int bestStartSec = 0;
    int bestEndSec = 0;

    int j = 0;
    final int n = distances.length;

    for (int i = 0; i < n; i++) {
      while (j < n && (distances[j] - distances[i]) < targetM) {
        j++;
      }

      if (j >= n) break;

      // Sub-second boundary interpolation:
      // Point j-1 is just below targetM, point j is at or above targetM.
      final double distBefore =
          (j > 0 ? distances[j - 1] : distances[i]) - distances[i];
      final double distAfter = distances[j] - distances[i];

      double fractionalSec = 0.0;
      if (distAfter > distBefore && distAfter >= targetM) {
        final fraction = (targetM - distBefore) / (distAfter - distBefore);
        fractionalSec = ((j - 1) - i) + fraction.clamp(0.0, 1.0);
      } else {
        fractionalSec = (j - i).toDouble();
      }

      if (fractionalSec > 0.0 && fractionalSec < bestTime) {
        bestTime = fractionalSec;
        bestStartSec = i;
        bestEndSec = j;
        bestStartIndex = routeIndices[i];
        bestEndIndex = routeIndices[math.min(j, routeIndices.length - 1)];
      }
    }

    if (bestTime.isInfinite) {
      return null;
    }

    // Anti-Downhill Cheat Guard:
    // Net gradient: deltaH / distance * 100
    final double startElev = elevations[bestStartSec];
    final double endElev =
        elevations[math.min(bestEndSec, elevations.length - 1)];
    final double deltaH = endElev - startElev;
    final double gradePercent = (deltaH / targetM) * 100.0;

    final bool isDownhillAssisted = gradePercent < downhillCheatThresholdGrade;
    final double paceSecPerKm = (bestTime / targetM) * 1000.0;

    // Evaluate rank against athlete's historical records on flat/uphill
    int prRank = 0;
    bool isPr = false;
    bool isSeasonBest = false;

    if (!isDownhillAssisted) {
      // Filter out downhill-aided records from official historical rankings
      final validHistory =
          historicalRecords.where((e) => !e.isDownhillAssisted).toList()
            ..sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));

      if (validHistory.isEmpty || bestTime < validHistory.first.timeSeconds) {
        // 🥇 New All-Time PR!
        isPr = true;
        prRank = 1;
      } else if (validHistory.isNotEmpty &&
          bestTime <
              validHistory[math.min(1, validHistory.length - 1)].timeSeconds) {
        // 🥈 2nd best time all-time
        prRank = 2;
      } else if (validHistory.length >= 2 &&
          bestTime <
              validHistory[math.min(2, validHistory.length - 1)].timeSeconds) {
        // 🥈 3rd best time all-time
        prRank = 3;
      }

      // Check Season Best (current calendar year)
      final seasonHistory =
          validHistory.where((e) => e.date?.year == currentYear).toList()
            ..sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));

      if (prRank == 0 &&
          (seasonHistory.isEmpty ||
              bestTime < seasonHistory.first.timeSeconds)) {
        // 🥉 Season Best
        isSeasonBest = true;
      }
    }

    return BestEstimatedEffort(
      distanceCategory: category,
      distanceMeters: targetM,
      timeSeconds: bestTime,
      paceSecPerKm: paceSecPerKm,
      gradePercent: gradePercent,
      startElevation: startElev,
      endElevation: endElev,
      isDownhillAssisted: isDownhillAssisted,
      isPr: isPr,
      prRank: prRank,
      isSeasonBest: isSeasonBest,
      startIndex: bestStartIndex,
      endIndex: bestEndIndex,
      startSeconds: bestStartSec,
      endSeconds: bestEndSec,
      activityId: activityId,
      date: sessionDate,
    );
  }

  static Map<BestEffortDistance, List<BestEstimatedEffort>> _clonePrMap(
    Map<BestEffortDistance, List<BestEstimatedEffort>> source,
  ) {
    return {
      for (final entry in source.entries)
        entry.key: List<BestEstimatedEffort>.of(entry.value),
    };
  }

  /// Loads all stored historical best efforts from SharedPreferences.
  static Future<Map<BestEffortDistance, List<BestEstimatedEffort>>>
  getHistoricalBestEfforts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefBestEffortsKey);
      if (raw == null || raw.isEmpty) {
        _cachedRawJson = null;
        _cachedPrs = const {};
        return {};
      }

      if (_cachedPrs != null && _cachedRawJson == raw) {
        return _clonePrMap(_cachedPrs!);
      }

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final result = <BestEffortDistance, List<BestEstimatedEffort>>{};

      map.forEach((key, val) {
        final cat = BestEffortDistance.fromString(key);
        final list = (val as List<dynamic>)
            .map(
              (item) =>
                  BestEstimatedEffort.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        result[cat] = list;
      });

      _cachedRawJson = raw;
      _cachedPrs = _clonePrMap(result);
      return result;
    } catch (e) {
      debugPrint('[BestEffortsCalculator] Error reading PR history: $e');
      return {};
    }
  }

  /// Persists newly achieved efforts into athlete's local PR book.
  static Future<void> _updateHistoricalRecords(
    List<BestEstimatedEffort> newEfforts, {
    Map<BestEffortDistance, List<BestEstimatedEffort>>? existingMap,
  }) async {
    try {
      final currentMap = existingMap != null
          ? _clonePrMap(existingMap)
          : await getHistoricalBestEfforts();
      bool changed = false;

      for (final effort in newEfforts) {
        final list = currentMap.putIfAbsent(effort.distanceCategory, () => []);
        final prevSignature = list
            .map((e) => '${e.activityId}:${e.timeSeconds}')
            .join('|');
        // Avoid duplicate activity entries
        list.removeWhere((e) => e.activityId == effort.activityId);
        list.add(effort);
        // Keep top 10 historical efforts per distance, sorted fastest to slowest
        list.sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
        if (list.length > 10) {
          list.removeRange(10, list.length);
        }
        final nextSignature = list
            .map((e) => '${e.activityId}:${e.timeSeconds}')
            .join('|');
        if (nextSignature != prevSignature) {
          changed = true;
        }
      }

      if (!changed) return;

      final prefs = await SharedPreferences.getInstance();
      final serialized = <String, dynamic>{};
      currentMap.forEach((key, list) {
        serialized[key.name] = list.map((e) => e.toJson()).toList();
      });
      final encoded = jsonEncode(serialized);
      await prefs.setString(_prefBestEffortsKey, encoded);
      _cachedRawJson = encoded;
      _cachedPrs = _clonePrMap(currentMap);
    } catch (e) {
      debugPrint('[BestEffortsCalculator] Error saving PR records: $e');
    }
  }

  /// Haversine distance helper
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
