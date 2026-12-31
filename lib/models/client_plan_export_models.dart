import 'package:flutter/material.dart';
import 'command_metric.dart';

typedef ClientPlanExportMetric = CommandMetric;

class ClientPlanExportSection {
  const ClientPlanExportSection({
    required this.title,
    required this.summary,
    required this.bullets,
    required this.accent,
  });

  final String title;
  final String summary;
  final List<String> bullets;
  final Color accent;
}

class ClientPlanExportSnapshot {
  const ClientPlanExportSnapshot({
    required this.exportScore,
    required this.exportLabel,
    required this.exportSummary,
    required this.headerTitle,
    required this.headerSubtitle,
    required this.metrics,
    required this.sections,
    required this.shareText,
  });

  final int exportScore;
  final String exportLabel;
  final String exportSummary;
  final String headerTitle;
  final String headerSubtitle;
  final List<ClientPlanExportMetric> metrics;
  final List<ClientPlanExportSection> sections;
  final String shareText;
}
