import 'package:flutter/material.dart';

class ConfidenceDecayMetric {
  const ConfidenceDecayMetric({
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

class ConfidenceDecayLane {
  const ConfidenceDecayLane({
    required this.title,
    required this.decayLabel,
    required this.triggerLabel,
    required this.riskLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String decayLabel;
  final String triggerLabel;
  final String riskLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ConfidenceDecayEvidenceRow {
  const ConfidenceDecayEvidenceRow({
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

class ConfidenceDecayRadarSnapshot {
  const ConfidenceDecayRadarSnapshot({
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
  final List<ConfidenceDecayMetric> metrics;
  final List<ConfidenceDecayLane> lanes;
  final List<ConfidenceDecayEvidenceRow> evidence;
}
