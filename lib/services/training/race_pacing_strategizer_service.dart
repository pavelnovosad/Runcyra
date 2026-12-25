import 'dart:math' as math;

import '../../utils/formatters.dart';
import '../preferences/unit_preferences_service.dart';

/// Tactical race pacing strategy archetypes
enum RacePacingStrategyType { evenPacing, negativeSplit, gradeAdjusted }

extension RacePacingStrategyTypeX on RacePacingStrategyType {
  String get title {
    switch (this) {
      case RacePacingStrategyType.evenPacing:
        return 'Even Pacing (Steady State)';
      case RacePacingStrategyType.negativeSplit:
        return 'Negative Split (Progressive Kick)';
      case RacePacingStrategyType.gradeAdjusted:
        return 'Effort-Matched (Grade Adjusted)';
    }
  }

  String get description {
    switch (this) {
      case RacePacingStrategyType.evenPacing:
        return 'Metronomical consistency. Minimizes lactate surges and glycogen wastage.';
      case RacePacingStrategyType.negativeSplit:
        return 'Conservative opening half (-2% to -3% effort), followed by a decisive second-half acceleration.';
      case RacePacingStrategyType.gradeAdjusted:
        return 'Maintains uniform aerobic power by giving back time on climbs and taking it back on descents.';
    }
  }
}

/// Target parameters for an individual kilometer during a race
class RaceSplitTarget {
  final int kmNumber;
  final double targetPaceSecondsPerKm;
  final Duration splitTime;
  final Duration cumulativeTime;
  final int targetHeartRateZone;
  final int targetPowerWatts;
  final String? fuelingCue;

  const RaceSplitTarget({
    required this.kmNumber,
    required this.targetPaceSecondsPerKm,
    required this.splitTime,
    required this.cumulativeTime,
    required this.targetHeartRateZone,
    required this.targetPowerWatts,
    this.fuelingCue,
  });

  String get formattedPace {
    final unit = UnitPreferencesService.instance.isImperial ? 'mi' : 'km';
    final pace = RunCyraFormatters.formatPaceSeconds(
      targetPaceSecondsPerKm,
      fallback: '--:--',
    );
    return '$pace/$unit';
  }

  String get formattedCumulativeTime =>
      RunCyraFormatters.formatDuration(cumulativeTime, padMinutes: false);
}

/// Complete comprehensive race strategy plan
class RacePacingPlan {
  final double raceDistanceKm;
  final Duration targetTime;
  final double averagePaceSecondsPerKm;
  final RacePacingStrategyType strategyType;
  final List<RaceSplitTarget> splits;
  final Duration firstHalfTime;
  final Duration secondHalfTime;
  final List<String> tacticalBriefing;

  const RacePacingPlan({
    required this.raceDistanceKm,
    required this.targetTime,
    required this.averagePaceSecondsPerKm,
    required this.strategyType,
    required this.splits,
    required this.firstHalfTime,
    required this.secondHalfTime,
    required this.tacticalBriefing,
  });

  String get formattedTargetTime {
    final hours = targetTime.inHours;
    final mins = targetTime.inMinutes.remainder(60);
    final secs = targetTime.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedAveragePace {
    final unit = UnitPreferencesService.instance.isImperial ? 'mi' : 'km';
    final pace = RunCyraFormatters.formatPaceSeconds(
      averagePaceSecondsPerKm,
      fallback: '--:--',
    );
    return '$pace/$unit';
  }
}

/// Race prediction results across championship distances
class RacePredictions {
  final Duration fiveK;
  final Duration tenK;
  final Duration halfMarathon;
  final Duration marathon;

  const RacePredictions({
    required this.fiveK,
    required this.tenK,
    required this.halfMarathon,
    required this.marathon,
  });
}

/// Service that computes advanced, science-based race pacing strategies
class RacePacingStrategizerService {
  const RacePacingStrategizerService();

