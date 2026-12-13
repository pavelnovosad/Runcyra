import 'package:flutter/material.dart';

enum SurfaceFamily {
  lockMini,
  homeStack,
  watchComplication,
  watchDock,
  instagramStory,
  instagramPortrait,
  tiktokVertical,
  communityProof,
}

extension SurfaceFamilyExtension on SurfaceFamily {
  String get label {
    switch (this) {
      case SurfaceFamily.lockMini:
        return 'Lock Mini';
      case SurfaceFamily.homeStack:
        return 'Home Stack';
      case SurfaceFamily.watchComplication:
        return 'Watch Complication';
      case SurfaceFamily.watchDock:
        return 'Watch Dock';
      case SurfaceFamily.instagramStory:
        return 'IG Story';
      case SurfaceFamily.instagramPortrait:
        return 'IG Portrait';
      case SurfaceFamily.tiktokVertical:
        return 'TikTok Vertical';
      case SurfaceFamily.communityProof:
        return 'Community Proof';
    }
  }
}

class WidgetSurfacePreset {
  const WidgetSurfacePreset({
    required this.id,
    required this.title,
    required this.family,
    required this.primaryMetric,
    required this.secondaryMetric,
    required this.summary,
    required this.priorityLabel,
    required this.accent,
  });

  final String id;
  final String title;
  final SurfaceFamily family;
  final String primaryMetric;
  final String secondaryMetric;
  final String summary;
  final String priorityLabel;
  final Color accent;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'family': family.name,
    'primaryMetric': primaryMetric,
    'secondaryMetric': secondaryMetric,
    'summary': summary,
    'priorityLabel': priorityLabel,
    'accent': accent.toARGB32(),
  };

  factory WidgetSurfacePreset.fromJson(Map<String, dynamic> json) {
    return WidgetSurfacePreset(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      family: SurfaceFamily.values.firstWhere(
        (item) => item.name == json['family'],
        orElse: () => SurfaceFamily.homeStack,
      ),
      primaryMetric: json['primaryMetric']?.toString() ?? '',
      secondaryMetric: json['secondaryMetric']?.toString() ?? '',
      summary: json['summary']?.toString() ?? '',
      priorityLabel: json['priorityLabel']?.toString() ?? '',
      accent: Color((json['accent'] as num?)?.toInt() ?? 0xFF38BDF8),
    );
  }
}

class WidgetStudioMetric {
  const WidgetStudioMetric({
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

enum CreatorCardTheme { classic, cyberpunk, darkNeon, minimalist }

class CreatorExportSurface {
  const CreatorExportSurface({
    required this.id,
    required this.title,
    required this.family,
    required this.headline,
    required this.primaryMetric,
    required this.secondaryMetric,
    required this.narrative,
    required this.nextAction,
    required this.caption,
    required this.accent,
    this.theme = CreatorCardTheme.classic,
  });

  final String id;
  final String title;
  final SurfaceFamily family;
  final String headline;
  final String primaryMetric;
  final String secondaryMetric;
  final String narrative;
  final String nextAction;
  final String caption;
  final Color accent;
  final CreatorCardTheme theme;
}

class WidgetStudioSnapshot {
  const WidgetStudioSnapshot({
    required this.studioScore,
    required this.studioLabel,
    required this.studioSummary,
    required this.metrics,
    required this.presets,
    required this.creatorExports,
  });

  final int studioScore;
  final String studioLabel;
  final String studioSummary;
  final List<WidgetStudioMetric> metrics;
  final List<WidgetSurfacePreset> presets;
  final List<CreatorExportSurface> creatorExports;
}
