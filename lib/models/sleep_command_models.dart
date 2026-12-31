import 'package:flutter/material.dart';

class SleepCommandMetric {
  const SleepCommandMetric({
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

class SleepScheduleCard {
  const SleepScheduleCard({
    required this.title,
    required this.primaryValue,
    required this.secondaryValue,
    required this.summary,
    required this.accent,
  });

  final String title;
  final String primaryValue;
  final String secondaryValue;
  final String summary;
  final Color accent;
}

class SleepProtectionCard {
  const SleepProtectionCard({
    required this.title,
    required this.summary,
    required this.accent,
    required this.positive,
  });

  final String title;
  final String summary;
  final Color accent;
  final bool positive;
}

class SleepCommandSettings {
  const SleepCommandSettings({
    required this.targetWakeMinutes,
    required this.flexibilityMinutes,
  });

  final int targetWakeMinutes;
  final int flexibilityMinutes;
}

class SleepCommandSnapshot {
  const SleepCommandSnapshot({
    required this.sleepScore,
    required this.sleepLabel,
    required this.sleepSummary,
    required this.targetBedtimeMinutes,
    required this.targetWakeMinutes,
    required this.flexibilityMinutes,
    required this.nextDayProtectionScore,
    required this.metrics,
    required this.scheduleCards,
    required this.protectionCards,
    this.isUncalibrated = false,
    this.isSubjectiveOnly = false,
  });

  final int sleepScore;
  final String sleepLabel;
  final String sleepSummary;
  final int targetBedtimeMinutes;
  final int targetWakeMinutes;
  final int flexibilityMinutes;
  final int nextDayProtectionScore;
  final List<SleepCommandMetric> metrics;
  final List<SleepScheduleCard> scheduleCards;
  final List<SleepProtectionCard> protectionCards;
  final bool isUncalibrated;
  final bool isSubjectiveOnly;
}