  /// Predicts race times across standard distances using Riegel's endurance power-law formula:
  /// T2 = T1 * (D2 / D1)^1.06
  RacePredictions predictEquivalentsFromFiveK(Duration fiveKTime) {
    const d1 = 5.0;
    final t1 = fiveKTime.inSeconds.toDouble();
    const exponent = 1.06;

    final tTen = t1 * math.pow(10.0 / d1, exponent);
    final tHalf = t1 * math.pow(21.0975 / d1, exponent);
    final tFull = t1 * math.pow(42.195 / d1, exponent);

    return RacePredictions(
      fiveK: fiveKTime,
      tenK: Duration(seconds: tTen.round()),
      halfMarathon: Duration(seconds: tHalf.round()),
      marathon: Duration(seconds: tFull.round()),
    );
  }

  /// Generates a kilometer- or mile-by-mile tactical pacing blueprint.
  RacePacingPlan generatePlan({
    required double raceDistanceKm,
    required Duration targetTime,
    RacePacingStrategyType strategy = RacePacingStrategyType.negativeSplit,
    double runnerWeightKg = 70.0,
    List<double>? elevationDeltaPerKm,
    bool? isImperial,
  }) {
    final useImperial =
        isImperial ?? UnitPreferencesService.instance.isImperial;
    final splitLengthKm = useImperial ? UnitPreferencesService.milesToKm : 1.0;
    final unitLabel = useImperial ? 'MI' : 'KM';
    final distance = math.max(1.0, raceDistanceKm);
    final totalSeconds = targetTime.inSeconds.toDouble();
    final avgPace = totalSeconds / distance;

    // Approximate metabolic running power: ~1.02 kcal/kg/km or ~1.04 W/kg at 1 m/s flat
    // Power (W) ≈ 0.98 * Weight (kg) * Speed (m/s) * 3.6
    final avgSpeedMs = 1000.0 / avgPace;
    final baseWatts = (runnerWeightKg * avgSpeedMs * 1.05).round();

    final totalUnits = distance / splitLengthKm;
    final splitsCount = totalUnits.ceil();
    final splitTargets = <RaceSplitTarget>[];

    double runningElapsedSeconds = 0.0;
    double firstHalfElapsed = 0.0;
    double secondHalfElapsed = 0.0;
    final halfDistance = distance / 2.0;

    for (int splitIndex = 1; splitIndex <= splitsCount; splitIndex++) {
      // Fraction of unit for the final partial split (e.g. 0.195km or 0.2mi for marathon)
      final remainderUnits = totalUnits % 1.0;
      final splitDistanceKm =
          (splitIndex == splitsCount && remainderUnits > 1e-6)
          ? remainderUnits * splitLengthKm
          : splitLengthKm;
      final startKm = (splitIndex - 1) * splitLengthKm;
      final endKm = math.min(distance, startKm + splitDistanceKm);

      double splitPace = avgPace;

      switch (strategy) {
        case RacePacingStrategyType.evenPacing:
          splitPace = avgPace;
          break;

        case RacePacingStrategyType.negativeSplit:
          final progress = (splitIndex - 0.5) / totalUnits;
          // Curve: Starts +2.2% slower, finishes -2.5% faster
          final modifier = 1.022 - (progress * 0.047);
          splitPace = avgPace * modifier;
          break;

        case RacePacingStrategyType.gradeAdjusted:
          double elevDeltaPerKm = 0.0;
          if (elevationDeltaPerKm != null && elevationDeltaPerKm.isNotEmpty) {
            final startIdx = startKm.floor();
            final endIdx = math.max(startIdx, (endKm - 1e-6).floor());
            double weightedDelta = 0.0;
            for (int kmIdx = startIdx; kmIdx <= endIdx; kmIdx++) {
              if (kmIdx >= elevationDeltaPerKm.length) break;
              final segStart = math.max(startKm, kmIdx.toDouble());
              final segEnd = math.min(endKm, (kmIdx + 1).toDouble());
              final overlap = math.max(0.0, segEnd - segStart);
              weightedDelta += elevationDeltaPerKm[kmIdx] * overlap;
            }
            if (splitDistanceKm > 0) {
              elevDeltaPerKm = weightedDelta / splitDistanceKm;
            }
          }
          // Gradient adjustment: +10m gain adds ~4.5s/km, -10m loss subtracts ~2.5s/km
          final gradeSec =
              (elevDeltaPerKm / 10.0) * (elevDeltaPerKm >= 0 ? 4.5 : 2.5);
          splitPace = avgPace + gradeSec;
          break;
      }

      final splitDurationSeconds = splitPace * splitDistanceKm;
      runningElapsedSeconds += splitDurationSeconds;

      if (endKm <= halfDistance + 1e-6) {
        firstHalfElapsed += splitDurationSeconds;
      } else if (startKm >= halfDistance - 1e-6) {
        secondHalfElapsed += splitDurationSeconds;
      } else {
        final firstFrac = (halfDistance - startKm) / splitDistanceKm;
        firstHalfElapsed += splitDurationSeconds * firstFrac;
        secondHalfElapsed += splitDurationSeconds * (1.0 - firstFrac);
      }

      // Fueling and hydration cues
      final fuelInterval = useImperial ? 3 : 5;
      final fluidInterval = useImperial ? 2 : 3;
      String? cue;
      if (distance >= 21.0 &&
          splitIndex % fuelInterval == 0 &&
          endKm < distance) {
        final gelNum = (splitIndex / fuelInterval).round();
        cue = 'Energy Gel #$gelNum + Water Station';
      } else if (splitIndex % fluidInterval == 0 &&
          distance >= 10.0 &&
          endKm < distance) {
        cue = 'Electrolyte Fluid Sip';
      } else if (splitIndex == splitsCount) {
        cue = 'Final Kick: Empty the tank!';
      } else if (splitIndex == 1) {
        cue = 'Controlled start: Resist race excitement';
      }

      // Target heart rate zone and power mapping based on km progress
      final midKm = (startKm + endKm) / 2.0;
      int zone = 3;
      if (distance <= 5.0) {
        zone = (midKm <= 2.0) ? 4 : 5;
      } else if (distance <= 10.0) {
        zone = (midKm <= 7.0) ? 4 : 5;
      } else if (distance <= 21.1) {
        zone = (midKm <= 15.0) ? 3 : 4;
      } else {
        zone = (midKm <= 30.0) ? 3 : 4;
      }

      final splitSpeedMs = 1000.0 / splitPace;
      final splitWatts = (runnerWeightKg * splitSpeedMs * 1.05).round();

      splitTargets.add(
        RaceSplitTarget(
          kmNumber: splitIndex,
          targetPaceSecondsPerKm: splitPace,
          splitTime: Duration(seconds: splitDurationSeconds.round()),
          cumulativeTime: Duration(seconds: runningElapsedSeconds.round()),
          targetHeartRateZone: zone,
          targetPowerWatts: splitWatts > 0 ? splitWatts : baseWatts,
          fuelingCue: cue,
        ),
      );
    }

    final briefing = <String>[
      '$unitLabel 1: Do not get pulled out by the pack; lock into your plan immediately.',
      if (strategy == RacePacingStrategyType.negativeSplit)
        '$unitLabel 1-${(totalUnits / 2).floor()}: Store glycogen; the real race begins at halfway.',
      if (distance >= 21.0)
        'Fuel early before thirst: Take water and gels at every planned station.',
      'Final 10%: Maintain high cadence (175-185 SPM) as leg muscular fatigue peaks.',
    ];

    return RacePacingPlan(
      raceDistanceKm: distance,
      targetTime: targetTime,
      averagePaceSecondsPerKm: avgPace,
      strategyType: strategy,
      splits: splitTargets,
      firstHalfTime: Duration(seconds: firstHalfElapsed.round()),
      secondHalfTime: Duration(seconds: secondHalfElapsed.round()),
      tacticalBriefing: briefing,
    );
  }
}
