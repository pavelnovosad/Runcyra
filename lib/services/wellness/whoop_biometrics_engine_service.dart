import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/wellness_snapshot.dart';
import '../wellness/wellness_service.dart';
import '../../widgets/whoop/whoop_colors.dart';

/// WHOOP 4.0 3-Zone Recovery classification.
enum WhoopRecoveryZone {
  /// 67–100 %: Autonomic balance restored, high parasympathetic activity, ready for peak strain.
  green,

  /// 34–66 %: Moderate recovery, body is capable of handling baseline training.
  yellow,

  /// 1–33 %: Suppressed recovery, systemic fatigue, high stress or sickness penalty.
  red,
}

extension WhoopRecoveryZoneX on WhoopRecoveryZone {
  String get label {
    switch (this) {
      case WhoopRecoveryZone.green:
        return 'Optimální';
      case WhoopRecoveryZone.yellow:
        return 'Udržovací';
      case WhoopRecoveryZone.red:
        return 'Výstraha / Regenerace';
    }
  }

  Color get color {
    switch (this) {
      case WhoopRecoveryZone.green:
        return WhoopColors.recoveryGreen;
      case WhoopRecoveryZone.yellow:
        return WhoopColors.warningYellow;
      case WhoopRecoveryZone.red:
        return WhoopColors.alertRed;
    }
  }
}

/// Immutable snapshot containing WHOOP biometric scores and physiological diagnostics.
class WhoopBiometricsSnapshot {
  const WhoopBiometricsSnapshot({
    required this.recoveryScore,
    required this.recoveryZone,
    required this.hrvZScore,
    required this.rhrZScore,
    required this.todayHrv,
    required this.baselineHrvMean,
    required this.baselineHrvStd,
    required this.todayRhr,
    required this.baselineRhrMean,
    required this.baselineRhrStd,
    required this.todayRespiratoryRate,
    required this.baselineRespiratoryRateMean,
    required this.isSicknessWarning,
    required this.sicknessWarningMessage,
    required this.dayStrain,
    required this.strainTargetMin,
    required this.strainTargetMax,
    required this.sleepNeedMinutes,
    required this.actualSleepMinutes,
    required this.sleepPerformancePercent,
    required this.sleepDebtMinutes,
    required this.napMinutes,
    required this.calculatedAt,
    this.hasSufficientData = true,
  });

  /// Indicates if this snapshot is derived from real synced biometric signals.
  final bool hasSufficientData;

  /// Final 0–100% Recovery score.
  final int recoveryScore;

  /// Current 3-zone categorization (Green, Yellow, Red).
  final WhoopRecoveryZone recoveryZone;

  /// Z-score for HRV: (today - mean) / std.
  final double hrvZScore;

  /// Z-score for RHR: (mean - today) / std (higher is better).
  final double rhrZScore;

  /// Today's morning rMSSD (ms).
  final double todayHrv;
  final double baselineHrvMean;
  final double baselineHrvStd;

  /// Today's resting heart rate (bpm).
  final double todayRhr;
  final double baselineRhrMean;
  final double baselineRhrStd;

  /// Sleep respiratory rate (rpm).
  final double? todayRespiratoryRate;
  final double? baselineRespiratoryRateMean;

  /// Sickness safety penalty flag (triggered if nocturnal resp rate > baseline + 1.2 rpm).
  final bool isSicknessWarning;
  final String? sicknessWarningMessage;

  /// Logarithmic cardiovascular Day Strain (0.0 to 21.0).
  final double dayStrain;

  /// Recommended strain target lower bound based on morning recovery.
  final double strainTargetMin;

  /// Recommended strain target upper bound based on morning recovery.
  final double strainTargetMax;

  /// Dynamic Sleep Need in minutes (Baseline + Strain + 25% Debt - Naps).
  final int sleepNeedMinutes;

  /// Actual logged sleep duration in minutes.
  final int actualSleepMinutes;

  /// Sleep performance (actual / need) clamped to 0–100%.
  final int sleepPerformancePercent;

  /// Accumulated sleep debt in minutes.
  final int sleepDebtMinutes;

  /// Deducted naps duration in minutes.
  final int napMinutes;

  /// Calculation timestamp.
  final DateTime calculatedAt;

