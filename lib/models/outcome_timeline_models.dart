import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef OutcomeTimelineMetric = CommandMetric;

class OutcomeTimelineShift {
  const OutcomeTimelineShift({
    required this.title,
    required this.windowLabel,
    required this.directionLabel,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String windowLabel;
  final String directionLabel;
  final String summary;
  final Color accent;
  final bool positive;
}

class OutcomeTimelineLane {
  const OutcomeTimelineLane({
    required this.title,
    required this.effectLabel,
    required this.summary,
    required this.stageLabel,
    required this.progress,
    required this.accent,
  });

  final String title;
  final String effectLabel;
  final String summary;
  final String stageLabel;
  final double progress;
  final Color accent;
}

class OutcomeTimelineSnapshot {
  const OutcomeTimelineSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.lanes,
    required this.shifts,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<OutcomeTimelineMetric> metrics;
  final List<OutcomeTimelineLane> lanes;
  final List<OutcomeTimelineShift> shifts;
}
