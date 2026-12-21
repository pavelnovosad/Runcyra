import 'dart:math' as math;

import '../../models/split_data.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';

enum Vo2TrendRange { month, quarter, halfYear, year }

extension Vo2TrendRangeX on Vo2TrendRange {
  String get label {
    switch (this) {
      case Vo2TrendRange.month:
        return '1M';
      case Vo2TrendRange.quarter:
        return '3M';
      case Vo2TrendRange.halfYear:
        return '6M';
      case Vo2TrendRange.year:
        return '1Y';
    }
  }

  int get days {
    switch (this) {
      case Vo2TrendRange.month:
        return 30;
      case Vo2TrendRange.quarter:
        return 90;
      case Vo2TrendRange.halfYear:
        return 180;
      case Vo2TrendRange.year:
        return 365;
    }
  }

  String get description {
    switch (this) {
      case Vo2TrendRange.month:
        return 'Posledni mesic';
      case Vo2TrendRange.quarter:
        return 'Posledni 3 mesice';
      case Vo2TrendRange.halfYear:
        return 'Posledniho pul roku';
      case Vo2TrendRange.year:
        return 'Posledni rok';
    }
  }
}

class Vo2EstimateSample {
  final TrainingSession session;
  final double vo2max;
  final double confidence;
  final String source;
  final double distanceKm;
  final double durationMinutes;
  final double workoutSignal;
  final bool isBenchmarkEffort;

  const Vo2EstimateSample({
    required this.session,
    required this.vo2max,
    required this.confidence,
    required this.source,
    required this.distanceKm,
    required this.durationMinutes,
    required this.workoutSignal,
    required this.isBenchmarkEffort,
  });
}

class Vo2TrendPoint {
  final DateTime date;
  final double vo2max;
  final int contributingActivities;

  const Vo2TrendPoint({
    required this.date,
    required this.vo2max,
    required this.contributingActivities,
  });
}

class Vo2TrendSummary {
  final Vo2TrendRange range;
  final List<TrainingSession> totalActivities;
  final List<TrainingSession> filteredActivities;
  final List<Vo2EstimateSample> usedActivities;
  final List<Vo2TrendPoint> points;
  final double? currentVo2max;
  final double? delta;
  final double? bestVo2max;
  final DateTime? lastEstimateDate;

  const Vo2TrendSummary({
    required this.range,
    required this.totalActivities,
    required this.filteredActivities,
    required this.usedActivities,
    required this.points,
    required this.currentVo2max,
    required this.delta,
    required this.bestVo2max,
    required this.lastEstimateDate,
  });

  bool get hasData => currentVo2max != null && points.isNotEmpty;
}

class _Vo2Candidate {
  final double distanceKm;
  final Duration duration;
  final double? averageHeartRate;
  final double elevationPenalty;
  final String source;
  final double steadinessScore;
  final double dataSignal;
  final double resilienceScore;
  final double smoothnessScore;
  final double intervalPatternScore;
  final double supportScore;
  final double progressionScore;
  final double blowupRiskScore;

  const _Vo2Candidate({
    required this.distanceKm,
    required this.duration,
    required this.averageHeartRate,
    required this.elevationPenalty,
    required this.source,
    this.steadinessScore = 0.0,
    this.dataSignal = 0.0,
    this.resilienceScore = 0.0,
    this.smoothnessScore = 0.0,
    this.intervalPatternScore = 0.0,
    this.supportScore = 0.0,
    this.progressionScore = 0.0,
    this.blowupRiskScore = 0.0,
  });
}

class _QualitySegment {
  final int start;
  final int end;

  const _QualitySegment({required this.start, required this.end});

  int get seconds => end - start;
}

class Vo2MaxEstimationService {
  static const List<double> _targetDistancesKm = <double>[1.6, 3.0, 5.0, 10.0];
  static const List<int> _targetEffortMinutes = <int>[6, 12, 20, 30];
  static const List<double> _standardRaceDistancesKm = <double>[
    3.0,
    5.0,
    10.0,
    21.0975,
    42.195,
  ];
  static const List<String> _benchmarkKeywords = <String>[
    'race',
    'tt',
    'time trial',
    'parkrun',
    '5k',
    '10k',
    'half marathon',
    'half-marathon',
    'marathon',
    'test',
    'cooper',
  ];
  static const List<String> _qualityWorkoutKeywords = <String>[
    'interval',
    'repetition',
    'tempo',
    'threshold',
    'vo2',
    'track',
    'fartlek',
    'progression',
  ];

