import 'package:flutter/material.dart';

class SignalAcquisitionMetric {
  const SignalAcquisitionMetric({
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

class SignalAcquisitionStep {
  const SignalAcquisitionStep({
    required this.title,
    required this.priorityLabel,
    required this.sourceLabel,
    required this.impactLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String priorityLabel;
  final String sourceLabel;
  final String impactLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class SignalAcquisitionEvidenceRow {
  const SignalAcquisitionEvidenceRow({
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

class SignalAcquisitionSnapshot {
  const SignalAcquisitionSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.steps,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<SignalAcquisitionMetric> metrics;
  final List<SignalAcquisitionStep> steps;
  final List<SignalAcquisitionEvidenceRow> evidence;
}
