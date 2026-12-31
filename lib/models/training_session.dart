import 'zone_data.dart';
import 'split_data.dart';

enum ActivityType {
  running,
  trailRunning,
  treadmill,
  walking,
  hiking,
  cycling,
  mountainBiking,
  swimming,
  rowing,
  elliptical,
  skiing,
  snowboarding,
  skating,
  soccer,
  strengthTraining,
  yoga,
  workout,
  other,
}

extension ActivityTypeX on ActivityType {
  static ActivityType fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'run':
      case 'running':
        return ActivityType.running;
      case 'trailrun':
      case 'trailrunning':
      case 'trail_running':
      case 'trail-running':
      case 'trail running':
        return ActivityType.trailRunning;
      case 'treadmill':
      case 'indoor_run':
      case 'indoor_running':
      case 'indoorrun':
      case 'indoorrunning':
      case 'indoor run':
        return ActivityType.treadmill;
      case 'walk':
      case 'walking':
        return ActivityType.walking;
      case 'hike':
      case 'hiking':
      case 'backcountryhike':
      case 'backcountry_hike':
      case 'backcountry-hike':
        return ActivityType.hiking;
      case 'ride':
      case 'cycling':
      case 'bike':
      case 'bikeride':
      case 'bike_ride':
      case 'bike-ride':
        return ActivityType.cycling;
      case 'mountainbike':
      case 'mountainbiking':
      case 'mountain_bike':
      case 'mountain-bike':
      case 'mountain biking':
      case 'mtb':
        return ActivityType.mountainBiking;
      case 'swim':
      case 'swimming':
        return ActivityType.swimming;
      case 'rowing':
      case 'row':
        return ActivityType.rowing;
      case 'elliptical':
        return ActivityType.elliptical;
      case 'ski':
      case 'skiing':
      case 'alpineski':
      case 'nordicski':
      case 'backcountryski':
        return ActivityType.skiing;
      case 'snowboard':
      case 'snowboarding':
        return ActivityType.snowboarding;
      case 'iceskate':
      case 'inlineskate':
      case 'rollerski':
      case 'roller_ski':
      case 'roller-ski':
      case 'skating':
        return ActivityType.skating;
      case 'soccer':
      case 'football':
        return ActivityType.soccer;
      case 'weighttraining':
      case 'weight_training':
      case 'weight-training':
      case 'strengthtraining':
      case 'strength_training':
      case 'strength-training':
      case 'strength':
      case 'gym':
        return ActivityType.strengthTraining;
      case 'yoga':
        return ActivityType.yoga;
      case 'workout':
      case 'crossfit':
      case 'hiit':
        return ActivityType.workout;
      default:
        return ActivityType.other;
    }
  }

  String get storageKey => name;

  bool get isCyclingLike =>
      this == ActivityType.cycling || this == ActivityType.mountainBiking;

  bool get isIndoor => this == ActivityType.treadmill;

  bool get isRunningLike =>
      this == ActivityType.running ||
      this == ActivityType.trailRunning ||
      this == ActivityType.treadmill ||
      this == ActivityType.walking ||
      this == ActivityType.hiking;

  bool get usesPace => isRunningLike;

  String get displayName {
    switch (this) {
      case ActivityType.running:
        return 'Running';
      case ActivityType.trailRunning:
        return 'Trail Running';
      case ActivityType.treadmill:
        return 'Treadmill';
      case ActivityType.walking:
        return 'Walking';
      case ActivityType.hiking:
        return 'Hiking';
      case ActivityType.cycling:
        return 'Cycling';
      case ActivityType.mountainBiking:
        return 'Mountain Biking';
      case ActivityType.swimming:
        return 'Swimming';
      case ActivityType.rowing:
        return 'Rowing';
      case ActivityType.elliptical:
        return 'Elliptical';
      case ActivityType.skiing:
        return 'Skiing';
      case ActivityType.snowboarding:
        return 'Snowboarding';
      case ActivityType.skating:
        return 'Skating';
      case ActivityType.soccer:
        return 'Soccer';
      case ActivityType.strengthTraining:
        return 'Strength Training';
      case ActivityType.yoga:
        return 'Yoga';
      case ActivityType.workout:
        return 'Workout';
      case ActivityType.other:
        return 'Other';
    }
  }
}

