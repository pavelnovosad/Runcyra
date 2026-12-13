import 'package:flutter/material.dart';

import 'wellness_snapshot.dart';

class DeviceSignalMetric {
  const DeviceSignalMetric({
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

class DeviceSignalSourceLane {
  const DeviceSignalSourceLane({
    required this.source,
    required this.healthScore,
    required this.reliabilityLabel,
    required this.summary,
    required this.contributionTags,
    required this.gapLabel,
  });

  final WellnessSourceInfo source;
  final int healthScore;
  final String reliabilityLabel;
  final String summary;
  final List<String> contributionTags;
  final String gapLabel;
}

class DeviceSignalCoverageLane {
  const DeviceSignalCoverageLane({
    required this.title,
    required this.summary,
    required this.coverageScore,
    required this.status,
    required this.accent,
  });

  final String title;
  final String summary;
  final int coverageScore;
  final String status;
  final Color accent;
}

class DeviceSignalRecommendation {
  const DeviceSignalRecommendation({
    required this.title,
    required this.body,
    required this.priorityLabel,
    required this.accent,
  });

  final String title;
  final String body;
  final String priorityLabel;
  final Color accent;
}

class DeviceSignalSnapshot {
  const DeviceSignalSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.sources,
    required this.coverage,
    required this.recommendations,
    required this.platformSourceLabel,
    required this.platformConnected,
    required this.platformBuiltIn,
    required this.connectedCount,
    required this.detectedCount,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<DeviceSignalMetric> metrics;
  final List<DeviceSignalSourceLane> sources;
  final List<DeviceSignalCoverageLane> coverage;
  final List<DeviceSignalRecommendation> recommendations;
  final String platformSourceLabel;
  final bool platformConnected;
  final bool platformBuiltIn;
  final int connectedCount;
  final int detectedCount;
}
