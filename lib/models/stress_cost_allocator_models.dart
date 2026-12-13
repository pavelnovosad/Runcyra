import 'package:flutter/material.dart';

class StressCostMetric {
  const StressCostMetric({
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

class StressCostLane {
  const StressCostLane({
    required this.title,
    required this.costLabel,
    required this.stressLabel,
    required this.returnLabel,
    required this.protectionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String costLabel;
  final String stressLabel;
  final String returnLabel;
  final String protectionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class StressCostEvidenceRow {
  const StressCostEvidenceRow({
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

class StressCostAllocatorSnapshot {
  const StressCostAllocatorSnapshot({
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
  final List<StressCostMetric> metrics;
  final List<StressCostLane> lanes;
  final List<StressCostEvidenceRow> evidence;
}