class TrainingSession {
  final String id;
  final DateTime dateTime;
  final double distance; // in kilometers
  final Duration duration;
  final Duration movingTime; // NEW: excludes stopped periods
  final int heartRateZone; // 1-5 (primary/avg zone)
  final int paceZone; // 1-5 (based on pace per km/mile)
  final int perceivedExertion; // 1-10 scale (Borg scale)
  final String? notes;
  final List<LatLng>? route; // GPS coordinates for map data
  final double? averageHeartRate; // optional
  final double? maxHeartRate; // optional
  final double? averagePace; // min per km or mile
  final double? bestPace; // NEW: best pace (lowest sec/km)
  final double? averageGapPace; // Grade Adjusted Pace (min per km)
  final double? elevationGain; // in meters
  final double? minElevation; // NEW: minimum elevation
  final double? maxElevation; // NEW: maximum elevation
  final double? totalElevationLoss; // NEW: total descent
  final ActivityType activityType;
  final String? activityTypeLabel;
  final bool isRace;
  final String? trainingTag;
  final String? equipmentId; // linked equipment (shoes, bike)
  final String? externalGearId; // raw external gear ID (e.g. Strava gear_id)
  final String? externalGearName; // human-readable external gear name if known
  final ZoneBreakdown? zoneBreakdown; // detailed zone time blocks
  final SplitsData? splitsData; // splits (laps) data
  // Time-series data for graphs (stored as JSON-compatible lists)
  final List<double>? heartRateBySecond; // HR value per second
  final List<double>? paceBySecond; // pace value per second (running)
  final List<double>? speedBySecond; // NEW: speed km/h per second (cycling)
  final List<double>? powerBySecond; // NEW: power watts per second
  final List<double>? tymeMinuteVolumeBySecond; // Tymewear minute volume
  final List<double>? tymeBreathRateBySecond; // Tymewear breath rate
  final List<double>? tymeTidalVolumeBySecond; // Tymewear tidal volume
  final List<double>? elevationBySecond; // elevation per second
  final List<double>? distanceBySecond; // NEW: cumulative distance per second
  final List<int>? routePointOffsetsSeconds;
  final List<int>? routeSegmentBreakIndices;
  final double? avgSpeed; // NEW: average speed km/h
  final double? maxSpeed; // NEW: max speed km/h
  final int? avgPower; // NEW: average watts
  final int? maxPower; // NEW: max watts
  final double? leftFootstrikeRatio; // NEW: Smart Insoles Left foot percentage
  final int? groundContactTimeMs; // NEW: Smart Insoles Ground Contact Time (ms)

  TrainingSession({
    required this.id,
    required this.dateTime,
    required this.distance,
    required this.duration,
    Duration? movingTime,
    required this.heartRateZone,
    required this.paceZone,
    required this.perceivedExertion,
    this.notes,
    this.route,
    this.averageHeartRate,
    this.maxHeartRate,
    this.averagePace,
    this.bestPace,
    this.averageGapPace,
    this.elevationGain,
    this.minElevation,
    this.maxElevation,
    this.totalElevationLoss,
    this.activityType = ActivityType.running,
    this.activityTypeLabel,
    this.isRace = false,
    this.trainingTag,
    this.equipmentId,
    this.externalGearId,
    this.externalGearName,
    this.zoneBreakdown,
    this.splitsData,
    this.heartRateBySecond,
    this.paceBySecond,
    this.speedBySecond,
    this.powerBySecond,
    this.tymeMinuteVolumeBySecond,
    this.tymeBreathRateBySecond,
    this.tymeTidalVolumeBySecond,
    this.elevationBySecond,
    this.distanceBySecond,
    this.routePointOffsetsSeconds,
    this.routeSegmentBreakIndices,
    this.avgSpeed,
    this.maxSpeed,
    this.avgPower,
    this.maxPower,
    this.leftFootstrikeRatio,
    this.groundContactTimeMs,
  }) : movingTime = movingTime ?? duration;

