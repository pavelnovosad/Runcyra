import 'package:flutter/material.dart';

class TrustArbitrationMetric {
  const TrustArbitrationMetric({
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

class TrustArbitrationRank {
  const TrustArbitrationRank({
    required this.rank,
    required this.title,
    required this.trustLabel,
    required this.sourceLabel,
    required this.weaknessLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final int rank;
  final String title;
  final String trustLabel;
  final String sourceLabel;
  final String weaknessLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class TrustArbitrationEvidenceRow {
  const TrustArbitrationEvidenceRow({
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

class TrustArbitrationSnapshot {
  const TrustArbitrationSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.ranks,
    required this.evidence,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<TrustArbitrationMetric> metrics;
  final List<TrustArbitrationRank> ranks;
  final List<TrustArbitrationEvidenceRow> evidence;
}
