import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/biometrics_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';

class BiometricsAnalyzerService {
  BiometricsAnalyzerService._();
  static final BiometricsAnalyzerService instance =
      BiometricsAnalyzerService._();

  /// Calculates the daily strain score (0.0 to 21.0) based on training sessions and step counts.
  /// Uses an exponential saturation model: Strain = 21 * (1 - e^(-0.0055 * totalLoad))
  DailyStrainBreakdown calculateDailyStrain({
    required List<TrainingSession> sessions,
    required int steps,
    required UserZoneConfig zoneConfig,
  }) {
    double cardioLoad = 0.0;
    double muscularLoad = 0.0;

    final double maxHeartRate = zoneConfig.maxHeartRate > 0
        ? zoneConfig.maxHeartRate.toDouble()
        : 190.0;
    final double restingHeartRate = zoneConfig.maxHeartRate > 0
        ? (zoneConfig.maxHeartRate * 0.32).roundToDouble()
        : 60.0;

    for (final session in sessions) {
      final double durationMinutes = session.duration.inSeconds / 60.0;
      if (durationMinutes <= 0) continue;

      // Estimate intensity factor (0.5 to 1.25)
      double intensity = 0.60;
      if (session.averageHeartRate != null && maxHeartRate > restingHeartRate) {
        intensity =
            (session.averageHeartRate! - restingHeartRate) /
            (maxHeartRate - restingHeartRate);
        intensity = intensity.clamp(0.4, 1.25);
      } else {
        // Fallback using pace zones or speed
        intensity = (0.55 + session.paceZone * 0.1).clamp(0.4, 1.25);
      }

      // TRIMP (Training Impulse) styled exponential cardio stimulus
      final double sessionCardio =
          durationMinutes * intensity * 10.0 * math.exp(intensity * 0.6);
      cardioLoad += sessionCardio;

      // Muscular strain contribution (strength training, hurdles, intervals have high muscular load)
      double sessionMuscular = 0.0;
      final isGym =
          session.activityType == ActivityType.strengthTraining ||
          session.activityType == ActivityType.workout ||
          session.notes?.toLowerCase().contains('gym') == true;
      final isIntervals =
          session.trainingTag?.toLowerCase().contains('interval') == true ||
          session.trainingTag?.toLowerCase().contains('sprint') == true;

      if (isGym) {
        sessionMuscular =
            durationMinutes *
            7.5; // Gym workouts spend substantial muscular load
      } else if (isIntervals) {
        sessionMuscular =
            durationMinutes * 4.5 * intensity; // High velocity running load
      } else {
        sessionMuscular =
            durationMinutes * 1.5 * intensity; // Low level mechanical loading
      }
      muscularLoad += sessionMuscular;
    }

    // Step-based low-intensity movement load contribution
    final double stepContribution = (steps / 1000.0).clamp(0.0, 25.0) * 8.0;

    final double totalLoad = cardioLoad + muscularLoad + stepContribution;

    // Exponential saturation curve
    double strainScore = 0.0;
    if (totalLoad > 0) {
      strainScore = 21.0 * (1.0 - math.exp(-0.0055 * totalLoad));
    }

    // Format score to 1 decimal place
    strainScore = double.parse(strainScore.toStringAsFixed(1));

    // Determine descriptive labels and branding colors
    String label;
    Color color;
    String summary;

    if (strainScore < 6.0) {
      label = 'Odpočinková (Restorative)';
      color = const Color(0xFF10B981); // Emerald Green
      summary =
          'Dnešní kardiovaskulární zátěž byla velmi nízká. Ideální stav pro podporu hluboké regenerace a doplnění energetických zásob.';
    } else if (strainScore < 12.0) {
      label = 'Udržovací (Maintenance)';
      color = const Color(0xFF38BDF8); // Sky Blue
      summary =
          'Stimul byl dostatečný pro udržení aktuální kondice, aniž by došlo k výraznému vyčerpání. Skvělá příprava na těžší dny.';
    } else if (strainScore < 16.0) {
      label = 'Optimální stimul (Optimal)';
      color = const Color(0xFFF59E0B); // Amber Yellow
      summary =
          'Dosáhl/a jsi skvělého tréninkového stimulu! Tělo bezpečně buduje aerobní a svalovou kapacitu. Nezapomeň dnes na kvalitní spánek.';
    } else {
      label = 'Hraniční (Overreaching)';
      color = const Color(0xFFEF4444); // Rose Red
      summary =
          'Extrémní zátěž! Tvůj kardiovaskulární systém byl vystaven maximálnímu stimulu. Zítra je nutné zařadit deload nebo úplný odpočinek.';
    }

    return DailyStrainBreakdown(
      score: strainScore,
      cardiovascularLoad: double.parse(cardioLoad.toStringAsFixed(1)),
      muscularLoad: double.parse(muscularLoad.toStringAsFixed(1)),
      stepContribution: double.parse(stepContribution.toStringAsFixed(1)),
      intensityLabel: label,
      color: color,
      summary: summary,
    );
  }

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
