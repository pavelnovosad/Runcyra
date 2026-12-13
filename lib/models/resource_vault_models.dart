import 'package:flutter/material.dart';

enum ResourceContentType {
  lesson,
  checklist,
  audio,
  protocol;

  String get label {
    switch (this) {
      case ResourceContentType.lesson:
        return 'Lesson';
      case ResourceContentType.checklist:
        return 'Checklist';
      case ResourceContentType.audio:
        return 'Audio';
      case ResourceContentType.protocol:
        return 'Protocol';
    }
  }
}

class ResourceVaultItem {
  const ResourceVaultItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.collectionId,
    required this.type,
    required this.minutes,
    required this.energyTag,
    required this.accent,
  });

  final String id;
  final String title;
  final String summary;
  final String collectionId;
  final ResourceContentType type;
  final int minutes;
  final String energyTag;
  final Color accent;
}

class ResourceVaultCollection {
  const ResourceVaultCollection({
    required this.id,
    required this.title,
    required this.summary,
    required this.accent,
    required this.items,
  });

  final String id;
  final String title;
  final String summary;
  final Color accent;
  final List<ResourceVaultItem> items;
}

class ResourceProgressEntry {
  const ResourceProgressEntry({
    required this.itemId,
    required this.completedAt,
  });

  final String itemId;
  final DateTime completedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'itemId': itemId,
    'completedAt': completedAt.toIso8601String(),
  };

  factory ResourceProgressEntry.fromJson(Map<String, dynamic> json) {
    return ResourceProgressEntry(
      itemId: json['itemId'] as String? ?? '',
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class ResourceVaultMetric {
  const ResourceVaultMetric({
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

class ResourceRecommendationCard {
  const ResourceRecommendationCard({
    required this.item,
    required this.reason,
    required this.priorityLabel,
  });

  final ResourceVaultItem item;
  final String reason;
  final String priorityLabel;
}

class ResourceVaultSnapshot {
  const ResourceVaultSnapshot({
    required this.vaultScore,
    required this.vaultLabel,
    required this.vaultSummary,
    required this.metrics,
    required this.recommendations,
    required this.collections,
    required this.recentProgress,
  });

  final int vaultScore;
  final String vaultLabel;
  final String vaultSummary;
  final List<ResourceVaultMetric> metrics;
  final List<ResourceRecommendationCard> recommendations;
  final List<ResourceVaultCollection> collections;
  final List<ResourceProgressEntry> recentProgress;
}
