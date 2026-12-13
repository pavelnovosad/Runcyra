import 'package:flutter/material.dart';

class InterventionMemoryMetric {
  const InterventionMemoryMetric({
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

class InterventionMemoryCard {
  const InterventionMemoryCard({
    required this.title,
    required this.dominantRouteLabel,
    required this.sampleCount,
    required this.winRateLabel,
    required this.averageReliefLabel,
    required this.averageClosureLabel,
    required this.lastSeenLabel,
    required this.whyItMatters,
    required this.evidenceLabel,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String dominantRouteLabel;
  final int sampleCount;
  final String winRateLabel;
  final String averageReliefLabel;
  final String averageClosureLabel;
  final String lastSeenLabel;
  final String whyItMatters;
  final String evidenceLabel;
  final Color accent;
  final double progress;
}

class InterventionMemorySnapshot {
  const InterventionMemorySnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.memories,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<InterventionMemoryMetric> metrics;
  final List<InterventionMemoryCard> memories;
}
