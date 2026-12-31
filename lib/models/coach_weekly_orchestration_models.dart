import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef CoachWeeklyMetric = CommandMetric;

class CoachWeeklyLane {
  const CoachWeeklyLane({
    required this.title,
    required this.windowLabel,
    required this.modeLabel,
    required this.summary,
    required this.guardrail,
    required this.accent,
  });

  final String title;
  final String windowLabel;
  final String modeLabel;
  final String summary;
  final String guardrail;
  final Color accent;
}

class CoachWeeklyPressureCard {
  const CoachWeeklyPressureCard({
    required this.title,
    required this.levelLabel,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String levelLabel;
  final String summary;
  final Color accent;
  final bool positive;
}

class CoachWeeklyOrchestrationSnapshot {
  const CoachWeeklyOrchestrationSnapshot({
    required this.orchestrationScore,
    required this.orchestrationLabel,
    required this.orchestrationSummary,
    required this.metrics,
    required this.lanes,
    required this.pressures,
  });

  final int orchestrationScore;
  final String orchestrationLabel;
  final String orchestrationSummary;
  final List<CoachWeeklyMetric> metrics;
  final List<CoachWeeklyLane> lanes;
  final List<CoachWeeklyPressureCard> pressures;
}
