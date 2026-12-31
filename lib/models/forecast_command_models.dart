import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef ForecastMetric = CommandMetric;

class ForecastHorizonCard {
  const ForecastHorizonCard({
    required this.title,
    required this.windowLabel,
    required this.readinessScore,
    required this.energyScore,
    required this.riskLabel,
    required this.summary,
    required this.priorityAction,
    required this.accent,
  });

  final String title;
  final String windowLabel;
  final int readinessScore;
  final int energyScore;
  final String riskLabel;
  final String summary;
  final String priorityAction;
  final Color accent;
}

class ForecastShiftCard {
  const ForecastShiftCard({
    required this.title,
    required this.deltaLabel,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String deltaLabel;
  final String summary;
  final Color accent;
  final bool positive;
}

class ForecastCommandSnapshot {
  const ForecastCommandSnapshot({
    required this.forecastScore,
    required this.forecastLabel,
    required this.forecastSummary,
    required this.metrics,
    required this.horizons,
    required this.shifts,
  });

  final int forecastScore;
  final String forecastLabel;
  final String forecastSummary;
  final List<ForecastMetric> metrics;
  final List<ForecastHorizonCard> horizons;
  final List<ForecastShiftCard> shifts;
}
