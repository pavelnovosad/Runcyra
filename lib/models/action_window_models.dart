import 'package:flutter/material.dart';

class ActionWindowMetric {
  const ActionWindowMetric({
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

class ActionWindowCard {
  const ActionWindowCard({
    required this.title,
    required this.windowLabel,
    required this.routeLabel,
    required this.timingLabel,
    required this.readinessLabel,
    required this.guardrailLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String windowLabel;
  final String routeLabel;
  final String timingLabel;
  final String readinessLabel;
  final String guardrailLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ActionWindowEvidenceRow {
  const ActionWindowEvidenceRow({
    required this.label,
    required this.value,
    required this.source,
    required this.freshnessLabel,
    required this.accent,
  });

  final String label;
  final String value;
  final String source;
  final String freshnessLabel;
  final Color accent;
}

class ActionWindowSnapshot {
  const ActionWindowSnapshot({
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
  final List<ActionWindowMetric> metrics;
  final List<ActionWindowCard> windows;
  final List<ActionWindowEvidenceRow> evidence;
}
