import '../utils/formatters.dart';

/// Represents a single split (lap) in a training session
class Split {
  final int number;
  final Duration time; // split time
  final double distance; // usually 1km or 1 mile
  final double? paceSecondsPerKm; // pace for this split
  final double? paceSecondsPerMile;
  final double? elevationChange; // positive = up, negative = down
  final double? avgHeartRate;
  final double? cadence;
  final double? avgSpeed; // NEW: km/h
  final int? avgPower; // NEW: watts
  final Duration? activeTime; // vs total time (includes pauses)
  final String? label; // "1km", "Mile 2", "Lap", etc.

  const Split({
    required this.number,
    required this.time,
    required this.distance,
    this.paceSecondsPerKm,
    this.paceSecondsPerMile,
    this.elevationChange,
    this.avgHeartRate,
    this.cadence,
    this.avgSpeed,
    this.avgPower,
    this.activeTime,
    this.label,
  });

  String get formattedPace {
    final pace = computedPaceSecondsPerKm;
    if (pace != null) {
      return formatPace(pace);
    }
    return '--:--';
  }

  String get formattedSpeed {
    final speed = computedAvgSpeedKmh;
    if (speed == null) return '--.-';
    return speed.toStringAsFixed(1);
  }

  double? get computedPaceSecondsPerKm {
    if (paceSecondsPerKm != null && paceSecondsPerKm! > 0) {
      return paceSecondsPerKm;
    }
    if (distance <= 0 || time.inSeconds <= 0) return null;
    return time.inSeconds / distance;
  }

  double? get computedAvgSpeedKmh {
    if (avgSpeed != null && avgSpeed! > 0) return avgSpeed;
    if (distance <= 0 || time.inSeconds <= 0) return null;
    return (distance / time.inSeconds) * 3600;
  }

  String get formattedTime {
    final mins = time.inMinutes;
    final secs = time.inSeconds.remainder(60);
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  static String formatPace(double secondsPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secondsPerKm,
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }

  Map<String, dynamic> toJson() => {
    'number': number,
    'time': time.inSeconds,
    'distance': distance,
    'paceSecondsPerKm': paceSecondsPerKm,
    'paceSecondsPerMile': paceSecondsPerMile,
    'elevationChange': elevationChange,
    'avgHeartRate': avgHeartRate,
    'cadence': cadence,
    'avgSpeed': avgSpeed,
    'avgPower': avgPower,
    'activeTime': activeTime?.inSeconds,
    'label': label,
  };

  factory Split.fromJson(Map<String, dynamic> json) => Split(
    number: json['number'] as int,
    time: Duration(seconds: json['time'] as int),
    distance: (json['distance'] as num).toDouble(),
    paceSecondsPerKm: (json['paceSecondsPerKm'] as num?)?.toDouble(),
    paceSecondsPerMile: (json['paceSecondsPerMile'] as num?)?.toDouble(),
    elevationChange: (json['elevationChange'] as num?)?.toDouble(),
    avgHeartRate: (json['avgHeartRate'] as num?)?.toDouble(),
    cadence: (json['cadence'] as num?)?.toDouble(),
    avgSpeed: (json['avgSpeed'] as num?)?.toDouble(),
    avgPower: json['avgPower'] as int?,
    activeTime: json['activeTime'] != null
        ? Duration(seconds: json['activeTime'] as int)
        : null,
    label: json['label'] as String?,
  );

  Split copyWith({
    int? number,
    Duration? time,
    double? distance,
    double? paceSecondsPerKm,
    double? paceSecondsPerMile,
    double? elevationChange,
    double? avgHeartRate,
    double? cadence,
    Duration? activeTime,
    String? label,
  }) {
    return Split(
      number: number ?? this.number,
      time: time ?? this.time,
      distance: distance ?? this.distance,
      paceSecondsPerKm: paceSecondsPerKm ?? this.paceSecondsPerKm,
      paceSecondsPerMile: paceSecondsPerMile ?? this.paceSecondsPerMile,
      elevationChange: elevationChange ?? this.elevationChange,
      avgHeartRate: avgHeartRate ?? this.avgHeartRate,
      cadence: cadence ?? this.cadence,
      activeTime: activeTime ?? this.activeTime,
      label: label ?? this.label,
    );
  }
}

/// Complete splits data for a training session
class SplitsData {
  final List<Split> splits;
  final SplitUnit unit; // km or mile
  final Duration totalTime;
  final Duration totalActiveTime; // moving time
  final double totalDistance;
  final double? averagePaceSecondsPerKm;
  final double? averagePaceSecondsPerMile;
  final double? averageSpeedKmh;
  final double? fastestKmSeconds;
  final double? slowestKmSeconds;
  final int? fastestSplitNumber;
  final int? slowestSplitNumber;

