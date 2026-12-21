import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;

import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../personal_best_level_system.dart';
import 'training_service.dart';
import 'vo2max_estimation_service.dart';

Vo2TrendSummary _computeVo2SummaryIsolate(
  ({
    List<TrainingSession> activities,
    DateTime referenceDate,
    Vo2TrendRange range,
    UserProfile? profile,
  })
  args,
) => Vo2MaxEstimationService().buildSummary(
  activities: args.activities,
  referenceDate: args.referenceDate,
  range: args.range,
  profile: args.profile,
);

/// Where a reference performance came from, so a screen can say so out loud.
enum RaceBenchmarkSource {
  /// A real 5 km segment found inside a logged run.
  measuredEffort,

  /// A race the athlete flagged as such.
  race,

  /// Back-calculated from the VO2max trend when no clean 5 km exists.
  vo2maxEstimate,
}

/// The athlete's current reference performance, expressed as a 5 km time.
class RaceBenchmark {
  const RaceBenchmark({
    required this.fiveKSeconds,
    required this.source,
    required this.date,
    required this.vdot,
  });

  final double fiveKSeconds;
  final RaceBenchmarkSource source;

  /// When the underlying effort happened; null for pure VO2max estimates.
  final DateTime? date;
  final double vdot;

  bool get isMeasured => source != RaceBenchmarkSource.vo2maxEstimate;

  double get fiveKMinutes => fiveKSeconds / 60;
}

/// Turns the athlete's logged training into a reference 5 km performance.
///
/// The pace and race calculators used to open on a fixed 24:00 default, which
/// meant every prediction had to be dialled in by hand even though the app
/// already knows how fast the athlete runs.
class RaceBenchmarkService {
  RaceBenchmarkService({
    TrainingService? trainingService,
    Vo2MaxEstimationService? vo2Service,
  }) : _trainingService = trainingService ?? TrainingService(),
       _vo2Service = vo2Service ?? Vo2MaxEstimationService(),
       _useDefaultVo2Service = vo2Service == null;

  final TrainingService _trainingService;
  final Vo2MaxEstimationService _vo2Service;
  final bool _useDefaultVo2Service;

  static const double _benchmarkDistanceKm = 5.0;

  /// Daniels' VDOT approximation used across the running calculators.
  static double vdotForFiveKMinutes(double minutes) {
    final vdot = 85.89 - 1.91 * minutes + 0.012 * math.pow(minutes, 2);
    return vdot.clamp(25.0, 85.0).toDouble();
  }

  /// Inverse of [vdotForFiveKMinutes]: the 5 km time implied by a VDOT.
  ///
  /// Solves 0.012·m² − 1.91·m + (85.89 − vdot) = 0 and takes the root that
  /// falls inside a plausible running range.
  static double? fiveKMinutesForVdot(double vdot) {
    const a = 0.012;
    const b = -1.91;
    final c = 85.89 - vdot;
    final discriminant = b * b - 4 * a * c;
    if (discriminant < 0) return null;

    final root = math.sqrt(discriminant);
    final lower = (-b - root) / (2 * a);
    final upper = (-b + root) / (2 * a);
    for (final candidate in <double>[lower, upper]) {
      if (candidate >= 11.0 && candidate <= 60.0) return candidate;
    }
    return null;
  }

  /// Resolves the athlete's current reference 5 km.
  ///
  /// Returns null when there is nothing to base it on; callers should then
  /// leave their inputs manual rather than inventing a number.
  Future<RaceBenchmark?> resolve({
    List<TrainingSession>? sessions,
    UserProfile? profile,
    DateTime? referenceDate,
    int lookbackDays = 180,
  }) async {
    final allSessions =
        sessions ?? await _trainingService.getAllTrainingSessions();
    final now = referenceDate ?? DateTime.now();
    final cutoff = now.subtract(Duration(days: lookbackDays));

    final recent = allSessions
        .where(
          (session) =>
              session.activityType.isRunningLike &&
              session.dateTime.isAfter(cutoff) &&
              !session.dateTime.isAfter(now),
        )
        .toList(growable: false);

    final measured = _bestMeasuredFiveK(recent);
    if (measured != null) return measured;

    final summary = _useDefaultVo2Service
        ? await compute(_computeVo2SummaryIsolate, (
            activities: allSessions,
            referenceDate: now,
            range: Vo2TrendRange.year,
            profile: profile,
          ))
        : _vo2Service.buildSummary(
            activities: allSessions,
            referenceDate: now,
            range: Vo2TrendRange.year,
            profile: profile,
          );
    final vo2max = summary.currentVo2max;
    if (vo2max == null) return null;

    // A VO2max carried over from a year-old run is not current fitness; hold
    // the fallback to the same recency bar as a measured effort.
    final lastEstimate = summary.lastEstimateDate;
    if (lastEstimate == null || lastEstimate.isBefore(cutoff)) return null;

    final minutes = fiveKMinutesForVdot(vo2max);
    if (minutes == null) return null;

    return RaceBenchmark(
      fiveKSeconds: minutes * 60,
      source: RaceBenchmarkSource.vo2maxEstimate,
      date: summary.lastEstimateDate,
      vdot: vdotForFiveKMinutes(minutes),
    );
  }

  RaceBenchmark? _bestMeasuredFiveK(List<TrainingSession> sessions) {
    double? bestSeconds;
    TrainingSession? bestSession;

    for (final session in sessions) {
      final seconds = PersonalBestLevelSystem.bestTimeForDistanceKm(
        session,
        _benchmarkDistanceKm,
      );
      if (seconds == null || seconds <= 0) continue;
      // A sub-11-minute 5 km is a broken stream, not a world record.
      if (seconds < 660) continue;
      if (bestSeconds == null || seconds < bestSeconds) {
        bestSeconds = seconds;
        bestSession = session;
      }
    }

    if (bestSeconds == null || bestSession == null) return null;

    return RaceBenchmark(
      fiveKSeconds: bestSeconds,
      source: bestSession.isRace
          ? RaceBenchmarkSource.race
          : RaceBenchmarkSource.measuredEffort,
      date: bestSession.dateTime,
      vdot: vdotForFiveKMinutes(bestSeconds / 60),
    );
  }
}
