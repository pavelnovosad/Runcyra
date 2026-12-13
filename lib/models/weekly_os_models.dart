import 'package:flutter/material.dart';

class WeeklyOsMetric {
  const WeeklyOsMetric({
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

class WeeklyRhythmCard {
  const WeeklyRhythmCard({
    required this.title,
    required this.dayLabel,
    required this.modeLabel,
    required this.summary,
    required this.guardrail,
    required this.accent,
  });

  final String title;
  final String dayLabel;
  final String modeLabel;
  final String summary;
  final String guardrail;
  final Color accent;
}

class WeeklyPressureCard {
  const WeeklyPressureCard({
    required this.title,
    required this.levelLabel,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String levelLabel;
  final String summary;
  final Color accent;
  final bool positive;
}

class WeeklyOsSnapshot {
  const WeeklyOsSnapshot({
    required this.weekScore,
    required this.weekLabel,
    required this.weekSummary,
    required this.metrics,
    required this.rhythm,
    required this.pressures,
  });

  final int weekScore;
  final String weekLabel;
  final String weekSummary;
  final List<WeeklyOsMetric> metrics;
  final List<WeeklyRhythmCard> rhythm;
  final List<WeeklyPressureCard> pressures;
}
