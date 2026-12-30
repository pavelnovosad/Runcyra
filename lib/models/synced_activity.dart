import 'training_session.dart';
import 'split_data.dart';
import 'user_zones.dart';
import 'zone_data.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../services/training/split_derivation_service.dart';

/// Represents an activity synced from Strava via the backend
class SyncedActivity {
  final String id;
  final String stravaActivityId;
  final String name;
  final DateTime startDate;
  final ActivityType activityType;
  final String activityTypeLabel;
  final double distanceMeters;
  final Duration movingTime;
  final Duration elapsedTime;
  final double? elevationGain;
  final double? averageSpeed;
  final double? maxSpeed;
  final double? averageHeartRate;
  final double? maxHeartRate;
  final double? averagePower;
  final double? maxPower;
  final double? bestPace;
  final double? minElevation;
  final double? maxElevation;
  final double? totalElevationLoss;
  final List<LatLng> routePoints;
  final LatLng? startLatlng;
  final LatLng? endLatlng;
  final List<double>? heartRateBySecond;
  final List<double>? paceBySecond;
  final List<double>? speedBySecond;
  final List<double>? powerBySecond;
  final List<double>? tymeMinuteVolumeBySecond;
  final List<double>? tymeBreathRateBySecond;
  final List<double>? tymeTidalVolumeBySecond;
  final List<double>? elevationBySecond;
  final List<double>? distanceBySecond;
  final List<SyncedSplit>? splits;
  final SplitAnalysis? splitAnalysis;
  final bool isRace;
  final String? trainingTag;
  final int? sufferScore;
  final double? averageCadence;
  final double? averageGapPace;
  final String? gearId;
  final String? gearName;
  final String? deviceName;

  SyncedActivity({
    required this.id,
    required this.stravaActivityId,
    required this.name,
    required this.startDate,
    required this.activityType,
    required this.activityTypeLabel,
    required this.distanceMeters,
    required this.movingTime,
    required this.elapsedTime,
    this.elevationGain,
    this.averageSpeed,
    this.maxSpeed,
    this.averageHeartRate,
    this.maxHeartRate,
    this.averagePower,
    this.maxPower,
    this.bestPace,
    this.minElevation,
    this.maxElevation,
    this.totalElevationLoss,
    this.routePoints = const [],
    this.startLatlng,
    this.endLatlng,
    this.heartRateBySecond,
    this.paceBySecond,
    this.speedBySecond,
    this.powerBySecond,
    this.tymeMinuteVolumeBySecond,
    this.tymeBreathRateBySecond,
    this.tymeTidalVolumeBySecond,
    this.elevationBySecond,
    this.distanceBySecond,
    this.splits,
    this.splitAnalysis,
    this.isRace = false,
    this.trainingTag,
    this.sufferScore,
    this.averageCadence,
    this.averageGapPace,
    this.gearId,
    this.gearName,
    this.deviceName,
  });

  double get distanceKm => distanceMeters / 1000;

  /// Average pace in seconds per km
  double? get averagePaceSeconds {
    if (averageSpeed == null || averageSpeed == 0) return null;
    return 1000 / averageSpeed!;
  }