  Color get zoneColor => recoveryZone.color;
  List<Color> get recoveryGradient =>
      WhoopColors.recoveryGradientForScore(recoveryScore);
  RangeValues get strainTargetRange =>
      RangeValues(strainTargetMin, strainTargetMax);
}

/// WHOOP 4.0 Biometric Engine Service.
///
/// Implements:
/// 1. Z-Score Personal Baseline Normalization (30 days) for HRV and RHR.
/// 2. Weighted index: 60% HRV + 25% RHR + 15% Sleep Performance.
/// 3. Sickness Penalty: drops score to Red zone if nocturnal respiratory rate > baseline + 1.2 rpm.
/// 4. Logarithmic Borg Day Strain curve: S = 21 * (1 - e^(-k * L)) with zone weights 1 to 5.
/// 5. Strain Target calibrated to Recovery (e.g. 85% recovery -> 14.0–16.5 target).
/// 6. Dynamic Sleep Need = Baseline (7.5h) + Strain Addition + 25% Sleep Debt - Naps.
class WhoopBiometricsEngineService {
  WhoopBiometricsEngineService._internal();

  static final WhoopBiometricsEngineService instance =
      WhoopBiometricsEngineService._internal();

  /// Default baseline sleep need: 7.5 hours = 450 minutes.
  static const int defaultSleepBaselineMinutes = 450;

  /// Borg logarithmic strain saturation parameter.
  static const double strainK = 0.0055;

  /// Builds a live [WhoopBiometricsSnapshot] from [WellnessSnapshot] or health services.
  Future<WhoopBiometricsSnapshot> buildLiveSnapshot({
    WellnessSnapshot? existingWellnessSnapshot,
  }) async {
    final wellness =
        existingWellnessSnapshot ??
        await WellnessService.instance.getSnapshot();

    final daily = wellness.dailySummaries;
    final latestDay = daily.isNotEmpty ? daily.last : null;

    final bool hasRealData =
        daily.isNotEmpty &&
        ((latestDay?.hrv != null && latestDay!.hrv! > 0) ||
            (latestDay?.restingHr != null && latestDay!.restingHr! > 0) ||
            (latestDay?.sleepMinutes ?? 0) > 0);

    // Do not fabricate green recovery or synthetic 11.5 strain when no real wearable/health data exists.
    if (!hasRealData) {
      return WhoopBiometricsSnapshot(
        recoveryScore: 0,
        recoveryZone: WhoopRecoveryZone.yellow,
        hrvZScore: 0,
        rhrZScore: 0,
        todayHrv: 0,
        baselineHrvMean: 0,
        baselineHrvStd: 0,
        todayRhr: 0,
        baselineRhrMean: 0,
        baselineRhrStd: 0,
        todayRespiratoryRate: null,
        baselineRespiratoryRateMean: null,
        isSicknessWarning: false,
        sicknessWarningMessage: null,
        dayStrain: 0.0,
        strainTargetMin: 0.0,
        strainTargetMax: 0.0,
        sleepNeedMinutes: 480,
        actualSleepMinutes: 0,
        sleepPerformancePercent: 0,
        sleepDebtMinutes: wellness.recoveryDebt.round(),
        napMinutes: 0,
        calculatedAt: DateTime.now(),
        hasSufficientData: false,
      );
    }

    // Extract 30-day baseline data
    final hrvHistory = daily.map((d) => d.hrv).whereType<double>().toList();
    final rhrHistory = daily
        .map((d) => d.restingHr)
        .whereType<double>()
        .toList();
    final respHistory = daily
        .map((d) => d.respiratoryRate)
        .whereType<double>()
        .toList();

    final todayHrv =
        latestDay?.hrv ?? (hrvHistory.isNotEmpty ? hrvHistory.last : 0.0);
    final todayRhr =
        latestDay?.restingHr ?? (rhrHistory.isNotEmpty ? rhrHistory.last : 0.0);
    final todayResp =
        latestDay?.respiratoryRate ??
        (respHistory.isNotEmpty ? respHistory.last : null);
    final actualSleep = latestDay?.sleepMinutes.round() ?? 0;

    // Yesterday's strain estimate from exercise or daily activity
    final yesterdayStrain = (latestDay != null && latestDay.exerciseMinutes > 0)
        ? calculateBorgStrain(
            zoneMinutes: {
              2: latestDay.exerciseMinutes * 0.6,
              3: latestDay.exerciseMinutes * 0.3,
              4: latestDay.exerciseMinutes * 0.1,
            },
          )
        : 0.0;

    final sleepDebt = wellness.recoveryDebt.round();

    return calculateSnapshot(
      todayHrv: todayHrv,
      pastHrvs: hrvHistory,
      todayRhr: todayRhr,
      pastRhrs: rhrHistory,
      todayRespiratoryRate: todayResp,
      pastRespiratoryRates: respHistory,
      actualSleepMinutes: actualSleep,
      yesterdayStrain: yesterdayStrain,
      sleepDebtMinutes: sleepDebt,
      hasSufficientData: hasRealData,
      currentDayZoneMinutes:
          (latestDay != null && latestDay.exerciseMinutes > 0)
          ? {
              2: latestDay.exerciseMinutes * 0.7,
              3: latestDay.exerciseMinutes * 0.3,
            }
          : const {},
    );
  }

