import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef AdaptiveSetupMetric = CommandMetric;

class AdaptiveSetupStep {
  const AdaptiveSetupStep({
    required this.title,
    required this.detail,
    required this.commandLabel,
    required this.accent,
  });

  final String title;
  final String detail;
  final String commandLabel;
  final Color accent;
}

class AdaptiveSetupLane {
  const AdaptiveSetupLane({
    required this.title,
    required this.whyItMatters,
    required this.priorityLabel,
    required this.readinessScore,
    required this.accent,
    required this.icon,
    required this.steps,
  });

  final String title;
  final String whyItMatters;
  final String priorityLabel;
  final int readinessScore;
  final Color accent;
  final IconData icon;
  final List<AdaptiveSetupStep> steps;
}

class AdaptiveSetupSnapshot {
  const AdaptiveSetupSnapshot({
    required this.setupScore,
    required this.setupLabel,
    required this.setupSummary,
    required this.metrics,
    required this.primaryLane,
    required this.secondaryLane,
    required this.baseStack,
  });

  final int setupScore;
  final String setupLabel;
  final String setupSummary;
  final List<AdaptiveSetupMetric> metrics;
  final AdaptiveSetupLane primaryLane;
  final AdaptiveSetupLane secondaryLane;
  final List<AdaptiveSetupLane> baseStack;
}