  /// Canonicalizes a raw average pace value to **minutes per kilometer**.
  ///
  /// Legacy persisted sessions (and some old sync writers) stored seconds per km
  /// (e.g. `300.0` for `5:00 /km`). Any finite value above `40.0` is treated as
  /// legacy seconds/km and divided by `60.0`.
  static double? normalizeAveragePaceMinutesPerKm(double? raw) {
    if (raw == null || !raw.isFinite || raw <= 0) return null;
    return raw > 40.0 ? raw / 60.0 : raw;
  }

  /// Average pace normalized to **minutes per kilometer** (`min/km`).
  double? get averagePaceMinutesPerKm =>
      normalizeAveragePaceMinutesPerKm(averagePace);

  /// Average pace normalized to **seconds per kilometer** (`sec/km`).
  double? get averagePaceSecondsPerKm {
    final minPerKm = averagePaceMinutesPerKm;
    return minPerKm != null ? minPerKm * 60.0 : null;
  }

  TrainingSession copyWith({
    String? id,
    DateTime? dateTime,
    double? distance,
    Duration? duration,
    Duration? movingTime,
    int? heartRateZone,
    int? paceZone,
    int? perceivedExertion,
    String? notes,
    List<LatLng>? route,
    double? averageHeartRate,
    double? maxHeartRate,
    double? averagePace,
    double? bestPace,
    double? averageGapPace,
    double? elevationGain,
    double? minElevation,
    double? maxElevation,
    double? totalElevationLoss,
    ActivityType? activityType,
    String? activityTypeLabel,
    bool? isRace,
    String? trainingTag,
    String? equipmentId,
    String? externalGearId,
    String? externalGearName,
    ZoneBreakdown? zoneBreakdown,
    SplitsData? splitsData,
    List<double>? heartRateBySecond,
    List<double>? paceBySecond,
    List<double>? speedBySecond,
    List<double>? powerBySecond,
    List<double>? tymeMinuteVolumeBySecond,
    List<double>? tymeBreathRateBySecond,
    List<double>? tymeTidalVolumeBySecond,
    List<double>? elevationBySecond,
    List<double>? distanceBySecond,
    List<int>? routePointOffsetsSeconds,
    List<int>? routeSegmentBreakIndices,
    double? avgSpeed,
    double? maxSpeed,
    int? avgPower,
    int? maxPower,
    double? leftFootstrikeRatio,
    int? groundContactTimeMs,
    bool clearNotes = false,
    bool clearRoute = false,
    bool clearTrainingTag = false,
    bool clearEquipmentId = false,
    bool clearExternalGearId = false,
    bool clearExternalGearName = false,
    bool clearSplitsData = false,
    bool clearZoneBreakdown = false,
    bool clearTelemetryStreams = false,
  }) {
    return TrainingSession(
      id: id ?? this.id,
      dateTime: dateTime ?? this.dateTime,
      distance: distance ?? this.distance,
      duration: duration ?? this.duration,
      movingTime: movingTime ?? this.movingTime,
      heartRateZone: heartRateZone ?? this.heartRateZone,
      paceZone: paceZone ?? this.paceZone,
      perceivedExertion: perceivedExertion ?? this.perceivedExertion,
      notes: clearNotes ? null : (notes ?? this.notes),
      route: clearRoute ? null : (route ?? this.route),
      averageHeartRate: averageHeartRate ?? this.averageHeartRate,
      maxHeartRate: maxHeartRate ?? this.maxHeartRate,
      averagePace: averagePace ?? this.averagePace,
      bestPace: bestPace ?? this.bestPace,
      averageGapPace: averageGapPace ?? this.averageGapPace,
      elevationGain: elevationGain ?? this.elevationGain,
      minElevation: minElevation ?? this.minElevation,
      maxElevation: maxElevation ?? this.maxElevation,
      totalElevationLoss: totalElevationLoss ?? this.totalElevationLoss,
      activityType: activityType ?? this.activityType,
      activityTypeLabel: activityTypeLabel ?? this.activityTypeLabel,
      isRace: isRace ?? this.isRace,
      trainingTag: clearTrainingTag ? null : (trainingTag ?? this.trainingTag),
      equipmentId: clearEquipmentId ? null : (equipmentId ?? this.equipmentId),
      externalGearId: clearExternalGearId
          ? null
          : (externalGearId ?? this.externalGearId),
      externalGearName: clearExternalGearName
          ? null
          : (externalGearName ?? this.externalGearName),
      zoneBreakdown: clearZoneBreakdown
          ? null
          : (zoneBreakdown ?? this.zoneBreakdown),
      splitsData: clearSplitsData ? null : (splitsData ?? this.splitsData),
      heartRateBySecond: clearTelemetryStreams
          ? null
          : (heartRateBySecond ?? this.heartRateBySecond),
      paceBySecond: clearTelemetryStreams
          ? null
          : (paceBySecond ?? this.paceBySecond),
      speedBySecond: clearTelemetryStreams
          ? null
          : (speedBySecond ?? this.speedBySecond),
      powerBySecond: clearTelemetryStreams
          ? null
          : (powerBySecond ?? this.powerBySecond),
      tymeMinuteVolumeBySecond: clearTelemetryStreams
          ? null
          : (tymeMinuteVolumeBySecond ?? this.tymeMinuteVolumeBySecond),
      tymeBreathRateBySecond: clearTelemetryStreams
          ? null
          : (tymeBreathRateBySecond ?? this.tymeBreathRateBySecond),
      tymeTidalVolumeBySecond: clearTelemetryStreams
          ? null
          : (tymeTidalVolumeBySecond ?? this.tymeTidalVolumeBySecond),
      elevationBySecond: clearTelemetryStreams
          ? null
          : (elevationBySecond ?? this.elevationBySecond),
      distanceBySecond: clearTelemetryStreams
          ? null
          : (distanceBySecond ?? this.distanceBySecond),
      routePointOffsetsSeconds: (clearRoute || clearTelemetryStreams)
          ? null
          : (routePointOffsetsSeconds ?? this.routePointOffsetsSeconds),
      routeSegmentBreakIndices: (clearRoute || clearTelemetryStreams)
          ? null
          : (routeSegmentBreakIndices ?? this.routeSegmentBreakIndices),
      avgSpeed: avgSpeed ?? this.avgSpeed,
      maxSpeed: maxSpeed ?? this.maxSpeed,
      avgPower: avgPower ?? this.avgPower,
      maxPower: maxPower ?? this.maxPower,
      leftFootstrikeRatio: leftFootstrikeRatio ?? this.leftFootstrikeRatio,
      groundContactTimeMs: groundContactTimeMs ?? this.groundContactTimeMs,
    );
  }