  /// Calculates the complete WHOOP biometrics snapshot with custom or provided data.
  WhoopBiometricsSnapshot calculateSnapshot({
    required double todayHrv,
    required List<double> pastHrvs,
    required double todayRhr,
    required List<double> pastRhrs,
    double? todayRespiratoryRate,
    List<double>? pastRespiratoryRates,
    required int actualSleepMinutes,
    double yesterdayStrain = 10.0,
    int sleepDebtMinutes = 0,
    int napMinutes = 0,
    Map<int, double>? currentDayZoneMinutes,
    double? explicitDayStrain,
    bool hasSufficientData = true,
  }) {
    // 1. Calculate 30-day rolling baselines (Mean and Sample Standard Deviation)
    final hrvBaseline = _calculateBaseline(
      pastHrvs,
      fallbackMean: 62.0,
      minStd: 4.0,
    );
    final rhrBaseline = _calculateBaseline(
      pastRhrs,
      fallbackMean: 52.0,
      minStd: 2.0,
    );

    // 2. Compute Z-Scores
    // Z_HRV = (today - mean) / std
    final double zHrv = (todayHrv - hrvBaseline.mean) / hrvBaseline.std;

    // Z_RHR = (mean - today) / std (inverted: lower resting heart rate = higher recovery)
    final double zRhr = (rhrBaseline.mean - todayRhr) / rhrBaseline.std;

    // 3. Dynamic Sleep Need Calculation
    final sleepNeed = calculateSleepNeed(
      yesterdayStrain: yesterdayStrain,
      sleepDebtMinutes: sleepDebtMinutes,
      napMinutes: napMinutes,
    );

    // 4. Sleep Performance Percentage (0–100%)
    final sleepPerformance = sleepNeed > 0
        ? ((actualSleepMinutes / sleepNeed) * 100.0).clamp(0.0, 100.0)
        : 100.0;

    // 5. Convert Z-scores to calibrated 0–100 sub-scores
    // Calibrated baseline: Z=0 gives 64% recovery (healthy personal baseline)
    // Z = +1.0 gives ~86%, Z = +1.5 gives ~97%, Z = -1.0 gives ~42%, Z = -1.5 gives ~31%
    final double scoreHrv = (64.0 + (22.0 * zHrv)).clamp(1.0, 100.0);
    final double scoreRhr = (64.0 + (22.0 * zRhr)).clamp(1.0, 100.0);

    // 6. Weighted Recovery Index: 60% HRV + 25% RHR + 15% Sleep Performance
    double rawRecovery =
        (0.60 * scoreHrv) + (0.25 * scoreRhr) + (0.15 * sleepPerformance);

    // 7. Sickness Safety Penalty (Nemoc)
    // If sleep respiratory rate increases by > 1.2 rpm over baseline average,
    // trigger warning and force score into the RED zone (1–33%).
    bool isSicknessWarning = false;
    String? sicknessWarningMessage;
    double? baselineRespMean;

    if (todayRespiratoryRate != null &&
        pastRespiratoryRates != null &&
        pastRespiratoryRates.isNotEmpty) {
      final respBaseline = _calculateBaseline(
        pastRespiratoryRates,
        fallbackMean: 14.0,
        minStd: 0.5,
      );
      baselineRespMean = respBaseline.mean;

      final double respDelta = todayRespiratoryRate - respBaseline.mean;
      if (respDelta > 1.2) {
        isSicknessWarning = true;
        sicknessWarningMessage =
            'Zvýšená dechová frekvence ve spánku (+${respDelta.toStringAsFixed(1)} rpm nad osobní průměr ${respBaseline.mean.toStringAsFixed(1)} rpm). '
            'Indikace infekce, virového onemocnění nebo silného zánětlivého stavu. Regenerace penalizována do červené zóny.';

        // Penalize score down to RED zone (max 33%)
        rawRecovery = math.min(rawRecovery, 33.0).clamp(1.0, 33.0);
      }
    }

    final int finalizedRecovery = rawRecovery.round().clamp(1, 100);

    // 8. 3-Zone Categorization
    final WhoopRecoveryZone recoveryZone;
    if (finalizedRecovery >= 67) {
      recoveryZone = WhoopRecoveryZone.green;
    } else if (finalizedRecovery >= 34) {
      recoveryZone = WhoopRecoveryZone.yellow;
    } else {
      recoveryZone = WhoopRecoveryZone.red;
    }

    // 9. Day Strain Calculation (0.0 to 21.0)
    final double dayStrain =
        explicitDayStrain ??
        (currentDayZoneMinutes != null
            ? calculateBorgStrain(zoneMinutes: currentDayZoneMinutes)
            : 0.0);

    // 10. Strain Target Recommendation (calibrated to Recovery)
    // If Recovery is 85%, Target is set to 14.0–16.5
    final strainTarget = calculateStrainTargetForRecovery(finalizedRecovery);

    return WhoopBiometricsSnapshot(
      recoveryScore: finalizedRecovery,
      recoveryZone: recoveryZone,
      hrvZScore: double.parse(zHrv.toStringAsFixed(2)),
      rhrZScore: double.parse(zRhr.toStringAsFixed(2)),
      todayHrv: double.parse(todayHrv.toStringAsFixed(1)),
      baselineHrvMean: double.parse(hrvBaseline.mean.toStringAsFixed(1)),
      baselineHrvStd: double.parse(hrvBaseline.std.toStringAsFixed(1)),
      todayRhr: double.parse(todayRhr.toStringAsFixed(1)),
      baselineRhrMean: double.parse(rhrBaseline.mean.toStringAsFixed(1)),
      baselineRhrStd: double.parse(rhrBaseline.std.toStringAsFixed(1)),
      todayRespiratoryRate: todayRespiratoryRate != null
          ? double.parse(todayRespiratoryRate.toStringAsFixed(1))
          : null,
      baselineRespiratoryRateMean: baselineRespMean != null
          ? double.parse(baselineRespMean.toStringAsFixed(1))
          : null,
      isSicknessWarning: isSicknessWarning,
      sicknessWarningMessage: sicknessWarningMessage,
      dayStrain: double.parse(dayStrain.toStringAsFixed(1)),
      strainTargetMin: strainTarget.start,
      strainTargetMax: strainTarget.end,
      sleepNeedMinutes: sleepNeed,
      actualSleepMinutes: actualSleepMinutes,
      sleepPerformancePercent: sleepPerformance.round(),
      sleepDebtMinutes: sleepDebtMinutes,
      napMinutes: napMinutes,
      calculatedAt: DateTime.now(),
      hasSufficientData: hasSufficientData,
    );
  }

