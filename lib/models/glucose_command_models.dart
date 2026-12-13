import 'package:flutter/material.dart';

enum CgmProvider { dexcom, libre, stelo, lingo }

extension CgmProviderExtension on CgmProvider {
  String get label {
    switch (this) {
      case CgmProvider.dexcom:
        return 'Dexcom';
      case CgmProvider.libre:
        return 'FreeStyle Libre';
      case CgmProvider.stelo:
        return 'Dexcom Stelo';
      case CgmProvider.lingo:
        return 'Lingo';
    }
  }
}

class GlucoseCheckpoint {
  const GlucoseCheckpoint({
    required this.id,
    required this.timestamp,
    required this.mgDl,
    required this.contextLabel,
    required this.note,
  });

  final String id;
  final DateTime timestamp;
  final int mgDl;
  final String contextLabel;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'timestamp': timestamp.toIso8601String(),
    'mgDl': mgDl,
    'contextLabel': contextLabel,
    'note': note,
  };

  factory GlucoseCheckpoint.fromJson(Map<String, dynamic> json) {
    return GlucoseCheckpoint(
      id: json['id'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      mgDl: (json['mgDl'] as num?)?.toInt() ?? 0,
      contextLabel: json['contextLabel'] as String? ?? '',
      note: json['note'] as String? ?? '',
    );
  }
}

class CgmConnection {
  const CgmConnection({
    required this.provider,
    required this.connectedAt,
    required this.sensorLabel,
    required this.streamMinutesFresh,
    required this.wearHours,
    this.isSimulated = true,
  });

  final CgmProvider provider;
  final DateTime connectedAt;
  final String sensorLabel;
  final int streamMinutesFresh;
  final int wearHours;

  /// Whether the readings behind this connection come from a real sensor.
  ///
  /// No vendor integration exists yet, so every connection the app can create
  /// today is simulated. Anything that would act on a glucose number as if it
  /// were measured — a hypoglycemia warning above all — must check this first.
  final bool isSimulated;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'provider': provider.name,
    'connectedAt': connectedAt.toIso8601String(),
    'sensorLabel': sensorLabel,
    'streamMinutesFresh': streamMinutesFresh,
    'wearHours': wearHours,
    'isSimulated': isSimulated,
  };

  factory CgmConnection.fromJson(Map<String, dynamic> json) {
    return CgmConnection(
      provider: CgmProvider.values.firstWhere(
        (item) => item.name == json['provider'],
        orElse: () => CgmProvider.dexcom,
      ),
      connectedAt:
          DateTime.tryParse(json['connectedAt'] as String? ?? '') ??
          DateTime.now(),
      sensorLabel: json['sensorLabel'] as String? ?? 'Sensor',
      streamMinutesFresh: (json['streamMinutesFresh'] as num?)?.toInt() ?? 15,
      wearHours: (json['wearHours'] as num?)?.toInt() ?? 8,
      // Connections stored before this flag existed were all simulated.
      isSimulated: json['isSimulated'] as bool? ?? true,
    );
  }
}

class CgmStreamCard {
  const CgmStreamCard({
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

class GlucoseCommandMetric {
  const GlucoseCommandMetric({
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

class MealImpactCard {
  const MealImpactCard({
    required this.title,
    required this.timeLabel,
    required this.impactLabel,
    required this.summary,
    required this.accent,
  });

  final String title;
  final String timeLabel;
  final String impactLabel;
  final String summary;
  final Color accent;
}

class GlucoseActionCard {
  const GlucoseActionCard({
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

class GlucoseCommandSnapshot {
  const GlucoseCommandSnapshot({
    required this.stabilityScore,
    required this.stabilityLabel,
    required this.stabilitySummary,
    required this.signalTrustScore,
    required this.checkpointsToday,
    required this.cgmConnection,
    required this.cgmTrustScore,
    required this.cgmLiveValue,
    required this.metrics,
    required this.cgmCards,
    required this.mealImpacts,
    required this.actionCards,
    required this.recentCheckpoints,
  });

  final int stabilityScore;
  final String stabilityLabel;
  final String stabilitySummary;
  final int signalTrustScore;
  final int checkpointsToday;
  final CgmConnection? cgmConnection;
  final int cgmTrustScore;
  final int? cgmLiveValue;
  final List<GlucoseCommandMetric> metrics;
  final List<CgmStreamCard> cgmCards;
  final List<MealImpactCard> mealImpacts;
  final List<GlucoseActionCard> actionCards;
  final List<GlucoseCheckpoint> recentCheckpoints;
}