  const SplitsData({
    required this.splits,
    required this.unit,
    required this.totalTime,
    required this.totalActiveTime,
    required this.totalDistance,
    this.averagePaceSecondsPerKm,
    this.averagePaceSecondsPerMile,
    this.averageSpeedKmh,
    this.fastestKmSeconds,
    this.slowestKmSeconds,
    this.fastestSplitNumber,
    this.slowestSplitNumber,
  });

  String get formattedAveragePace {
    final pace = unit == SplitUnit.km
        ? computedAveragePaceSecondsPerKm
        : computedAveragePaceSecondsPerMile;
    if (pace != null) {
      return Split.formatPace(pace);
    }
    return '--:--';
  }

  String get formattedAverageSpeed {
    final speed = computedAverageSpeedKmh;
    if (speed == null) return '--.-';
    return speed.toStringAsFixed(1);
  }

  String get formattedFastestPace {
    if (fastestKmSeconds != null) {
      return Split.formatPace(fastestKmSeconds!);
    }
    return '--:--';
  }

  double? get computedAveragePaceSecondsPerKm {
    if (averagePaceSecondsPerKm != null && averagePaceSecondsPerKm! > 0) {
      return averagePaceSecondsPerKm;
    }
    if (totalDistance <= 0 || effectiveActiveSeconds <= 0) return null;
    final pacePerUnit = effectiveActiveSeconds / totalDistance;
    return unit == SplitUnit.km ? pacePerUnit : pacePerUnit / 1.60934;
  }

  double? get computedAveragePaceSecondsPerMile {
    if (averagePaceSecondsPerMile != null && averagePaceSecondsPerMile! > 0) {
      return averagePaceSecondsPerMile;
    }
    if (totalDistance <= 0 || effectiveActiveSeconds <= 0) return null;
    final pacePerUnit = effectiveActiveSeconds / totalDistance;
    return unit == SplitUnit.mile ? pacePerUnit : pacePerUnit * 1.60934;
  }

  double? get computedAverageSpeedKmh {
    if (averageSpeedKmh != null && averageSpeedKmh! > 0) return averageSpeedKmh;
    if (totalDistance <= 0 || effectiveActiveSeconds <= 0) return null;
    return (totalDistance / effectiveActiveSeconds) * 3600;
  }

  double get effectiveActiveSeconds {
    final active = totalActiveTime.inSeconds;
    if (active > 0) return active.toDouble();
    return totalTime.inSeconds.toDouble();
  }

  Duration get activeVsTotalDifference => totalTime - totalActiveTime;

  Map<String, dynamic> toJson() => {
    'splits': splits.map((s) => s.toJson()).toList(),
    'unit': unit.name,
    'totalTime': totalTime.inSeconds,
    'totalActiveTime': totalActiveTime.inSeconds,
    'totalDistance': totalDistance,
    'averagePaceSecondsPerKm': averagePaceSecondsPerKm,
    'averagePaceSecondsPerMile': averagePaceSecondsPerMile,
    'averageSpeedKmh': averageSpeedKmh,
    'fastestKmSeconds': fastestKmSeconds,
    'slowestKmSeconds': slowestKmSeconds,
    'fastestSplitNumber': fastestSplitNumber,
    'slowestSplitNumber': slowestSplitNumber,
  };