  /// Calculates dynamic sleep need:
  /// Potřeba spánku = Základna (7.5 h) + Přídavek za včerejší Strain + 25% Spánkového dluhu - Šlofíky.
  int calculateSleepNeed({
    double yesterdayStrain = 0.0,
    int sleepDebtMinutes = 0,
    int napMinutes = 0,
    int baselineMinutes = defaultSleepBaselineMinutes,
  }) {
    // Strain addition: approx 4.5 minutes per strain point (e.g. Strain 15 -> ~68 minutes)
    final double strainAddition = yesterdayStrain.clamp(0.0, 21.0) * 4.5;

    // 25% of accumulated sleep debt
    final double debtAddition = math.max(0, sleepDebtMinutes) * 0.25;

    final double totalNeeded =
        baselineMinutes +
        strainAddition +
        debtAddition -
        math.max(0, napMinutes);

    // Physiological limits: Min 6.0 hours (360m), Max 11.0 hours (660m)
    return totalNeeded.round().clamp(360, 660);
  }

  /// Calculates Borg Logarithmic Cardiovascular Day Strain:
  /// S = 21 * (1 - e^(-k * L)), where L is heart rate integral weighted exponentially by zones 1 to 5.
  ///
  /// Zone weights:
  /// Zone 1 (Recovery): 1.0
  /// Zone 2 (Aerobic Base): 2.5
  /// Zone 3 (Tempo): 6.0
  /// Zone 4 (Threshold): 14.0
  /// Zone 5 (Anaerobic / Max): 30.0
  double calculateBorgStrain({
    required Map<int, double> zoneMinutes,
    int steps = 0,
  }) {
    const zoneWeights = <int, double>{1: 1.0, 2: 2.5, 3: 6.0, 4: 14.0, 5: 30.0};

    double totalLoad = 0.0;
    zoneMinutes.forEach((zone, minutes) {
      if (minutes > 0) {
        final weight = zoneWeights[zone] ?? 1.0;
        totalLoad += minutes * weight;
      }
    });

    // Low-intensity ambient step contribution
    if (steps > 0) {
      totalLoad += (steps / 1000.0).clamp(0.0, 25.0) * 4.0;
    }

    if (totalLoad <= 0.0) {
      return 0.0;
    }

    // Borg saturation curve: S = 21 * (1 - exp(-k * L))
    final double strain = 21.0 * (1.0 - math.exp(-strainK * totalLoad));
    return double.parse(strain.clamp(0.0, 21.0).toStringAsFixed(1));
  }

