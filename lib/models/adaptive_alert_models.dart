import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef AdaptiveAlertMetric = CommandMetric;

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
