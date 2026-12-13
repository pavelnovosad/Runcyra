import 'package:flutter/material.dart';

class ConfidenceRecoveryMetric {
  const ConfidenceRecoveryMetric({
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

class ConfidenceRecoveryWindow {
  const ConfidenceRecoveryWindow({
    required this.title,
    required this.etaLabel,
    required this.triggerLabel,
    required this.recoveryLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String etaLabel;
  final String triggerLabel;
  final String recoveryLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ConfidenceRecoveryEvidenceRow {
  const ConfidenceRecoveryEvidenceRow({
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

class ConfidenceRecoveryEtaSnapshot {
  const ConfidenceRecoveryEtaSnapshot({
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
  final List<ConfidenceRecoveryMetric> metrics;
  final List<ConfidenceRecoveryWindow> windows;
  final List<ConfidenceRecoveryEvidenceRow> evidence;
}
