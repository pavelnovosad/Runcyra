import 'package:flutter/material.dart';

class RevalidationCascadeMetric {
  const RevalidationCascadeMetric({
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

class RevalidationCascadeStep {
  const RevalidationCascadeStep({
    required this.order,
    required this.title,
    required this.stageLabel,
    required this.sourceLabel,
    required this.refreshLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final int order;
  final String title;
  final String stageLabel;
  final String sourceLabel;
  final String refreshLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationCascadeEvidenceRow {
  const RevalidationCascadeEvidenceRow({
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

class RevalidationCascadeSnapshot {
  const RevalidationCascadeSnapshot({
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
  final List<RevalidationCascadeMetric> metrics;
  final List<RevalidationCascadeStep> steps;
  final List<RevalidationCascadeEvidenceRow> evidence;
}
