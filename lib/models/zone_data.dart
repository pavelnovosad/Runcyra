import 'package:flutter/material.dart';

/// Represents a time block spent in a specific zone
class ZoneTimeBlock {
  final int zone; // 1-5
  final Duration duration;
  final double? avgHeartRate;
  final double? avgPace; // seconds per km
  final String? description; // "warmup", "main set", "cooldown", "intervals"
  final int? startOffsetSeconds; // offset from session start

  const ZoneTimeBlock({
    required this.zone,
    required this.duration,
    this.avgHeartRate,
    this.avgPace,
    this.description,
    this.startOffsetSeconds,
  });

  Map<String, dynamic> toJson() => {
    'zone': zone,
    'duration': duration.inSeconds,
    'avgHeartRate': avgHeartRate,
    'avgPace': avgPace,
    'description': description,
    'startOffsetSeconds': startOffsetSeconds,
  };

  factory ZoneTimeBlock.fromJson(Map<String, dynamic> json) => ZoneTimeBlock(
    zone: json['zone'] as int,
    duration: Duration(seconds: json['duration'] as int),
    avgHeartRate: (json['avgHeartRate'] as num?)?.toDouble(),
    avgPace: (json['avgPace'] as num?)?.toDouble(),
    description: json['description'] as String?,
    startOffsetSeconds: json['startOffsetSeconds'] as int?,
  );

  ZoneTimeBlock copyWith({
    int? zone,
    Duration? duration,
    double? avgHeartRate,
    double? avgPace,
    String? description,
    int? startOffsetSeconds,
  }) {
    return ZoneTimeBlock(
      zone: zone ?? this.zone,
      duration: duration ?? this.duration,
      avgHeartRate: avgHeartRate ?? this.avgHeartRate,
      avgPace: avgPace ?? this.avgPace,
      description: description ?? this.description,
      startOffsetSeconds: startOffsetSeconds ?? this.startOffsetSeconds,
    );
  }
}

/// Complete zone breakdown for a training session
class ZoneBreakdown {
  final List<ZoneTimeBlock> blocks;
  final Duration totalTime;

  const ZoneBreakdown({required this.blocks, required this.totalTime});

  /// Get total time spent in each zone (1-5)
  Map<int, Duration> get zoneTotals {
    final totals = <int, Duration>{};
    for (int i = 1; i <= 5; i++) {
      totals[i] = Duration.zero;
    }
    for (final block in blocks) {
      totals[block.zone] = totals[block.zone]! + block.duration;
    }
    return totals;
  }

