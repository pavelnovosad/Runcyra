import 'package:flutter/material.dart';

class StrainSpendMetric {
  const StrainSpendMetric({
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

class StrainSpendLane {
  const StrainSpendLane({
    required this.title,
    required this.spendLabel,
    required this.costLabel,
    required this.returnLabel,
    required this.riskLabel,
    required this.protectionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String spendLabel;
  final String costLabel;
  final String returnLabel;
  final String riskLabel;
  final String protectionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class StrainSpendEvidenceRow {
  const StrainSpendEvidenceRow({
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

class StrainSpendMapSnapshot {
  const StrainSpendMapSnapshot({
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
  final List<StrainSpendMetric> metrics;
  final List<StrainSpendLane> lanes;
  final List<StrainSpendEvidenceRow> evidence;
}
