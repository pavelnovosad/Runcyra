import 'package:flutter/material.dart';

class RevalidationOpportunityCostMetric {
  const RevalidationOpportunityCostMetric({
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

class RevalidationOpportunityCostLane {
  const RevalidationOpportunityCostLane({
    required this.title,
    required this.costLabel,
    required this.waitCostLabel,
    required this.earlyCostLabel,
    required this.triggerLabel,
    required this.actionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String costLabel;
  final String waitCostLabel;
  final String earlyCostLabel;
  final String triggerLabel;
  final String actionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RevalidationOpportunityCostEvidenceRow {
  const RevalidationOpportunityCostEvidenceRow({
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

class RevalidationOpportunityCostSnapshot {
  const RevalidationOpportunityCostSnapshot({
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
  final List<RevalidationOpportunityCostMetric> metrics;
  final List<RevalidationOpportunityCostLane> lanes;
  final List<RevalidationOpportunityCostEvidenceRow> evidence;
}
