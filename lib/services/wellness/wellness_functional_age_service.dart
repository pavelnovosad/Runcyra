import 'dart:math' as math;

import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_functional_age.dart';
import '../../models/wellness_snapshot.dart';
import '../training/vo2max_estimation_service.dart';

class WellnessFunctionalAgeService {
  const WellnessFunctionalAgeService();

  WellnessFunctionalAgeInsight? build({
    required UserProfile? profile,
    required WellnessSnapshot snapshot,
    required List<TrainingSession> sessions,
    required DateTime referenceDate,
    required Vo2MaxEstimationService vo2Service,
  }) {
    final birthYear = profile?.birthYear;
    if (birthYear == null) {
      return null;
    }

    final chronologicalAge = _chronologicalAge(
      birthYear: birthYear,
      referenceDate: referenceDate,
    ).toDouble();
    final meaningfulDays = snapshot.dailySummaries
        .where(
          (day) =>
              day.sleepMinutes > 0 ||
              day.steps > 0 ||
              day.exerciseMinutes > 0 ||
              day.hrv != null ||
              day.restingHr != null,
        )
        .toList();
    final recent30 = meaningfulDays.length > 30
        ? meaningfulDays.sublist(meaningfulDays.length - 30)
        : meaningfulDays;
    final recent7 = meaningfulDays.length > 7
        ? meaningfulDays.sublist(meaningfulDays.length - 7)
        : meaningfulDays;

    final avgSleepHours = _average(
      recent30.map((day) => day.sleepMinutes / 60).where((value) => value > 0),
    );
    final sleepConsistency = _sleepConsistencyFromSnapshot(snapshot);
    final avgSteps = _average(
      recent30.map((day) => day.steps.toDouble()).where((value) => value > 0),
    );
    final avgRestingHr = _averageNullable(
      recent30.map((day) => day.restingHr).whereType<double>(),
    );
    final avgHrv = _averageNullable(
      recent30.map((day) => day.hrv).whereType<double>(),
    );
    final avgExerciseMinutes = _average(
      recent30.map((day) => day.exerciseMinutes).where((value) => value > 0),
    );

    final vo2Summary = vo2Service.buildSummary(
      activities: sessions,
      referenceDate: referenceDate,
      range: Vo2TrendRange.halfYear,
      profile: profile,
    );
    final vo2 = vo2Summary.currentVo2max;

    final contributors = <WellnessFunctionalAgeContributor>[];
    final missingSignals = <String>[];

    void addContributor({
      required String label,
      required double impactYears,
      required String detail,
    }) {
      contributors.add(
        WellnessFunctionalAgeContributor(
          label: label,
          impactYears: impactYears,
          detail: detail,
          positive: impactYears <= 0,
        ),
      );
    }

    double ageShift = 0;

    if (avgSleepHours > 0) {
      final impact = _sleepImpact(avgSleepHours);
      ageShift += impact;
      addContributor(
        label: 'Sleep duration',
        impactYears: impact,
        detail:
            '${avgSleepHours.toStringAsFixed(1)} h average over recent days',
      );
    } else {
      missingSignals.add('Sleep duration');
    }

    if (sleepConsistency != null) {
      final impact = _sleepConsistencyImpact(sleepConsistency);
      ageShift += impact;
      addContributor(
        label: 'Sleep consistency',
        impactYears: impact,
        detail: '$sleepConsistency / 100 recent consistency',
      );
    } else {
      missingSignals.add('Sleep consistency');
    }

    if (avgSteps > 0) {
      final impact = _stepsImpact(avgSteps);
      ageShift += impact;
      addContributor(
        label: 'Daily steps',
        impactYears: impact,
        detail: '${avgSteps.round()} daily average',
      );
    } else {
      missingSignals.add('Steps');
    }

    if (avgRestingHr != null) {
      final impact = _restingHrImpact(avgRestingHr);
      ageShift += impact;
      addContributor(
        label: 'Resting HR',
        impactYears: impact,
        detail: '${avgRestingHr.toStringAsFixed(1)} bpm average',
      );
    } else {
      missingSignals.add('Resting HR');
    }

    if (avgHrv != null) {
      final impact = _hrvImpact(avgHrv, chronologicalAge);
      ageShift += impact;
      addContributor(
        label: 'HRV',
        impactYears: impact,
        detail:
            '${avgHrv.toStringAsFixed(0)} ms against age-adjusted expectation',
      );
    } else {
      missingSignals.add('HRV');
    }

    if (vo2 != null) {
      final impact = _vo2Impact(vo2);
      ageShift += impact;
      addContributor(
        label: 'Estimated VO2 max',
        impactYears: impact,
        detail: '${vo2.toStringAsFixed(1)} ml/kg/min from training history',
      );
    } else if (avgExerciseMinutes > 0) {
      final impact = _exerciseMinutesImpact(avgExerciseMinutes);
      ageShift += impact;
      addContributor(
        label: 'Exercise volume',
        impactYears: impact,
        detail: '${avgExerciseMinutes.toStringAsFixed(0)} min daily average',
      );
      missingSignals.add('VO2 max');
    } else {
      missingSignals.add('VO2 max');
      missingSignals.add('Exercise volume');
    }

    ageShift = ageShift.clamp(-8.0, 8.0);
    final functionalAge = (chronologicalAge + ageShift).clamp(18.0, 95.0);
    final deltaYears = functionalAge - chronologicalAge;

    final baseline30 = _functionalShiftForWindow(
      chronologicalAge: chronologicalAge,
      days: recent30,
    );
    final baseline7 = _functionalShiftForWindow(
      chronologicalAge: chronologicalAge,
      days: recent7,
    );
    final trend = baseline7 - baseline30;
    final paceOfAging = (1.0 + (trend / 6)).clamp(0.75, 1.35);
    final paceLabel = paceOfAging <= 0.92
        ? 'Slowing'
        : paceOfAging <= 1.08
        ? 'On pace'
        : 'Speeding up';

    contributors.sort(
      (a, b) => b.impactYears.abs().compareTo(a.impactYears.abs()),
    );

    return WellnessFunctionalAgeInsight(
      chronologicalAge: chronologicalAge,
      functionalAge: double.parse(functionalAge.toStringAsFixed(1)),
      deltaYears: double.parse(deltaYears.toStringAsFixed(1)),
      statusLabel: deltaYears <= -1.5
          ? 'Younger'
          : deltaYears >= 1.5
          ? 'Older'
          : 'On pace',
      summary: _summary(deltaYears, paceLabel, missingSignals.isNotEmpty),
      paceOfAging: double.parse(paceOfAging.toStringAsFixed(2)),
      paceLabel: paceLabel,
      contributors: contributors.take(4).toList(),
      missingSignals: missingSignals.toSet().toList()..sort(),
    );
  }

