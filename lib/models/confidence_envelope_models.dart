import 'package:flutter/material.dart';

class ConfidenceEnvelopeMetric {
  const ConfidenceEnvelopeMetric({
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

class ConfidenceEnvelopeCard {
  const ConfidenceEnvelopeCard({
    required this.title,
    required this.envelopeLabel,
    required this.primaryConfidenceLabel,
    required this.alternativeConfidenceLabel,
    required this.boundaryLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String envelopeLabel;
  final String primaryConfidenceLabel;
  final String alternativeConfidenceLabel;
  final String boundaryLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class ConfidenceEnvelopeSnapshot {
  const ConfidenceEnvelopeSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.envelopes,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<ConfidenceEnvelopeMetric> metrics;
  final List<ConfidenceEnvelopeCard> envelopes;
}
