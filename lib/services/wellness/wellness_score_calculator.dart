import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:intl/intl.dart';

import '../../models/wellness_snapshot.dart';
import '../../models/biometrics_models.dart';
import '../../models/user_profile.dart';
import 'biometrics_analyzer_service.dart';

class WellnessScoreCalculator {
  WellnessScoreCalculator._internal();
  static final WellnessScoreCalculator instance =
      WellnessScoreCalculator._internal();

  WellnessSnapshot buildSnapshotFromData({
    required List<HealthDataPoint> points,
    required List<String> detectedSources,
    required DateTime now,
    required UserProfile profile,
    List<WellnessDailySummary>? customDailySummaries,
  }) {
    final daily = customDailySummaries ?? buildDailySummaries(points, now);
    final anchorIndex = _lastMeaningfulDayIndex(daily);
    final latestDay = anchorIndex >= 0 ? daily[anchorIndex] : null;
    final currentWeek = _windowEndingAt(
      daily,
      endInclusive: anchorIndex,
      dayCount: 7,
    );
    final previousWeek = _windowEndingAt(
      daily,
      endInclusive: anchorIndex - 7,
      dayCount: 7,
    );

    final averageSleepWeek = _averageOrZero(
      currentWeek.map((day) => day.sleepMinutes),
    );
    final averageStepsWeek = _averageOrZero(
      currentWeek.map((day) => day.steps.toDouble()),
    );
    final averageExerciseWeek = _averageOrZero(
      currentWeek.map((day) => day.exerciseMinutes),
    );
    final averageReadinessWeek = _averageOrZero(
      currentWeek.map((day) => day.readinessScore.toDouble()),
    );
    final averageReadinessPrevWeek = _averageOrZero(
      previousWeek.map((day) => day.readinessScore.toDouble()),
    );
    final sleepDebtMinutes = _sleepDebtMinutes(currentWeek);
    final sleepConsistency = _sleepConsistencyScore(currentWeek);
    final bedtimeAnchor = _averageClockMinutes(
      currentWeek.map((day) => day.sleepStartMinutes).whereType<int>(),
    );
    final averageHrvWeek = _averageNullable(
      currentWeek.map((day) => day.hrv).whereType<double>(),
    );
    final averageRestingHrWeek = _averageNullable(
      currentWeek.map((day) => day.restingHr).whereType<double>(),
    );
    final hrvTrend = _trendFromValues(
      daily.map((day) => day.hrv).whereType<double>().toList(),
    );
    final restingHrTrend = _trendFromValues(
      daily.map((day) => day.restingHr).whereType<double>().toList(),
      invert: true,
    );
    final sleepTrend = _trendFromValues(
      daily.map((day) => day.sleepMinutes).toList(),
    );
    final readinessTrend = _trendFromValues(
      daily.map((day) => day.readinessScore.toDouble()).toList(),
    );
    final loadBalance = _loadBalanceScore(currentWeek);
    final sleepScore = latestDay == null
        ? 0
        : _calculateSleepScore(latestDay.sleepMinutes);
    final estimatedStress = latestDay == null
        ? 0
        : _estimateStressLoadFromDay(day: latestDay, daily: daily);
    final readinessScore = latestDay?.readinessScore ?? 0;
    final morningBrief = _morningBrief(
      readinessScore: readinessScore,
      sleepDebtMinutes: sleepDebtMinutes,
      estimatedStress: estimatedStress,
      latestDay: latestDay,
    );
    final actionPlan = _buildActionPlan(
      readinessScore: readinessScore,
      sleepDebtMinutes: sleepDebtMinutes,
      estimatedStress: estimatedStress,
      loadBalance: loadBalance,
    );
    final confidence = _buildConfidence(
      currentWeek: currentWeek,
      daily: daily,
      detectedSources: detectedSources,
    );
    double recoveryDebt = 0.0;
    for (int i = 0; i < daily.length; i++) {
      final day = daily[i];
      final history = daily.sublist(0, i + 1);
      final stress = _dayStressLoad(day: day, history: history);

      double dailySleepDebt = 0.0;
      if (day.sleepMinutes > 0 && day.sleepMinutes < 420) {
        dailySleepDebt = (420 - day.sleepMinutes) / 60.0 * 15.0;
      } else if (day.sleepMinutes >= 480) {
        dailySleepDebt = -(day.sleepMinutes - 480) / 60.0 * 10.0;
      }

      double dailyStressDebt = 0.0;
      if (stress > 60) {
        dailyStressDebt = (stress - 60) * 0.5;
      } else if (stress < 35) {
        dailyStressDebt = -(35 - stress) * 0.3;
      }

      recoveryDebt = (recoveryDebt + dailySleepDebt + dailyStressDebt).clamp(
        0.0,
        100.0,
      );
    }

    final scoreDrivers = _buildScoreDrivers(
      latestDay: latestDay,
      daily: daily,
      sleepDebtMinutes: sleepDebtMinutes,
    );
    final alerts = _buildAlerts(
      latestDay: latestDay,
      daily: daily,
      sleepDebtMinutes: sleepDebtMinutes,
      sleepConsistency: sleepConsistency,
      averageReadinessWeek: averageReadinessWeek,
      averageReadinessPrevWeek: averageReadinessPrevWeek,
    );

    if (recoveryDebt > 50.0) {
      alerts.removeWhere((a) => a.title == 'No obvious red flags');
      alerts.insert(
        0,
        WellnessAlert(
          title:
              'Vysoký dluh regenerace (${recoveryDebt.toStringAsFixed(0)}/100)',
          body:
              'Váš spánkový a stresový deficit se hromadí. Doporučujeme zařadit odlehčovací trénink (Deload) nebo dnes zvolit velmi lehké tempo.',
          severity: WellnessAlertSeverity.high,
        ),
      );
    }

    final weeklyReview = _buildWeeklyReview(
      currentWeek: currentWeek,
      sleepDebtMinutes: sleepDebtMinutes,
      sleepConsistency: sleepConsistency,
      averageStepsWeek: averageStepsWeek,
    );
    final sleepCoach = _buildSleepCoach(
      currentWeek: currentWeek,
      bedtimeAnchor: bedtimeAnchor,
      sleepConsistency: sleepConsistency,
    );
    final sleepNeed = _buildSleepNeed(
      profile: profile,
      latestDay: latestDay,
      currentWeek: currentWeek,
      sleepDebtMinutes: sleepDebtMinutes,
      estimatedStress: estimatedStress,
    );
    final strainTarget = _buildStrainTarget(
      readinessScore: readinessScore,
      estimatedStress: estimatedStress,
      latestDay: latestDay,
    );

    final metrics = <WellnessMetric>[
      WellnessMetric(
        label: 'Recovery debt',
        value: '${recoveryDebt.round()}',
        unit: '/100',
        status: recoveryDebt > 50
            ? 'High'
            : recoveryDebt > 25
            ? 'Watch'
            : 'Optimal',
        context:
            'Kumulativní index spánkového a stresového deficitu za posledních 30 dní.',
        progress: recoveryDebt / 100,
        trend: recoveryDebt > 50 ? WellnessTrend.rising : WellnessTrend.steady,
      ),
      WellnessMetric(
        label: 'Sleep score',
        value: '$sleepScore',
        unit: '/100',
        status: _scoreStatus(sleepScore),
        context: latestDay != null
            ? '${_formatDurationMinutes(latestDay.sleepMinutes)} last night'
            : 'Waiting for the first valid sleep sample',
        progress: sleepScore / 100,
        trend: sleepTrend,
      ),
      WellnessMetric(
        label: 'Sleep consistency',
        value: '$sleepConsistency',
        unit: '/100',
        status: _scoreStatus(sleepConsistency),
        context: bedtimeAnchor != null
            ? 'Bedtime anchor around ${_formatClockMinutes(bedtimeAnchor)}'
            : 'Builds after several nights of synced sleep',
        progress: sleepConsistency / 100,
        trend: sleepTrend,
      ),
      WellnessMetric(
        label: 'Sleep debt',
        value: _formatDurationMinutes(sleepDebtMinutes.toDouble()),
        unit: '',
        status: sleepDebtMinutes <= 60
            ? 'Low'
            : sleepDebtMinutes <= 180
            ? 'Manageable'
            : 'Watch',
        context: 'Gap to an 8-hour nightly target over the last 7 days',
        progress: 1 - ((sleepDebtMinutes / 420).clamp(0, 1).toDouble()),
        trend: sleepTrend == WellnessTrend.falling
            ? WellnessTrend.falling
            : WellnessTrend.rising,
      ),
      WellnessMetric(
        label: 'VST / HRV status',
        value: averageHrvWeek?.toStringAsFixed(0) ?? 'No data',
        unit: averageHrvWeek != null ? 'ms' : '',
        status: _hrvBandStatus(latestDay, daily),
        context: averageHrvWeek != null
            ? '7-day average HRV with rolling baseline logic'
            : 'More overnight HRV samples are needed',
        progress: averageHrvWeek == null
            ? 0
            : (averageHrvWeek / 120).clamp(0, 1).toDouble(),
        trend: hrvTrend,
      ),
      WellnessMetric(
        label: 'Resting HR',
        value: latestDay?.restingHr?.toStringAsFixed(0) ?? 'No data',
        unit: latestDay?.restingHr != null ? 'bpm' : '',
        status: _restingHrStatus(latestDay: latestDay, daily: daily),
        context: averageRestingHrWeek != null
            ? '7-day average ${averageRestingHrWeek.toStringAsFixed(1)} bpm'
            : 'Baseline builds once enough mornings are synced',
        progress: latestDay?.restingHr == null
            ? 0
            : (1 - (((latestDay!.restingHr! - 45) / 20).clamp(0, 1)))
                  .toDouble(),
        trend: restingHrTrend,
      ),
      WellnessMetric(
        label: 'Steps today',
        value: _formatInt(latestDay?.steps ?? 0),
        unit: '',
        status: (latestDay?.steps ?? 0) >= 12000
            ? 'Big day'
            : (latestDay?.steps ?? 0) >= 7000
            ? 'On pace'
            : 'Easy day',
        context: '7-day average ${_formatInt(averageStepsWeek.round())} steps',
        progress: ((latestDay?.steps ?? 0) / 14000).clamp(0, 1).toDouble(),
        trend: _trendFromValues(
          daily.map((day) => day.steps.toDouble()).toList(),
        ),
      ),
      WellnessMetric(
        label: 'Exercise load',
        value: averageExerciseWeek.toStringAsFixed(0),
        unit: 'min',
        status: loadBalance >= 75
            ? 'Balanced'
            : loadBalance >= 55
            ? 'Usable'
            : 'Skewed',
        context: 'Average daily exercise minutes over the last 7 days',
        progress: (averageExerciseWeek / 90).clamp(0, 1).toDouble(),
        trend: _trendFromValues(
          daily.map((day) => day.exerciseMinutes).toList(),
        ),
      ),
      WellnessMetric(
        label: 'Stress load',
        value: '$estimatedStress',
        unit: '/100',
        status: estimatedStress <= 35
            ? 'Low'
            : estimatedStress <= 60
            ? 'Moderate'
            : 'Elevated',
        context:
            'Estimated from HRV suppression, resting HR drift, sleep debt, and recent movement load',
        progress: 1 - (estimatedStress / 100),
        trend: readinessTrend == WellnessTrend.rising
            ? WellnessTrend.falling
            : readinessTrend,
      ),
      if (latestDay?.respiratoryRate != null)
        WellnessMetric(
          label: 'Respiration',
          value: latestDay!.respiratoryRate!.toStringAsFixed(0),
          unit: '/min',
          status: 'Tracked',
          context: 'Latest respiratory rate sample from the health store',
          progress: (1 - (((latestDay.respiratoryRate! - 12) / 10).clamp(0, 1)))
              .toDouble(),
          trend: _trendFromValues(
            daily
                .map((day) => day.respiratoryRate)
                .whereType<double>()
                .toList(),
            invert: true,
          ),
        ),
    ];

    final highlights = <WellnessHighlight>[
      WellnessHighlight(
        label: '7d readiness',
        value: '${averageReadinessWeek.round()} / 100',
        detail: averageReadinessPrevWeek > 0
            ? '${(averageReadinessWeek - averageReadinessPrevWeek).round()} vs previous week'
            : 'Baseline week is still forming',
      ),
      WellnessHighlight(
        label: 'Avg sleep',
        value: _formatDurationMinutes(averageSleepWeek),
        detail: 'Average nightly sleep over the last 7 days',
      ),
      WellnessHighlight(
        label: 'Bedtime anchor',
        value: bedtimeAnchor == null
            ? 'Learning'
            : _formatClockMinutes(bedtimeAnchor),
        detail: 'Typical sleep start over the last 7 days',
      ),
      WellnessHighlight(
        label: 'Training minutes',
        value:
            '${currentWeek.fold<double>(0, (sum, day) => sum + day.exerciseMinutes).round()} min',
        detail: 'Total exercise time recorded across the last 7 days',
      ),
    ];

    final breakdown = <WellnessScoreBreakdown>[
      WellnessScoreBreakdown(
        label: 'Sleep quantity',
        score: sleepScore,
        detail: latestDay == null
            ? 'No sleep sample yet'
            : 'Driven by ${_formatDurationMinutes(latestDay.sleepMinutes)} of sleep',
      ),
      WellnessScoreBreakdown(
        label: 'Sleep consistency',
        score: sleepConsistency,
        detail: 'Based on bedtime regularity and duration stability',
      ),
      WellnessScoreBreakdown(
        label: 'Autonomic recovery',
        score: _autonomicRecoveryScore(latestDay, daily),
        detail: 'Combines HRV level, HRV drift, and resting HR drift',
      ),
      WellnessScoreBreakdown(
        label: 'Movement balance',
        score: loadBalance,
        detail: 'Balances steps and exercise minutes against recovery',
      ),
    ];

    final insights = _buildInsights(
      readinessScore: readinessScore,
      sleepDebtMinutes: sleepDebtMinutes,
      sleepConsistency: sleepConsistency,
      latestDay: latestDay,
      averageStepsWeek: averageStepsWeek,
      detectedSources: detectedSources,
      averageReadinessWeek: averageReadinessWeek,
      averageReadinessPrevWeek: averageReadinessPrevWeek,
    );

    return WellnessSnapshot(
      readinessTitle: readinessScore >= 80
          ? 'Your recovery stack looks sharp today'
          : readinessScore >= 65
          ? 'Recovery is good with a few caveats'
          : readinessScore >= 50
          ? 'Usable day, but not a full-send one'
          : 'Recovery is asking for a lighter hand today',
      readinessScore: readinessScore,
      recoverySummary:
          'This dashboard combines sleep, HRV, resting heart rate, steps, and exercise time into a 30-day recovery picture driven by live platform health data. A strong night of sleep is worth about ${_recoveryRunway(readinessScore, sleepDebtMinutes)} readiness points right now.',
      morningBrief: morningBrief,
      refreshedAt: now,
      metrics: metrics,
      insights: insights,
      highlights: highlights,
      breakdown: breakdown,
      dailySummaries: daily,
      actionPlan: actionPlan,
      confidence: confidence,
      alerts: alerts,
      scoreDrivers: scoreDrivers,
      weeklyReview: weeklyReview,
      sleepCoach: sleepCoach,
      sleepNeed: sleepNeed,
      strainTarget: strainTarget,
      isLive: true,
      recoveryDebt: recoveryDebt,
    );
  }

