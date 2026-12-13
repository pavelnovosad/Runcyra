import 'package:flutter/material.dart';

class NutritionCommandMetric {
  const NutritionCommandMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String summary;
  final double progress;
  final Color accent;
}

class NutritionTimingWindow {
  const NutritionTimingWindow({
    required this.title,
    required this.covered,
    required this.summary,
    required this.detail,
    required this.accent,
  });

  final String title;
  final bool covered;
  final String summary;
  final String detail;
  final Color accent;
}

class WeeklyComplianceLane {
  const WeeklyComplianceLane({
    required this.label,
    required this.current,
    required this.target,
    required this.progress,
    required this.summary,
    required this.accent,
  });

  final String label;
  final int current;
  final int target;
  final double progress;
  final String summary;
  final Color accent;
}

class NutritionCommandSnapshot {
  const NutritionCommandSnapshot({
    required this.fuelScore,
    required this.fuelLabel,
    required this.fuelSummary,
    required this.hydrationRunwayHours,
    required this.hydrationProgress,
    required this.proteinProgress,
    required this.carbProgress,
    required this.calorieProgress,
    required this.todayMealsCount,
    required this.todayHydrationMl,
    required this.metrics,
    required this.timingWindows,
    required this.complianceLanes,
  });

  final int fuelScore;
  final String fuelLabel;
  final String fuelSummary;
  final double hydrationRunwayHours;
  final double hydrationProgress;
  final double proteinProgress;
  final double carbProgress;
  final double calorieProgress;
  final int todayMealsCount;
  final double todayHydrationMl;
  final List<NutritionCommandMetric> metrics;
  final List<NutritionTimingWindow> timingWindows;
  final List<WeeklyComplianceLane> complianceLanes;
}
