import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/biometrics_models.dart';
import '../../models/user_profile.dart';

class BiometricsAnalyzerService {
  BiometricsAnalyzerService._();
  static final BiometricsAnalyzerService instance =
      BiometricsAnalyzerService._();

  /// Calculates the rolling autonomic balance band for HRV (RMSSD/SDNN).
  HrvBaselineBand calculateHrvBaselineBand(List<double> pastHrvs) {
    if (pastHrvs.isEmpty) {
      return const HrvBaselineBand(
        average: 0.0,
        standardDeviation: 0.0,
        optimalMin: 0.0,
        optimalMax: 0.0,
        sampleCount: 0,
      );
    }

    final double sum = pastHrvs.fold(0.0, (acc, val) => acc + val);
    final double average = sum / pastHrvs.length;

    double varianceSum = 0.0;
    for (final val in pastHrvs) {
      varianceSum += math.pow(val - average, 2);
    }

    // Calculate sample standard deviation
    double sd = 8.0; // Standard fallback deviation
    if (pastHrvs.length > 1) {
      sd = math.sqrt(varianceSum / (pastHrvs.length - 1));
    }

    // Enforce a minimum standard deviation (5ms) to prevent extremely narrow bands
    sd = math.max(5.0, sd);

    // Baseline range guidelines: WHOOP uses slightly tighter bottom band and wider top band
    final double optimalMin = average - 0.75 * sd;
    final double optimalMax = average + 1.25 * sd;

    return HrvBaselineBand(
      average: double.parse(average.toStringAsFixed(1)),
      standardDeviation: double.parse(sd.toStringAsFixed(1)),
      optimalMin: double.parse(optimalMin.toStringAsFixed(1)),
      optimalMax: double.parse(optimalMax.toStringAsFixed(1)),
      sampleCount: pastHrvs.length,
    );
  }

  /// Evaluates today's HRV value against the computed rolling baseline band.
  HrvBiometricStatus evaluateHrvStatus(double todayHrv, HrvBaselineBand band) {
    if (band.sampleCount < 4) {
      return HrvBiometricStatus(
        todayValue: todayHrv,
        status: HrvStatus.learning,
        label: 'Kalibrace (Learning)',
        color: const Color(0xFF94A3B8), // Slate
        recommendation:
            'Probíhá kalibrace biometrického profilu. K přesnému určení autonomního napětí potřebujeme alespoň 4 ranní měření.',
      );
    }

    if (todayHrv < band.optimalMin) {
      return HrvBiometricStatus(
        todayValue: todayHrv,
        status: HrvStatus.suppressed,
        label: 'Potlačená (Sympatikus)',
        color: const Color(0xFFEF4444), // Rose
        recommendation:
            'Tvůj nervový systém je přetížen (dominance sympatiku). Zvýšená zánětlivost a únava. Dnes doporučujeme pouze regenerační klus nebo kompenzační cvičení.',
      );
    }

    if (todayHrv > band.optimalMax) {
      return HrvBiometricStatus(
        todayValue: todayHrv,
        status: HrvStatus.saturated,
        label: 'Přesycená (Parasympatikus)',
        color: const Color(0xFFF59E0B), // Amber
        recommendation:
            'Extrémně vysoké HRV může značit parasympatickou saturaci nebo systémový šok (např. začátek nemoci). Dnes trénuj opatrně a nepřekračuj zónu 2.',
      );
    }

    return HrvBiometricStatus(
      todayValue: todayHrv,
      status: HrvStatus.optimal,
      label: 'Optimální (Rovnováha)',
      color: const Color(0xFF10B981), // Emerald
      recommendation:
          'Autonomní nervový systém je v dokonalé rovnováze. Tělo je plně připravené absorbovat náročné anaerobní nebo silové stimuly.',
    );
  }

  /// Calculates the dynamic sleep need adjusted for cumulative strain, sleep debt, and stress levels.
  SleepNeedBreakdown calculateDynamicSleepNeed({
    required UserProfile profile,
    required DailyStrainBreakdown strain,
    required int sleepDebtMinutes,
    required int estimatedStress,
  }) {
    // 1. Calculate baseline sleep need (typically 8 hours, adjusted per user profile if set)
    final int baselineMinutes = 480; // 8 hours baseline

    // 2. Strain-based cardiovascular adjustment: Up to 120 minutes for a strain of 21.0
    // Formula: strain^1.6 * 1.05 minutes
    final int strainAdjustment = (math.pow(strain.score, 1.6) * 1.05)
        .round()
        .clamp(0, 120);

    // 3. Sleep Debt paydown adjustment: Pay down 40% of the accumulated debt tonight
    final int debtAdjustment = (sleepDebtMinutes * 0.40).round().clamp(0, 150);

    // 4. Cognitive Stress adjustment: Elevate sleep target if stress load is high
    final int stressAdjustment = math.max(0, estimatedStress - 35) * 1;

    final int recommended =
        baselineMinutes + strainAdjustment + debtAdjustment + stressAdjustment;

    // Apply strict guidelines limits (Min 6.5 hours, Max 11.5 hours)
    final int finalizedMinutes = recommended.clamp(390, 690);

    String label;
    if (finalizedMinutes >= 570) {
      label = 'Vysoká potřeba spánku';
    } else if (finalizedMinutes >= 510) {
      label = 'Zvýšená potřeba spánku';
    } else {
      label = 'Normální potřeba spánku';
    }

    final double recommendedHours = finalizedMinutes / 60.0;
    final String summary =
        'Doporučený spánek pro dnešní noc je ${recommendedHours.toStringAsFixed(1)} hodin. '
        'Navýšení o ${strainAdjustment + debtAdjustment + stressAdjustment} minut zohledňuje dnešní kardiovaskulární zátěž (${strain.score}/21) a nahromaděný spánkový deficit.';

    return SleepNeedBreakdown(
      recommendedMinutes: finalizedMinutes,
      baselineMinutes: baselineMinutes,
      strainAdjustmentMinutes: strainAdjustment,
      debtAdjustmentMinutes: debtAdjustment,
      stressAdjustmentMinutes: stressAdjustment,
      label: label,
      summary: summary,
    );
  }
}
