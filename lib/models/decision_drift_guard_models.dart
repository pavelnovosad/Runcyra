import 'package:flutter/material.dart';

class DecisionDriftGuardMetric {
  const DecisionDriftGuardMetric({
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

class DecisionDriftGuardCard {
  const DecisionDriftGuardCard({
    required this.title,
    required this.driftLabel,
    required this.plannedSignal,
    required this.actualSignal,
    required this.dataGateLabel,
    required this.correctionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String driftLabel;
  final String plannedSignal;
  final String actualSignal;
  final String dataGateLabel;
  final String correctionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class DecisionDriftEvidenceRow {
  const DecisionDriftEvidenceRow({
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

class DecisionDriftGuardSnapshot {
  const DecisionDriftGuardSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.drifts,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<DecisionDriftGuardMetric> metrics;
  final List<DecisionDriftGuardCard> drifts;
  final List<DecisionDriftEvidenceRow> evidence;
}