  String get displayTitle {
    final trimmedNotes = notes?.trim();
    if (trimmedNotes != null && trimmedNotes.isNotEmpty) {
      return trimmedNotes;
    }

    final trimmedLabel = activityTypeLabel?.trim();
    if (trimmedLabel != null && trimmedLabel.isNotEmpty) {
      return trimmedLabel;
    }

    return activityType.displayName;
  }

  factory TrainingSession.fromJson(Map<String, dynamic> json) {
    return TrainingSession(
      id: json['id'] as String,
      dateTime: _parseDateTime(json['dateTime'] as String?),
      distance: (json['distance'] as num).toDouble(),
      duration: Duration(seconds: json['duration'] as int),
      movingTime: json['movingTime'] != null
          ? Duration(seconds: json['movingTime'] as int)
          : null,
      heartRateZone: json['heartRateZone'] as int,
      paceZone: json['paceZone'] as int,
      perceivedExertion: json['perceivedExertion'] as int,
      notes: json['notes'] as String?,
      route: _parseRoute(json['route']),
      averageHeartRate: json['averageHeartRate'] != null
          ? (json['averageHeartRate'] as num).toDouble()
          : null,
      maxHeartRate: json['maxHeartRate'] != null
          ? (json['maxHeartRate'] as num).toDouble()
          : null,
      averagePace: normalizeAveragePaceMinutesPerKm(
        json['averagePace'] != null
            ? (json['averagePace'] as num).toDouble()
            : null,
      ),
      bestPace: json['bestPace'] != null
          ? (json['bestPace'] as num).toDouble()
          : null,
      averageGapPace: json['averageGapPace'] != null
          ? (json['averageGapPace'] as num).toDouble()
          : null,
      elevationGain: json['elevationGain'] != null
          ? (json['elevationGain'] as num).toDouble()
          : null,
      minElevation: json['minElevation'] != null
          ? (json['minElevation'] as num).toDouble()
          : null,
      maxElevation: json['maxElevation'] != null
          ? (json['maxElevation'] as num).toDouble()
          : null,
      totalElevationLoss: json['totalElevationLoss'] != null
          ? (json['totalElevationLoss'] as num).toDouble()
          : null,
      activityType: ActivityTypeX.fromString(json['activityType'] as String?),
      activityTypeLabel: json['activityTypeLabel'] as String?,
      isRace:
          json['isRace'] as bool? ??
          _deriveIsRaceFromTrainingTag(json['trainingTag'] as String?),
      trainingTag: json['trainingTag'] as String?,
      equipmentId: json['equipmentId'] as String?,
      externalGearId: json['externalGearId'] as String?,
      externalGearName: json['externalGearName'] as String?,
      zoneBreakdown: json['zoneBreakdown'] != null
          ? ZoneBreakdown.fromJson(
              json['zoneBreakdown'] as Map<String, dynamic>,
            )
          : null,
      splitsData: json['splitsData'] != null
          ? SplitsData.fromJson(json['splitsData'] as Map<String, dynamic>)
          : null,
      heartRateBySecond: _parseDoubleList(json['heartRateBySecond']),
      paceBySecond: _parseDoubleList(json['paceBySecond']),
      speedBySecond: _parseDoubleList(json['speedBySecond']),
      elevationBySecond: _parseDoubleList(json['elevationBySecond']),
      powerBySecond: _parseDoubleList(json['powerBySecond']),
      tymeMinuteVolumeBySecond: _parseDoubleList(
        json['tymeMinuteVolumeBySecond'],
      ),
      tymeBreathRateBySecond: _parseDoubleList(json['tymeBreathRateBySecond']),
      tymeTidalVolumeBySecond: _parseDoubleList(
        json['tymeTidalVolumeBySecond'],
      ),
      distanceBySecond: _parseDoubleList(json['distanceBySecond']),
      routePointOffsetsSeconds: _parseIntList(json['routePointOffsetsSeconds']),
      routeSegmentBreakIndices: _parseIntList(json['routeSegmentBreakIndices']),
      avgSpeed: json['avgSpeed'] != null
          ? (json['avgSpeed'] as num).toDouble()
          : null,
      maxSpeed: json['maxSpeed'] != null
          ? (json['maxSpeed'] as num).toDouble()
          : null,
      avgPower: json['avgPower'] as int?,
      maxPower: json['maxPower'] as int?,
      leftFootstrikeRatio: json['leftFootstrikeRatio'] != null
          ? (json['leftFootstrikeRatio'] as num).toDouble()
          : null,
      groundContactTimeMs: json['groundContactTimeMs'] as int?,
    );
  }

