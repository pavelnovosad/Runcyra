import 'package:flutter/material.dart';

enum InterventionVerdict { open, testing, proved, leaking }

extension InterventionVerdictX on InterventionVerdict {
  String get label {
    switch (this) {
      case InterventionVerdict.open:
        return 'Open';
      case InterventionVerdict.testing:
        return 'Testing';
      case InterventionVerdict.proved:
        return 'Proved';
      case InterventionVerdict.leaking:
        return 'Leaking';
    }
  }
}

class InterventionImpactMetric {
  const InterventionImpactMetric({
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

class InterventionInsightCard {
  const InterventionInsightCard({
    required this.title,
    required this.status,
    required this.summary,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String status;
  final String summary;
  final Color accent;
  final double progress;
}

class InterventionImpactItem {
  const InterventionImpactItem({
    required this.id,
    required this.title,
    required this.driver,
    required this.expectedUplift,
    required this.summary,
    required this.proofReason,
    required this.verdict,
    required this.confidence,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String title;
  final String driver;
  final int expectedUplift;
  final String summary;
  final String proofReason;
  final InterventionVerdict verdict;
  final double confidence;
  final Color accent;
  final IconData icon;

  InterventionImpactItem copyWith({
    InterventionVerdict? verdict,
    double? confidence,
  }) {
    return InterventionImpactItem(
      id: id,
      title: title,
      driver: driver,
      expectedUplift: expectedUplift,
      summary: summary,
      proofReason: proofReason,
      verdict: verdict ?? this.verdict,
      confidence: confidence ?? this.confidence,
      accent: accent,
      icon: icon,
    );
  }
}

class InterventionImpactState {
  const InterventionImpactState({required this.verdicts});

  final Map<String, String> verdicts;

  Map<String, dynamic> toJson() => <String, dynamic>{'verdicts': verdicts};

  factory InterventionImpactState.fromJson(Map<String, dynamic> json) {
    final raw = json['verdicts'];
    final verdicts = <String, String>{};
    if (raw is Map<String, dynamic>) {
      for (final entry in raw.entries) {
        verdicts[entry.key] = entry.value.toString();
      }
    }
    return InterventionImpactState(verdicts: verdicts);
  }
}

class InterventionImpactSnapshot {
  const InterventionImpactSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.insights,
    required this.interventions,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<InterventionImpactMetric> metrics;
  final List<InterventionInsightCard> insights;
  final List<InterventionImpactItem> interventions;
}
