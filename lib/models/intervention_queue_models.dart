import 'package:flutter/material.dart';

class InterventionQueueMetric {
  const InterventionQueueMetric({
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

class InterventionQueueCard {
  const InterventionQueueCard({
    required this.rank,
    required this.title,
    required this.routeLabel,
    required this.priorityScore,
    required this.action,
    required this.timeWindow,
    required this.whyFirst,
    required this.dataGate,
    required this.accent,
    required this.progress,
  });

  final int rank;
  final String title;
  final String routeLabel;
  final int priorityScore;
  final String action;
  final String timeWindow;
  final String whyFirst;
  final String dataGate;
  final Color accent;
  final double progress;
}

class InterventionQueueSnapshot {
  const InterventionQueueSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.queue,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<InterventionQueueMetric> metrics;
  final List<InterventionQueueCard> queue;
}