  static List<LatLng>? _parseRoute(dynamic value) {
    if (value is! List) return null;
    return value.whereType<Map>().map((point) {
      final map = Map<String, dynamic>.from(point);
      return LatLng(
        latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      );
    }).toList();
  }

  static List<double>? _parseDoubleList(dynamic value) {
    if (value is! List) return null;
    return value
        .whereType<num>()
        .map((item) => item.toDouble())
        .toList(growable: false);
  }

  static List<int>? _parseIntList(dynamic value) {
    if (value is! List) return null;
    return value
        .whereType<num>()
        .map((item) => item.toInt())
        .toList(growable: false);
  }

  static DateTime _parseDateTime(String? value) {
    if (value == null || value.isEmpty) {
      return DateTime.now();
    }

    final parsed = DateTime.parse(value);
    return parsed.isUtc ? parsed.toLocal() : parsed;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dateTime': dateTime.toIso8601String(),
      'distance': distance,
      'duration': duration.inSeconds,
      'movingTime': movingTime.inSeconds,
      'heartRateZone': heartRateZone,
      'paceZone': paceZone,
      'perceivedExertion': perceivedExertion,
      'notes': notes,
      'route': route
          ?.map(
            (point) => {
              'latitude': point.latitude,
              'longitude': point.longitude,
            },
          )
          .toList(),
      'averageHeartRate': averageHeartRate,
      'maxHeartRate': maxHeartRate,
      'averagePace': averagePace,
      'bestPace': bestPace,
      'averageGapPace': averageGapPace,
      'elevationGain': elevationGain,
      'minElevation': minElevation,
      'maxElevation': maxElevation,
      'totalElevationLoss': totalElevationLoss,
      'activityType': activityType.storageKey,
      'activityTypeLabel': activityTypeLabel,
      'isRace': isRace,
      'trainingTag': trainingTag,
      'equipmentId': equipmentId,
      if (externalGearId != null) 'externalGearId': externalGearId,
      if (externalGearName != null) 'externalGearName': externalGearName,
      'zoneBreakdown': zoneBreakdown?.toJson(),
      'splitsData': splitsData?.toJson(),
      'heartRateBySecond': heartRateBySecond,
      'paceBySecond': paceBySecond,
      'speedBySecond': speedBySecond,
      'elevationBySecond': elevationBySecond,
      'powerBySecond': powerBySecond,
      'tymeMinuteVolumeBySecond': tymeMinuteVolumeBySecond,
      'tymeBreathRateBySecond': tymeBreathRateBySecond,
      'tymeTidalVolumeBySecond': tymeTidalVolumeBySecond,
      'distanceBySecond': distanceBySecond,
      'routePointOffsetsSeconds': routePointOffsetsSeconds,
      'routeSegmentBreakIndices': routeSegmentBreakIndices,
      'avgSpeed': avgSpeed,
      'maxSpeed': maxSpeed,
      'avgPower': avgPower,
      'maxPower': maxPower,
      'leftFootstrikeRatio': leftFootstrikeRatio,
      'groundContactTimeMs': groundContactTimeMs,
    };
  }

  String get resolvedActivityLabel =>
      activityTypeLabel?.trim().isNotEmpty == true
      ? activityTypeLabel!.trim()
      : activityType.displayName;

  String? get resolvedTrainingTag {
    final trimmed = trainingTag?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed;
    }
    return isRace ? 'Race' : null;
  }

  static bool _deriveIsRaceFromTrainingTag(String? value) {
    final normalized = value?.trim().toLowerCase();
    return normalized == 'race' ||
        normalized == 'zavod' ||
        normalized == 'závod';
  }

  // Helper method to get zone description
  String getHeartRateZoneDescription() {
    switch (heartRateZone) {
      case 1:
        return 'Very Light (50-60% HRmax)';
      case 2:
        return 'Light (60-70% HRmax)';
      case 3:
        return 'Moderate (70-80% HRmax)';
      case 4:
        return 'Hard (80-90% HRmax)';
      case 5:
        return 'Maximum (90-100% HRmax)';
      default:
        return 'Unknown Zone';
    }
  }

  String getPaceZoneDescription() {
    switch (paceZone) {
      case 1:
        return 'Very Easy/Jogging';
      case 2:
        return 'Easy/Endurance';
      case 3:
        return 'Moderate/Tempo';
      case 4:
        return 'Hard/Threshold';
      case 5:
        return 'Very Hard/Interval';
      default:
        return 'Unknown Pace Zone';
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TrainingSession && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() {
    return 'TrainingSession(id: $id, date: $dateTime, distance: $distance km, duration: $duration, HR Zone: $heartRateZone, Pace Zone: $paceZone, RPE: $perceivedExertion)';
  }
}

// Helper class for GPS coordinates
class LatLng {
  final double latitude;
  final double longitude;

  LatLng({required this.latitude, required this.longitude});

  factory LatLng.fromJson(Map<String, dynamic> json) {
    return LatLng(
      latitude: json['latitude'] as double,
      longitude: json['longitude'] as double,
    );
  }

  Map<String, dynamic> toJson() {
    return {'latitude': latitude, 'longitude': longitude};
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LatLng &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
