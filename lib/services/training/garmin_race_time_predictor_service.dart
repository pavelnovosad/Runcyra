import 'dart:collection';
import 'dart:math' as math;
import '../../models/training_session.dart';
import '../../models/user_profile.dart';

/// Standard race distances recognized by Garmin & World Athletics.
enum RaceDistance { fiveKm, tenKm, halfMarathon, marathon }

extension RaceDistanceX on RaceDistance {
  String get title {
    switch (this) {
      case RaceDistance.fiveKm:
        return '5 km';
      case RaceDistance.tenKm:
        return '10 km';
      case RaceDistance.halfMarathon:
        return 'Půlmaraton';
      case RaceDistance.marathon:
        return 'Maraton';
    }
  }

  String get shortLabel {
    switch (this) {
      case RaceDistance.fiveKm:
        return '5K';
      case RaceDistance.tenKm:
        return '10K';
      case RaceDistance.halfMarathon:
        return '21.1K';
      case RaceDistance.marathon:
        return '42.2K';
    }
  }

  double get distanceMeters {
    switch (this) {
      case RaceDistance.fiveKm:
        return 5000.0;
      case RaceDistance.tenKm:
        return 10000.0;
      case RaceDistance.halfMarathon:
        return 21097.5;
      case RaceDistance.marathon:
        return 42195.0;
    }
  }

  double get distanceKm => distanceMeters / 1000.0;
}

/// Predicted race performance result with trend metrics.
class RacePredictionResult {
  final RaceDistance distance;
  final Duration predictedDuration;
  final double paceSecondsPerKm;
  final int
  trendDeltaSeconds; // negative = improved (faster), positive = decayed
  final int confidencePercent;
  final String statusTag;

  const RacePredictionResult({
    required this.distance,
    required this.predictedDuration,
    required this.paceSecondsPerKm,
    required this.trendDeltaSeconds,
    required this.confidencePercent,
    required this.statusTag,
  });

  String get formattedTime {
    final hours = predictedDuration.inHours;
    final mins = predictedDuration.inMinutes % 60;
    final secs = predictedDuration.inSeconds % 60;

    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    } else {
      return '$mins:${secs.toString().padLeft(2, '0')}';
    }
  }

  String get formattedPace {
    final totalSec = paceSecondsPerKm.round();
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')} /km';
  }

  String get formattedTrendDelta {
    if (trendDeltaSeconds == 0) return 'Stabilní';
    final sign = trendDeltaSeconds < 0 ? '-' : '+';
    final absSec = trendDeltaSeconds.abs();
    if (absSec >= 60) {
      final mins = absSec ~/ 60;
      final secs = absSec % 60;
      return '$sign$mins:${secs.toString().padLeft(2, '0')}';
    }
    return '$sign${absSec}s';
  }

  bool get isImproved => trendDeltaSeconds < 0;
}

/// Complete Garmin-grade race prediction summary.
class GarminRacePredictorSummary {
  final double effectiveVo2max;
  final double recentWeeklyMileageKm;
  final List<RacePredictionResult> predictions;
  final DateTime calculatedAt;

  const GarminRacePredictorSummary({
    required this.effectiveVo2max,
    required this.recentWeeklyMileageKm,
    required this.predictions,
    required this.calculatedAt,
  });

  RacePredictionResult get fiveKm =>
      predictions.firstWhere((p) => p.distance == RaceDistance.fiveKm);
  RacePredictionResult get tenKm =>
      predictions.firstWhere((p) => p.distance == RaceDistance.tenKm);
  RacePredictionResult get halfMarathon =>
      predictions.firstWhere((p) => p.distance == RaceDistance.halfMarathon);
  RacePredictionResult get marathon =>
      predictions.firstWhere((p) => p.distance == RaceDistance.marathon);
}

/// Flagship race performance estimation engine based on Jack Daniels VDOT
/// and Pete Riegel endurance power-law modeling with weekly mileage fatigue scaling.
class GarminRaceTimePredictorService {
  GarminRaceTimePredictorService._();
  static final GarminRaceTimePredictorService instance =
      GarminRaceTimePredictorService._();

  static const int _maxCacheEntries = 16;
  static final LinkedHashMap<String, GarminRacePredictorSummary> _cache =
      LinkedHashMap<String, GarminRacePredictorSummary>();

  static void clearCache() {
    _cache.clear();
  }