  int _chronologicalAge({
    required int birthYear,
    required DateTime referenceDate,
  }) {
    return math.max(18, referenceDate.year - birthYear);
  }

  int? _sleepConsistencyFromSnapshot(WellnessSnapshot snapshot) {
    for (final metric in snapshot.metrics) {
      if (metric.label == 'Sleep consistency') {
        return int.tryParse(metric.value);
      }
    }
    return null;
  }

  double _average(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) {
      return 0;
    }
    return list.reduce((a, b) => a + b) / list.length;
  }

  double? _averageNullable(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) {
      return null;
    }
    return list.reduce((a, b) => a + b) / list.length;
  }

  double _sleepImpact(double hours) {
    if (hours >= 7.8) return -1.0;
    if (hours >= 7.2) return -0.4;
    if (hours >= 6.5) return 0.3;
    if (hours >= 6.0) return 0.8;
    return 1.5;
  }

  double _sleepConsistencyImpact(int score) {
    if (score >= 82) return -0.9;
    if (score >= 72) return -0.3;
    if (score >= 62) return 0.4;
    return 1.0;
  }

  double _stepsImpact(double steps) {
    if (steps >= 11000) return -1.2;
    if (steps >= 8500) return -0.5;
    if (steps >= 6500) return 0.1;
    if (steps >= 4500) return 0.7;
    return 1.3;
  }

  double _restingHrImpact(double rhr) {
    if (rhr <= 54) return -1.0;
    if (rhr <= 60) return -0.5;
    if (rhr <= 66) return 0.1;
    if (rhr <= 72) return 0.6;
    return 1.2;
  }

  double _hrvImpact(double hrv, double chronologicalAge) {
    final expected = math.max(24.0, 78.0 - (chronologicalAge * 0.7));
    final ratio = hrv / expected;
    if (ratio >= 1.2) return -0.8;
    if (ratio >= 1.0) return -0.3;
    if (ratio >= 0.82) return 0.4;
    return 1.0;
  }

  double _vo2Impact(double vo2) {
    if (vo2 >= 50) return -1.8;
    if (vo2 >= 44) return -0.9;
    if (vo2 >= 38) return -0.2;
    if (vo2 >= 32) return 0.6;
    return 1.4;
  }

  double _exerciseMinutesImpact(double minutes) {
    if (minutes >= 50) return -0.6;
    if (minutes >= 30) return -0.2;
    if (minutes >= 15) return 0.2;
    return 0.8;
  }

  double _functionalShiftForWindow({
    required double chronologicalAge,
    required List<WellnessDailySummary> days,
  }) {
    if (days.isEmpty) {
      return 0;
    }
    final avgSleepHours = _average(
      days.map((day) => day.sleepMinutes / 60).where((value) => value > 0),
    );
    final avgSteps = _average(
      days.map((day) => day.steps.toDouble()).where((value) => value > 0),
    );
    final avgRestingHr = _averageNullable(
      days.map((day) => day.restingHr).whereType<double>(),
    );
    final avgHrv = _averageNullable(
      days.map((day) => day.hrv).whereType<double>(),
    );
    final avgExercise = _average(
      days.map((day) => day.exerciseMinutes).where((value) => value > 0),
    );

    double shift = 0;
    if (avgSleepHours > 0) shift += _sleepImpact(avgSleepHours);
    if (avgSteps > 0) shift += _stepsImpact(avgSteps);
    if (avgRestingHr != null) shift += _restingHrImpact(avgRestingHr);
    if (avgHrv != null) shift += _hrvImpact(avgHrv, chronologicalAge);
    if (avgExercise > 0) shift += _exerciseMinutesImpact(avgExercise);
    return shift;
  }

  String _summary(double deltaYears, String paceLabel, bool hasMissing) {
    final delta = deltaYears.abs().toStringAsFixed(1);
    final base = deltaYears <= -1.5
        ? 'Your current habits point to a body acting about $delta years younger than your real age.'
        : deltaYears >= 1.5
        ? 'Your current recovery and fitness picture points to a body acting about $delta years older than your real age.'
        : 'Your recent data suggest your body is tracking close to your real age right now.';

    if (hasMissing) {
      return '$base Pace of aging looks $paceLabel, but this estimate is using only the signals currently available in the app.';
    }
    return '$base Pace of aging looks $paceLabel based on your recent sleep, movement, cardio, and recovery pattern.';
  }
}