  List<WellnessDailySummary> buildDailySummaries(
    List<HealthDataPoint> points,
    DateTime now,
  ) {
    final days = List<DateTime>.generate(30, (index) {
      final day = now.subtract(Duration(days: 29 - index));
      return DateTime(day.year, day.month, day.day);
    });

    final sleepSessions = _extractSleepSessions(points);
    final daySessions = <DateTime, _SleepSession>{};
    for (final session in sleepSessions) {
      final key = DateTime(
        session.end.year,
        session.end.month,
        session.end.day,
      );
      final existing = daySessions[key];
      if (existing == null ||
          session.duration.inMinutes > existing.duration.inMinutes) {
        daySessions[key] = session;
      }
    }

    final stepPoints = _numericPointsByType(points, HealthDataType.STEPS);
    final hrvPoints = _numericPointsByTypes(points, <HealthDataType>[
      HealthDataType.HEART_RATE_VARIABILITY_SDNN,
      HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    ]);
    final restingHrPoints = _numericPointsByType(
      points,
      HealthDataType.RESTING_HEART_RATE,
    );
    final respiratoryPoints = _numericPointsByType(
      points,
      HealthDataType.RESPIRATORY_RATE,
    );
    final exerciseTimePoints = _numericPointsByType(
      points,
      HealthDataType.EXERCISE_TIME,
    );
    final workoutPoints = points
        .where((point) => point.type == HealthDataType.WORKOUT)
        .toList();

    final summaries = <WellnessDailySummary>[];

    for (final day in days) {
      final nextDay = day.add(const Duration(days: 1));
      final session = daySessions[day];
      final hrv = _averageForDay(hrvPoints, day, nextDay);
      final restingHr = _averageForDay(restingHrPoints, day, nextDay);
      final respiratory = _averageForDay(respiratoryPoints, day, nextDay);
      final steps = _sumForDay(stepPoints, day, nextDay).round();
      final exerciseTimeMinutes = _sumForDay(exerciseTimePoints, day, nextDay);
      final workoutMinutes = _sumWorkoutMinutesForDay(
        workoutPoints,
        day,
        nextDay,
      );
      final exerciseMinutes = exerciseTimeMinutes > 0
          ? exerciseTimeMinutes
          : workoutMinutes;
      final sleepMinutes =
          session?.duration.inMinutes.toDouble() ??
          _fallbackSleepMinutesForDay(points, day, nextDay);

      summaries.add(
        WellnessDailySummary(
          date: day,
          readinessScore: 0,
          sleepMinutes: sleepMinutes,
          steps: steps,
          exerciseMinutes: exerciseMinutes,
          hrv: hrv,
          restingHr: restingHr,
          respiratoryRate: respiratory,
          sleepStartMinutes: session == null
              ? null
              : session.start.hour * 60 + session.start.minute,
          sleepEndMinutes: session == null
              ? null
              : session.end.hour * 60 + session.end.minute,
        ),
      );
    }

    for (int index = 0; index < summaries.length; index++) {
      final windowStart = math.max(0, index - 6);
      final history = summaries.sublist(windowStart, index + 1);
      final sleepScore = _calculateSleepScore(summaries[index].sleepMinutes);
      final hrvScore = _dayHrvScore(summaries[index], history);
      final heartScore = _dayRestingHrScore(summaries[index], history);
      final consistencyScore = _sleepConsistencyScore(history);
      final loadScore = _dayLoadScore(summaries[index], history);
      final stressLoad = _dayStressLoad(
        day: summaries[index],
        history: history,
      );

      final readiness =
          (sleepScore * 0.34 +
                  hrvScore * 0.22 +
                  heartScore * 0.16 +
                  consistencyScore * 0.14 +
                  loadScore * 0.14 -
                  (stressLoad - 30) * 0.15)
              .round()
              .clamp(0, 100);

      summaries[index] = WellnessDailySummary(
        date: summaries[index].date,
        readinessScore: readiness,
        sleepMinutes: summaries[index].sleepMinutes,
        steps: summaries[index].steps,
        exerciseMinutes: summaries[index].exerciseMinutes,
        hrv: summaries[index].hrv,
        restingHr: summaries[index].restingHr,
        respiratoryRate: summaries[index].respiratoryRate,
        sleepStartMinutes: summaries[index].sleepStartMinutes,
        sleepEndMinutes: summaries[index].sleepEndMinutes,
      );
    }

    return summaries;
  }

