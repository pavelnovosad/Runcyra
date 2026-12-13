enum WellnessSourceType { appleHealth, healthConnect, garmin, coros, manual }

enum WellnessSourceStatus { available, partial, planned }

enum WellnessTrend { rising, steady, falling }

enum WellnessAlertSeverity { info, caution, high }

class WellnessMetric {
  const WellnessMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.context,
    required this.progress,
    required this.trend,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String context;
  final double progress;
  final WellnessTrend trend;
}

class WellnessInsight {
  const WellnessInsight({required this.title, required this.body});

  final String title;
  final String body;
}

class WellnessHighlight {
  const WellnessHighlight({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;
}

class WellnessScoreBreakdown {
  const WellnessScoreBreakdown({
    required this.label,
    required this.score,
    required this.detail,
  });

  final String label;
  final int score;
  final String detail;
}

class WellnessDailySummary {
  const WellnessDailySummary({
    required this.date,
    required this.readinessScore,
    required this.sleepMinutes,
    required this.steps,
    required this.exerciseMinutes,
    required this.hrv,
    required this.restingHr,
    required this.respiratoryRate,
    required this.sleepStartMinutes,
    required this.sleepEndMinutes,
  });

  final DateTime date;
  final int readinessScore;
  final double sleepMinutes;
  final int steps;
  final double exerciseMinutes;
  final double? hrv;
  final double? restingHr;
  final double? respiratoryRate;
  final int? sleepStartMinutes;
  final int? sleepEndMinutes;
}

class WellnessActionPlan {
  const WellnessActionPlan({
    required this.label,
    required this.title,
    required this.body,
    required this.trainingContext,
  });

  final String label;
  final String title;
  final String body;
  final String trainingContext;
}

class WellnessConfidence {
  const WellnessConfidence({
    required this.score,
    required this.label,
    required this.summary,
    required this.missingSignals,
  });

  final int score;
  final String label;
  final String summary;
  final List<String> missingSignals;
}

class WellnessAlert {
  const WellnessAlert({
    required this.title,
    required this.body,
    required this.severity,
  });

  final String title;
  final String body;
  final WellnessAlertSeverity severity;
}

class WellnessScoreDriver {
  const WellnessScoreDriver({
    required this.label,
    required this.impact,
    required this.detail,
    required this.positive,
  });

  final String label;
  final int impact;
  final String detail;
  final bool positive;
}

class WellnessWeeklyReview {
  const WellnessWeeklyReview({
    required this.averageReadiness,
    required this.bestDayLabel,
    required this.bestDayScore,
    required this.worstDayLabel,
    required this.worstDayScore,
    required this.limitingFactor,
  });

  final int averageReadiness;
  final String bestDayLabel;
  final int bestDayScore;
  final String worstDayLabel;
  final int worstDayScore;
  final String limitingFactor;
}

class WellnessSleepCoach {
  const WellnessSleepCoach({
    required this.title,
    required this.body,
    required this.targetBedtime,
    required this.regularityGapMinutes,
  });

  final String title;
  final String body;
  final String targetBedtime;
  final int regularityGapMinutes;
}

class WellnessSleepNeed {
  const WellnessSleepNeed({
    required this.recommendedMinutes,
    required this.baselineMinutes,
    required this.strainAdjustmentMinutes,
    required this.debtAdjustmentMinutes,
    required this.label,
    required this.summary,
  });

  final int recommendedMinutes;
  final int baselineMinutes;
  final int strainAdjustmentMinutes;
  final int debtAdjustmentMinutes;
  final String label;
  final String summary;
}

class WellnessStrainTarget {
  const WellnessStrainTarget({
    required this.target,
    required this.minimum,
    required this.optimalLow,
    required this.optimalHigh,
    required this.cap,
    required this.label,
    required this.summary,
  });

  final double target;
  final double minimum;
  final double optimalLow;
  final double optimalHigh;
  final double cap;
  final String label;
  final String summary;
}

class WellnessDayAnnotation {
  const WellnessDayAnnotation({
    required this.date,
    required this.tags,
    required this.note,
  });

  final DateTime date;
  final List<String> tags;
  final String note;
}

class WellnessSnapshot {
  const WellnessSnapshot({
    required this.readinessTitle,
    required this.readinessScore,
    required this.recoverySummary,
    required this.morningBrief,
    required this.refreshedAt,
    required this.metrics,
    required this.insights,
    required this.highlights,
    required this.breakdown,
    required this.dailySummaries,
    required this.actionPlan,
    required this.confidence,
    required this.alerts,
    required this.scoreDrivers,
    required this.weeklyReview,
    required this.sleepCoach,
    required this.sleepNeed,
    required this.strainTarget,
    required this.isLive,
    required this.recoveryDebt,
  });

  final String readinessTitle;
  final int readinessScore;
  final String recoverySummary;
  final String morningBrief;
  final DateTime refreshedAt;
  final List<WellnessMetric> metrics;
  final List<WellnessInsight> insights;
  final List<WellnessHighlight> highlights;
  final List<WellnessScoreBreakdown> breakdown;
  final List<WellnessDailySummary> dailySummaries;
  final WellnessActionPlan actionPlan;
  final WellnessConfidence confidence;
  final List<WellnessAlert> alerts;
  final List<WellnessScoreDriver> scoreDrivers;
  final WellnessWeeklyReview weeklyReview;
  final WellnessSleepCoach sleepCoach;
  final WellnessSleepNeed sleepNeed;
  final WellnessStrainTarget strainTarget;
  final bool isLive;
  final double recoveryDebt;
}

class WellnessSourceInfo {
  const WellnessSourceInfo({
    required this.type,
    required this.name,
    required this.status,
    required this.summary,
    required this.detail,
    required this.isConnected,
    required this.isDetected,
  });

  final WellnessSourceType type;
  final String name;
  final WellnessSourceStatus status;
  final String summary;
  final String detail;
  final bool isConnected;
  final bool isDetected;
}
