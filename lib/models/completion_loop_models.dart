import 'package:flutter/material.dart';

class CompletionLoopMetric {
  const CompletionLoopMetric({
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

class CompletionLoopCard {
  const CompletionLoopCard({
    required this.title,
    required this.routeLabel,
    required this.closureLabel,
    required this.carryoverLabel,
    required this.completionSignal,
    required this.pressureShift,
    required this.whyItMatters,
    required this.dataSourceLabel,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String routeLabel;
  final String closureLabel;
  final String carryoverLabel;
  final String completionSignal;
  final String pressureShift;
  final String whyItMatters;
  final String dataSourceLabel;
  final Color accent;
  final double progress;
}

class CompletionLoopSnapshot {
  const CompletionLoopSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.loops,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<CompletionLoopMetric> metrics;
  final List<CompletionLoopCard> loops;
}