  List<_SleepSession> _extractSleepSessions(List<HealthDataPoint> points) {
    return points
        .where((point) => point.type == HealthDataType.SLEEP_SESSION)
        .map((point) => _SleepSession(start: point.dateFrom, end: point.dateTo))
        .toList()
      ..sort((a, b) => a.end.compareTo(b.end));
  }

  double _fallbackSleepMinutesForDay(
    List<HealthDataPoint> points,
    DateTime day,
    DateTime nextDay,
  ) {
    final stagedSleep = points
        .where(
          (point) => <HealthDataType>{
            HealthDataType.SLEEP_ASLEEP,
            HealthDataType.SLEEP_LIGHT,
            HealthDataType.SLEEP_DEEP,
            HealthDataType.SLEEP_REM,
          }.contains(point.type),
        )
        .where((point) => _overlapsDay(point, day, nextDay));

    return stagedSleep.fold<double>(
      0,
      (sum, point) => sum + point.dateTo.difference(point.dateFrom).inMinutes,
    );
  }

  List<HealthDataPoint> _numericPointsByType(
    List<HealthDataPoint> points,
    HealthDataType type,
  ) {
    return points
        .where((point) => point.type == type)
        .where((point) => point.value is NumericHealthValue)
        .toList();
  }

  List<HealthDataPoint> _numericPointsByTypes(
    List<HealthDataPoint> points,
    List<HealthDataType> types,
  ) {
    return points
        .where((point) => types.contains(point.type))
        .where((point) => point.value is NumericHealthValue)
        .toList();
  }

  double _sumForDay(
    List<HealthDataPoint> points,
    DateTime day,
    DateTime nextDay,
  ) {
    return points
        .where((point) => _overlapsDay(point, day, nextDay))
        .map((point) => (point.value as NumericHealthValue).numericValue)
        .fold<double>(0, (sum, value) => sum + value.toDouble());
  }

  double? _averageForDay(
    List<HealthDataPoint> points,
    DateTime day,
    DateTime nextDay,
  ) {
    final values = points
        .where((point) => _overlapsDay(point, day, nextDay))
        .map(
          (point) =>
              (point.value as NumericHealthValue).numericValue.toDouble(),
        )
        .toList();
    return _averageNullable(values);
  }

  double _sumWorkoutMinutesForDay(
    List<HealthDataPoint> points,
    DateTime day,
    DateTime nextDay,
  ) {
    return points
        .where((point) => _overlapsDay(point, day, nextDay))
        .fold<double>(
          0,
          (sum, point) =>
              sum + point.dateTo.difference(point.dateFrom).inMinutes,
        );
  }