  String get formattedPace {
    final pace = averagePaceSeconds;
    if (pace == null) return '--:--';
    final mins = (pace / 60).floor();
    final secs = (pace % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  /// Convert to TrainingSession for use in existing UI
  TrainingSession toTrainingSession({UserZoneConfig? zoneConfig}) {
    final hrSeries = heartRateBySecond;
    final hrInts = hrSeries?.map((v) => v.round()).toList();
    final config = zoneConfig ?? UserZoneConfig.withDefaults();
    final resolvedSplits = splits;
    final resolvedSplitsData = _toSplitsData(resolvedSplits);

    int exertion = 5;
    if (sufferScore != null && sufferScore! > 0) {
      if (sufferScore! < 25) {
        exertion = 3;
      } else if (sufferScore! < 50) {
        exertion = 4;
      } else if (sufferScore! < 80) {
        exertion = 6;
      } else if (sufferScore! < 120) {
        exertion = 7;
      } else if (sufferScore! < 180) {
        exertion = 8;
      } else if (sufferScore! < 250) {
        exertion = 9;
      } else {
        exertion = 10;
      }
    }

    return TrainingSession(
      id: 'strava_$stravaActivityId',
      dateTime: startDate,
      distance: distanceKm,
      duration: movingTime,
      heartRateZone: _estimateHRZone(averageHeartRate, config),
      paceZone: _estimatePaceZone(averagePaceSeconds, config),
      perceivedExertion: exertion,
      notes: name,
      route: routePoints.isNotEmpty ? routePoints : null,
      averageHeartRate: averageHeartRate,
      maxHeartRate: maxHeartRate,
      averagePace: averagePaceSeconds != null
          ? averagePaceSeconds! / 60.0
          : null,
      bestPace: bestPace,
      elevationGain: elevationGain,
      minElevation: minElevation,
      maxElevation: maxElevation,
      totalElevationLoss: totalElevationLoss,
      activityType: activityType,
      activityTypeLabel: activityTypeLabel,
      isRace: isRace,
      trainingTag: trainingTag,
      equipmentId: gearId,
      externalGearId: (gearId != null && gearId!.trim().isNotEmpty)
          ? gearId!.trim()
          : null,
      externalGearName: (gearName != null && gearName!.trim().isNotEmpty)
          ? gearName!.trim()
          : null,
      splitsData: resolvedSplitsData,
      zoneBreakdown: hrInts != null && hrInts.isNotEmpty && maxHeartRate != null
          ? ZoneBreakdown.fromHRBySecond(hrInts, maxHeartRate!.round())
          : null,
      heartRateBySecond: heartRateBySecond,
      paceBySecond: paceBySecond,
      speedBySecond: speedBySecond,
      powerBySecond: powerBySecond,
      tymeMinuteVolumeBySecond: tymeMinuteVolumeBySecond,
      tymeBreathRateBySecond: tymeBreathRateBySecond,
      tymeTidalVolumeBySecond: tymeTidalVolumeBySecond,
      elevationBySecond: elevationBySecond,
      distanceBySecond: distanceBySecond,
      avgSpeed: averageSpeed != null ? averageSpeed! * 3.6 : null,
      maxSpeed: maxSpeed != null ? maxSpeed! * 3.6 : null,
      avgPower: averagePower?.toInt(),
      maxPower: maxPower?.toInt(),
    );
  }

  int _estimateHRZone(double? hr, UserZoneConfig config) {
    if (hr == null) return 3;
    for (final zone in config.hrZones) {
      if (hr >= zone.minBpm && hr < zone.maxBpm) {
        return zone.zone;
      }
    }
    if (config.hrZones.isEmpty) return 3;
    if (hr < config.hrZones.first.minBpm) return config.hrZones.first.zone;
    return config.hrZones.last.zone;
  }

  int _estimatePaceZone(double? pace, UserZoneConfig config) {
    if (pace == null) return 3;
    for (final zone in config.paceZones) {
      if (pace <= zone.minPace && pace > zone.maxPace) {
        return zone.zone;
      }
    }
    if (config.paceZones.isEmpty) return 3;
    if (pace > config.paceZones.first.minPace) {
      return config.paceZones.first.zone;
    }
    return config.paceZones.last.zone;
  }

  SplitsData? _toSplitsData(List<SyncedSplit>? resolvedSplits) {
    if (resolvedSplits == null || resolvedSplits.length <= 1) return null;

    final splitRows = resolvedSplits.map((s) => s.toSplit()).toList();
    final fastestSplitNumber = _resolveSplitNumber(
      splitAnalysis?.fastestSplit,
      resolvedSplits,
    );
    final slowestSplitNumber = _resolveSplitNumber(
      splitAnalysis?.slowestSplit,
      resolvedSplits,
    );

    final kmSplits = SplitsData(
      splits: splitRows,
      unit: SplitUnit.km,
      totalTime: movingTime,
      totalActiveTime: movingTime,
      totalDistance: distanceKm,
      averagePaceSecondsPerKm: averagePaceSeconds,
      fastestKmSeconds: splitAnalysis?.fastestSplit?['pace'],
      slowestKmSeconds: splitAnalysis?.slowestSplit?['pace'],
      fastestSplitNumber: fastestSplitNumber,
      slowestSplitNumber: slowestSplitNumber,
    );

    if (UnitPreferencesService.instance.isImperial) {
      if (distanceBySecond != null && distanceBySecond!.isNotEmpty) {
        final derived = const SplitDerivationService().derive(
          TrainingSession(
            id: 'strava_$stravaActivityId',
            dateTime: startDate,
            distance: distanceKm,
            duration: elapsedTime,
            movingTime: movingTime,
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 5,
            heartRateBySecond: heartRateBySecond,
            powerBySecond: powerBySecond,
            elevationBySecond: elevationBySecond,
            distanceBySecond: distanceBySecond,
          ),
          isImperial: true,
        );
        if (derived != null) return derived;
      }
      return SplitDerivationService.convertKmSplitsToMiles(kmSplits);
    }

    return kmSplits;
  }

  int? _resolveSplitNumber(
    Map<String, dynamic>? analysisSplit,
    List<SyncedSplit> resolvedSplits,
  ) {
    if (analysisSplit == null || resolvedSplits.isEmpty) {
      return null;
    }

    final number = analysisSplit['splitNumber'] ?? analysisSplit['number'];
    if (number is num) {
      return number.toInt();
    }

    final index = analysisSplit['index'];
    if (index is num) {
      final splitIndex = index.toInt();
      if (splitIndex >= 0 && splitIndex < resolvedSplits.length) {
        return resolvedSplits[splitIndex].splitNumber;
      }
    }

    return null;
  }

  factory SyncedActivity.fromJson(Map<String, dynamic> json) {
    return SyncedActivity(
      id: json['id'] as String,
      stravaActivityId: json['stravaActivityId'] as String,
      name: json['name'] as String? ?? 'Activity',
      startDate: _parseStartDate(
        json['startDate'] as String?,
        source: json['startDateSource'] as String?,
      ),
      activityType: ActivityTypeX.fromString(
        (json['activityType'] ?? json['sportType']) as String?,
      ),
      activityTypeLabel: _parseActivityTypeLabel(
        (json['activityTypeLabel'] ?? json['sportType'] ?? json['activityType'])
            as String?,
      ),
      distanceMeters: (json['distance'] as num?)?.toDouble() ?? 0,
      movingTime: Duration(seconds: (json['movingTime'] as int?) ?? 0),
      elapsedTime: Duration(seconds: (json['elapsedTime'] as int?) ?? 0),
      elevationGain: (json['totalElevationGain'] as num?)?.toDouble(),
      averageSpeed: (json['averageSpeed'] as num?)?.toDouble(),
      maxSpeed: (json['maxSpeed'] as num?)?.toDouble(),
      averageHeartRate: (json['averageHeartrate'] as num?)?.toDouble(),
      maxHeartRate: (json['maxHeartrate'] as num?)?.toDouble(),
      averagePower:
          (json['averagePower'] as num?)?.toDouble() ??
          (json['average_watts'] as num?)?.toDouble(),
      maxPower:
          (json['maxPower'] as num?)?.toDouble() ??
          (json['max_watts'] as num?)?.toDouble(),
      bestPace: (json['bestPace'] as num?)?.toDouble(),
      minElevation: (json['minElevation'] as num?)?.toDouble(),
      maxElevation: (json['maxElevation'] as num?)?.toDouble(),
      totalElevationLoss: (json['totalElevationLoss'] as num?)?.toDouble(),
      routePoints: _parseRoutePoints(json['routePoints']),
      startLatlng: _parseLatLng(json['startLatlng']),
      endLatlng: _parseLatLng(json['endLatlng']),
      heartRateBySecond: _parseDoubleList(json['heartRateBySecond']),
      paceBySecond: _parseDoubleList(json['paceBySecond']),
      speedBySecond: _parseDoubleList(json['speedBySecond']),
      powerBySecond: _parseDoubleList(json['powerBySecond']),
      tymeMinuteVolumeBySecond: _parseDoubleList(
        json['tymeMinuteVolumeBySecond'],
      ),
      tymeBreathRateBySecond: _parseDoubleList(json['tymeBreathRateBySecond']),
      tymeTidalVolumeBySecond: _parseDoubleList(
        json['tymeTidalVolumeBySecond'],
      ),
      elevationBySecond: _parseDoubleList(json['elevationBySecond']),
      distanceBySecond: _parseDoubleList(json['distanceBySecond']),
      splits: _parseSplits(json['splits']),
      splitAnalysis: json['splitAnalysis'] != null
          ? SplitAnalysis.fromJson(
              json['splitAnalysis'] as Map<String, dynamic>,
            )
          : null,
      isRace: (json['isRace'] as bool?) ?? (json['workout_type'] == 1),
      trainingTag:
          json['trainingTag'] as String? ??
          (json['workout_type'] == 1
              ? 'race'
              : json['workout_type'] == 2
              ? 'long_run'
              : json['workout_type'] == 3
              ? 'workout'
              : null),
      sufferScore:
          (json['sufferScore'] as num?)?.toInt() ??
          (json['suffer_score'] as num?)?.toInt(),
      averageCadence:
          (json['averageCadence'] as num?)?.toDouble() ??
          (json['average_cadence'] as num?)?.toDouble(),
      averageGapPace: (json['averageGapPace'] as num?)?.toDouble(),
      gearId: json['gearId']?.toString() ?? json['gear_id']?.toString(),
      gearName:
          json['gearName']?.toString() ??
          (json['gear'] is Map ? json['gear']['name']?.toString() : null),
      deviceName:
          json['deviceName']?.toString() ?? json['device_name']?.toString(),
    );
  }

  static String _parseActivityTypeLabel(String? type) {
    final trimmed = type?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return ActivityType.other.displayName;
    }

    final normalized = trimmed
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (match) => '${match.group(1)} ${match.group(2)}',
        )
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');

    return normalized
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }

  static DateTime _parseStartDate(String? value, {String? source}) {
    if (value == null || value.isEmpty) {
      return DateTime.now();
    }

    if (source == 'local') {
      final localValue = value.replaceFirst(
        RegExp(r'(Z|[+-]\d{2}:\d{2})$'),
        '',
      );
      return DateTime.parse(localValue);
    }

    final parsed = DateTime.parse(value);
    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  static List<LatLng> _parseRoutePoints(dynamic points) {
    if (points == null) return [];
    if (points is! List) return [];
    return points
        .map((p) => LatLng.fromJson(p as Map<String, dynamic>))
        .toList();
  }

  static LatLng? _parseLatLng(dynamic data) {
    if (data == null) return null;
    if (data is! Map<String, dynamic>) return null;
    return LatLng.fromJson(data);
  }

  static List<SyncedSplit>? _parseSplits(dynamic value) {
    if (value == null) return null;
    if (value is! List) return null;
    return value
        .whereType<Map>()
        .map((s) => SyncedSplit.fromJson(Map<String, dynamic>.from(s)))
        .toList();
  }

  static List<double>? _parseDoubleList(dynamic value) {
    if (value is! List) return null;
    return value
        .whereType<num>()
        .map((item) => item.toDouble())
        .toList(growable: false);
  }
}

/// Represents a single split within a synced activity
class SyncedSplit {
  final int splitNumber;
  final double distance; // in meters
  final Duration elapsedTime;
  final Duration? movingTime;
  final double? paceSeconds;
  final double? elevationDifference;
  final double? averageHeartRate;
  final double? avgSpeed;
  final int? avgPower;
  final double? cadence;