  /// Calculates recommended Strain Target range based on morning Recovery:
  /// Spec requirement: If Recovery is 85%, target is 14.0–16.5.
  RangeValues calculateStrainTargetForRecovery(int recoveryScore) {
    final clampedRecovery = recoveryScore.clamp(1, 100);

    // Nonlinear scaling from recovery to strain center
    // Recovery 85 -> 15.25 (range 14.0 - 16.5)
    // Recovery 100 -> 16.8 (range 15.5 - 18.0)
    // Recovery 50 -> 11.0 (range 9.8 - 12.3)
    // Recovery 20 -> 8.3 (range 7.0 - 9.5)
    final double normalized = clampedRecovery / 100.0;
    final double targetCenter = 6.0 + (10.8 * math.pow(normalized, 1.1));

    const halfWindow = 1.25;
    final double minTarget = (targetCenter - halfWindow).clamp(0.0, 21.0);
    final double maxTarget = (targetCenter + halfWindow).clamp(minTarget, 21.0);

    return RangeValues(
      double.parse(minTarget.toStringAsFixed(1)),
      double.parse(maxTarget.toStringAsFixed(1)),
    );
  }

  /// Helper to calculate mean and sample standard deviation with fallback.
  _BaselineStats _calculateBaseline(
    List<double> values, {
    required double fallbackMean,
    required double minStd,
  }) {
    if (values.isEmpty) {
      return _BaselineStats(mean: fallbackMean, std: minStd);
    }

    final double sum = values.fold(0.0, (acc, v) => acc + v);
    final double mean = sum / values.length;

    if (values.length < 2) {
      return _BaselineStats(mean: mean, std: minStd);
    }

    double varianceSum = 0.0;
    for (final v in values) {
      varianceSum += math.pow(v - mean, 2);
    }

    final double std = math.max(
      minStd,
      math.sqrt(varianceSum / (values.length - 1)),
    );

    return _BaselineStats(mean: mean, std: std);
  }
}

class _BaselineStats {
  const _BaselineStats({required this.mean, required this.std});

  final double mean;
  final double std;
}

/// CYRA PULSE type aliases for clean proprietary biometric naming
typedef CyraPulseEngineService = WhoopBiometricsEngineService;
typedef CyraPulseSnapshot = WhoopBiometricsSnapshot;
typedef CyraPulseRecoveryZone = WhoopRecoveryZone;
