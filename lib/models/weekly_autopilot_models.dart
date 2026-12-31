import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef WeeklyAutopilotMetric = CommandMetric;

class WeeklyAutopilotLane {
  const WeeklyAutopilotLane({
    required this.title,
    required this.dayLabel,
    required this.defaultMode,
    required this.reason,
    required this.locked,
    required this.accent,
  });

  final String title;
  final String dayLabel;
  final String defaultMode;
  final String reason;
  final bool locked;
  final Color accent;
}

class WeeklyAutopilotGuardrail {
  const WeeklyAutopilotGuardrail({
    required this.title,
    required this.trigger,
    required this.action,
    required this.accent,
    required this.progress,
  });

  final String title;
  final String trigger;
  final String action;
  final Color accent;
  final double progress;
}

class WeeklyAutopilotSnapshot {
  const WeeklyAutopilotSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.lanes,
    required this.guardrails,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<WeeklyAutopilotMetric> metrics;
  final List<WeeklyAutopilotLane> lanes;
  final List<WeeklyAutopilotGuardrail> guardrails;
}