  SyncedSplit({
    required this.splitNumber,
    required this.distance,
    required this.elapsedTime,
    this.paceSeconds,
    this.elevationDifference,
    this.averageHeartRate,
    this.avgSpeed,
    this.avgPower,
    this.movingTime,
    this.cadence,
  });

  double get distanceKm => distance / 1000;

  String get formattedPace {
    if (paceSeconds == null) return '--:--';
    final mins = (paceSeconds! / 60).floor();
    final secs = (paceSeconds! % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  Split toSplit() {
    return Split(
      number: splitNumber,
      time: elapsedTime,
      distance: distanceKm,
      paceSecondsPerKm: paceSeconds,
      elevationChange: elevationDifference,
      avgHeartRate: averageHeartRate,
      cadence: cadence,
      avgSpeed: avgSpeed,
      avgPower: avgPower,
      activeTime: movingTime,
    );
  }

  factory SyncedSplit.fromJson(Map<String, dynamic> json) {
    return SyncedSplit(
      splitNumber: json['splitNumber'] as int,
      distance: (json['distance'] as num?)?.toDouble() ?? 0,
      elapsedTime: Duration(seconds: (json['elapsedTime'] as int?) ?? 0),
      movingTime: json['movingTime'] != null
          ? Duration(seconds: json['movingTime'] as int)
          : null,
      paceSeconds: (json['paceSeconds'] as num?)?.toDouble(),
      elevationDifference: (json['elevationDifference'] as num?)?.toDouble(),
      averageHeartRate: (json['averageHeartrate'] as num?)?.toDouble(),
      avgSpeed: (json['avgSpeed'] as num?)?.toDouble(),
      avgPower: json['avgPower'] as int?,
      cadence:
          (json['cadence'] as num?)?.toDouble() ??
          (json['average_cadence'] as num?)?.toDouble(),
    );
  }
}

/// Analysis of splits for an activity
class SplitAnalysis {
  final Map<String, dynamic>? fastestSplit;
  final Map<String, dynamic>? slowestSplit;
  final String? paceConsistency;
  final String? fatigueFactor;
  final String? splitTrend;

  SplitAnalysis({
    this.fastestSplit,
    this.slowestSplit,
    this.paceConsistency,
    this.fatigueFactor,
    this.splitTrend,
  });

  factory SplitAnalysis.fromJson(Map<String, dynamic> json) {
    return SplitAnalysis(
      fastestSplit: json['fastestSplit'] as Map<String, dynamic>?,
      slowestSplit: json['slowestSplit'] as Map<String, dynamic>?,
      paceConsistency: json['paceConsistency'] as String?,
      fatigueFactor: json['fatigueFactor'] as String?,
      splitTrend: json['splitTrend'] as String?,
    );
  }
}