  static String _buildCacheKey({
    required List<TrainingSession> allSessions,
    required UserProfile? profile,
    required DateTime now,
  }) {
    final dayKey = '${now.year}-${now.month}-${now.day}';
    int hash = 17;
    int latestMs = 0;
    for (final s in allSessions) {
      final ms = s.dateTime.millisecondsSinceEpoch;
      if (ms > latestMs) latestMs = ms;
      hash =
          0x1fffffff &
          (hash * 31 +
              Object.hash(
                s.id,
                s.distance,
                s.duration.inSeconds,
                s.averageHeartRate,
              ));
    }
    final hrKey = profile == null
        ? 'null'
        : '${profile.zoneConfig.maxHeartRate}:${profile.zoneConfig.restingHeartRate}';
    return '$dayKey|${allSessions.length}:$latestMs:$hash|$hrKey';
  }

  static double? _estimateSessionVo2(
    TrainingSession s,
    double hrMax,
    double hrRest,
  ) {
    final durationMinutes = s.duration.inSeconds / 60.0;
    if (durationMinutes <= 0) return null;
    final speedMPerMin = (s.distance * 1000.0) / durationMinutes;
    final oxygenCost =
        -4.60 +
        (0.182258 * speedMPerMin) +
        (0.000104 * speedMPerMin * speedMPerMin);
    final double estimatedVo2;
    if (s.averageHeartRate != null && s.averageHeartRate! > 100) {
      final hrRatio = ((s.averageHeartRate! - hrRest) / (hrMax - hrRest)).clamp(
        0.55,
        1.0,
      );
      estimatedVo2 = oxygenCost / hrRatio;
    } else {
      estimatedVo2 = oxygenCost / 0.85;
    }
    return (estimatedVo2 >= 30.0 && estimatedVo2 <= 85.0) ? estimatedVo2 : null;
  }

  static double _percentile75(List<double> estimates) {
    if (estimates.isEmpty) return 47.5;
    estimates.sort();
    final topIndex = (estimates.length * 0.75).floor().clamp(
      0,
      estimates.length - 1,
    );
    return estimates[topIndex];
  }

