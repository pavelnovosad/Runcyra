import 'package:flutter/material.dart';

class EvidenceSufficiencyMetric {
  const EvidenceSufficiencyMetric({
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

class EvidenceSufficiencyGate {
  const EvidenceSufficiencyGate({
    required this.title,
    required this.gateLabel,
    required this.evidenceLabel,
    required this.riskLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String gateLabel;
  final String evidenceLabel;
  final String riskLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class EvidenceSufficiencyRow {
  const EvidenceSufficiencyRow({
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

class EvidenceSufficiencySnapshot {
  const EvidenceSufficiencySnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.gates,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<EvidenceSufficiencyMetric> metrics;
  final List<EvidenceSufficiencyGate> gates;
  final List<EvidenceSufficiencyRow> evidence;
}
