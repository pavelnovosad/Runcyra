import 'package:flutter/material.dart';

class RecommendationWeightingMetric {
  const RecommendationWeightingMetric({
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

class RecommendationWeightingCard {
  const RecommendationWeightingCard({
    required this.rank,
    required this.title,
    required this.routeLabel,
    required this.baseScore,
    required this.weightedScore,
    required this.memoryBoostLabel,
    required this.matchReason,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final int rank;
  final String title;
  final String routeLabel;
  final int baseScore;
  final int weightedScore;
  final String memoryBoostLabel;
  final String matchReason;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RecommendationWeightingSnapshot {
  const RecommendationWeightingSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.weightedQueue,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<RecommendationWeightingMetric> metrics;
  final List<RecommendationWeightingCard> weightedQueue;
}
