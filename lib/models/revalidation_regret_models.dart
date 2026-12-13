import 'package:flutter/material.dart';

class RevalidationRegretMetric {
  const RevalidationRegretMetric({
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

class RevalidationRegretLane {
  const RevalidationRegretLane({
    required this.title,
    required this.regretLabel,
    required this.nowLabel,
    required this.deferLabel,
    required this.bestPathLabel,
    required this.triggerLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String regretLabel;
  final String nowLabel;
  final String deferLabel;
  final String bestPathLabel;
  final String triggerLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationRegretEvidenceRow {
  const RevalidationRegretEvidenceRow({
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

class RevalidationRegretSnapshot {
  const RevalidationRegretSnapshot({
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
  final List<RevalidationRegretMetric> metrics;
  final List<RevalidationRegretLane> lanes;
  final List<RevalidationRegretEvidenceRow> evidence;
}
