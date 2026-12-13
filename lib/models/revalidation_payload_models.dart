import 'package:flutter/material.dart';

class RevalidationPayloadMetric {
  const RevalidationPayloadMetric({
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

class RevalidationPayloadLane {
  const RevalidationPayloadLane({
    required this.title,
    required this.payloadLabel,
    required this.scopeLabel,
    required this.triggerLabel,
    required this.refreshLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String payloadLabel;
  final String scopeLabel;
  final String triggerLabel;
  final String refreshLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationPayloadEvidenceRow {
  const RevalidationPayloadEvidenceRow({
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

class RevalidationPayloadSnapshot {
  const RevalidationPayloadSnapshot({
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
  final List<RevalidationPayloadMetric> metrics;
  final List<RevalidationPayloadLane> lanes;
  final List<RevalidationPayloadEvidenceRow> evidence;
}