  bool _overlapsDay(HealthDataPoint point, DateTime day, DateTime nextDay) {
    return (point.dateFrom.isAtSameMomentAs(day) ||
            (point.dateFrom.isAfter(day) && point.dateFrom.isBefore(nextDay)) ||
            point.dateFrom.isBefore(day)) &&
        (point.dateTo.isAfter(day) ||
            point.dateTo.isAtSameMomentAs(day) ||
            point.dateFrom.isAtSameMomentAs(point.dateTo));
  }

  int _lastMeaningfulDayIndex(List<WellnessDailySummary> days) {
    return days.lastIndexWhere(_hasMeaningfulData);
  }

  bool _hasMeaningfulData(WellnessDailySummary day) {
    return day.sleepMinutes > 0 ||
        day.steps > 0 ||
        day.exerciseMinutes > 0 ||
        day.hrv != null ||
        day.restingHr != null ||
        day.respiratoryRate != null;
  }

  List<WellnessDailySummary> _windowEndingAt(
    List<WellnessDailySummary> days, {
    required int endInclusive,
    required int dayCount,
  }) {
    if (endInclusive < 0 || days.isEmpty) {
      return <WellnessDailySummary>[];
    }
    final endExclusive = math.min(endInclusive + 1, days.length);
    final start = math.max(0, endExclusive - dayCount);
    return days.sublist(start, endExclusive);
  }

  int _sleepDebtMinutes(List<WellnessDailySummary> days) {
    if (days.isEmpty) {
      return 0;
    }
    final totalSleep = days.fold<double>(
      0,
      (sum, day) => sum + day.sleepMinutes,
    );
    final target = days.length * 8 * 60;
    return (target - totalSleep).round().clamp(0, 10000);
  }

  int _sleepConsistencyScore(List<WellnessDailySummary> days) {
    final bedtimes = days
        .map((day) => day.sleepStartMinutes)
        .whereType<int>()
        .toList();
    final durations = days
        .map((day) => day.sleepMinutes)
        .where((value) => value > 0)
        .toList();
    if (bedtimes.length < 3 || durations.length < 3) {
      return 52;
    }

    final bedtimeStd = _circularStandardDeviationMinutes(bedtimes);
    final durationStd = _standardDeviation(durations);
    final bedtimeScore = 100 - (bedtimeStd / 90 * 100);
    final durationScore = 100 - (durationStd / 90 * 100);
    return ((bedtimeScore * 0.65) + (durationScore * 0.35)).round().clamp(
      0,
      100,
    );
  }

  int _loadBalanceScore(List<WellnessDailySummary> days) {
    if (days.isEmpty) {
      return 50;
    }
    final avgSteps = _averageOrZero(days.map((day) => day.steps.toDouble()));
    final avgExercise = _averageOrZero(days.map((day) => day.exerciseMinutes));
    final normalizedSteps = (avgSteps / 11000).clamp(0.0, 1.2);
    final normalizedExercise = (avgExercise / 55).clamp(0.0, 1.2);
    final overloadPenalty = (normalizedSteps + normalizedExercise) > 1.8
        ? 14
        : 0;
    final underloadPenalty = (normalizedSteps + normalizedExercise) < 0.65
        ? 12
        : 0;
    return (82 - overloadPenalty - underloadPenalty).clamp(35, 95);
  }

  int _calculateSleepScore(double sleepMinutes) {
    final hours = sleepMinutes / 60;
    if (hours <= 0) {
      return 0;
    }
    if (hours >= 8.2) {
      return 92;
    }
    if (hours >= 7.5) {
      return 85;
    }
    if (hours >= 7.0) {
      return 78;
    }
    if (hours >= 6.5) {
      return 70;
    }
    if (hours >= 6.0) {
      return 62;
    }
    if (hours >= 5.0) {
      return 50;
    }
    return 35;
  }

  int _dayHrvScore(
    WellnessDailySummary day,
    List<WellnessDailySummary> history,
  ) {
    if (day.hrv == null) {
      return 52;
    }
    final pastHrvs = history
        .map((entry) => entry.hrv)
        .whereType<double>()
        .toList();
    final band = BiometricsAnalyzerService.instance.calculateHrvBaselineBand(
      pastHrvs,
    );
    if (band.sampleCount < 2) {
      return 58;
    }
    final status = BiometricsAnalyzerService.instance.evaluateHrvStatus(
      day.hrv!,
      band,
    );
    return switch (status.status) {
      HrvStatus.optimal => 85,
      HrvStatus.saturated => 70,
      HrvStatus.suppressed => 45,
      HrvStatus.learning => 60,
    };
  }

  int _dayRestingHrScore(
    WellnessDailySummary day,
    List<WellnessDailySummary> history,
  ) {
    if (day.restingHr == null) {
      return 55;
    }
    final baseline = _averageNullable(
      history.map((entry) => entry.restingHr).whereType<double>(),
    );
    if (baseline == null) {
      return 60;
    }
    final drift = day.restingHr! - baseline;
    if (drift <= 0.5) return 88;
    if (drift <= 2) return 76;
    if (drift <= 4) return 63;
    if (drift <= 6) return 52;
    return 40;
  }

  int _dayLoadScore(
    WellnessDailySummary day,
    List<WellnessDailySummary> history,
  ) {
    final avgSteps = _averageOrZero(
      history.map((entry) => entry.steps.toDouble()),
    );
    final avgExercise = _averageOrZero(
      history.map((entry) => entry.exerciseMinutes),
    );
    final stepRatio = avgSteps <= 0 ? 1.0 : day.steps / avgSteps;
    final exerciseRatio = avgExercise <= 0
        ? 1.0
        : day.exerciseMinutes / avgExercise;
    final strain = (stepRatio * 0.55) + (exerciseRatio * 0.45);
    if (strain <= 0.7) return 76;
    if (strain <= 1.15) return 84;
    if (strain <= 1.45) return 68;
    if (strain <= 1.75) return 56;
    return 42;
  }

  int _dayStressLoad({
    required WellnessDailySummary day,
    required List<WellnessDailySummary> history,
  }) {
    final hrvBaseline = _averageNullable(
      history.map((entry) => entry.hrv).whereType<double>(),
    );
    final restingBaseline = _averageNullable(
      history.map((entry) => entry.restingHr).whereType<double>(),
    );

    double score = 30;

    if (day.hrv != null && hrvBaseline != null && hrvBaseline > 0) {
      final ratio = day.hrv! / hrvBaseline;
      if (ratio < 0.85) {
        score += 28;
      } else if (ratio < 0.95) {
        score += 14;
      } else if (ratio > 1.05) {
        score -= 6;
      }
    }

    if (day.restingHr != null &&
        restingBaseline != null &&
        day.restingHr! > restingBaseline) {
      score += (day.restingHr! - restingBaseline).clamp(0, 12) * 2.2;
    }

    if (day.sleepMinutes < 390) {
      score += 10;
    }
    if (day.steps > 14000) {
      score += 8;
    }
    if (day.exerciseMinutes > 75) {
      score += 8;
    }

    return score.round().clamp(12, 96);
  }

  int _estimateStressLoadFromDay({
    required WellnessDailySummary day,
    required List<WellnessDailySummary> daily,
  }) {
    final history = daily.length > 7 ? daily.sublist(daily.length - 7) : daily;
    return _dayStressLoad(day: day, history: history);
  }

