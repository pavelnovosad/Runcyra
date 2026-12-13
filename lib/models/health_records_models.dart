import 'package:flutter/material.dart';

class BiomarkerReading {
  const BiomarkerReading({
    required this.key,
    required this.label,
    required this.category,
    required this.value,
    required this.unit,
    required this.optimalLow,
    required this.optimalHigh,
    this.warningLow,
    this.warningHigh,
  });

  final String key;
  final String label;
  final String category;
  final double value;
  final String unit;
  final double optimalLow;
  final double optimalHigh;
  final double? warningLow;
  final double? warningHigh;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'key': key,
    'label': label,
    'category': category,
    'value': value,
    'unit': unit,
    'optimalLow': optimalLow,
    'optimalHigh': optimalHigh,
    'warningLow': warningLow,
    'warningHigh': warningHigh,
  };

  factory BiomarkerReading.fromJson(Map<String, dynamic> json) {
    return BiomarkerReading(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      category: json['category'] as String? ?? '',
      value: (json['value'] as num?)?.toDouble() ?? 0,
      unit: json['unit'] as String? ?? '',
      optimalLow: (json['optimalLow'] as num?)?.toDouble() ?? 0,
      optimalHigh: (json['optimalHigh'] as num?)?.toDouble() ?? 0,
      warningLow: (json['warningLow'] as num?)?.toDouble(),
      warningHigh: (json['warningHigh'] as num?)?.toDouble(),
    );
  }
}

class HealthRecordPanel {
  const HealthRecordPanel({
    required this.id,
    required this.title,
    required this.source,
    required this.collectedAt,
    required this.note,
    required this.readings,
  });

  final String id;
  final String title;
  final String source;
  final DateTime collectedAt;
  final String note;
  final List<BiomarkerReading> readings;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'source': source,
    'collectedAt': collectedAt.toIso8601String(),
    'note': note,
    'readings': readings.map((item) => item.toJson()).toList(growable: false),
  };

  factory HealthRecordPanel.fromJson(Map<String, dynamic> json) {
    return HealthRecordPanel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      source: json['source'] as String? ?? '',
      collectedAt:
          DateTime.tryParse(json['collectedAt'] as String? ?? '') ??
          DateTime.now(),
      note: json['note'] as String? ?? '',
      readings: (json['readings'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(BiomarkerReading.fromJson)
          .toList(growable: false),
    );
  }
}

class BiomarkerPriorityCard {
  const BiomarkerPriorityCard({
    required this.label,
    required this.valueLabel,
    required this.statusLabel,
    required this.summary,
    required this.accent,
  });

  final String label;
  final String valueLabel;
  final String statusLabel;
  final String summary;
  final Color accent;
}

class BiomarkerTrendCard {
  const BiomarkerTrendCard({
    required this.label,
    required this.latestLabel,
    required this.bestWindowLabel,
    required this.deltaLabel,
    required this.summary,
    required this.accent,
  });

  final String label;
  final String latestLabel;
  final String bestWindowLabel;
  final String deltaLabel;
  final String summary;
  final Color accent;
}

class HealthRecordsSnapshot {
  const HealthRecordsSnapshot({
    required this.biologyScore,
    required this.biologyLabel,
    required this.biologySummary,
    required this.dataConfidence,
    required this.dataConfidenceLabel,
    required this.priorityCards,
    required this.trendCards,
    required this.records,
    required this.missingSignals,
    required this.functionalAgeBridge,
  });

  final int biologyScore;
  final String biologyLabel;
  final String biologySummary;
  final int dataConfidence;
  final String dataConfidenceLabel;
  final List<BiomarkerPriorityCard> priorityCards;
  final List<BiomarkerTrendCard> trendCards;
  final List<HealthRecordPanel> records;
  final List<String> missingSignals;
  final String functionalAgeBridge;
}
