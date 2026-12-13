import 'package:flutter/material.dart';

class ExecutionDoseMetric {
  const ExecutionDoseMetric({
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

class ExecutionDoseCard {
  const ExecutionDoseCard({
    required this.title,
    required this.doseLabel,
    required this.routeLabel,
    required this.doseReason,
    required this.protectionLabel,
    required this.intensityLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String doseLabel;
  final String routeLabel;
  final String doseReason;
  final String protectionLabel;
  final String intensityLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ExecutionDoseEvidenceRow {
  const ExecutionDoseEvidenceRow({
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

class ExecutionDoseSnapshot {
  const ExecutionDoseSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.doses,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<ExecutionDoseMetric> metrics;
  final List<ExecutionDoseCard> doses;
  final List<ExecutionDoseEvidenceRow> evidence;
}