  int _autonomicRecoveryScore(
    WellnessDailySummary? latestDay,
    List<WellnessDailySummary> daily,
  ) {
    if (latestDay == null) {
      return 0;
    }
    final history = daily.length > 7 ? daily.sublist(daily.length - 7) : daily;
    final hrv = _dayHrvScore(latestDay, history);
    final heart = _dayRestingHrScore(latestDay, history);
    return ((hrv * 0.6) + (heart * 0.4)).round().clamp(0, 100);
  }

  String _scoreStatus(int score) {
    if (score >= 82) return 'Strong';
    if (score >= 70) return 'Good';
    if (score >= 58) return 'Okay';
    return 'Watch';
  }

  String _hrvBandStatus(
    WellnessDailySummary? latestDay,
    List<WellnessDailySummary> daily,
  ) {
    if (latestDay?.hrv == null) {
      return 'Building';
    }
    final history = daily.length > 7 ? daily.sublist(daily.length - 7) : daily;
    final score = _dayHrvScore(latestDay!, history);
    if (score >= 85) return 'Positive';
    if (score >= 70) return 'Baseline';
    if (score >= 56) return 'Watch';
    return 'Suppressed';
  }

  String _restingHrStatus({
    required WellnessDailySummary? latestDay,
    required List<WellnessDailySummary> daily,
  }) {
    if (latestDay?.restingHr == null) {
      return 'Building';
    }
    final history = daily.length > 14
        ? daily.sublist(daily.length - 14)
        : daily;
    final score = _dayRestingHrScore(latestDay!, history);
    if (score >= 80) return 'Normal';
    if (score >= 63) return 'Watch';
    return 'Elevated';
  }

  WellnessTrend _trendFromValues(List<double> values, {bool invert = false}) {
    if (values.length < 4) {
      return WellnessTrend.steady;
    }
    final recent = _averageOrZero(values.skip(math.max(0, values.length - 4)));
    final previous = _averageOrZero(
      values.take(math.max(1, values.length - 4)),
    );
    final delta = recent - previous;
    if (delta.abs() < (invert ? 0.8 : 2.0)) {
      return WellnessTrend.steady;
    }
    final isRising = delta > 0;
    if (invert) {
      return isRising ? WellnessTrend.falling : WellnessTrend.rising;
    }
    return isRising ? WellnessTrend.rising : WellnessTrend.falling;
  }

