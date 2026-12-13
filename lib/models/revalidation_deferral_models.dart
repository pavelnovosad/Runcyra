import 'package:flutter/material.dart';

class RevalidationDeferralMetric {
  const RevalidationDeferralMetric({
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

class RevalidationDeferralLane {
  const RevalidationDeferralLane({
    required this.title,
    required this.windowLabel,
    required this.deferralLabel,
    required this.triggerLabel,
    required this.reasonLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String windowLabel;
  final String deferralLabel;
  final String triggerLabel;
  final String reasonLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationDeferralEvidenceRow {
  const RevalidationDeferralEvidenceRow({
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

class RevalidationDeferralSnapshot {
  const RevalidationDeferralSnapshot({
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
  final List<RevalidationDeferralMetric> metrics;
  final List<RevalidationDeferralLane> lanes;
  final List<RevalidationDeferralEvidenceRow> evidence;
}
