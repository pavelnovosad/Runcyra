import 'package:flutter/material.dart';

class RevalidationTriggerMetric {
  const RevalidationTriggerMetric({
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

class RevalidationTriggerLane {
  const RevalidationTriggerLane({
    required this.title,
    required this.triggerLabel,
    required this.sourceLabel,
    required this.invalidationLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String triggerLabel;
  final String sourceLabel;
  final String invalidationLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationTriggerEvidenceRow {
  const RevalidationTriggerEvidenceRow({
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

class RevalidationTriggerMapSnapshot {
  const RevalidationTriggerMapSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.lanes,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<RevalidationTriggerMetric> metrics;
  final List<RevalidationTriggerLane> lanes;
  final List<RevalidationTriggerEvidenceRow> evidence;
}
