import 'package:flutter/material.dart';

class RevalidationRoiMetric {
  const RevalidationRoiMetric({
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

class RevalidationRoiLane {
  const RevalidationRoiLane({
    required this.title,
    required this.roiLabel,
    required this.gainLabel,
    required this.costLabel,
    required this.refreshLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String roiLabel;
  final String gainLabel;
  final String costLabel;
  final String refreshLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationRoiEvidenceRow {
  const RevalidationRoiEvidenceRow({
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

class RevalidationRoiSnapshot {
  const RevalidationRoiSnapshot({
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
  final List<RevalidationRoiMetric> metrics;
  final List<RevalidationRoiLane> lanes;
  final List<RevalidationRoiEvidenceRow> evidence;
}
