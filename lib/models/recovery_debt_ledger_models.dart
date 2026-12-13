import 'package:flutter/material.dart';

class RecoveryDebtMetric {
  const RecoveryDebtMetric({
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

class RecoveryDebtLedgerLane {
  const RecoveryDebtLedgerLane({
    required this.title,
    required this.debtLabel,
    required this.balanceLabel,
    required this.driverLabel,
    required this.paybackLabel,
    required this.whyItMatters,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String debtLabel;
  final String balanceLabel;
  final String driverLabel;
  final String paybackLabel;
  final String whyItMatters;
  final Color accent;
  final double progress;
}

class RecoveryDebtEvidenceRow {
  const RecoveryDebtEvidenceRow({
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

class RecoveryDebtLedgerSnapshot {
  const RecoveryDebtLedgerSnapshot({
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
  final List<RecoveryDebtMetric> metrics;
  final List<RecoveryDebtLedgerLane> lanes;
  final List<RecoveryDebtEvidenceRow> evidence;
}
