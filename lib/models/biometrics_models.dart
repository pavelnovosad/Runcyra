import 'package:flutter/material.dart';

/// Represents the rolling autonomic balance band for HRV analysis.
class HrvBaselineBand {
  const HrvBaselineBand({
    required this.average,
    required this.standardDeviation,
    required this.optimalMin,
    required this.optimalMax,
    required this.sampleCount,
  });

  final double average;
  final double standardDeviation;
  final double optimalMin;
  final double optimalMax;
  final int sampleCount;

  Map<String, dynamic> toJson() => {
    'average': average,
    'standardDeviation': standardDeviation,
    'optimalMin': optimalMin,
    'optimalMax': optimalMax,
    'sampleCount': sampleCount,
  };
}

/// Physiological evaluation of the daily HRV measurement.
enum HrvStatus {
  optimal, // HRV within the healthy baseline band
  suppressed, // HRV below optimal band (sympathetic dominance/fatigue)
  saturated, // HRV excessively above optimal band (parasympathetic shock/saturation)
  learning, // Insufficient data to form a baseline band
}

class HrvBiometricStatus {
  const HrvBiometricStatus({
    required this.todayValue,
    required this.status,
    required this.label,
    required this.color,
    required this.recommendation,
  });

  final double todayValue;
  final HrvStatus status;
  final String label;
  final Color color;
  final String recommendation;
}

/// Represents the daily cardiovascular and muscular strain score (0.0 to 21.0).
class DailyStrainBreakdown {
  const DailyStrainBreakdown({
    required this.score,
    required this.cardiovascularLoad,
    required this.muscularLoad,
    required this.stepContribution,
    required this.intensityLabel,
    required this.color,
    required this.summary,
  });

  final double score; // 0.0 - 21.0
  final double cardiovascularLoad; // raw cardio stimulus units
  final double muscularLoad; // raw resistance/strength load units
  final double stepContribution; // raw movement load units
  final String intensityLabel; // e.g. 'Restorative', 'Optimal', 'Overreaching'
  final Color color;
  final String summary;

  Map<String, dynamic> toJson() => {
    'score': score,
    'cardiovascularLoad': cardiovascularLoad,
    'muscularLoad': muscularLoad,
    'stepContribution': stepContribution,
    'intensityLabel': intensityLabel,
    'summary': summary,
  };
}

/// Breakdown of the recommended sleep need calculations.
class SleepNeedBreakdown {
  const SleepNeedBreakdown({
    required this.recommendedMinutes,
    required this.baselineMinutes,
    required this.strainAdjustmentMinutes,
    required this.debtAdjustmentMinutes,
    required this.stressAdjustmentMinutes,
    required this.label,
    required this.summary,
  });

  final int recommendedMinutes;
  final int baselineMinutes;
  final int strainAdjustmentMinutes;
  final int debtAdjustmentMinutes;
  final int stressAdjustmentMinutes;
  final String label;
  final String summary;

  Map<String, dynamic> toJson() => {
    'recommendedMinutes': recommendedMinutes,
    'baselineMinutes': baselineMinutes,
    'strainAdjustmentMinutes': strainAdjustmentMinutes,
    'debtAdjustmentMinutes': debtAdjustmentMinutes,
    'stressAdjustmentMinutes': stressAdjustmentMinutes,
    'label': label,
    'summary': summary,
  };
}
