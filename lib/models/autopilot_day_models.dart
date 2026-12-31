import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef AutopilotDayMetric = CommandMetric;

class AutopilotDefaultCard {
  const AutopilotDefaultCard({
    required this.title,
    required this.windowLabel,
    required this.defaultAction,
    required this.reason,
    required this.accent,
    required this.locked,
  });

  final String title;
  final String windowLabel;
  final String defaultAction;
  final String reason;
  final Color accent;
  final bool locked;
}

class AutopilotModeCard {
  const AutopilotModeCard({
    required this.title,
    required this.status,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String title;
  final String status;
  final String summary;
  final double progress;
  final Color accent;
}

class AutopilotDaySnapshot {
  const AutopilotDaySnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.modes,
    required this.defaults,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<AutopilotDayMetric> metrics;
  final List<AutopilotModeCard> modes;
  final List<AutopilotDefaultCard> defaults;
}
