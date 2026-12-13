import 'package:flutter/material.dart';

class ConfidencePreservationMetric {
  const ConfidencePreservationMetric({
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

class ConfidencePreservationAction {
  const ConfidencePreservationAction({
    required this.title,
    required this.priorityLabel,
    required this.triggerLabel,
    required this.protectionLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String priorityLabel;
  final String triggerLabel;
  final String protectionLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ConfidencePreservationEvidenceRow {
  const ConfidencePreservationEvidenceRow({
    required this.label,
    required this.value,
    required this.source,
    required this.contextLabel,
    required this.accent,
  });

  final String label;
  final String value;
  final String source;
  final String contextLabel;
  final Color accent;
}

class ConfidencePreservationSnapshot {
  const ConfidencePreservationSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.actions,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<ConfidencePreservationMetric> metrics;
  final List<ConfidencePreservationAction> actions;
  final List<ConfidencePreservationEvidenceRow> evidence;
}
