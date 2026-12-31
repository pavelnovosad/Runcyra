import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef DataTruthMetric = CommandMetric;

class DataTruthSourceCard {
  const DataTruthSourceCard({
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

class DataTruthInputRow {
  const DataTruthInputRow({
    required this.label,
    required this.value,
    required this.source,
    required this.windowLabel,
    required this.isLive,
    required this.accent,
  });

  final String label;
  final String value;
  final String source;
  final String windowLabel;
  final bool isLive;
  final Color accent;
}

class DataTruthSnapshot {
  const DataTruthSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.sources,
    required this.inputs,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<DataTruthMetric> metrics;
  final List<DataTruthSourceCard> sources;
  final List<DataTruthInputRow> inputs;
}