  Vo2TrendSummary buildSummary({
    required List<TrainingSession> activities,
    required DateTime referenceDate,
    required Vo2TrendRange range,
    UserProfile? profile,
    TrainingSession? ensureIncluded,
  }) {
    final merged = _mergeActivities(activities, ensureIncluded: ensureIncluded);
    final startDate = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    ).subtract(Duration(days: range.days));
    final endDate = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
      23,
      59,
      59,
    );

    final filtered =
        merged
            .where(
              (session) =>
                  !session.dateTime.isBefore(startDate) &&
                  !session.dateTime.isAfter(endDate),
            )
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final allValidSamples =
        merged
            .map((session) => _estimateFromSession(session, profile))
            .whereType<Vo2EstimateSample>()
            .toList()
          ..sort((a, b) => a.session.dateTime.compareTo(b.session.dateTime));

    final validSamples = allValidSamples
        .where(
          (sample) =>
              !sample.session.dateTime.isBefore(startDate) &&
              !sample.session.dateTime.isAfter(endDate),
        )
        .toList();

    final oneYearBack = endDate.subtract(const Duration(days: 365));
    final firstSampleDate = allValidSamples.isEmpty
        ? null
        : DateTime(
            allValidSamples.first.session.dateTime.year,
            allValidSamples.first.session.dateTime.month,
            allValidSamples.first.session.dateTime.day,
          );
    final historyStartDate = firstSampleDate == null
        ? startDate
        : (firstSampleDate.isAfter(oneYearBack)
              ? firstSampleDate
              : oneYearBack);
    final rawHistoryPoints = _buildTrendPoints(
      allValidSamples,
      historyStartDate,
      endDate,
      stepDays: 7,
    );
    final stabilizedHistoryPoints = _stabilizeTrendPoints(rawHistoryPoints);
    final points = stabilizedHistoryPoints
        .where(
          (point) =>
              !point.date.isBefore(startDate) && !point.date.isAfter(endDate),
        )
        .toList();
    final currentSnapshot = points.isNotEmpty
        ? points.last
        : (stabilizedHistoryPoints.isNotEmpty
              ? stabilizedHistoryPoints.last
              : _buildCompositePoint(allValidSamples, endDate));
    final currentVo2max = points.isNotEmpty
        ? points.last.vo2max
        : currentSnapshot?.vo2max;
    final delta = currentVo2max != null && points.isNotEmpty
        ? currentVo2max - points.first.vo2max
        : null;
    final bestVo2max = points.isEmpty
        ? (validSamples.isEmpty
              ? null
              : validSamples.map((sample) => sample.vo2max).reduce(math.max))
        : points.map((point) => point.vo2max).reduce(math.max);

    return Vo2TrendSummary(
      range: range,
      totalActivities: merged,
      filteredActivities: filtered,
      usedActivities: validSamples,
      points: points,
      currentVo2max: currentVo2max,
      delta: delta,
      bestVo2max: bestVo2max,
      lastEstimateDate: allValidSamples.isEmpty
          ? null
          : allValidSamples.last.session.dateTime,
    );
  }

  List<TrainingSession> _mergeActivities(
    List<TrainingSession> activities, {
    TrainingSession? ensureIncluded,
  }) {
    final all = <TrainingSession>[
      ...activities,
      ...[ensureIncluded].whereType<TrainingSession>(),
    ];
    final deduped = <String, TrainingSession>{};
    for (final session in all) {
      final key = [
        session.id,
        session.dateTime.toIso8601String(),
        session.distance.toStringAsFixed(3),
      ].join('|');
      deduped[key] = session;
    }
    return deduped.values.toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  Vo2EstimateSample? _estimateFromSession(
    TrainingSession session,
    UserProfile? profile,
  ) {
    if (!_supportsVo2Estimation(session)) return null;

    final candidates = _buildCandidates(session, profile);
    if (candidates.isEmpty) return null;

    Vo2EstimateSample? best;
    for (final candidate in candidates) {
      final estimate = _estimateCandidate(session, candidate, profile);
      if (estimate == null) continue;

      if (best == null) {
        best = estimate;
        continue;
      }

      final bestScore = best.vo2max * (0.85 + best.confidence * 0.3);
      final currentScore = estimate.vo2max * (0.85 + estimate.confidence * 0.3);
      if (currentScore > bestScore) {
        best = estimate;
      }
    }

    return best;
  }

  bool _supportsVo2Estimation(TrainingSession session) {
    if (!session.activityType.isRunningLike) return false;
    if (session.activityType == ActivityType.hiking) return false;
    if (session.distance < 1.5) return false;
    if (session.movingTime.inMinutes < 6) return false;
    return true;
  }

  double _workoutSignal(TrainingSession session) {
    final label = '${session.displayTitle} ${session.resolvedActivityLabel}'
        .toLowerCase();
    if (_benchmarkKeywords.any(label.contains)) return 1.0;
    if (_looksLikeRaceDistance(session.distance)) return 0.45;
    if (_qualityWorkoutKeywords.any(label.contains)) return 0.7;
    return 0.0;
  }

  bool _isBenchmarkEffort(TrainingSession session) {
    return _workoutSignal(session) >= 0.95;
  }

  List<_Vo2Candidate> _buildCandidates(
    TrainingSession session,
    UserProfile? profile,
  ) {
    final candidates = <_Vo2Candidate>[];
    final fullActivityCandidate = _Vo2Candidate(
      distanceKm: session.distance,
      duration: session.movingTime,
      averageHeartRate: session.averageHeartRate,
      elevationPenalty: _elevationPenalty(
        session.elevationGain,
        session.distance,
      ),
      source: 'full activity',
      steadinessScore: _fullActivitySteadiness(session),
      dataSignal: _fullActivityDataSignal(session, profile),
      resilienceScore: _fullActivityResilience(session),
      smoothnessScore: _fullActivitySmoothness(session),
      intervalPatternScore: _fullActivityIntervalPattern(session),
      supportScore: _fullActivitySupportScore(session),
      progressionScore: _fullActivityProgression(session),
      blowupRiskScore: _fullActivityBlowupRisk(session),
    );

    final splits = session.splitsData?.splits;
    if (_qualifiesAsPerformanceEffort(
          session,
          profile,
          candidate: fullActivityCandidate,
        ) ||
        splits == null ||
        splits.isEmpty) {
      candidates.add(fullActivityCandidate);
    }

    if (splits == null || splits.isEmpty) {
      return candidates;
    }

    for (final targetDistance in _targetDistancesKm) {
      final rolling = _fastestRollingSplitEffort(
        splits,
        targetDistanceKm: targetDistance,
      );
      if (rolling != null) {
        candidates.add(rolling);
      }
    }

    for (final targetMinutes in _targetEffortMinutes) {
      final splitSustained = _bestSustainedEffortFromSplits(
        splits,
        targetMinutes: targetMinutes,
      );
      if (splitSustained != null) {
        candidates.add(splitSustained);
      }
      final sustained = _bestSustainedEffortFromStream(
        session,
        targetMinutes: targetMinutes,
        profile: profile,
      );
      if (sustained != null) {
        candidates.add(sustained);
      }
      final segmentedSplit = _bestSegmentedEffortFromSplits(
        splits,
        targetMinutes: targetMinutes,
        profile: profile,
      );
      if (segmentedSplit != null) {
        candidates.add(segmentedSplit);
      }
      final segmentedStream = _bestSegmentedEffortFromStream(
        session,
        targetMinutes: targetMinutes,
        profile: profile,
      );
      if (segmentedStream != null) {
        candidates.add(segmentedStream);
      }
    }

    if (candidates.isEmpty) {
      candidates.add(fullActivityCandidate);
    }

    return candidates;
  }

  bool _qualifiesAsPerformanceEffort(
    TrainingSession session,
    UserProfile? profile, {
    required _Vo2Candidate candidate,
  }) {
    final maxHeartRate = profile?.zoneConfig.maxHeartRate.toDouble();
    final avgHeartRate = candidate.averageHeartRate;
    final avgPace = session.averagePaceSecondsPerKm;
    final bestPace = session.bestPace;
    final durationMinutes = candidate.duration.inSeconds / 60;

    if (durationMinutes < 8) return false;

    if (maxHeartRate != null && avgHeartRate != null && maxHeartRate > 0) {
      final hrRatio = avgHeartRate / maxHeartRate;
      if (hrRatio >= 0.84) return true;
      if (hrRatio < 0.78) return false;
    }

    if (avgPace != null && bestPace != null && avgPace > 0) {
      final paceRatio = bestPace / avgPace;
      if (paceRatio >= 0.92) return true;
      if (paceRatio < 0.84) return false;
    }

    if (_isBenchmarkEffort(session)) return true;
    if (_looksLikeRaceDistance(candidate.distanceKm)) return true;
    return durationMinutes <= 50;
  }

  _Vo2Candidate? _fastestRollingSplitEffort(
    List<Split> splits, {
    required double targetDistanceKm,
  }) {
    if (splits.isEmpty) return null;

    var bestTimeSeconds = double.infinity;
    var bestDistance = 0.0;
    double? bestHr;
    double elevationGain = 0;

    double distance = 0;
    int timeSeconds = 0;
    double hrWeighted = 0;
    double hrWeight = 0;
    double climb = 0;
    var start = 0;

    for (var end = 0; end < splits.length; end++) {
      final split = splits[end];
      distance += split.distance;
      timeSeconds += split.activeTime?.inSeconds ?? split.time.inSeconds;

      if (split.avgHeartRate != null) {
        hrWeighted += split.avgHeartRate! * split.distance;
        hrWeight += split.distance;
      }
      if (split.elevationChange != null && split.elevationChange! > 0) {
        climb += split.elevationChange!;
      }

      while (distance >= targetDistanceKm && start <= end) {
        final ratio = targetDistanceKm / distance;
        final adjustedSeconds = timeSeconds * ratio;
        if (adjustedSeconds < bestTimeSeconds) {
          bestTimeSeconds = adjustedSeconds;
          bestDistance = targetDistanceKm;
          bestHr = hrWeight > 0 ? hrWeighted / hrWeight : null;
          elevationGain = climb * ratio;
        }
        final drop = splits[start++];
        distance -= drop.distance;
        timeSeconds -= drop.activeTime?.inSeconds ?? drop.time.inSeconds;
        if (drop.avgHeartRate != null) {
          hrWeighted -= drop.avgHeartRate! * drop.distance;
          hrWeight -= drop.distance;
        }
        if (drop.elevationChange != null && drop.elevationChange! > 0) {
          climb -= drop.elevationChange!;
        }
        if (start > end) {
          distance = 0;
          timeSeconds = 0;
          hrWeighted = 0;
          hrWeight = 0;
          climb = 0;
        }
      }
    }

    if (!bestTimeSeconds.isFinite || bestDistance <= 0) return null;
    if (bestTimeSeconds < 6 * 60 || bestTimeSeconds > 75 * 60) return null;

    return _Vo2Candidate(
      distanceKm: bestDistance,
      duration: Duration(seconds: bestTimeSeconds.round()),
      averageHeartRate: bestHr,
      elevationPenalty: _elevationPenalty(elevationGain, bestDistance),
      source:
          'best ${targetDistanceKm.toStringAsFixed(targetDistanceKm.truncateToDouble() == targetDistanceKm ? 0 : 1)} km effort',
      steadinessScore: bestDistance >= 3 ? 0.72 : 0.62,
      dataSignal: 0.70,
      resilienceScore: bestDistance >= 3 ? 0.58 : 0.46,
      smoothnessScore: bestDistance >= 3 ? 0.66 : 0.54,
      intervalPatternScore: 0.18,
      supportScore: bestHr != null ? 0.42 : 0.24,
      progressionScore: 0.52,
      blowupRiskScore: 0.16,
    );
  }

  _Vo2Candidate? _bestSustainedEffortFromSplits(
    List<Split> splits, {
    required int targetMinutes,
  }) {
    if (splits.isEmpty) return null;

    final targetSeconds = targetMinutes * 60;
    double bestDistanceKm = 0.0;
    double? bestHr;
    double bestClimb = 0.0;
    double bestSupport = 0.0;

    int elapsedSeconds = 0;
    double distanceKm = 0.0;
    double hrWeighted = 0.0;
    double hrWeight = 0.0;
    double climb = 0.0;
    double cadenceWeighted = 0.0;
    double cadenceWeight = 0.0;
    double powerWeighted = 0.0;
    double powerWeight = 0.0;
    var start = 0;

    for (var end = 0; end < splits.length; end++) {
      final split = splits[end];
      elapsedSeconds += split.activeTime?.inSeconds ?? split.time.inSeconds;
      distanceKm += split.distance;
      if (split.avgHeartRate != null) {
        hrWeighted += split.avgHeartRate! * split.distance;
        hrWeight += split.distance;
      }
      if (split.elevationChange != null && split.elevationChange! > 0) {
        climb += split.elevationChange!;
      }
      if (split.cadence != null) {
        cadenceWeighted += split.cadence! * split.distance;
        cadenceWeight += split.distance;
      }
      if (split.avgPower != null) {
        powerWeighted += split.avgPower! * split.distance;
        powerWeight += split.distance;
      }

      while (elapsedSeconds >= targetSeconds && start <= end) {
        final ratio = targetSeconds / elapsedSeconds;
        final adjustedDistance = distanceKm * ratio;
        final avgCadence = cadenceWeight > 0
            ? cadenceWeighted / cadenceWeight
            : null;
        final avgPower = powerWeight > 0 ? powerWeighted / powerWeight : null;
        final support = _splitSupportScore(
          averageCadence: avgCadence,
          averagePower: avgPower,
          averageHeartRate: hrWeight > 0 ? hrWeighted / hrWeight : null,
        );
        if (adjustedDistance > bestDistanceKm) {
          bestDistanceKm = adjustedDistance;
          bestHr = hrWeight > 0 ? hrWeighted / hrWeight : null;
          bestClimb = climb * ratio;
          bestSupport = support;
        }
        final drop = splits[start++];
        elapsedSeconds -= drop.activeTime?.inSeconds ?? drop.time.inSeconds;
        distanceKm -= drop.distance;
        if (drop.avgHeartRate != null) {
          hrWeighted -= drop.avgHeartRate! * drop.distance;
          hrWeight -= drop.distance;
        }
        if (drop.elevationChange != null && drop.elevationChange! > 0) {
          climb -= drop.elevationChange!;
        }
        if (drop.cadence != null) {
          cadenceWeighted -= drop.cadence! * drop.distance;
          cadenceWeight -= drop.distance;
        }
        if (drop.avgPower != null) {
          powerWeighted -= drop.avgPower! * drop.distance;
          powerWeight -= drop.distance;
        }
        if (start > end) {
          elapsedSeconds = 0;
          distanceKm = 0.0;
          hrWeighted = 0.0;
          hrWeight = 0.0;
          climb = 0.0;
          cadenceWeighted = 0.0;
          cadenceWeight = 0.0;
          powerWeighted = 0.0;
          powerWeight = 0.0;
        }
      }
    }

    if (bestDistanceKm <= 0) {
      return null;
    }

    return _Vo2Candidate(
      distanceKm: bestDistanceKm,
      duration: Duration(seconds: targetSeconds),
      averageHeartRate: bestHr,
      elevationPenalty: _elevationPenalty(bestClimb, bestDistanceKm),
      source: 'best $targetMinutes min split effort',
      steadinessScore: bestDistanceKm >= 3 ? 0.60 : 0.50,
      dataSignal: 0.54,
      resilienceScore: bestDistanceKm >= 3 ? 0.48 : 0.38,
      smoothnessScore: bestDistanceKm >= 3 ? 0.52 : 0.42,
      intervalPatternScore: 0.16,
      supportScore: bestSupport,
      progressionScore: 0.48,
      blowupRiskScore: 0.18,
    );
  }

  _Vo2Candidate? _bestSustainedEffortFromStream(
    TrainingSession session, {
    required int targetMinutes,
    required UserProfile? profile,
  }) {
    final distances = session.distanceBySecond;
    if (distances == null || distances.length < targetMinutes * 60) {
      return null;
    }

    final totalSeconds = targetMinutes * 60;
    final heartRates = session.heartRateBySecond;
    final elevations = session.elevationBySecond;
    final paces = session.paceBySecond;
    final speeds = session.speedBySecond;

    double bestDistanceKm = 0.0;
    double? bestHr;
    double bestClimb = 0.0;
    double bestSteadiness = 0.0;
    double bestDataSignal = 0.0;
    double bestResilience = 0.0;
    double bestSmoothness = 0.0;
    double bestIntervalPattern = 0.0;
    double bestSupport = 0.0;

    for (var start = 0; start + totalSeconds < distances.length; start += 5) {
      final end = start + totalSeconds;
      final distanceKm = distances[end] - distances[start];
      if (distanceKm <= 0.8) continue;

      final hr = _averageWindow(heartRates, start, end);
      final climb = _positiveElevationGain(elevations, start, end);
      final steadiness = session.activityType.isCyclingLike
          ? _steadinessFromSeries(speeds, start, end, maxReasonableValue: 85)
          : _steadinessFromSeries(
              paces,
              start,
              end,
              maxReasonableValue: 1200,
              invert: true,
            );
      final dataSignal = _streamEffortSignal(
        session,
        start: start,
        end: end,
        averageHeartRate: hr,
        steadiness: steadiness,
        profile: profile,
      );
      final resilience = _effortResilienceSignal(
        session,
        start: start,
        end: end,
      );
      final smoothness = _effortSmoothnessSignal(
        session,
        start: start,
        end: end,
      );
      final intervalPattern = _intervalPatternSignal(
        session,
        start: start,
        end: end,
      );
      final support = _windowSupportScore(
        session,
        start: start,
        end: end,
        averageHeartRate: hr,
      );

      final score =
          (distanceKm * 1.8) +
          (steadiness * 1.1) +
          (dataSignal * 1.3) +
          (resilience * 1.2) +
          (smoothness * 1.15) +
          (support * 0.9) -
          (intervalPattern * 0.95);
      final bestScore =
          (bestDistanceKm * 1.8) +
          (bestSteadiness * 1.1) +
          (bestDataSignal * 1.3) +
          (bestResilience * 1.2) +
          (bestSmoothness * 1.15) +
          (bestSupport * 0.9) -
          (bestIntervalPattern * 0.95);
      if (score > bestScore) {
        bestDistanceKm = distanceKm;
        bestHr = hr;
        bestClimb = climb;
        bestSteadiness = steadiness;
        bestDataSignal = dataSignal;
        bestResilience = resilience;
        bestSmoothness = smoothness;
        bestIntervalPattern = intervalPattern;
        bestSupport = support;
      }
    }

    if (bestDistanceKm <= 0) {
      return null;
    }

    return _Vo2Candidate(
      distanceKm: bestDistanceKm,
      duration: Duration(seconds: totalSeconds),
      averageHeartRate: bestHr,
      elevationPenalty: _elevationPenalty(bestClimb, bestDistanceKm),
      source: 'best $targetMinutes min sustained effort',
      steadinessScore: bestSteadiness,
      dataSignal: bestDataSignal,
      resilienceScore: bestResilience,
      smoothnessScore: bestSmoothness,
      intervalPatternScore: bestIntervalPattern,
      supportScore: bestSupport,
      progressionScore: 0.50,
      blowupRiskScore: 0.16,
    );
  }

  _Vo2Candidate? _bestSegmentedEffortFromSplits(
    List<Split> splits, {
    required int targetMinutes,
    required UserProfile? profile,
  }) {
    if (splits.length < 4) return null;

    final maxHeartRate = profile?.zoneConfig.maxHeartRate.toDouble();
    final blockDurations = splits
        .map((split) => split.activeTime?.inSeconds ?? split.time.inSeconds)
        .toList();
    final blockDistances = splits.map((split) => split.distance).toList();
    final blockSpeeds = <double>[];
    final blockHrs = <double?>[];

    for (var i = 0; i < splits.length; i++) {
      final seconds = blockDurations[i];
      final distanceKm = blockDistances[i];
      blockSpeeds.add(
        seconds > 0 && distanceKm > 0 ? distanceKm / (seconds / 3600) : 0.0,
      );
      blockHrs.add(splits[i].avgHeartRate);
    }

    final segments = _qualitySegmentsFromBlocks(
      blockSpeeds,
      blockHrs,
      blockDurations,
      maxHeartRate: maxHeartRate,
      minimumSegmentSeconds: math.max(360, targetMinutes * 45),
      maxGapBlocks: 1,
      absoluteSpeedFloor: 7.5,
    );
    if (segments.isEmpty) return null;

    final targetSeconds = targetMinutes * 60;
    _Vo2Candidate? best;
    double bestScore = double.negativeInfinity;

    for (final segment in segments) {
      var elapsedSeconds = 0;
      double distanceKm = 0.0;
      double hrWeighted = 0.0;
      double hrWeight = 0.0;
      double climb = 0.0;
      double cadenceWeighted = 0.0;
      double cadenceWeight = 0.0;
      double powerWeighted = 0.0;
      double powerWeight = 0.0;

      for (var index = segment.start; index < segment.end; index++) {
        final split = splits[index];
        final seconds = split.activeTime?.inSeconds ?? split.time.inSeconds;
        elapsedSeconds += seconds;
        distanceKm += split.distance;
        if (split.avgHeartRate != null) {
          hrWeighted += split.avgHeartRate! * split.distance;
          hrWeight += split.distance;
        }
        if (split.elevationChange != null && split.elevationChange! > 0) {
          climb += split.elevationChange!;
        }
        if (split.cadence != null) {
          cadenceWeighted += split.cadence! * split.distance;
          cadenceWeight += split.distance;
        }
        if (split.avgPower != null) {
          powerWeighted += split.avgPower! * split.distance;
          powerWeight += split.distance;
        }
      }

      if (elapsedSeconds < math.max(360, targetSeconds ~/ 2) ||
          distanceKm <= 0) {
        continue;
      }

      final adjustedRatio = elapsedSeconds > targetSeconds
          ? targetSeconds / elapsedSeconds
          : 1.0;
      final adjustedDistance = distanceKm * adjustedRatio;
      final avgHr = hrWeight > 0 ? hrWeighted / hrWeight : null;
      final avgCadence = cadenceWeight > 0
          ? cadenceWeighted / cadenceWeight
          : null;
      final avgPower = powerWeight > 0 ? powerWeighted / powerWeight : null;
      final support = _splitSupportScore(
        averageCadence: avgCadence,
        averagePower: avgPower,
        averageHeartRate: avgHr,
      );
      final steadiness = _blockSteadiness(
        blockSpeeds.sublist(segment.start, segment.end),
      );
      final intervalPattern = _blockIntervalPattern(
        blockSpeeds.sublist(segment.start, segment.end),
      );
      final progression = _blockProgressionSignal(
        blockSpeeds.sublist(segment.start, segment.end),
      );
      final blowupRisk = _blockBlowupRisk(
        blockSpeeds.sublist(segment.start, segment.end),
      );
      final durationFit =
          1.0 -
          ((elapsedSeconds - targetSeconds).abs() /
                  math.max(targetSeconds.toDouble(), 1.0))
              .clamp(0.0, 1.0);
      final score =
          (adjustedDistance * 1.95) +
          (steadiness * 1.20) +
          (durationFit * 0.95) +
          (progression * 0.80) +
          (support * 0.80) -
          (blowupRisk * 1.05) -
          (intervalPattern * 0.90);

      if (score <= bestScore) continue;
      bestScore = score;
      best = _Vo2Candidate(
        distanceKm: adjustedDistance,
        duration: Duration(seconds: math.min(elapsedSeconds, targetSeconds)),
        averageHeartRate: avgHr,
        elevationPenalty: _elevationPenalty(
          climb * adjustedRatio,
          adjustedDistance,
        ),
        source: 'segmented $targetMinutes min split effort',
        steadinessScore: (steadiness * 0.82 + durationFit * 0.18).clamp(
          0.0,
          1.0,
        ),
        dataSignal: (0.52 + durationFit * 0.18 + support * 0.12).clamp(
          0.0,
          1.0,
        ),
        resilienceScore: (0.44 + steadiness * 0.24).clamp(0.0, 1.0),
        smoothnessScore: (steadiness * 0.74 + durationFit * 0.12).clamp(
          0.0,
          1.0,
        ),
        intervalPatternScore: intervalPattern,
        supportScore: support,
        progressionScore: progression,
        blowupRiskScore: blowupRisk,
      );
    }

    return best;
  }

  _Vo2Candidate? _bestSegmentedEffortFromStream(
    TrainingSession session, {
    required int targetMinutes,
    required UserProfile? profile,
  }) {
    final distances = session.distanceBySecond;
    if (distances == null || distances.length < 360) {
      return null;
    }

    final maxHeartRate = profile?.zoneConfig.maxHeartRate.toDouble();
    const blockSeconds = 30;
    final blockSpeeds = <double>[];
    final blockHrs = <double?>[];
    final blockDurations = <int>[];
    final blockStarts = <int>[];

    for (
      var start = 0;
      start + blockSeconds < distances.length;
      start += blockSeconds
    ) {
      final end = start + blockSeconds;
      final speed = _windowSpeed(distances, start, end);
      if (speed == null || !speed.isFinite || speed <= 0) continue;
      blockStarts.add(start);
      blockDurations.add(blockSeconds);
      blockSpeeds.add(speed);
      blockHrs.add(_averageWindow(session.heartRateBySecond, start, end));
    }

    if (blockSpeeds.length < 6) {
      return null;
    }

    final segments = _qualitySegmentsFromBlocks(
      blockSpeeds,
      blockHrs,
      blockDurations,
      maxHeartRate: maxHeartRate,
      minimumSegmentSeconds: math.max(360, targetMinutes * 45),
      maxGapBlocks: 1,
      absoluteSpeedFloor: 8.0,
    );
    if (segments.isEmpty) {
      return null;
    }

    final targetSeconds = targetMinutes * 60;
    _Vo2Candidate? best;
    double bestScore = double.negativeInfinity;

    for (final segment in segments) {
      final startSecond = blockStarts[segment.start];
      final endBlockIndex = segment.end - 1;
      final endSecond = math.min(
        distances.length - 1,
        blockStarts[endBlockIndex] + blockDurations[endBlockIndex],
      );
      final durationSeconds = endSecond - startSecond;
      if (durationSeconds < math.max(360, targetSeconds ~/ 2)) {
        continue;
      }

      final rawDistance = distances[endSecond] - distances[startSecond];
      if (rawDistance <= 0.8) continue;

      final adjustedRatio = durationSeconds > targetSeconds
          ? targetSeconds / durationSeconds
          : 1.0;
      final adjustedDistance = rawDistance * adjustedRatio;
      final hr = _averageWindow(
        session.heartRateBySecond,
        startSecond,
        endSecond,
      );
      final climb = _positiveElevationGain(
        session.elevationBySecond,
        startSecond,
        endSecond,
      );
      final steadiness = session.activityType.isCyclingLike
          ? _steadinessFromSeries(
              session.speedBySecond,
              startSecond,
              endSecond,
              maxReasonableValue: 85,
            )
          : _steadinessFromSeries(
              session.paceBySecond,
              startSecond,
              endSecond,
              maxReasonableValue: 1200,
              invert: true,
            );
      final dataSignal = _streamEffortSignal(
        session,
        start: startSecond,
        end: endSecond,
        averageHeartRate: hr,
        steadiness: steadiness,
        profile: profile,
      );
      final resilience = _effortResilienceSignal(
        session,
        start: startSecond,
        end: endSecond,
      );
      final smoothness = _effortSmoothnessSignal(
        session,
        start: startSecond,
        end: endSecond,
      );
      final intervalPattern = _intervalPatternSignal(
        session,
        start: startSecond,
        end: endSecond,
      );
      final support = _windowSupportScore(
        session,
        start: startSecond,
        end: endSecond,
        averageHeartRate: hr,
      );
      final durationFit =
          1.0 -
          ((durationSeconds - targetSeconds).abs() /
                  math.max(targetSeconds.toDouble(), 1.0))
              .clamp(0.0, 1.0);
      final blockAlignment = _segmentAlignmentScore(
        blockSpeeds,
        segment: segment,
      );
      final progression = _progressionSignal(
        session,
        start: startSecond,
        end: endSecond,
      );
      final blowupRisk = _blowupRiskSignal(
        session,
        start: startSecond,
        end: endSecond,
      );

      final score =
          (adjustedDistance * 2.15) +
          (steadiness * 1.10) +
          (dataSignal * 1.25) +
          (resilience * 1.15) +
          (smoothness * 1.00) +
          (support * 0.90) +
          (durationFit * 0.95) +
          (blockAlignment * 0.75) -
          (blowupRisk * 1.10) +
          (progression * 0.95) -
          (intervalPattern * 0.95);
      if (score <= bestScore) continue;

      bestScore = score;
      best = _Vo2Candidate(
        distanceKm: adjustedDistance,
        duration: Duration(seconds: math.min(durationSeconds, targetSeconds)),
        averageHeartRate: hr,
        elevationPenalty: _elevationPenalty(
          climb * adjustedRatio,
          adjustedDistance,
        ),
        source: 'segmented $targetMinutes min effort',
        steadinessScore: ((steadiness * 0.78) + (blockAlignment * 0.22)).clamp(
          0.0,
          1.0,
        ),
        dataSignal: ((dataSignal * 0.82) + (durationFit * 0.18)).clamp(
          0.0,
          1.0,
        ),
        resilienceScore: resilience,
        smoothnessScore: smoothness,
        intervalPatternScore: intervalPattern,
        supportScore: support,
        progressionScore: progression,
        blowupRiskScore: blowupRisk,
      );
    }

    return best;
  }

  Vo2EstimateSample? _estimateCandidate(
    TrainingSession session,
    _Vo2Candidate candidate,
    UserProfile? profile,
  ) {
    final durationMinutes = candidate.duration.inSeconds / 60;
    if (durationMinutes < 6 || durationMinutes > 240) return null;

    final distanceMeters = candidate.distanceKm * 1000;
    if (distanceMeters <= 0) return null;

    final velocityMetersPerMinute = distanceMeters / durationMinutes;
    final oxygenCost =
        -4.60 +
        (0.182258 * velocityMetersPerMinute) +
        (0.000104 * math.pow(velocityMetersPerMinute, 2));
    final raceFraction =
        0.8 +
        0.1894393 * math.exp(-0.012778 * durationMinutes) +
        0.2989558 * math.exp(-0.1932605 * durationMinutes);

    if (raceFraction <= 0) return null;

    var vo2max = oxygenCost / raceFraction;
    vo2max -= candidate.elevationPenalty;

    if (vo2max.isNaN || vo2max.isInfinite || vo2max < 20 || vo2max > 92) {
      return null;
    }

    final confidence = _confidenceForCandidate(session, candidate, profile);
    vo2max = _applyPerformanceCalibration(
      vo2max: vo2max,
      session: session,
      candidate: candidate,
      profile: profile,
      confidence: confidence,
    );
    if (confidence < 0.42) return null;
    final workoutSignal = _workoutSignal(session);

    return Vo2EstimateSample(
      session: session,
      vo2max: vo2max,
      confidence: confidence,
      source: candidate.source,
      distanceKm: candidate.distanceKm,
      durationMinutes: durationMinutes,
      workoutSignal: workoutSignal,
      isBenchmarkEffort: _isBenchmarkEffort(session),
    );
  }

  double _confidenceForCandidate(
    TrainingSession session,
    _Vo2Candidate candidate,
    UserProfile? profile,
  ) {
    final durationMinutes = candidate.duration.inMinutes.toDouble();
    final durationFactor = ((durationMinutes.clamp(10.0, 45.0) - 10.0) / 35.0);
    final distanceFactor =
        ((candidate.distanceKm.clamp(2.0, 10.0) - 2.0) / 8.0);

    var confidence = 0.46 + durationFactor * 0.18 + distanceFactor * 0.18;
    confidence += _durationPreferenceBoost(durationMinutes, candidate.source);
    confidence += _workoutSignal(session) * 0.10;

    final maxHeartRate = profile?.zoneConfig.maxHeartRate;
    final avgHeartRate = candidate.averageHeartRate;
    if (maxHeartRate != null && avgHeartRate != null && maxHeartRate > 0) {
      final ratio = avgHeartRate / maxHeartRate;
      if (ratio >= 0.88) {
        confidence += 0.22;
      } else if (ratio >= 0.84) {
        confidence += 0.16;
      } else if (ratio >= 0.80) {
        confidence += 0.11;
      } else if (ratio >= 0.76) {
        confidence += 0.05;
      } else {
        confidence -= 0.10;
      }
    } else if (candidate.averageHeartRate != null) {
      confidence += 0.04;
    }

    if (candidate.source != 'full activity') {
      confidence += 0.10;
    } else if (!_qualifiesAsPerformanceEffort(
      session,
      profile,
      candidate: candidate,
    )) {
      confidence -= 0.16;
    }

    if (_looksLikeRaceDistance(candidate.distanceKm)) {
      confidence += 0.08;
    }

    confidence += candidate.steadinessScore * 0.08;
    confidence += candidate.dataSignal * 0.10;
    confidence += candidate.resilienceScore * 0.09;
    confidence += candidate.smoothnessScore * 0.08;
    confidence -= candidate.intervalPatternScore * 0.10;
    confidence += candidate.supportScore * 0.07;
    confidence += candidate.progressionScore * 0.08;
    confidence -= candidate.blowupRiskScore * 0.12;

    final avgPaceSec = session.averagePaceSecondsPerKm;
    if (session.bestPace != null &&
        avgPaceSec != null &&
        avgPaceSec > 0 &&
        candidate.source == 'full activity') {
      final ratio = session.bestPace! / avgPaceSec;
      if (ratio < 0.86) {
        confidence -= 0.10;
      }
    }

    if (session.activityType == ActivityType.trailRunning) {
      confidence -= 0.08;
    }

    confidence -= candidate.elevationPenalty * 0.04;
    return confidence.clamp(0.25, 0.97);
  }

  double _elevationPenalty(double? elevationGain, double distanceKm) {
    if (elevationGain == null || elevationGain <= 0 || distanceKm <= 0) {
      return 0;
    }

    final climbPerKm = elevationGain / distanceKm;
    if (climbPerKm <= 12) return 0;
    if (climbPerKm <= 25) return 0.4;
    if (climbPerKm <= 40) return 0.8;
    if (climbPerKm <= 60) return 1.4;
    return 2.1;
  }

  double _durationPreferenceBoost(double durationMinutes, String source) {
    if (source != 'full activity') {
      if (durationMinutes >= 12 && durationMinutes <= 35) return 0.10;
      if (durationMinutes > 35 && durationMinutes <= 55) return 0.06;
      return 0.03;
    }

    if (durationMinutes >= 18 && durationMinutes <= 45) return 0.06;
    if (durationMinutes > 45 && durationMinutes <= 75) return 0.02;
    if (durationMinutes < 10) return -0.08;
    return -0.02;
  }

  double _applyPerformanceCalibration({
    required double vo2max,
    required TrainingSession session,
    required _Vo2Candidate candidate,
    required UserProfile? profile,
    required double confidence,
  }) {
    var adjustment = 0.0;
    final workoutSignal = _workoutSignal(session);
    final isRaceDistance = _looksLikeRaceDistance(candidate.distanceKm);
    final durationMinutes = candidate.duration.inSeconds / 60;

    if (isRaceDistance) {
      adjustment += 0.8 + (confidence * 0.9);
    }

    adjustment += candidate.dataSignal * 0.85;
    adjustment += candidate.steadinessScore * 0.55;
    adjustment += candidate.resilienceScore * 0.75;
    adjustment += candidate.smoothnessScore * 0.60;
    adjustment -= candidate.intervalPatternScore * 0.70;
    adjustment += candidate.supportScore * 0.45;
    adjustment += candidate.progressionScore * 0.70;
    adjustment -= candidate.blowupRiskScore * 0.95;

    if (candidate.source != 'full activity' &&
        candidate.distanceKm >= 3 &&
        candidate.distanceKm <= 10 &&
        confidence >= 0.74) {
      adjustment += 0.45;
    }

    if (workoutSignal >= 0.7 &&
        durationMinutes >= 10 &&
        durationMinutes <= 45) {
      adjustment += 0.35 + (workoutSignal * 0.55);
    }

    final maxHeartRate = profile?.zoneConfig.maxHeartRate;
    final avgHeartRate = candidate.averageHeartRate;
    if (maxHeartRate != null &&
        avgHeartRate != null &&
        maxHeartRate > 0 &&
        avgHeartRate > 0) {
      final hrRatio = avgHeartRate / maxHeartRate;
      if (hrRatio >= 0.91) {
        adjustment += 0.95;
      } else if (hrRatio >= 0.88) {
        adjustment += 0.65;
      } else if (hrRatio >= 0.85) {
        adjustment += 0.35;
      }
    }

    if (_isBenchmarkEffort(session)) {
      adjustment += 0.6;
    }

    return vo2max + adjustment.clamp(0.0, 3.4);
  }

  double _fullActivitySteadiness(TrainingSession session) {
    final series = session.activityType.isCyclingLike
        ? session.speedBySecond
        : session.paceBySecond;
    if (series == null || series.isEmpty) {
      return 0.35;
    }
    return _steadinessFromSeries(
      series,
      0,
      series.length - 1,
      maxReasonableValue: session.activityType.isCyclingLike ? 85 : 1200,
      invert: !session.activityType.isCyclingLike,
    );
  }

  double _fullActivityDataSignal(
    TrainingSession session,
    UserProfile? profile,
  ) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 60) {
      return 0.25;
    }
    return _streamEffortSignal(
      session,
      start: 0,
      end: length - 1,
      averageHeartRate: session.averageHeartRate,
      steadiness: _fullActivitySteadiness(session),
      profile: profile,
    );
  }

  double _fullActivityResilience(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 240) {
      return 0.32;
    }
    return _effortResilienceSignal(session, start: 0, end: length - 1);
  }

  double _fullActivitySmoothness(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 240) {
      return 0.30;
    }
    return _effortSmoothnessSignal(session, start: 0, end: length - 1);
  }

  double _fullActivityIntervalPattern(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 240) {
      return 0.08;
    }
    return _intervalPatternSignal(session, start: 0, end: length - 1);
  }

  double _fullActivitySupportScore(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 60) {
      return 0.18;
    }
    return _windowSupportScore(
      session,
      start: 0,
      end: length - 1,
      averageHeartRate: session.averageHeartRate,
    );
  }

  double _fullActivityProgression(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 240) {
      return 0.30;
    }
    return _progressionSignal(session, start: 0, end: length - 1);
  }

  double _fullActivityBlowupRisk(TrainingSession session) {
    final length =
        session.distanceBySecond?.length ??
        session.paceBySecond?.length ??
        session.speedBySecond?.length ??
        0;
    if (length < 240) {
      return 0.16;
    }
    return _blowupRiskSignal(session, start: 0, end: length - 1);
  }

  double _streamEffortSignal(
    TrainingSession session, {
    required int start,
    required int end,
    required double? averageHeartRate,
    required double steadiness,
    required UserProfile? profile,
  }) {
    var signal = 0.18 + (steadiness * 0.34);
    final maxHeartRate = profile?.zoneConfig.maxHeartRate;
    if (maxHeartRate != null &&
        averageHeartRate != null &&
        maxHeartRate > 0 &&
        averageHeartRate > 0) {
      final hrRatio = averageHeartRate / maxHeartRate;
      if (hrRatio >= 0.90) {
        signal += 0.42;
      } else if (hrRatio >= 0.86) {
        signal += 0.30;
      } else if (hrRatio >= 0.82) {
        signal += 0.18;
      } else if (hrRatio < 0.75) {
        signal -= 0.08;
      }
    }

    final distanceSeries = session.distanceBySecond;
    if (distanceSeries != null &&
        distanceSeries.isNotEmpty &&
        end > start &&
        end < distanceSeries.length) {
      final distanceCovered = distanceSeries[end] - distanceSeries[start];
      final speedPerMinute = distanceCovered / ((end - start) / 60);
      if (speedPerMinute > 0.18) {
        signal += 0.10;
      }
      if (speedPerMinute > 0.24) {
        signal += 0.08;
      }
    }

    return signal.clamp(0.0, 1.0);
  }

  double _effortResilienceSignal(
    TrainingSession session, {
    required int start,
    required int end,
  }) {
    final span = end - start;
    if (span < 180) {
      return 0.0;
    }

    final midpoint = start + (span ~/ 2);
    final distanceSeries = session.distanceBySecond;
    final heartRates = session.heartRateBySecond;

    final firstHalfSpeed = _windowSpeed(distanceSeries, start, midpoint);
    final secondHalfSpeed = _windowSpeed(distanceSeries, midpoint, end);
    final firstHalfHr = _averageWindow(heartRates, start, midpoint);
    final secondHalfHr = _averageWindow(heartRates, midpoint, end);

    double signal = 0.42;

    if (firstHalfSpeed != null &&
        secondHalfSpeed != null &&
        firstHalfSpeed > 0 &&
        secondHalfSpeed > 0) {
      final speedRatio = secondHalfSpeed / firstHalfSpeed;
      if (speedRatio >= 0.995) {
        signal += 0.32;
      } else if (speedRatio >= 0.98) {
        signal += 0.22;
      } else if (speedRatio >= 0.96) {
        signal += 0.12;
      } else if (speedRatio < 0.92) {
        signal -= 0.20;
      } else if (speedRatio < 0.95) {
        signal -= 0.10;
      }
    }

    if (firstHalfHr != null &&
        secondHalfHr != null &&
        firstHalfHr > 0 &&
        secondHalfHr > 0) {
      final hrDrift = (secondHalfHr - firstHalfHr) / firstHalfHr;
      if (hrDrift <= 0.02) {
        signal += 0.20;
      } else if (hrDrift <= 0.04) {
        signal += 0.10;
      } else if (hrDrift >= 0.10) {
        signal -= 0.22;
      } else if (hrDrift >= 0.07) {
        signal -= 0.12;
      }
    }

    return signal.clamp(0.0, 1.0);
  }

  double _effortSmoothnessSignal(
    TrainingSession session, {
    required int start,
    required int end,
  }) {
    final distanceSeries = session.distanceBySecond;
    if (distanceSeries == null || end <= start) {
      return 0.0;
    }

    const blockSeconds = 60;
    final blockSpeeds = <double>[];
    for (
      var cursor = start;
      cursor + blockSeconds <= end;
      cursor += blockSeconds
    ) {
      final blockEnd = cursor + blockSeconds;
      final speed = _windowSpeed(distanceSeries, cursor, blockEnd);
      if (speed != null && speed.isFinite && speed > 0) {
        blockSpeeds.add(speed);
      }
    }

    if (blockSpeeds.length < 4) {
      return 0.0;
    }

    final mean = blockSpeeds.reduce((a, b) => a + b) / blockSpeeds.length;
    if (mean <= 0) {
      return 0.0;
    }

    double variance = 0;
    for (final speed in blockSpeeds) {
      variance += math.pow(speed - mean, 2);
    }
    variance /= blockSpeeds.length;
    final coefficient = math.sqrt(variance) / mean;

    int sharpSwings = 0;
    for (var i = 1; i < blockSpeeds.length; i++) {
      final change = (blockSpeeds[i] - blockSpeeds[i - 1]).abs() / mean;
      if (change >= 0.09) {
        sharpSwings++;
      }
    }

    var signal = (1.0 - (coefficient * 2.1)).clamp(0.0, 1.0);
    if (sharpSwings == 0) {
      signal += 0.12;
    } else if (sharpSwings >= 3) {
      signal -= math.min(0.28, sharpSwings * 0.06);
    } else {
      signal -= sharpSwings * 0.04;
    }

    return signal.clamp(0.0, 1.0);
  }

  double _intervalPatternSignal(
    TrainingSession session, {
    required int start,
    required int end,
  }) {
    final distanceSeries = session.distanceBySecond;
    if (distanceSeries == null || end <= start) {
      return 0.0;
    }

    const blockSeconds = 45;
    final blockSpeeds = <double>[];
    for (
      var cursor = start;
      cursor + blockSeconds <= end;
      cursor += blockSeconds
    ) {
      final speed = _windowSpeed(distanceSeries, cursor, cursor + blockSeconds);
      if (speed != null && speed.isFinite && speed > 0) {
        blockSpeeds.add(speed);
      }
    }

    if (blockSpeeds.length < 6) {
      return 0.0;
    }

    final mean = blockSpeeds.reduce((a, b) => a + b) / blockSpeeds.length;
    if (mean <= 0) {
      return 0.0;
    }

    int alternatingSwings = 0;
    int majorSwings = 0;
    for (var i = 2; i < blockSpeeds.length; i++) {
      final prevDelta = blockSpeeds[i - 1] - blockSpeeds[i - 2];
      final nextDelta = blockSpeeds[i] - blockSpeeds[i - 1];
      final prevRatio = prevDelta.abs() / mean;
      final nextRatio = nextDelta.abs() / mean;
      final directionFlip =
          (prevDelta > 0 && nextDelta < 0) || (prevDelta < 0 && nextDelta > 0);
      if (directionFlip && prevRatio >= 0.05 && nextRatio >= 0.05) {
        alternatingSwings++;
      }
      if (prevRatio >= 0.08) {
        majorSwings++;
      }
    }

    final alternatingScore =
        (alternatingSwings / math.max(1, blockSpeeds.length - 2)).clamp(
          0.0,
          1.0,
        );
    final majorSwingScore = (majorSwings / math.max(1, blockSpeeds.length - 2))
        .clamp(0.0, 1.0);

    return ((alternatingScore * 0.65) + (majorSwingScore * 0.35)).clamp(
      0.0,
      1.0,
    );
  }

  double _progressionSignal(
    TrainingSession session, {
    required int start,
    required int end,
  }) {
    final distanceSeries = session.distanceBySecond;
    if (distanceSeries == null || end <= start) {
      return 0.0;
    }

    final blockSpeeds = _windowBlockSpeeds(distanceSeries, start, end);
    if (blockSpeeds.length < 4) {
      return 0.0;
    }

    return _blockProgressionSignal(blockSpeeds);
  }

  double _blowupRiskSignal(
    TrainingSession session, {
    required int start,
    required int end,
  }) {
    final distanceSeries = session.distanceBySecond;
    if (distanceSeries == null || end <= start) {
      return 0.0;
    }

    final blockSpeeds = _windowBlockSpeeds(distanceSeries, start, end);
    if (blockSpeeds.length < 4) {
      return 0.0;
    }

    final heartRates = session.heartRateBySecond;
    final blockHrs = <double?>[];
    const blockSeconds = 60;
    for (
      var cursor = start;
      cursor + blockSeconds <= end;
      cursor += blockSeconds
    ) {
      blockHrs.add(_averageWindow(heartRates, cursor, cursor + blockSeconds));
    }

    return _blockBlowupRisk(blockSpeeds, heartRates: blockHrs);
  }

  double _windowSupportScore(
    TrainingSession session, {
    required int start,
    required int end,
    required double? averageHeartRate,
  }) {
    double signal = 0.0;

    final powerStability = _stabilityScore(
      session.powerBySecond,
      start,
      end,
      maxReasonableValue: 1600,
    );
    if (powerStability > 0) {
      signal += 0.18 + (powerStability * 0.24);
    }

    final breathRateStability = _stabilityScore(
      session.tymeBreathRateBySecond,
      start,
      end,
      maxReasonableValue: 120,
    );
    final minuteVolumeStability = _stabilityScore(
      session.tymeMinuteVolumeBySecond,
      start,
      end,
      maxReasonableValue: 250,
    );
    if (breathRateStability > 0) {
      signal += 0.10 + (breathRateStability * 0.12);
    }
    if (minuteVolumeStability > 0) {
      signal += 0.08 + (minuteVolumeStability * 0.10);
    }

    final hrPresenceBonus = averageHeartRate != null && averageHeartRate > 0
        ? 0.08
        : 0.0;
    signal += hrPresenceBonus;

    return signal.clamp(0.0, 1.0);
  }

  List<double> _windowBlockSpeeds(List<double> distances, int start, int end) {
    const blockSeconds = 60;
    final blockSpeeds = <double>[];
    for (
      var cursor = start;
      cursor + blockSeconds <= end;
      cursor += blockSeconds
    ) {
      final speed = _windowSpeed(distances, cursor, cursor + blockSeconds);
      if (speed != null && speed.isFinite && speed > 0) {
        blockSpeeds.add(speed);
      }
    }
    return blockSpeeds;
  }

  double _splitSupportScore({
    required double? averageCadence,
    required double? averagePower,
    required double? averageHeartRate,
  }) {
    double signal = 0.0;
    if (averageCadence != null && averageCadence >= 160) {
      signal += 0.16;
      if (averageCadence >= 172) {
        signal += 0.08;
      }
    }
    if (averagePower != null && averagePower >= 220) {
      signal += 0.18;
    }
    if (averageHeartRate != null && averageHeartRate >= 150) {
      signal += 0.10;
    }
    return signal.clamp(0.0, 1.0);
  }

  List<_QualitySegment> _qualitySegmentsFromBlocks(
    List<double> blockSpeeds,
    List<double?> blockHrs,
    List<int> blockDurations, {
    required double? maxHeartRate,
    required int minimumSegmentSeconds,
    required int maxGapBlocks,
    required double absoluteSpeedFloor,
  }) {
    if (blockSpeeds.length < 4 ||
        blockSpeeds.length != blockHrs.length ||
        blockSpeeds.length != blockDurations.length) {
      return const [];
    }

    final validSpeeds =
        blockSpeeds.where((speed) => speed.isFinite && speed > 0).toList()
          ..sort();
    if (validSpeeds.length < 4) {
      return const [];
    }

    final medianSpeed = validSpeeds[validSpeeds.length ~/ 2];
    final upperQuartileSpeed =
        validSpeeds[((validSpeeds.length - 1) * 0.75).floor()];
    final speedThreshold = math.max(
      absoluteSpeedFloor,
      math.max(medianSpeed * 1.04, upperQuartileSpeed * 0.95),
    );
    final hrThreshold = maxHeartRate != null && maxHeartRate > 0
        ? maxHeartRate * 0.82
        : null;

    final segments = <_QualitySegment>[];
    int? segmentStart;
    int weakGapCount = 0;

    for (var index = 0; index < blockSpeeds.length; index++) {
      final speed = blockSpeeds[index];
      final hr = blockHrs[index];
      final passesSpeed = speed >= speedThreshold;
      final passesHr = hrThreshold != null && hr != null && hr >= hrThreshold;
      final qualityBlock =
          passesSpeed || (passesHr && speed >= speedThreshold * 0.93);

      if (qualityBlock) {
        segmentStart ??= index;
        weakGapCount = 0;
        continue;
      }

      if (segmentStart == null) {
        continue;
      }

      weakGapCount++;
      if (weakGapCount <= maxGapBlocks) {
        continue;
      }

      final segment = _QualitySegment(
        start: segmentStart,
        end: index - weakGapCount + 1,
      );
      if (_segmentDuration(blockDurations, segment) >= minimumSegmentSeconds) {
        segments.add(segment);
      }
      segmentStart = null;
      weakGapCount = 0;
    }

    if (segmentStart != null) {
      final segment = _QualitySegment(
        start: segmentStart,
        end: blockSpeeds.length,
      );
      if (_segmentDuration(blockDurations, segment) >= minimumSegmentSeconds) {
        segments.add(segment);
      }
    }

    return segments;
  }

  int _segmentDuration(List<int> blockDurations, _QualitySegment segment) {
    var total = 0;
    for (var index = segment.start; index < segment.end; index++) {
      total += blockDurations[index];
    }
    return total;
  }

  double _segmentAlignmentScore(
    List<double> blockSpeeds, {
    required _QualitySegment segment,
  }) {
    final values = blockSpeeds.sublist(segment.start, segment.end);
    final steadiness = _blockSteadiness(values);
    final intervalPattern = _blockIntervalPattern(values);
    return ((steadiness * 0.78) + ((1 - intervalPattern) * 0.22)).clamp(
      0.0,
      1.0,
    );
  }

  double _blockSteadiness(List<double> values) {
    if (values.length < 3) {
      return 0.0;
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean <= 0) {
      return 0.0;
    }
    double variance = 0.0;
    for (final value in values) {
      variance += math.pow(value - mean, 2);
    }
    variance /= values.length;
    final coefficient = math.sqrt(variance) / mean;
    return (1.0 - coefficient * 2.0).clamp(0.0, 1.0);
  }

  double _blockIntervalPattern(List<double> values) {
    if (values.length < 5) {
      return 0.0;
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean <= 0) {
      return 0.0;
    }
    int flips = 0;
    int swings = 0;
    for (var index = 2; index < values.length; index++) {
      final previousDelta = values[index - 1] - values[index - 2];
      final nextDelta = values[index] - values[index - 1];
      final previousRatio = previousDelta.abs() / mean;
      final nextRatio = nextDelta.abs() / mean;
      final flipped =
          (previousDelta > 0 && nextDelta < 0) ||
          (previousDelta < 0 && nextDelta > 0);
      if (flipped && previousRatio >= 0.05 && nextRatio >= 0.05) {
        flips++;
      }
      if (previousRatio >= 0.08) {
        swings++;
      }
    }
    return ((flips / math.max(1, values.length - 2)) * 0.7 +
            (swings / math.max(1, values.length - 2)) * 0.3)
        .clamp(0.0, 1.0);
  }

  double _blockProgressionSignal(List<double> values) {
    if (values.length < 4) {
      return 0.0;
    }
    final firstThirdCount = math.max(1, values.length ~/ 3);
    final lastThirdStart = math.max(
      firstThirdCount,
      values.length - firstThirdCount,
    );
    final firstThird = values.sublist(0, firstThirdCount);
    final lastThird = values.sublist(lastThirdStart);
    final meanFirst = firstThird.reduce((a, b) => a + b) / firstThird.length;
    final meanLast = lastThird.reduce((a, b) => a + b) / lastThird.length;
    if (meanFirst <= 0 || meanLast <= 0) {
      return 0.0;
    }

    final ratio = meanLast / meanFirst;
    final slope = (values.last - values.first) / meanFirst;
    var signal = 0.38;
    if (ratio >= 1.04) {
      signal += 0.34;
    } else if (ratio >= 1.015) {
      signal += 0.22;
    } else if (ratio >= 0.99) {
      signal += 0.12;
    } else if (ratio < 0.95) {
      signal -= 0.18;
    } else if (ratio < 0.98) {
      signal -= 0.10;
    }

    if (slope >= 0.03) {
      signal += 0.18;
    } else if (slope >= 0.01) {
      signal += 0.10;
    } else if (slope <= -0.06) {
      signal -= 0.20;
    } else if (slope <= -0.03) {
      signal -= 0.12;
    }

    return signal.clamp(0.0, 1.0);
  }

  double _blockBlowupRisk(List<double> values, {List<double?>? heartRates}) {
    if (values.length < 4) {
      return 0.0;
    }

    final openingCount = math.max(1, values.length ~/ 4);
    final closingCount = openingCount;
    final opening = values.sublist(0, openingCount);
    final closing = values.sublist(values.length - closingCount);
    final meanOpening = opening.reduce((a, b) => a + b) / opening.length;
    final meanClosing = closing.reduce((a, b) => a + b) / closing.length;
    if (meanOpening <= 0 || meanClosing <= 0) {
      return 0.0;
    }

    final earlyPeak = values.take(openingCount + 1).reduce(math.max);
    final lateFadeRatio = meanClosing / meanOpening;
    final earlySurgeRatio = earlyPeak / meanOpening;

    var risk = 0.12;
    if (lateFadeRatio < 0.92) {
      risk += 0.40;
    } else if (lateFadeRatio < 0.96) {
      risk += 0.24;
    } else if (lateFadeRatio >= 1.0) {
      risk -= 0.06;
    }

    if (earlySurgeRatio >= 1.08) {
      risk += 0.22;
    } else if (earlySurgeRatio >= 1.05) {
      risk += 0.12;
    }

    if (heartRates != null && heartRates.length >= values.length) {
      final validOpeningHr = heartRates
          .take(openingCount)
          .whereType<double>()
          .toList();
      final validClosingHr = heartRates
          .skip(heartRates.length - closingCount)
          .whereType<double>()
          .toList();
      if (validOpeningHr.isNotEmpty && validClosingHr.isNotEmpty) {
        final openingHr =
            validOpeningHr.reduce((a, b) => a + b) / validOpeningHr.length;
        final closingHr =
            validClosingHr.reduce((a, b) => a + b) / validClosingHr.length;
        if (closingHr > openingHr * 1.06 && lateFadeRatio < 0.97) {
          risk += 0.16;
        }
      }
    }

    return risk.clamp(0.0, 1.0);
  }

  double _stabilityScore(
    List<double>? series,
    int start,
    int end, {
    required double maxReasonableValue,
  }) {
    if (series == null || series.isEmpty || end <= start) {
      return 0.0;
    }
    final values = <double>[];
    for (var i = start; i <= end && i < series.length; i++) {
      final value = series[i];
      if (!value.isFinite || value <= 0 || value > maxReasonableValue) {
        continue;
      }
      values.add(value);
    }
    if (values.length < 30) {
      return 0.0;
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean <= 0) {
      return 0.0;
    }
    double variance = 0;
    for (final value in values) {
      variance += math.pow(value - mean, 2);
    }
    variance /= values.length;
    final coefficient = math.sqrt(variance) / mean;
    return (1.0 - coefficient * 1.8).clamp(0.0, 1.0);
  }

  double _steadinessFromSeries(
    List<double>? series,
    int start,
    int end, {
    required double maxReasonableValue,
    bool invert = false,
  }) {
    if (series == null || series.isEmpty || end <= start) {
      return 0.0;
    }

    final values = <double>[];
    for (var i = start; i <= end && i < series.length; i++) {
      final value = series[i];
      if (!value.isFinite || value <= 0 || value > maxReasonableValue) {
        continue;
      }
      values.add(value);
    }

    if (values.length < 30) {
      return 0.0;
    }

    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean <= 0) {
      return 0.0;
    }

    double variance = 0;
    for (final value in values) {
      variance += math.pow(value - mean, 2);
    }
    variance /= values.length;
    final coefficient = math.sqrt(variance) / mean;
    final steadiness = (1.0 - coefficient * (invert ? 1.15 : 1.0)).clamp(
      0.0,
      1.0,
    );
    return steadiness;
  }

  double? _averageWindow(List<double>? series, int start, int end) {
    if (series == null || series.isEmpty || end <= start) {
      return null;
    }
    double total = 0;
    int count = 0;
    for (var i = start; i <= end && i < series.length; i++) {
      final value = series[i];
      if (!value.isFinite || value <= 0) continue;
      total += value;
      count++;
    }
    if (count == 0) {
      return null;
    }
    return total / count;
  }

  double? _windowSpeed(List<double>? distances, int start, int end) {
    if (distances == null ||
        distances.isEmpty ||
        end <= start ||
        end >= distances.length ||
        start < 0) {
      return null;
    }
    final distanceKm = distances[end] - distances[start];
    final seconds = end - start;
    if (distanceKm <= 0 || seconds <= 0) {
      return null;
    }
    return distanceKm / (seconds / 3600);
  }

  double _positiveElevationGain(List<double>? elevations, int start, int end) {
    if (elevations == null || elevations.length < 2 || end <= start) {
      return 0.0;
    }
    double gain = 0;
    for (var i = start + 1; i <= end && i < elevations.length; i++) {
      final delta = elevations[i] - elevations[i - 1];
      if (delta.isFinite && delta > 0) {
        gain += delta;
      }
    }
    return gain;
  }

  List<Vo2TrendPoint> _buildTrendPoints(
    List<Vo2EstimateSample> samples,
    DateTime startDate,
    DateTime endDate, {
    int? stepDays,
  }) {
    if (samples.isEmpty) return const [];

    final points = <Vo2TrendPoint>[];
    final daysSpan = endDate.difference(startDate).inDays;
    final resolvedStepDays =
        stepDays ??
        (daysSpan <= 45
            ? 5
            : daysSpan <= 120
            ? 10
            : 21);

    for (
      var cursor = startDate;
      !cursor.isAfter(endDate);
      cursor = cursor.add(Duration(days: resolvedStepDays))
    ) {
      final point = _buildCompositePoint(samples, cursor);
      if (point != null) {
        points.add(point);
      }
    }

    final lastPoint = _buildCompositePoint(samples, endDate);
    if (lastPoint != null &&
        (points.isEmpty || points.last.date != lastPoint.date)) {
      points.add(lastPoint);
    }

    return points;
  }

  List<Vo2TrendPoint> _stabilizeTrendPoints(List<Vo2TrendPoint> points) {
    if (points.length < 2) {
      return points;
    }

    final stabilized = <Vo2TrendPoint>[points.first];
    for (var index = 1; index < points.length; index++) {
      final previous = stabilized.last;
      final current = points[index];
      final daysGap = math.max(
        1,
        current.date.difference(previous.date).inDays.abs(),
      );
      final maxStep = daysGap <= 7
          ? 0.9
          : daysGap <= 14
          ? 1.25
          : 1.7;
      final clampedDelta = (current.vo2max - previous.vo2max).clamp(
        -maxStep,
        maxStep,
      );
      final blendedVo2 = previous.vo2max + (clampedDelta * 0.78);
      stabilized.add(
        Vo2TrendPoint(
          date: current.date,
          vo2max: blendedVo2,
          contributingActivities: current.contributingActivities,
        ),
      );
    }

    return stabilized;
  }

  Vo2TrendPoint? _buildCompositePoint(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final availableSamples = samples
        .where((sample) => !sample.session.dateTime.isAfter(anchorDate))
        .toList();
    if (availableSamples.isEmpty) {
      return null;
    }

    final currentPoint = _rollingPoint(availableSamples, anchorDate);
    final performanceAnchor = _recentPerformanceAnchor(
      availableSamples,
      anchorDate,
    );
    final raceAnchor = _recentRaceDistanceAnchor(availableSamples, anchorDate);
    final ceilingAnchor = _recentCeilingAnchor(availableSamples, anchorDate);
    final momentumAnchor = _recentMomentumAnchor(availableSamples, anchorDate);
    final equivalentRaceAnchor = _recentEquivalentRaceAnchor(
      availableSamples,
      anchorDate,
    );
    final blendedVo2 = _blendCurrentVo2(
      currentPoint: currentPoint,
      performanceAnchor: performanceAnchor,
      raceAnchor: raceAnchor,
      ceilingAnchor: ceilingAnchor,
      momentumAnchor: momentumAnchor,
      equivalentRaceAnchor: equivalentRaceAnchor,
    );
    final activityDrivenVo2 = _applyActivityStateAdjustment(
      baseCurrentVo2max: blendedVo2,
      samples: availableSamples,
      anchorDate: anchorDate,
    );
    if (activityDrivenVo2 == null) {
      return null;
    }

    return Vo2TrendPoint(
      date: anchorDate,
      vo2max: activityDrivenVo2,
      contributingActivities:
          currentPoint?.contributingActivities ??
          math.min(availableSamples.length, 1),
    );
  }

  Vo2TrendPoint? _rollingPoint(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final windowStart = anchorDate.subtract(const Duration(days: 56));
    final candidates = samples
        .where(
          (sample) =>
              !sample.session.dateTime.isAfter(anchorDate) &&
              !sample.session.dateTime.isBefore(windowStart),
        )
        .toList();
    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final aScore = _sampleTrendScore(a, anchorDate);
      final bScore = _sampleTrendScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final selected = _selectRepresentativeSamples(candidates, anchorDate);
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in selected) {
      final weight = _rollingWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) return null;

    return Vo2TrendPoint(
      date: anchorDate,
      vo2max: totalValue / totalWeight,
      contributingActivities: selected.length,
    );
  }

  List<Vo2EstimateSample> _selectRepresentativeSamples(
    List<Vo2EstimateSample> candidates,
    DateTime anchorDate,
  ) {
    final short = <Vo2EstimateSample>[];
    final medium = <Vo2EstimateSample>[];
    final long = <Vo2EstimateSample>[];

    for (final sample in candidates) {
      if (sample.durationMinutes < 12) {
        short.add(sample);
      } else if (sample.durationMinutes <= 28) {
        medium.add(sample);
      } else {
        long.add(sample);
      }
    }

    final selected = <Vo2EstimateSample>[];
    for (final bucket in [medium, long, short]) {
      if (bucket.isEmpty) continue;
      bucket.sort(
        (a, b) => _sampleTrendScore(
          b,
          anchorDate,
        ).compareTo(_sampleTrendScore(a, anchorDate)),
      );
      final best = bucket.first;
      if (!selected.any((existing) => existing.session.id == best.session.id)) {
        selected.add(best);
      }
    }

    for (final sample in candidates) {
      if (selected.length >= 4) break;
      if (selected.any(
        (existing) => existing.session.id == sample.session.id,
      )) {
        continue;
      }
      selected.add(sample);
    }

    return selected;
  }

  double _sampleTrendScore(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final durationBonus =
        sample.durationMinutes >= 12 && sample.durationMinutes <= 35
        ? 1.1
        : sample.durationMinutes <= 55
        ? 0.6
        : 0.2;
    final benchmarkBonus = sample.isBenchmarkEffort
        ? 1.5
        : sample.workoutSignal * 0.9;
    final breakPenalty = _historicalBreakPenalty(sample, anchorDate);
    return sample.vo2max +
        (sample.confidence * 3.8) +
        benchmarkBonus +
        durationBonus -
        breakPenalty -
        (daysOld * 0.018);
  }

  double _rollingWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 26);
    final qualityWeight =
        0.75 +
        sample.confidence +
        (sample.isBenchmarkEffort ? 0.18 : sample.workoutSignal * 0.1);
    final breakFactor =
        1 - (_historicalBreakPenalty(sample, anchorDate) * 0.08);
    return recencyWeight * qualityWeight * breakFactor.clamp(0.55, 1.0);
  }

  double? _recentPerformanceAnchor(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final cutoff = anchorDate.subtract(const Duration(days: 120));
    final recent = samples
        .where((sample) => !sample.session.dateTime.isBefore(cutoff))
        .toList();
    if (recent.isEmpty) return null;

    recent.sort((a, b) {
      final aScore = _anchorScore(a, anchorDate);
      final bScore = _anchorScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final anchors = recent.take(math.min(3, recent.length)).toList();
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in anchors) {
      final weight = _anchorWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) return null;
    return totalValue / totalWeight;
  }

  double _anchorScore(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final signalBonus = sample.isBenchmarkEffort
        ? 2.0
        : (sample.workoutSignal * 1.2);
    final durationBonus =
        sample.durationMinutes >= 10 && sample.durationMinutes <= 45
        ? 0.8
        : 0.25;
    return sample.vo2max +
        (sample.confidence * 4.2) +
        signalBonus +
        durationBonus -
        (daysOld * 0.012);
  }

  double _anchorWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 45);
    final signalWeight = sample.isBenchmarkEffort
        ? 1.35
        : 1.0 + (sample.workoutSignal * 0.22);
    final raceDistanceWeight = _looksLikeRaceDistance(sample.distanceKm)
        ? 1.16
        : 1.0;
    return recencyWeight *
        signalWeight *
        raceDistanceWeight *
        (0.8 + sample.confidence);
  }

  double? _blendCurrentVo2({
    required Vo2TrendPoint? currentPoint,
    required double? performanceAnchor,
    required double? raceAnchor,
    required double? ceilingAnchor,
    required double? momentumAnchor,
    required double? equivalentRaceAnchor,
  }) {
    final rollingValue = currentPoint?.vo2max;
    final weightedAnchors = <MapEntry<double, double>>[
      if (performanceAnchor != null) MapEntry(performanceAnchor, 1.0),
      if (raceAnchor != null) MapEntry(raceAnchor, 1.18),
      if (ceilingAnchor != null) MapEntry(ceilingAnchor, 1.28),
      if (momentumAnchor != null) MapEntry(momentumAnchor, 1.10),
      if (equivalentRaceAnchor != null) MapEntry(equivalentRaceAnchor, 1.22),
    ];
    if (rollingValue == null && weightedAnchors.isEmpty) return null;
    if (rollingValue == null) {
      final totalWeight = weightedAnchors.fold<double>(
        0,
        (sum, entry) => sum + entry.value,
      );
      final totalValue = weightedAnchors.fold<double>(
        0,
        (sum, entry) => sum + (entry.key * entry.value),
      );
      return totalValue / totalWeight;
    }
    if (weightedAnchors.isEmpty) return rollingValue;

    final totalWeight = weightedAnchors.fold<double>(
      0,
      (sum, entry) => sum + entry.value,
    );
    final totalValue = weightedAnchors.fold<double>(
      0,
      (sum, entry) => sum + (entry.key * entry.value),
    );
    final mergedAnchor = totalValue / totalWeight;
    final strongestAnchor = weightedAnchors
        .map((entry) => entry.key)
        .reduce(math.max);
    final gap = mergedAnchor - rollingValue;
    final ceilingGap = strongestAnchor - rollingValue;
    if (gap <= 0) {
      return (rollingValue * 0.88) + (mergedAnchor * 0.12);
    }
    final cappedUplift = math.min(
      2.2,
      (gap * 0.34) + math.max(0.0, ceilingGap - 2.0) * 0.08,
    );
    if (ceilingGap >= 8) {
      return rollingValue + math.min(2.4, cappedUplift + 0.25);
    }
    if (gap >= 6) {
      return rollingValue + math.min(2.0, cappedUplift);
    }
    if (gap >= 3) {
      return rollingValue + math.min(1.45, cappedUplift);
    }
    return rollingValue + math.min(0.95, cappedUplift * 0.72);
  }

  double? _recentRaceDistanceAnchor(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final cutoff = anchorDate.subtract(const Duration(days: 160));
    final candidates = samples
        .where(
          (sample) =>
              !sample.session.dateTime.isBefore(cutoff) &&
              _looksLikeRaceDistance(sample.distanceKm),
        )
        .toList();
    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final aScore = _raceAnchorScore(a, anchorDate);
      final bScore = _raceAnchorScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final selected = candidates.take(math.min(3, candidates.length)).toList();
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in selected) {
      final weight = _raceAnchorWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) return null;
    return totalValue / totalWeight;
  }

  double _raceAnchorScore(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final benchmarkBonus = sample.isBenchmarkEffort
        ? 2.2
        : 1.1 + (sample.workoutSignal * 0.8);
    final durationBonus =
        sample.durationMinutes >= 10 && sample.durationMinutes <= 120
        ? 0.9
        : 0.3;
    return sample.vo2max +
        (sample.confidence * 4.4) +
        benchmarkBonus +
        durationBonus -
        (daysOld * 0.01);
  }

  double _raceAnchorWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 55);
    final benchmarkWeight = sample.isBenchmarkEffort ? 1.28 : 1.08;
    return recencyWeight * benchmarkWeight * (0.92 + sample.confidence);
  }

  double? _recentCeilingAnchor(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final cutoff = anchorDate.subtract(const Duration(days: 180));
    final candidates = samples
        .where(
          (sample) =>
              !sample.session.dateTime.isBefore(cutoff) &&
              sample.confidence >= 0.72 &&
              (sample.isBenchmarkEffort ||
                  sample.workoutSignal >= 0.7 ||
                  _looksLikeRaceDistance(sample.distanceKm)),
        )
        .toList();
    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final aScore = _ceilingAnchorScore(a, anchorDate);
      final bScore = _ceilingAnchorScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final selected = candidates.take(math.min(2, candidates.length)).toList();
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in selected) {
      final weight = _ceilingAnchorWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) return null;
    return totalValue / totalWeight;
  }

  double _ceilingAnchorScore(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final specificityBonus = _looksLikeRaceDistance(sample.distanceKm)
        ? 1.4
        : 0.7;
    return sample.vo2max +
        (sample.confidence * 5.2) +
        specificityBonus +
        (sample.workoutSignal * 1.2) -
        (daysOld * 0.012);
  }

  double _ceilingAnchorWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 60);
    final signalWeight =
        1.05 +
        (sample.isBenchmarkEffort ? 0.24 : 0.0) +
        (sample.workoutSignal * 0.22);
    final specificityWeight = _looksLikeRaceDistance(sample.distanceKm)
        ? 1.18
        : 1.0;
    return recencyWeight * signalWeight * specificityWeight * sample.confidence;
  }

  double? _recentMomentumAnchor(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final recentCutoff = anchorDate.subtract(const Duration(days: 42));
    final baselineCutoff = anchorDate.subtract(const Duration(days: 140));

    final recent = samples
        .where((sample) => !sample.session.dateTime.isBefore(recentCutoff))
        .toList();
    final baseline = samples
        .where(
          (sample) =>
              sample.session.dateTime.isBefore(recentCutoff) &&
              !sample.session.dateTime.isBefore(baselineCutoff),
        )
        .toList();

    if (recent.isEmpty) return null;

    recent.sort((a, b) {
      final aScore = _ceilingAnchorScore(a, anchorDate);
      final bScore = _ceilingAnchorScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final recentTop = recent.take(math.min(2, recent.length)).toList();
    final recentValue =
        recentTop.map((sample) => sample.vo2max).reduce((a, b) => a + b) /
        recentTop.length;

    if (baseline.isEmpty) {
      return recentValue;
    }

    baseline.sort((a, b) {
      final aScore = _anchorScore(a, anchorDate);
      final bScore = _anchorScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final baselineTop = baseline.take(math.min(2, baseline.length)).toList();
    final baselineValue =
        baselineTop.map((sample) => sample.vo2max).reduce((a, b) => a + b) /
        baselineTop.length;
    final uplift = (recentValue - baselineValue).clamp(0.0, 4.0);
    if (uplift <= 0.2) {
      return recentValue;
    }

    return recentValue + math.min(1.6, uplift * 0.32);
  }

  double? _recentEquivalentRaceAnchor(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final cutoff = anchorDate.subtract(const Duration(days: 200));
    final candidates = samples
        .where(
          (sample) =>
              !sample.session.dateTime.isBefore(cutoff) &&
              sample.source == 'full activity' &&
              _looksLikeRaceDistance(sample.distanceKm) &&
              sample.confidence >= 0.68,
        )
        .toList();
    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final aScore = _equivalentRaceScore(a, anchorDate);
      final bScore = _equivalentRaceScore(b, anchorDate);
      return bScore.compareTo(aScore);
    });

    final selected = candidates.take(math.min(3, candidates.length)).toList();
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in selected) {
      final weight = _equivalentRaceWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) return null;
    return totalValue / totalWeight;
  }

  double _equivalentRaceScore(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final durationBonus =
        sample.durationMinutes >= 10 && sample.durationMinutes <= 120
        ? 1.0
        : 0.4;
    final benchmarkBonus = sample.isBenchmarkEffort
        ? 1.8
        : 0.9 + (sample.workoutSignal * 0.9);
    return sample.vo2max +
        (sample.confidence * 4.8) +
        durationBonus +
        benchmarkBonus -
        (daysOld * 0.010);
  }

  double _equivalentRaceWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 58);
    final confidenceWeight = 0.95 + sample.confidence;
    final signalWeight =
        1.08 +
        (sample.isBenchmarkEffort ? 0.18 : 0.0) +
        (sample.workoutSignal * 0.16);
    return recencyWeight * confidenceWeight * signalWeight;
  }

  double? _applyActivityStateAdjustment({
    required double? baseCurrentVo2max,
    required List<Vo2EstimateSample> samples,
    required DateTime anchorDate,
  }) {
    if (baseCurrentVo2max == null || samples.isEmpty) {
      return baseCurrentVo2max;
    }

    final signal = _activityStateSignal(samples, anchorDate);
    return (baseCurrentVo2max + signal).clamp(20.0, 92.0);
  }

  double _activityStateSignal(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    final recentCutoff = anchorDate.subtract(const Duration(days: 28));
    final baselineCutoff = anchorDate.subtract(const Duration(days: 84));
    final freshnessCutoff = anchorDate.subtract(const Duration(days: 12));

    final recent = samples
        .where((sample) => !sample.session.dateTime.isBefore(recentCutoff))
        .toList();
    final baseline = samples
        .where(
          (sample) =>
              sample.session.dateTime.isBefore(recentCutoff) &&
              !sample.session.dateTime.isBefore(baselineCutoff),
        )
        .toList();
    final freshQuality = samples
        .where(
          (sample) =>
              !sample.session.dateTime.isBefore(freshnessCutoff) &&
              (sample.workoutSignal >= 0.7 ||
                  sample.isBenchmarkEffort ||
                  _looksLikeRaceDistance(sample.distanceKm)),
        )
        .toList();

    if (recent.isEmpty) {
      return -0.8;
    }

    final recentQuality = _weightedSampleValue(recent, anchorDate);
    final baselineQuality = baseline.isEmpty
        ? recentQuality
        : _weightedSampleValue(baseline, anchorDate);
    final recentDensity = _trainingDensityScore(recent, anchorDate);
    final baselineDensity = baseline.isEmpty
        ? recentDensity
        : _trainingDensityScore(baseline, anchorDate);

    var signal = (recentQuality - baselineQuality) * 0.12;
    signal += (recentDensity - baselineDensity) * 0.08;

    if (freshQuality.isEmpty) {
      signal -= 0.35;
    } else {
      signal += math.min(0.35, freshQuality.length * 0.05);
    }

    final latestSample = samples.last;
    final daysSinceLast = anchorDate
        .difference(latestSample.session.dateTime)
        .inDays;
    if (daysSinceLast >= 10) {
      signal -= math.min(0.65, (daysSinceLast - 9) * 0.04);
    }

    final sampleDepthFactor = (recent.length / 4.0).clamp(0.45, 1.0);
    return (signal * sampleDepthFactor).clamp(-1.1, 1.0);
  }

  double _weightedSampleValue(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    double totalWeight = 0;
    double totalValue = 0;
    for (final sample in samples) {
      final weight = _stateSampleWeight(sample, anchorDate);
      totalWeight += weight;
      totalValue += sample.vo2max * weight;
    }
    if (totalWeight == 0) {
      return 0;
    }
    return totalValue / totalWeight;
  }

  double _trainingDensityScore(
    List<Vo2EstimateSample> samples,
    DateTime anchorDate,
  ) {
    double score = 0;
    for (final sample in samples) {
      final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
      final recencyWeight = math.exp(-daysOld / 18);
      final qualityWeight =
          0.6 +
          (sample.confidence * 0.5) +
          (sample.workoutSignal * 0.35) +
          (_looksLikeRaceDistance(sample.distanceKm) ? 0.15 : 0.0);
      score += recencyWeight * qualityWeight;
    }
    return score;
  }

  double _stateSampleWeight(Vo2EstimateSample sample, DateTime anchorDate) {
    final daysOld = anchorDate.difference(sample.session.dateTime).inDays;
    final recencyWeight = math.exp(-daysOld / 20);
    final confidenceWeight = 0.82 + sample.confidence;
    final performanceWeight =
        0.85 +
        (sample.isBenchmarkEffort ? 0.24 : 0.0) +
        (sample.workoutSignal * 0.22) +
        (_looksLikeRaceDistance(sample.distanceKm) ? 0.18 : 0.0);
    return recencyWeight * confidenceWeight * performanceWeight;
  }

  bool _looksLikeRaceDistance(double distanceKm) {
    for (final standardDistance in _standardRaceDistancesKm) {
      final tolerance = standardDistance < 10 ? 0.35 : standardDistance * 0.03;
      if ((distanceKm - standardDistance).abs() <= tolerance) {
        return true;
      }
    }
    return false;
  }

  double _historicalBreakPenalty(
    Vo2EstimateSample sample,
    DateTime anchorDate,
  ) {
    final recentCutoff = anchorDate.subtract(const Duration(days: 21));
    if (sample.session.dateTime.isBefore(recentCutoff)) {
      return 0.6;
    }
    return 0;
  }
}
