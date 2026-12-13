import 'package:flutter/material.dart';

class DecisionReplayMetric {
  const DecisionReplayMetric({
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

class DecisionReplayEvent {
  const DecisionReplayEvent({
    required this.title,
    required this.timeLabel,
    required this.effectLabel,
    required this.summary,
    required this.accent,
    required this.positive,
    required this.confidence,
  });

  final String title;
  final String timeLabel;
  final String effectLabel;
  final String summary;
  final Color accent;
  final bool positive;
  final double confidence;
}

class DecisionReplayCallout {
  const DecisionReplayCallout({
    required this.title,
    required this.summary,
    required this.status,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String summary;
  final String status;
  final Color accent;
  final double progress;
}

class DecisionReplaySnapshot {
  const DecisionReplaySnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.callouts,
    required this.events,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<DecisionReplayMetric> metrics;
  final List<DecisionReplayCallout> callouts;
  final List<DecisionReplayEvent> events;
}
