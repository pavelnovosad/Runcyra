import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef DayPlannerMetric = CommandMetric;

class DayTimelineBlock {
  const DayTimelineBlock({
    required this.title,
    required this.windowLabel,
    required this.intent,
    required this.summary,
    required this.protectionNote,
    required this.accent,
  });

  final String title;
  final String windowLabel;
  final String intent;
  final String summary;
  final String protectionNote;
  final Color accent;
}

class DayPressureCard {
  const DayPressureCard({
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

class DayPlannerCommandSnapshot {
  const DayPlannerCommandSnapshot({
    required this.plannerScore,
    required this.plannerLabel,
    required this.plannerSummary,
    required this.metrics,
    required this.timeline,
    required this.pressures,
  });

  final int plannerScore;
  final String plannerLabel;
  final String plannerSummary;
  final List<DayPlannerMetric> metrics;
  final List<DayTimelineBlock> timeline;
  final List<DayPressureCard> pressures;
}
