import 'package:flutter/material.dart';

class ClientPlanExportMetric {
  const ClientPlanExportMetric({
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
