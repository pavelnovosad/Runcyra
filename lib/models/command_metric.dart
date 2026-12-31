import 'package:flutter/material.dart';

/// Shared immutable metric DTO used across command center snapshots.
class CommandMetric {
  const CommandMetric({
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