  /// Predicts race times for 5K, 10K, Half Marathon, and Full Marathon.
  GarminRacePredictorSummary predict({
    required List<TrainingSession> allSessions,
    UserProfile? profile,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final cacheKey = _buildCacheKey(
      allSessions: allSessions,
      profile: profile,
      now: now,
    );
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
      return cached;
    }

    // Single-pass scan over allSessions for 4-week volume, current VO2max, and 30d-ago VO2max.
    final fourWeeksAgo = now.subtract(const Duration(days: 28));
    final oneMonthAgo = now.subtract(const Duration(days: 30));
    final currentWindowStart = now.subtract(const Duration(days: 60));
    final pastWindowStart = oneMonthAgo.subtract(const Duration(days: 60));
    final hrMax = profile?.zoneConfig.maxHeartRate.toDouble() ?? 190.0;
    final hrRest = profile?.zoneConfig.restingHeartRate.toDouble() ?? 55.0;

    double totalRecentKm = 0.0;
    int recentCount = 0;
    final currentEstimates = <double>[];
    final pastEstimates = <double>[];

    for (final s in allSessions) {
      if (s.activityType != ActivityType.running &&
          s.activityType != ActivityType.trailRunning) {
        continue;
      }
      final dt = s.dateTime;
      if (dt.isAfter(now)) continue;

      if (dt.isAfter(fourWeeksAgo)) {
        totalRecentKm += s.distance;
        recentCount++;
      }

      if (s.distance >= 2.0 && s.duration.inMinutes >= 10) {
        final inCurrent = !dt.isBefore(currentWindowStart);
        final inPast =
            !dt.isBefore(pastWindowStart) && !dt.isAfter(oneMonthAgo);
        if (inCurrent || inPast) {
          final est = _estimateSessionVo2(s, hrMax, hrRest);
          if (est != null) {
            if (inCurrent) currentEstimates.add(est);
            if (inPast) pastEstimates.add(est);
          }
        }
      }
    }

    final avgWeeklyMileageKm = totalRecentKm / 4.0;
    final effectiveVo2max = _percentile75(currentEstimates);
    final pastVo2max = _percentile75(pastEstimates);

    // Calculate predictions for all 4 distances
    final predictions = <RacePredictionResult>[];
    for (final dist in RaceDistance.values) {
      final currentPred = _calculatePredictionForDistance(
        distance: dist,
        vo2max: effectiveVo2max,
        weeklyMileageKm: avgWeeklyMileageKm,
        sessionCount: recentCount,
      );

      final pastPred = _calculatePredictionForDistance(
        distance: dist,
        vo2max: pastVo2max,
        weeklyMileageKm: avgWeeklyMileageKm * 0.95,
        sessionCount: recentCount,
      );

      final deltaSec =
          currentPred.predictedDuration.inSeconds -
          pastPred.predictedDuration.inSeconds;

      predictions.add(
        RacePredictionResult(
          distance: dist,
          predictedDuration: currentPred.predictedDuration,
          paceSecondsPerKm: currentPred.paceSecondsPerKm,
          trendDeltaSeconds: deltaSec,
          confidencePercent: currentPred.confidencePercent,
          statusTag: currentPred.statusTag,
        ),
      );
    }

    final summary = GarminRacePredictorSummary(
      effectiveVo2max: effectiveVo2max,
      recentWeeklyMileageKm: avgWeeklyMileageKm,
      predictions: predictions,
      calculatedAt: now,
    );
    _cache[cacheKey] = summary;
    while (_cache.length > _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    return summary;
  }

  /// Calculates predicted time for a specific distance using Daniels/Riegel.
  RacePredictionResult _calculatePredictionForDistance({
    required RaceDistance distance,
    required double vo2max,
    required double weeklyMileageKm,
    required int sessionCount,
  }) {
    // Velocity at VO2max (vVO2max) in meters/minute using Daniels equation:
    // VO2 = -4.60 + 0.182258 * v + 0.000104 * v^2
    // 0.000104 * v^2 + 0.182258 * v - (4.60 + VO2) = 0
    const a = 0.000104;
    const b = 0.182258;
    final c = -(4.60 + vo2max);
    final discriminant = (b * b) - (4 * a * c);
    final vVo2maxMPerMin =
        (-b + math.sqrt(math.max(0.0, discriminant))) / (2 * a);

    // Baseline 5K prediction (fraction of VO2max ~95%)
    final v5kMPerMin = vVo2maxMPerMin * 0.952;
    final time5kMinutes = 5000.0 / v5kMPerMin;

    // Riegel fatigue exponent c adjusted for runner's weekly mileage
    // Elite marathoners have c ~ 1.055; undertrained runners suffer c ~ 1.11+
    double fatigueExponent = 1.060;
    if (weeklyMileageKm >= 60.0) {
      fatigueExponent = 1.055;
    } else if (weeklyMileageKm >= 40.0) {
      fatigueExponent = 1.065;
    } else if (weeklyMileageKm >= 25.0) {
      fatigueExponent = 1.080;
    } else if (weeklyMileageKm >= 12.0) {
      fatigueExponent = 1.095;
    } else {
      fatigueExponent = 1.115;
    }

    // Project using Pete Riegel power law: T2 = T1 * (D2 / D1)^c
    final double projectedMinutes;
    if (distance == RaceDistance.fiveKm) {
      projectedMinutes = time5kMinutes;
    } else {
      final ratio = distance.distanceMeters / 5000.0;
      projectedMinutes = time5kMinutes * math.pow(ratio, fatigueExponent);
    }

    final totalSeconds = (projectedMinutes * 60.0).round();
    final duration = Duration(seconds: totalSeconds);
    final paceSecPerKm = totalSeconds / distance.distanceKm;

    // Confidence and status tag
    int confidence = 50;
    if (sessionCount >= 12) {
      confidence = 94;
    } else if (sessionCount >= 6) {
      confidence = 82;
    } else if (sessionCount >= 2) {
      confidence = 68;
    }

    String statusTag = 'Stabilní';
    if (vo2max >= 55.0) {
      statusTag = 'Elitní forma';
    } else if (vo2max >= 48.0) {
      statusTag = 'Výborná kondice';
    } else if (weeklyMileageKm < 15.0 && distance == RaceDistance.marathon) {
      statusTag = 'Pozor na objem';
    } else if (confidence >= 80) {
      statusTag = 'Kalibrováno';
    }

    return RacePredictionResult(
      distance: distance,
      predictedDuration: duration,
      paceSecondsPerKm: paceSecPerKm,
      trendDeltaSeconds: 0,
      confidencePercent: confidence,
      statusTag: statusTag,
    );
  }
}
