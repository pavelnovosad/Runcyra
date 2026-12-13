import 'package:flutter/material.dart';

class PressureReliefProofMetric {
  const PressureReliefProofMetric({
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

class PressureReliefProofCard {
  const PressureReliefProofCard({
    required this.title,
    required this.beforeLabel,
    required this.afterLabel,
    required this.deltaLabel,
    required this.status,
    required this.evidenceLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String beforeLabel;
  final String afterLabel;
  final String deltaLabel;
  final String status;
  final String evidenceLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class PressureReliefProofSnapshot {
  const PressureReliefProofSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.proofs,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<PressureReliefProofMetric> metrics;
  final List<PressureReliefProofCard> proofs;
}
