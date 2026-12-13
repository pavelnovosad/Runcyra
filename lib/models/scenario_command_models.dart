import 'package:flutter/material.dart';

class ScenarioMetric {
  const ScenarioMetric({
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

class ScenarioStep {
  const ScenarioStep({
    required this.title,
    required this.detail,
    required this.accent,
  });

  final String title;
  final String detail;
  final Color accent;
}

class ScenarioBlueprint {
  const ScenarioBlueprint({
    required this.id,
    required this.title,
    required this.windowLabel,
    required this.riskLabel,
    required this.summary,
    required this.advantage,
    required this.forecastEffect,
    required this.protocolTieIn,
    required this.score,
    required this.progress,
    required this.icon,
    required this.accent,
    required this.steps,
  });

  final String id;
  final String title;
  final String windowLabel;
  final String riskLabel;
  final String summary;
  final String advantage;
  final String forecastEffect;
  final String protocolTieIn;
  final int score;
  final double progress;
  final IconData icon;
  final Color accent;
  final List<ScenarioStep> steps;
}

class ScenarioCommandSnapshot {
  const ScenarioCommandSnapshot({
    required this.scenarioScore,
    required this.scenarioLabel,
    required this.scenarioSummary,
    required this.metrics,
    required this.scenarios,
  });

  final int scenarioScore;
  final String scenarioLabel;
  final String scenarioSummary;
  final List<ScenarioMetric> metrics;
  final List<ScenarioBlueprint> scenarios;
}
