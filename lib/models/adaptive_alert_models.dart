import 'package:flutter/material.dart';

class AdaptiveAlertMetric {
  const AdaptiveAlertMetric({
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

class AdaptiveAlertCard {
  const AdaptiveAlertCard({
    required this.title,
    required this.triggerLabel,
    required this.action,
    required this.reason,
    required this.priorityLabel,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String triggerLabel;
  final String action;
  final String reason;
  final String priorityLabel;
  final Color accent;
  final double progress;
}

class AdaptiveAlertSnapshot {
  const AdaptiveAlertSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.alerts,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<AdaptiveAlertMetric> metrics;
  final List<AdaptiveAlertCard> alerts;
}