  factory SplitsData.fromJson(Map<String, dynamic> json) {
    final splitsList = _parseSplits(json['splits']);

    // Calculate fastest/slowest
    double? fastest;
    double? slowest;
    int? fastestNum;
    int? slowestNum;

    for (final split in splitsList) {
      final pace = split.computedPaceSecondsPerKm;
      if (pace != null) {
        if (fastest == null || pace < fastest) {
          fastest = pace;
          fastestNum = split.number;
        }
        if (slowest == null || pace > slowest) {
          slowest = pace;
          slowestNum = split.number;
        }
      }
    }

    return SplitsData(
      splits: splitsList,
      unit: json['unit'] == 'mile' ? SplitUnit.mile : SplitUnit.km,
      totalTime: Duration(seconds: json['totalTime'] as int),
      totalActiveTime: Duration(seconds: json['totalActiveTime'] as int),
      totalDistance: (json['totalDistance'] as num).toDouble(),
      averagePaceSecondsPerKm: (json['averagePaceSecondsPerKm'] as num?)
          ?.toDouble(),
      averagePaceSecondsPerMile: (json['averagePaceSecondsPerMile'] as num?)
          ?.toDouble(),
      averageSpeedKmh: (json['averageSpeedKmh'] as num?)?.toDouble(),
      fastestKmSeconds: fastest,
      slowestKmSeconds: slowest,
      fastestSplitNumber: fastestNum,
      slowestSplitNumber: slowestNum,
    );
  }

  static List<Split> _parseSplits(dynamic value) {
    if (value is! List) return <Split>[];
    return value
        .whereType<Map>()
        .map((s) => Split.fromJson(Map<String, dynamic>.from(s)))
        .toList();
  }

  /// Create from list of split times and distances
  factory SplitsData.create({
    required List<Split> splits,
    required SplitUnit unit,
    required Duration totalTime,
    required double totalDistance,
  }) {
    // Calculate totals
    Duration totalActiveTime = Duration.zero;
    double? fastest;
    double? slowest;
    int? fastestNum;
    int? slowestNum;

    for (final split in splits) {
      totalActiveTime += split.activeTime ?? split.time;

      final pace = split.computedPaceSecondsPerKm;
      if (pace != null) {
        if (fastest == null || pace < fastest) {
          fastest = pace;
          fastestNum = split.number;
        }
        if (slowest == null || pace > slowest) {
          slowest = pace;
          slowestNum = split.number;
        }
      }
    }

    final activeSeconds = totalActiveTime.inSeconds;
    final pacePerUnit = totalDistance > 0 && activeSeconds > 0
        ? activeSeconds / totalDistance
        : null;
    final avgPaceKm = pacePerUnit == null
        ? null
        : (unit == SplitUnit.km ? pacePerUnit : pacePerUnit / 1.60934);
    final avgPaceMile = pacePerUnit == null
        ? null
        : (unit == SplitUnit.mile ? pacePerUnit : pacePerUnit * 1.60934);
    final totalDistanceKm = unit == SplitUnit.mile
        ? totalDistance * 1.60934
        : totalDistance;
    final avgSpeedKmh = totalDistanceKm > 0 && activeSeconds > 0
        ? (totalDistanceKm / activeSeconds) * 3600
        : null;

    return SplitsData(
      splits: splits,
      unit: unit,
      totalTime: totalTime,
      totalActiveTime: totalActiveTime,
      totalDistance: totalDistance,
      averagePaceSecondsPerKm: avgPaceKm,
      averagePaceSecondsPerMile: avgPaceMile,
      averageSpeedKmh: avgSpeedKmh,
      fastestKmSeconds: fastest,
      slowestKmSeconds: slowest,
      fastestSplitNumber: fastestNum,
      slowestSplitNumber: slowestNum,
    );
  }
}

enum SplitUnit { km, mile }