  /// Get percentage of time in each zone
  Map<int, double> get zonePercentages {
    if (totalTime.inSeconds == 0) {
      return {1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    }
    final totals = zoneTotals;
    return totals.map(
      (zone, duration) =>
          MapEntry(zone, duration.inSeconds / totalTime.inSeconds * 100),
    );
  }

  /// Get zone distribution as formatted strings
  String getZoneSummary() {
    final totals = zoneTotals;
    final parts = <String>[];
    for (int i = 1; i <= 5; i++) {
      if (totals[i]!.inSeconds > 0) {
        final mins = totals[i]!.inMinutes;
        parts.add('Z$i: ${mins}min');
      }
    }
    return parts.join(' • ');
  }

  Map<String, dynamic> toJson() => {
    'blocks': blocks.map((b) => b.toJson()).toList(),
    'totalTime': totalTime.inSeconds,
  };

  factory ZoneBreakdown.fromJson(Map<String, dynamic> json) => ZoneBreakdown(
    blocks: _parseBlocks(json['blocks']),
    totalTime: Duration(seconds: json['totalTime'] as int),
  );

  /// Create a simple single-zone breakdown (for sessions without detailed data)
  factory ZoneBreakdown.singleZone(int zone, Duration duration) {
    return ZoneBreakdown(
      blocks: [
        ZoneTimeBlock(zone: zone, duration: duration, description: 'Training'),
      ],
      totalTime: duration,
    );
  }

  /// Create from HR time series data (average zone per minute)
  factory ZoneBreakdown.fromHeartRateData(
    List<int> heartRateByMinute,
    int maxHR,
  ) {
    if (heartRateByMinute.isEmpty) {
      return const ZoneBreakdown(blocks: [], totalTime: Duration.zero);
    }

    final blocks = <ZoneTimeBlock>[];
    int currentZone = 0;
    int blockStartMinute = 0;

    for (int i = 0; i < heartRateByMinute.length; i++) {
      final hr = heartRateByMinute[i];
      final zone = _hrToZone(hr, maxHR);

      if (zone != currentZone) {
        if (currentZone > 0) {
          // Save previous block
          blocks.add(
            ZoneTimeBlock(
              zone: currentZone,
              duration: Duration(minutes: i - blockStartMinute),
              avgHeartRate: _avgHeartRate(
                heartRateByMinute,
                blockStartMinute,
                i,
              ),
              startOffsetSeconds: blockStartMinute * 60,
            ),
          );
        }
        currentZone = zone;
        blockStartMinute = i;
      }
    }

    // Add final block
    if (currentZone > 0) {
      blocks.add(
        ZoneTimeBlock(
          zone: currentZone,
          duration: Duration(
            minutes: heartRateByMinute.length - blockStartMinute,
          ),
          avgHeartRate: _avgHeartRate(
            heartRateByMinute,
            blockStartMinute,
            heartRateByMinute.length,
          ),
          startOffsetSeconds: blockStartMinute * 60,
        ),
      );
    }

    return ZoneBreakdown(
      blocks: blocks,
      totalTime: Duration(minutes: heartRateByMinute.length),
    );
  }

  /// Create from per-second HR data (more accurate)
  factory ZoneBreakdown.fromHRBySecond(List<int> heartRateBySecond, int maxHR) {
    if (heartRateBySecond.isEmpty) {
      return const ZoneBreakdown(blocks: [], totalTime: Duration.zero);
    }

    // Convert to minutes for block analysis
    final heartRateByMinute = <int>[];
    for (int i = 0; i < heartRateBySecond.length; i += 60) {
      final end = (i + 60).clamp(0, heartRateBySecond.length);
      int sum = 0;
      for (int j = i; j < end; j++) {
        sum += heartRateBySecond[j];
      }
      heartRateByMinute.add((sum / (end - i)).round());
    }

    if (heartRateByMinute.isEmpty) {
      return const ZoneBreakdown(blocks: [], totalTime: Duration.zero);
    }

    final blocks = <ZoneTimeBlock>[];
    int currentZone = 0;
    int blockStartMinute = 0;

    for (int i = 0; i < heartRateByMinute.length; i++) {
      final hr = heartRateByMinute[i];
      final zone = _hrToZone(hr, maxHR);

      if (zone != currentZone) {
        if (currentZone > 0) {
          blocks.add(
            ZoneTimeBlock(
              zone: currentZone,
              duration: Duration(minutes: i - blockStartMinute),
              avgHeartRate: _avgHeartRate(
                heartRateByMinute,
                blockStartMinute,
                i,
              ),
              startOffsetSeconds: blockStartMinute * 60,
            ),
          );
        }
        currentZone = zone;
        blockStartMinute = i;
      }
    }

    if (currentZone > 0) {
      blocks.add(
        ZoneTimeBlock(
          zone: currentZone,
          duration: Duration(
            minutes: heartRateByMinute.length - blockStartMinute,
          ),
          avgHeartRate: _avgHeartRate(
            heartRateByMinute,
            blockStartMinute,
            heartRateByMinute.length,
          ),
          startOffsetSeconds: blockStartMinute * 60,
        ),
      );
    }

    return ZoneBreakdown(
      blocks: blocks,
      totalTime: Duration(seconds: heartRateBySecond.length),
    );
  }

  static int _hrToZone(int hr, int maxHR) {
    final percentage = hr / maxHR;
    if (percentage >= 0.90) return 5;
    if (percentage >= 0.80) return 4;
    if (percentage >= 0.70) return 3;
    if (percentage >= 0.60) return 2;
    return 1;
  }

  static double _avgHeartRate(List<int> hrData, int start, int end) {
    if (start >= end) return 0;
    int sum = 0;
    for (int i = start; i < end; i++) {
      sum += hrData[i];
    }
    return sum / (end - start);
  }

  static List<ZoneTimeBlock> _parseBlocks(dynamic value) {
    if (value is! List) return <ZoneTimeBlock>[];
    return value
        .whereType<Map>()
        .map((b) => ZoneTimeBlock.fromJson(Map<String, dynamic>.from(b)))
        .toList();
  }
}

/// Zone configuration with custom thresholds
/// Represents distribution of time across a single zone
class ZoneDistribution {
  final int zone;
  final String name;
  final Duration duration;
  final double percentage; // 0-100
  final Color color;
  final String rangeLabel; // e.g., "114-133 bpm" or "5:00-6:00 /km"

  const ZoneDistribution({
    required this.zone,
    required this.name,
    required this.duration,
    required this.percentage,
    required this.color,
    required this.rangeLabel,
  });

  String get formattedDuration {
    final hours = duration.inHours;
    final mins = duration.inMinutes.remainder(60);
    final secs = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours}h ${mins}m';
    } else if (mins > 0) {
      return '${mins}m ${secs}s';
    }
    return '${secs}s';
  }
}

class ZoneConfig {
  final int zone;
  final String name;
  final Color color;
  final int minHRPercentage;
  final int maxHRPercentage;
  final String? minPaceSecondsPerKm; // null = not applicable
  final String? maxPaceSecondsPerKm;

  const ZoneConfig({
    required this.zone,
    required this.name,
    required this.color,
    required this.minHRPercentage,
    required this.maxHRPercentage,
    this.minPaceSecondsPerKm,
    this.maxPaceSecondsPerKm,
  });

  String get hrRange => '$minHRPercentage-$maxHRPercentage%';

  static const List<ZoneConfig> defaultZones = [
    ZoneConfig(
      zone: 1,
      name: 'Recovery',
      color: Color(0xFF2196F3), // Blue
      minHRPercentage: 50,
      maxHRPercentage: 60,
    ),
    ZoneConfig(
      zone: 2,
      name: 'Endurance',
      color: Color(0xFF4CAF50), // Green
      minHRPercentage: 60,
      maxHRPercentage: 70,
    ),
    ZoneConfig(
      zone: 3,
      name: 'Tempo',
      color: Color(0xFFFF9800), // Orange
      minHRPercentage: 70,
      maxHRPercentage: 80,
    ),
    ZoneConfig(
      zone: 4,
      name: 'Threshold',
      color: Color(0xFFF44336), // Red
      minHRPercentage: 80,
      maxHRPercentage: 90,
    ),
    ZoneConfig(
      zone: 5,
      name: 'VO2 Max',
      color: Color(0xFF9C27B0), // Purple
      minHRPercentage: 90,
      maxHRPercentage: 100,
    ),
  ];

  static ZoneConfig getZoneConfig(int zone) {
    return defaultZones.firstWhere(
      (z) => z.zone == zone,
      orElse: () => defaultZones[0],
    );
  }
}