  double _averageOrZero(Iterable<double> values) {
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

  int? _averageClockMinutes(Iterable<int> values) {
    final list = values.toList();
    if (list.isEmpty) {
      return null;
    }
    final radians = list.map((value) => (value / 1440) * math.pi * 2).toList();
    final sinAvg =
        radians.map(math.sin).reduce((a, b) => a + b) / radians.length;
    final cosAvg =
        radians.map(math.cos).reduce((a, b) => a + b) / radians.length;
    final angle = math.atan2(sinAvg, cosAvg);
    final normalized = angle < 0 ? angle + math.pi * 2 : angle;
    return ((normalized / (math.pi * 2)) * 1440).round() % 1440;
  }

  double _circularStandardDeviationMinutes(List<int> values) {
    if (values.length < 2) {
      return 0;
    }
    final radians = values
        .map((value) => (value / 1440) * math.pi * 2)
        .toList();
    final sinAvg =
        radians.map(math.sin).reduce((a, b) => a + b) / radians.length;
    final cosAvg =
        radians.map(math.cos).reduce((a, b) => a + b) / radians.length;
    final resultant = math
        .sqrt((sinAvg * sinAvg) + (cosAvg * cosAvg))
        .clamp(0.0001, 1.0);
    final circStd = math.sqrt(-2 * math.log(resultant));
    return (circStd / (math.pi * 2)) * 1440;
  }

  double _standardDeviation(List<double> values) {
    if (values.length < 2) {
      return 0;
    }
    final mean = _averageOrZero(values);
    final variance =
        values
            .map((value) => math.pow(value - mean, 2))
            .reduce((a, b) => a + b) /
        values.length;
    return math.sqrt(variance);
  }

  int _recoveryRunway(int readinessScore, int sleepDebtMinutes) {
    final bonus = readinessScore >= 75
        ? 4
        : readinessScore >= 55
        ? 7
        : 10;
    final debtPenalty = (sleepDebtMinutes / 90).floor();
    return (bonus - debtPenalty).clamp(2, 12);
  }

  String _formatClockMinutes(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final hour = (safe ~/ 60) % 24;
    final minute = safe % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  String _formatDurationMinutes(double minutes) {
    final total = minutes.round();
    final hours = total ~/ 60;
    final mins = total % 60;
    if (hours <= 0) {
      return '${mins}m';
    }
    return '$hours h ${mins.toString().padLeft(2, '0')} m';
  }

  String _formatInt(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (int index = 0; index < digits.length; index++) {
      final reverseIndex = digits.length - index;
      buffer.write(digits[index]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  WellnessDailySummary? _previousMeaningfulDay(
    List<WellnessDailySummary> daily,
    DateTime beforeDate,
  ) {
    for (final day in daily.reversed) {
      if (day.date.isBefore(beforeDate) && _hasMeaningfulData(day)) {
        return day;
      }
    }
    return null;
  }

  List<WellnessInsight> _buildInsights({
    required int readinessScore,
    required int sleepDebtMinutes,
    required int sleepConsistency,
    required WellnessDailySummary? latestDay,
    required double averageStepsWeek,
    required List<String> detectedSources,
    required double averageReadinessWeek,
    required double averageReadinessPrevWeek,
  }) {
    return <WellnessInsight>[
      WellnessInsight(
        title: readinessScore >= 75
            ? 'Good window for quality work'
            : readinessScore >= 55
            ? 'Train, but stay selective'
            : 'Recovery-first call',
        body: readinessScore >= 75
            ? 'Your combined sleep, HRV, and load profile says the system is open for a harder session if muscle soreness agrees.'
            : readinessScore >= 55
            ? 'The readiness score is workable, but the safest win is quality over volume and avoiding junk fatigue.'
            : 'Today looks better suited to technique work, aerobic support, mobility, or extra recovery instead of forcing intensity.',
      ),
      WellnessInsight(
        title: sleepDebtMinutes > 120
            ? 'Sleep debt is the loudest limiter'
            : sleepConsistency < 68
            ? 'Regularity is the next unlock'
            : 'Your baseline is getting sharper',
        body: sleepDebtMinutes > 120
            ? 'You are carrying roughly ${_formatDurationMinutes(sleepDebtMinutes.toDouble())} of sleep debt across the last week, which usually drags both HRV and perceived freshness down.'
            : sleepConsistency < 68
            ? 'Your bedtime pattern is still noisy enough to blunt recovery. Consistency is likely the fastest way to improve tomorrow’s readiness score.'
            : 'Recent sleep timing and recovery markers are stable enough that the dashboard can react more confidently to real fatigue changes.',
      ),
      WellnessInsight(
        title:
            averageReadinessPrevWeek > 0 &&
                averageReadinessWeek > averageReadinessPrevWeek
            ? 'Weekly momentum is positive'
            : 'Source coverage',
        body:
            averageReadinessPrevWeek > 0 &&
                averageReadinessWeek > averageReadinessPrevWeek
            ? 'Your 7-day average readiness is up by ${(averageReadinessWeek - averageReadinessPrevWeek).round()} points versus the previous week.'
            : detectedSources.isEmpty
            ? 'No specific device vendor was detected in recent samples yet. Once data arrive, the app will tag likely Garmin, COROS, Apple Watch, or phone-origin samples automatically.'
            : 'Detected recent wellness sources: ${detectedSources.join(', ')}.',
      ),
      WellnessInsight(
        title: averageStepsWeek > 11000
            ? 'Movement load is high even outside workouts'
            : 'Plenty more can be extracted from the same data',
        body: averageStepsWeek > 11000
            ? 'Your non-training movement is already substantial. If recovery stalls, daily step load may be part of the story, not just planned training.'
            : 'The current dashboard already converts the health-store data into sleep debt, consistency, readiness, and load balance without needing direct vendor APIs.',
      ),
    ];
  }

  WellnessActionPlan _buildActionPlan({
    required int readinessScore,
    required int sleepDebtMinutes,
    required int estimatedStress,
    required int loadBalance,
  }) {
    if (readinessScore >= 80 && estimatedStress <= 45) {
      return const WellnessActionPlan(
        label: 'Push',
        title: 'Good day for quality work',
        body:
            'Your recovery profile looks open enough for intensity or a key session if soreness and schedule agree.',
        trainingContext:
            'Bias toward quality today. Keep the hard work deliberate instead of turning the whole day into hidden load.',
      );
    }
    if (readinessScore >= 65) {
      return WellnessActionPlan(
        label: 'Normal',
        title: 'Train normally, but cap the drag',
        body: sleepDebtMinutes > 90
            ? 'You can still train, but the sleep debt suggests protecting volume and keeping execution crisp.'
            : 'Recovery looks usable. This is a solid day for normal training with a little restraint.',
        trainingContext: loadBalance >= 70
            ? 'Use your normal plan, but avoid tacking on extra fatigue just because the day feels okay.'
            : 'Keep the session productive, then leave some headroom for tomorrow.',
      );
    }
    if (readinessScore >= 50) {
      return const WellnessActionPlan(
        label: 'Easy',
        title: 'Useful day for lighter work',
        body:
            'The system still looks trainable, but this is better suited to aerobic support, technique, or reduced volume.',
        trainingContext:
            'Treat intensity as optional and avoid stacking fatigue on top of a mediocre recovery day.',
      );
    }
    return const WellnessActionPlan(
      label: 'Recover',
      title: 'Recovery-first day',
      body:
          'Today looks more valuable as recovery, mobility, easy walking, or technical work than as a high-cost session.',
      trainingContext:
          'If you train at all, keep it intentionally easy and let the next good day be the one you spend.',
    );
  }

  WellnessConfidence _buildConfidence({
    required List<WellnessDailySummary> currentWeek,
    required List<WellnessDailySummary> daily,
    required List<String> detectedSources,
  }) {
    final missing = <String>[];
    final hasSleep = currentWeek.any((day) => day.sleepMinutes > 0);
    final hasSteps = currentWeek.any((day) => day.steps > 0);
    final hasHrv = currentWeek.any((day) => day.hrv != null);
    final hasRestingHr = currentWeek.any((day) => day.restingHr != null);
    final hasRespiration = currentWeek.any(
      (day) => day.respiratoryRate != null,
    );

    if (!hasSleep) missing.add('Sleep');
    if (!hasSteps) missing.add('Steps');
    if (!hasHrv) missing.add('HRV');
    if (!hasRestingHr) missing.add('Resting HR');
    if (!hasRespiration) missing.add('Respiration');

    int score = 25;
    score += hasSleep ? 20 : 0;
    score += hasSteps ? 15 : 0;
    score += hasHrv ? 18 : 0;
    score += hasRestingHr ? 14 : 0;
    score += hasRespiration ? 6 : 0;
    score += daily.where(_hasMeaningfulData).length >= 14 ? 12 : 0;
    score += detectedSources.isNotEmpty ? 5 : 0;
    score = score.clamp(0, 100);

    final label = score >= 80
        ? 'High confidence'
        : score >= 60
        ? 'Usable confidence'
        : 'Partial data';
    final summary = score >= 80
        ? 'The main recovery signals are present, so the guidance should be directionally reliable.'
        : score >= 60
        ? 'The dashboard has enough signal to be useful, but one or two missing inputs can soften the interpretation.'
        : 'The score is still informative, but you should treat it as a rough draft until more signals start syncing.';

    return WellnessConfidence(
      score: score,
      label: label,
      summary: summary,
      missingSignals: missing,
    );
  }

  List<WellnessScoreDriver> _buildScoreDrivers({
    required WellnessDailySummary? latestDay,
    required List<WellnessDailySummary> daily,
    required int sleepDebtMinutes,
  }) {
    if (latestDay == null) {
      return const <WellnessScoreDriver>[];
    }

    final previous = _previousMeaningfulDay(daily, latestDay.date);
    if (previous == null) {
      return const <WellnessScoreDriver>[
        WellnessScoreDriver(
          label: 'Baseline forming',
          impact: 0,
          detail:
              'At least one more synced day is needed before score movement can be explained.',
          positive: false,
        ),
      ];
    }

    final drivers = <WellnessScoreDriver>[
      WellnessScoreDriver(
        label: 'Sleep',
        impact: ((latestDay.sleepMinutes - previous.sleepMinutes) / 12).round(),
        detail:
            '${_formatDurationMinutes(latestDay.sleepMinutes)} vs ${_formatDurationMinutes(previous.sleepMinutes)}',
        positive: latestDay.sleepMinutes >= previous.sleepMinutes,
      ),
      if (latestDay.hrv != null && previous.hrv != null)
        WellnessScoreDriver(
          label: 'HRV',
          impact: ((latestDay.hrv! - previous.hrv!) / 2).round(),
          detail:
              '${latestDay.hrv!.toStringAsFixed(0)} ms vs ${previous.hrv!.toStringAsFixed(0)} ms',
          positive: latestDay.hrv! >= previous.hrv!,
        ),
      if (latestDay.restingHr != null && previous.restingHr != null)
        WellnessScoreDriver(
          label: 'Resting HR',
          impact: ((previous.restingHr! - latestDay.restingHr!) * 2).round(),
          detail:
              '${latestDay.restingHr!.toStringAsFixed(0)} bpm vs ${previous.restingHr!.toStringAsFixed(0)} bpm',
          positive: latestDay.restingHr! <= previous.restingHr!,
        ),
      WellnessScoreDriver(
        label: 'Load',
        impact: ((previous.exerciseMinutes - latestDay.exerciseMinutes) / 8)
            .round(),
        detail:
            '${latestDay.exerciseMinutes.toStringAsFixed(0)} min exercise and ${_formatInt(latestDay.steps)} steps',
        positive: latestDay.exerciseMinutes <= previous.exerciseMinutes,
      ),
      WellnessScoreDriver(
        label: 'Sleep debt',
        impact: -(sleepDebtMinutes / 60).round(),
        detail: sleepDebtMinutes <= 0
            ? 'No sleep debt is showing in the last 7 days.'
            : '${_formatDurationMinutes(sleepDebtMinutes.toDouble())} of debt is still hanging around.',
        positive: sleepDebtMinutes <= 60,
      ),
    ];

    drivers.sort((a, b) => b.impact.abs().compareTo(a.impact.abs()));
    return drivers.take(3).toList();
  }

  List<WellnessAlert> _buildAlerts({
    required WellnessDailySummary? latestDay,
    required List<WellnessDailySummary> daily,
    required int sleepDebtMinutes,
    required int sleepConsistency,
    required double averageReadinessWeek,
    required double averageReadinessPrevWeek,
  }) {
    final alerts = <WellnessAlert>[];
    final lastThree = daily.where(_hasMeaningfulData).toList();
    final recentThree = lastThree.length >= 3
        ? lastThree.sublist(lastThree.length - 3)
        : lastThree;
    final hrvTrendDown =
        recentThree.length == 3 &&
        recentThree.every((day) => day.hrv != null) &&
        recentThree[0].hrv! > recentThree[1].hrv! &&
        recentThree[1].hrv! > recentThree[2].hrv!;

    if (hrvTrendDown) {
      alerts.add(
        const WellnessAlert(
          title: 'HRV has been sliding for 3 readings',
          body:
              'That usually points to cumulative fatigue, stress, poor sleep, or an illness ramping up.',
          severity: WellnessAlertSeverity.high,
        ),
      );
    }
    if (sleepDebtMinutes > 150) {
      alerts.add(
        WellnessAlert(
          title: 'Sleep debt is now meaningful',
          body:
              'About ${_formatDurationMinutes(sleepDebtMinutes.toDouble())} of lost sleep is likely weighing on readiness.',
          severity: WellnessAlertSeverity.high,
        ),
      );
    }
    if (sleepConsistency < 60) {
      alerts.add(
        const WellnessAlert(
          title: 'Your bedtime pattern is noisy',
          body:
              'Regularity is probably the fastest lever available right now for improving tomorrow’s score.',
          severity: WellnessAlertSeverity.caution,
        ),
      );
    }
    if (averageReadinessPrevWeek > 0 &&
        averageReadinessWeek < averageReadinessPrevWeek - 6) {
      alerts.add(
        WellnessAlert(
          title: 'Weekly readiness is drifting down',
          body:
              'The 7-day average is down by ${(averageReadinessPrevWeek - averageReadinessWeek).round()} points versus the previous week.',
          severity: WellnessAlertSeverity.caution,
        ),
      );
    }
    if (latestDay != null &&
        latestDay.exerciseMinutes > 75 &&
        latestDay.readinessScore < 55) {
      alerts.add(
        const WellnessAlert(
          title: 'High load on a low-readiness day',
          body:
              'That combination is often where soreness or delayed recovery starts to accumulate.',
          severity: WellnessAlertSeverity.caution,
        ),
      );
    }

    if (alerts.isEmpty) {
      alerts.add(
        const WellnessAlert(
          title: 'No obvious red flags',
          body:
              'The current recovery picture looks stable enough that the biggest gains are likely from consistency, not firefighting.',
          severity: WellnessAlertSeverity.info,
        ),
      );
    }

    return alerts;
  }

  WellnessWeeklyReview _buildWeeklyReview({
    required List<WellnessDailySummary> currentWeek,
    required int sleepDebtMinutes,
    required int sleepConsistency,
    required double averageStepsWeek,
  }) {
    if (currentWeek.isEmpty) {
      return const WellnessWeeklyReview(
        averageReadiness: 0,
        bestDayLabel: 'Waiting',
        bestDayScore: 0,
        worstDayLabel: 'Waiting',
        worstDayScore: 0,
        limitingFactor: 'No weekly pattern yet',
      );
    }

    final bestDay = currentWeek.reduce(
      (a, b) => a.readinessScore >= b.readinessScore ? a : b,
    );
    final worstDay = currentWeek.reduce(
      (a, b) => a.readinessScore <= b.readinessScore ? a : b,
    );

    final limiter = sleepDebtMinutes > 120
        ? 'Sleep debt is still the main limiter.'
        : sleepConsistency < 68
        ? 'Sleep timing regularity is the main limiter.'
        : averageStepsWeek > 12000
        ? 'Your non-training movement load is unusually high.'
        : 'The week looks mostly limited by normal training load variation.';

    return WellnessWeeklyReview(
      averageReadiness: _averageOrZero(
        currentWeek.map((day) => day.readinessScore.toDouble()),
      ).round(),
      bestDayLabel: DateFormat('EEE').format(bestDay.date),
      bestDayScore: bestDay.readinessScore,
      worstDayLabel: DateFormat('EEE').format(worstDay.date),
      worstDayScore: worstDay.readinessScore,
      limitingFactor: limiter,
    );
  }

  WellnessSleepCoach _buildSleepCoach({
    required List<WellnessDailySummary> currentWeek,
    required int? bedtimeAnchor,
    required int sleepConsistency,
  }) {
    if (bedtimeAnchor == null) {
      return const WellnessSleepCoach(
        title: 'Sleep coach is learning your pattern',
        body:
            'A few more nights are needed before bedtime guidance becomes specific instead of generic.',
        targetBedtime: '--:--',
        regularityGapMinutes: 0,
      );
    }

    final bedtimes = currentWeek
        .map((day) => day.sleepStartMinutes)
        .whereType<int>()
        .toList();
    final gap = bedtimes.length < 2
        ? 0
        : _circularStandardDeviationMinutes(bedtimes).round();
    final title = sleepConsistency >= 75
        ? 'Keep protecting this bedtime rhythm'
        : 'Tighten your sleep timing a bit';
    final body = sleepConsistency >= 75
        ? 'Your recent sleep timing is stable enough that the next gains probably come from preserving the routine.'
        : 'Aim to land within about ${math.max(15, gap)} minutes of your anchor to make recovery more predictable.';

    return WellnessSleepCoach(
      title: title,
      body: body,
      targetBedtime: _formatClockMinutes(bedtimeAnchor),
      regularityGapMinutes: gap,
    );
  }

  WellnessSleepNeed _buildSleepNeed({
    required UserProfile profile,
    required WellnessDailySummary? latestDay,
    required List<WellnessDailySummary> currentWeek,
    required int sleepDebtMinutes,
    required int estimatedStress,
  }) {
    final steps = latestDay?.steps ?? 0;
    final double exerciseMinutes = latestDay?.exerciseMinutes ?? 0.0;
    final double stepContribution = (steps / 1000.0).clamp(0.0, 25.0) * 8.0;
    final double totalLoad =
        (exerciseMinutes * 0.70 * 10.0 * math.exp(0.70 * 0.6)) +
        stepContribution;

    double strainScore = 0.0;
    if (totalLoad > 0) {
      strainScore = 21.0 * (1.0 - math.exp(-0.0055 * totalLoad));
    }
    strainScore = double.parse(strainScore.toStringAsFixed(1));

    final strainBreakdown = DailyStrainBreakdown(
      score: strainScore,
      cardiovascularLoad: totalLoad,
      muscularLoad: 0,
      stepContribution: stepContribution,
      intensityLabel: '',
      color: Colors.transparent,
      summary: '',
    );

    final breakdown = BiometricsAnalyzerService.instance
        .calculateDynamicSleepNeed(
          profile: profile,
          strain: strainBreakdown,
          sleepDebtMinutes: sleepDebtMinutes,
          estimatedStress: estimatedStress,
        );

    return WellnessSleepNeed(
      recommendedMinutes: breakdown.recommendedMinutes,
      baselineMinutes: breakdown.baselineMinutes,
      strainAdjustmentMinutes: breakdown.strainAdjustmentMinutes,
      debtAdjustmentMinutes: breakdown.debtAdjustmentMinutes,
      label: breakdown.label,
      summary: breakdown.summary,
    );
  }

  WellnessStrainTarget _buildStrainTarget({
    required int readinessScore,
    required int estimatedStress,
    required WellnessDailySummary? latestDay,
  }) {
    final readinessBase = readinessScore >= 85
        ? 15.5
        : readinessScore >= 75
        ? 13.5
        : readinessScore >= 65
        ? 11.5
        : readinessScore >= 55
        ? 9.5
        : 7.0;
    final stressPenalty = ((estimatedStress - 35).clamp(0, 35)) / 10;
    final loadPenalty = latestDay == null
        ? 0.0
        : ((latestDay.exerciseMinutes / 45) + (latestDay.steps / 9000)).clamp(
            0,
            2.5,
          );
    final computedTarget = (readinessBase - stressPenalty - (loadPenalty * 0.5))
        .clamp(4.5, 17.5);
    final minimum = math.max(3.0, computedTarget - 3.0);
    final optimalLow = math.max(minimum, computedTarget - 1.5);
    final optimalHigh = math.min(18.0, computedTarget + 1.5);
    final cap = math.min(19.0, computedTarget + 3.5);

    final label = readinessScore >= 75
        ? 'Build'
        : readinessScore >= 60
        ? 'Maintain'
        : 'Protect';
    final summary = readinessScore >= 75
        ? 'Recovery looks good enough to accumulate more purposeful strain today, but still keep it controlled.'
        : readinessScore >= 60
        ? 'Aim for useful work without trying to squeeze every last drop out of the day.'
        : 'The best target today is enough movement to stay engaged without digging a deeper recovery hole.';

    return WellnessStrainTarget(
      target: double.parse(computedTarget.toStringAsFixed(1)),
      minimum: double.parse(minimum.toStringAsFixed(1)),
      optimalLow: double.parse(optimalLow.toStringAsFixed(1)),
      optimalHigh: double.parse(optimalHigh.toStringAsFixed(1)),
      cap: double.parse(cap.toStringAsFixed(1)),
      label: label,
      summary: summary,
    );
  }

  String _morningBrief({
    required int readinessScore,
    required int sleepDebtMinutes,
    required int estimatedStress,
    required WellnessDailySummary? latestDay,
  }) {
    if (latestDay == null) {
      return 'The dashboard is still waiting for enough synced data to give a useful morning brief.';
    }
    if (readinessScore >= 80) {
      return 'You look ready for a strong day. Recovery is cooperating and the system appears open for quality work.';
    }
    if (readinessScore >= 65) {
      return sleepDebtMinutes > 90
          ? 'You look usable today, but the lingering sleep debt suggests keeping the work high-quality rather than high-volume.'
          : 'This looks like a solid working day with only a few small caveats in the background.';
    }
    if (readinessScore >= 50) {
      return estimatedStress > 55
          ? 'You can still get something done today, but the stress profile says to keep the session honest and lighter.'
          : 'The day is workable, though it looks better for controlled effort than for a full-send session.';
    }
    return 'Recovery is asking for a lighter touch today. The best move is probably to protect tomorrow rather than spend too much today.';
  }

  WellnessSnapshot disconnectedSnapshot({
    required String title,
    required String summary,
  }) {
    return WellnessSnapshot(
      readinessTitle: title,
      readinessScore: 0,
      recoverySummary: summary,
      morningBrief:
          'Connect Apple Health or Health Connect first, then this cockpit can tell you what kind of day you are having.',
      refreshedAt: DateTime.now(),
      metrics: const <WellnessMetric>[
        WellnessMetric(
          label: 'Sleep score',
          value: 'Connect source',
          unit: '',
          status: 'Waiting',
          context: 'Apple Health or Health Connect permission is required.',
          progress: 0,
          trend: WellnessTrend.steady,
        ),
        WellnessMetric(
          label: 'Sleep consistency',
          value: '0',
          unit: '/100',
          status: 'Waiting',
          context: 'This builds after a few synced nights.',
          progress: 0,
          trend: WellnessTrend.steady,
        ),
        WellnessMetric(
          label: 'VST / HRV status',
          value: 'No baseline',
          unit: '',
          status: 'Waiting',
          context:
              'Overnight HRV samples start filling this after sync is enabled.',
          progress: 0,
          trend: WellnessTrend.steady,
        ),
        WellnessMetric(
          label: 'Steps today',
          value: '0',
          unit: '',
          status: 'Waiting',
          context:
              'Daily steps appear after the platform health source is connected.',
          progress: 0,
          trend: WellnessTrend.steady,
        ),
      ],
      insights: const <WellnessInsight>[
        WellnessInsight(
          title: 'First step',
          body:
              'Connect the platform health source first. That unlocks Apple Watch, Apple Health, and most Android aggregation flows immediately.',
        ),
        WellnessInsight(
          title: 'What this dashboard can do',
          body:
              'Once connected, the app turns the health-store data into readiness, sleep debt, sleep consistency, load balance, and long-form recovery trends.',
        ),
      ],
      highlights: const <WellnessHighlight>[
        WellnessHighlight(
          label: '7d readiness',
          value: 'Waiting',
          detail: 'Needs several synced days first',
        ),
        WellnessHighlight(
          label: 'Bedtime anchor',
          value: 'Waiting',
          detail: 'Built from your recent sleep start times',
        ),
      ],
      breakdown: const <WellnessScoreBreakdown>[
        WellnessScoreBreakdown(
          label: 'Sleep quantity',
          score: 0,
          detail: 'Waiting for your first synced night',
        ),
        WellnessScoreBreakdown(
          label: 'Autonomic recovery',
          score: 0,
          detail: 'Needs HRV and resting HR data',
        ),
      ],
      dailySummaries: const <WellnessDailySummary>[],
      actionPlan: const WellnessActionPlan(
        label: 'Setup',
        title: 'Connect your health source first',
        body:
            'Once the permissions are granted, the app can start building sleep, readiness, and recovery guidance.',
        trainingContext: 'No training guidance is available until data arrive.',
      ),
      confidence: const WellnessConfidence(
        score: 0,
        label: 'No data',
        summary: 'The dashboard is still waiting for its first usable samples.',
        missingSignals: <String>['Sleep', 'HRV', 'Resting HR', 'Steps'],
      ),
      alerts: const <WellnessAlert>[
        WellnessAlert(
          title: 'Connection required',
          body:
              'Grant Apple Health or Health Connect access before the recovery engine can produce alerts.',
          severity: WellnessAlertSeverity.info,
        ),
      ],
      scoreDrivers: const <WellnessScoreDriver>[
        WellnessScoreDriver(
          label: 'No comparison yet',
          impact: 0,
          detail:
              'The app needs at least two synced days to explain score movement.',
          positive: false,
        ),
      ],
      weeklyReview: const WellnessWeeklyReview(
        averageReadiness: 0,
        bestDayLabel: 'Waiting',
        bestDayScore: 0,
        worstDayLabel: 'Waiting',
        worstDayScore: 0,
        limitingFactor: 'No weekly review yet',
      ),
      sleepCoach: const WellnessSleepCoach(
        title: 'Sleep coach is waiting',
        body:
            'A few synced nights are needed before bedtime coaching becomes useful.',
        targetBedtime: '--:--',
        regularityGapMinutes: 0,
      ),
      sleepNeed: const WellnessSleepNeed(
        recommendedMinutes: 480,
        baselineMinutes: 480,
        strainAdjustmentMinutes: 0,
        debtAdjustmentMinutes: 0,
        label: 'Waiting',
        summary:
            'Sleep need will become personalized once recent sleep and load data are available.',
      ),
      strainTarget: const WellnessStrainTarget(
        target: 8,
        minimum: 4,
        optimalLow: 6,
        optimalHigh: 10,
        cap: 12,
        label: 'Waiting',
        summary:
            'Strain guidance will appear after recovery data starts syncing.',
      ),
      isLive: false,
      recoveryDebt: 0.0,
    );
  }
}

class _SleepSession {
  const _SleepSession({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);
}
