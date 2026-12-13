import 'package:flutter/material.dart';

class DecisionValidityMetric {
  const DecisionValidityMetric({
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

class DecisionValidityWindow {
  const DecisionValidityWindow({
    required this.title,
    required this.horizonLabel,
    required this.triggerLabel,
    required this.expiryLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String horizonLabel;
  final String triggerLabel;
  final String expiryLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class DecisionValidityEvidenceRow {
  const DecisionValidityEvidenceRow({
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

class DecisionValidityHorizonSnapshot {
  const DecisionValidityHorizonSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.windows,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<DecisionValidityMetric> metrics;
  final List<DecisionValidityWindow> windows;
  final List<DecisionValidityEvidenceRow> evidence;
}
