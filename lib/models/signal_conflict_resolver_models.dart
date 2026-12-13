import 'package:flutter/material.dart';

class SignalConflictMetric {
  const SignalConflictMetric({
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

class SignalConflictLane {
  const SignalConflictLane({
    required this.title,
    required this.conflictLabel,
    required this.syncLabel,
    required this.selfReportLabel,
    required this.resolutionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String conflictLabel;
  final String syncLabel;
  final String selfReportLabel;
  final String resolutionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class SignalConflictEvidenceRow {
  const SignalConflictEvidenceRow({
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

class SignalConflictResolverSnapshot {
  const SignalConflictResolverSnapshot({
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
  final List<SignalConflictMetric> metrics;
  final List<SignalConflictLane> lanes;
  final List<SignalConflictEvidenceRow> evidence;
}
