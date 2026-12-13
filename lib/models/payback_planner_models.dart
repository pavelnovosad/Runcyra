import 'package:flutter/material.dart';

class PaybackPlannerMetric {
  const PaybackPlannerMetric({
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

class PaybackPlannerStep {
  const PaybackPlannerStep({
    required this.title,
    required this.windowLabel,
    required this.actionLabel,
    required this.debtImpactLabel,
    required this.guardrailLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String windowLabel;
  final String actionLabel;
  final String debtImpactLabel;
  final String guardrailLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class PaybackPlannerEvidenceRow {
  const PaybackPlannerEvidenceRow({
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

class PaybackPlannerSnapshot {
  const PaybackPlannerSnapshot({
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
  final List<PaybackPlannerMetric> metrics;
  final List<PaybackPlannerStep> steps;
  final List<PaybackPlannerEvidenceRow> evidence;
}
