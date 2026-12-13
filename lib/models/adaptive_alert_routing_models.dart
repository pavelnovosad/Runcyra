import 'package:flutter/material.dart';

class AdaptiveAlertRoutingMetric {
  const AdaptiveAlertRoutingMetric({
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

class AdaptiveAlertRouteCard {
  const AdaptiveAlertRouteCard({
    required this.title,
    required this.routeLabel,
    required this.action,
    required this.windowLabel,
    required this.whyNow,
    required this.holdReason,
    required this.accent,
    required this.progress,
    required this.isBlocked,
  });

  final String title;
  final String routeLabel;
  final String action;
  final String windowLabel;
  final String whyNow;
  final String holdReason;
  final Color accent;
  final double progress;
  final bool isBlocked;
}

class AdaptiveAlertRoutingSnapshot {
  const AdaptiveAlertRoutingSnapshot({
    required this.commandScore,
    required this.commandLabel,
    required this.commandSummary,
    required this.metrics,
    required this.routes,
  });

  final int commandScore;
  final String commandLabel;
  final String commandSummary;
  final List<AdaptiveAlertRoutingMetric> metrics;
  final List<AdaptiveAlertRouteCard> routes;
}
