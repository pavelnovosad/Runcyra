import 'package:flutter/material.dart';

class CounterfactualCoachMetric {
  const CounterfactualCoachMetric({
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

class CounterfactualCoachCard {
  const CounterfactualCoachCard({
    required this.title,
    required this.primaryLabel,
    required this.alternativeLabel,
    required this.edgeLabel,
    required this.tradeoffLabel,
    required this.whyPrimaryWon,
    required this.whyAlternativeLost,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String primaryLabel;
  final String alternativeLabel;
  final String edgeLabel;
  final String tradeoffLabel;
  final String whyPrimaryWon;
  final String whyAlternativeLost;
  final Color accent;
  final double progress;
}

class CounterfactualCoachSnapshot {
  const CounterfactualCoachSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.comparisons,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<CounterfactualCoachMetric> metrics;
  final List<CounterfactualCoachCard> comparisons;
}
