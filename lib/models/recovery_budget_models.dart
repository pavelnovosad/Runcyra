import 'package:flutter/material.dart';

class RecoveryBudgetMetric {
  const RecoveryBudgetMetric({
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

class RecoveryBudgetLane {
  const RecoveryBudgetLane({
    required this.title,
    required this.budgetLabel,
    required this.availableLabel,
    required this.pressureLabel,
    required this.protectionLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String budgetLabel;
  final String availableLabel;
  final String pressureLabel;
  final String protectionLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RecoveryBudgetEvidenceRow {
  const RecoveryBudgetEvidenceRow({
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

class RecoveryBudgetSnapshot {
  const RecoveryBudgetSnapshot({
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
  final List<RecoveryBudgetMetric> metrics;
  final List<RecoveryBudgetLane> lanes;
  final List<RecoveryBudgetEvidenceRow> evidence;
}
