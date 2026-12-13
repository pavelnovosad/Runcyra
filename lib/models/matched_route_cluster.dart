import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// An individual run effort matched against a specific route cluster.
@immutable
class MatchedRunEffort {
  final String activityId;
  final DateTime date;
  final int durationSeconds;
  final double distanceMeters;
  final double avgPaceSecPerKm;
  final double? temperatureCelsius; // e.g. 14.0 or 29.0
  final String? weatherCondition; // e.g. 'ideální', 'horko', 'déšť'
  final List<LatLng> polyline;
  final List<double>
  timeByDistance; // Interpolated time (s) per distance checkpoint
  final List<double>?
  elevationByDistance; // Elevation (m) per distance checkpoint

  const MatchedRunEffort({
    required this.activityId,
    required this.date,
    required this.durationSeconds,
    required this.distanceMeters,
    required this.avgPaceSecPerKm,
    this.temperatureCelsius,
    this.weatherCondition,
    this.polyline = const [],
    this.timeByDistance = const [],
    this.elevationByDistance,
  });

  /// Formatted duration (e.g. "34:12" or "1:15:20")
  String get formattedDuration {
    final int hours = durationSeconds ~/ 3600;
    final int minutes = (durationSeconds % 3600) ~/ 60;
    final int seconds = durationSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  /// Formatted pace (e.g. "4:10/km")
  String get formattedPace {
    if (avgPaceSecPerKm <= 0 ||
        avgPaceSecPerKm.isInfinite ||
        avgPaceSecPerKm.isNaN) {
      return '--:--/km';
    }
    final int totalSecs = avgPaceSecPerKm.round();
    final int minutes = totalSecs ~/ 60;
    final int seconds = totalSecs % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}/km';
  }

  /// Formatted distance in km (e.g. "8.2 km")
  String get formattedDistanceKm =>
      '${(distanceMeters / 1000.0).toStringAsFixed(1)} km';

  /// Weather context badge string (e.g. "14 °C (ideální)" or "29 °C (horko)")
  String get weatherSummary {
    if (temperatureCelsius == null) return 'N/A';
    final tempStr = '${temperatureCelsius!.round()} °C';
    if (weatherCondition != null && weatherCondition!.isNotEmpty) {
      return '$tempStr ($weatherCondition)';
    }
    return tempStr;
  }

  Map<String, dynamic> toJson() => {
    'activityId': activityId,
    'date': date.toIso8601String(),
    'durationSeconds': durationSeconds,
    'distanceMeters': distanceMeters,
    'avgPaceSecPerKm': avgPaceSecPerKm,
    if (temperatureCelsius != null) 'temperatureCelsius': temperatureCelsius,
    if (weatherCondition != null) 'weatherCondition': weatherCondition,
    'polyline': polyline.map((p) => [p.latitude, p.longitude]).toList(),
    'timeByDistance': timeByDistance,
    if (elevationByDistance != null) 'elevationByDistance': elevationByDistance,
  };

  factory MatchedRunEffort.fromJson(Map<String, dynamic> json) {
    final rawPoly = json['polyline'] as List<dynamic>? ?? [];
    final poly = rawPoly
        .map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()))
        .toList();

    return MatchedRunEffort(
      activityId: json['activityId'] as String? ?? '',
      date: json['date'] != null
          ? DateTime.tryParse(json['date'] as String) ?? DateTime.now()
          : DateTime.now(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0.0,
      avgPaceSecPerKm: (json['avgPaceSecPerKm'] as num?)?.toDouble() ?? 0.0,
      temperatureCelsius: (json['temperatureCelsius'] as num?)?.toDouble(),
      weatherCondition: json['weatherCondition'] as String?,
      polyline: poly,
      timeByDistance:
          (json['timeByDistance'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          [],
      elevationByDistance: (json['elevationByDistance'] as List<dynamic>?)
          ?.map((e) => (e as num).toDouble())
          .toList(),
    );
  }
}

/// A cluster of repeated runs on the exact same physical route or 400m stadium track.
class MatchedRouteCluster {
  final String clusterId;
  final String routeName; // e.g. "Stromovka 8.2 km" or "Stadion Eden (400 m)"
  final bool isTrackWorkout;
  final int? trackLapsCount;
  final List<LatLng> basePolyline;
  final double targetDistanceMeters;
  final int runCount;
  final List<MatchedRunEffort> effortsList;

  const MatchedRouteCluster({
    required this.clusterId,
    required this.routeName,
    this.isTrackWorkout = false,
    this.trackLapsCount,
    required this.basePolyline,
    required this.targetDistanceMeters,
    required this.runCount,
    required this.effortsList,
  });

  /// Fastest recorded historical effort on this route (the "Ghost PR")
  MatchedRunEffort? get bestEffort {
    if (effortsList.isEmpty) return null;
    return effortsList.reduce(
      (a, b) => a.durationSeconds < b.durationSeconds ? a : b,
    );
  }

  /// Most recent run recorded on this route (Today's run)
  MatchedRunEffort? get latestEffort {
    if (effortsList.isEmpty) return null;
    return effortsList.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
  }

  /// Average pace across all attempts on this route
  double get averagePaceSecPerKm {
    if (effortsList.isEmpty) return 0.0;
    final total = effortsList.fold<double>(
      0.0,
      (sum, e) => sum + e.avgPaceSecPerKm,
    );
    return total / effortsList.length;
  }

  /// Badge text, e.g. "Běženo 14×" or "Dráhové tréninky (8 kol)"
  String get runCountBadge {
    if (isTrackWorkout) {
      final laps = trackLapsCount ?? (targetDistanceMeters / 400.0).round();
      return 'Dráha ($laps kol)';
    }
    return 'Běženo $runCount×';
  }

  Map<String, dynamic> toJson() => {
    'clusterId': clusterId,
    'routeName': routeName,
    'isTrackWorkout': isTrackWorkout,
    if (trackLapsCount != null) 'trackLapsCount': trackLapsCount,
    'basePolyline': basePolyline.map((p) => [p.latitude, p.longitude]).toList(),
    'targetDistanceMeters': targetDistanceMeters,
    'runCount': runCount,
    'effortsList': effortsList.map((e) => e.toJson()).toList(),
  };

  factory MatchedRouteCluster.fromJson(Map<String, dynamic> json) {
    final rawPoly = json['basePolyline'] as List<dynamic>? ?? [];
    final base = rawPoly
        .map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()))
        .toList();

    final rawEfforts = json['effortsList'] as List<dynamic>? ?? [];
    final efforts = rawEfforts
        .map((e) => MatchedRunEffort.fromJson(e as Map<String, dynamic>))
        .toList();

    return MatchedRouteCluster(
      clusterId: json['clusterId'] as String? ?? '',
      routeName: json['routeName'] as String? ?? 'Trasa',
      isTrackWorkout: json['isTrackWorkout'] as bool? ?? false,
      trackLapsCount: (json['trackLapsCount'] as num?)?.toInt(),
      basePolyline: base,
      targetDistanceMeters:
          (json['targetDistanceMeters'] as num?)?.toDouble() ?? 0.0,
      runCount: (json['runCount'] as num?)?.toInt() ?? efforts.length,
      effortsList: efforts,
    );
  }
}
