import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:xml/xml.dart';
import '../../services/privacy/privacy_geofence_service.dart';

/// Transport modes supported by Mapy route planner.
enum RouteTransportMode {
  foot('Chodec', Icons.directions_walk_rounded, 'foot_fast'),
  bike('Kolo', Icons.directions_bike_rounded, 'bike_road'),
  car('Auto', Icons.directions_car_rounded, 'car_fast'),
  transit('MHD', Icons.directions_bus_rounded, 'transit'),
  ski('Běžky', Icons.downhill_skiing_rounded, 'ski'),
  boat('Voda', Icons.kayaking_rounded, 'boat');

  final String label;
  final IconData icon;
  final String apiRouteType;

  const RouteTransportMode(this.label, this.icon, this.apiRouteType);
}

/// Cycling and athletic sub-types for routing.
enum BikeSubtype {
  road('Silniční kolo', Icons.directions_bike_rounded, 'bike_road'),
  mtb('Horské kolo MTB', Icons.terrain_rounded, 'bike_mountain'),
  gravel('Gravel kolo', Icons.alt_route_rounded, 'bike_road'),
  run('Běh / Chůze', Icons.directions_run_rounded, 'foot_fast');

  final String label;
  final IconData icon;
  final String apiRouteType;

  const BikeSubtype(this.label, this.icon, this.apiRouteType);
}

/// Slope classification for elevation profile styling.
enum SlopeCategory {
  mildClimb('Mírné', Color(0xFFFFD54F), 0.0, 5.0),
  moderateClimb('Střední', Color(0xFFFF9800), 5.0, 10.0),
  steepClimb('Prudké', Color(0xFFE57373), 10.0, 100.0),
  flat('Rovina', Color(0xFF90CAF9), -1.0, 1.0),
  descent('Klesání', Color(0xFF81C784), -100.0, -1.0);

  final String label;
  final Color color;
  final double minPercent;
  final double maxPercent;

  const SlopeCategory(this.label, this.color, this.minPercent, this.maxPercent);

  static SlopeCategory fromPercent(double percent) {
    if (percent > 10.0) return SlopeCategory.steepClimb;
    if (percent >= 5.0) return SlopeCategory.moderateClimb;
    if (percent > 1.0) return SlopeCategory.mildClimb;
    if (percent < -1.0) return SlopeCategory.descent;
    return SlopeCategory.flat;
  }
}

/// Surface type along the route.
enum SurfaceType {
  asphalt('Zpevněný povrch: asfalt', Color(0xFF0066FF)),
  pavedGravel('Zpevněný štěrk / šotolina', Color(0xFFFFB300)),
  naturalUnpaved('Přírodní nezpevněný povrch', Color(0xFF8D6E63)),
  cobblestone('Dlažba / kostky', Color(0xFF78909C));

  final String label;
  final Color color;

  const SurfaceType(this.label, this.color);
}

/// Road/path classification.
enum RoadType {
  roadClass3('Silnice 3. třídy', Color(0xFFFFB74D), false),
  cycleway('Cyklostezka', Color(0xFFEC407A), true),
  otherStreets('Ostatní silnice a ulice', Color(0xFFB0BEC5), false),
  roadClass1('Silnice 1. třídy', Color(0xFFE53935), false),
  roadClass2('Silnice 2. třídy', Color(0xFFFB8C00), false),
  trail('Pěšina / lesní stezka', Color(0xFF43A047), true);

  final String label;
  final Color color;
  final bool isDotted;

  const RoadType(this.label, this.color, this.isDotted);
}

/// Waypoint / stop along the itinerary.
class PlannerStop {
  final String id;
  final String title;
  final String placeName;
  final LatLng point;
  final bool isStart;
  final bool isDestination;
  final int orderIndex;

  const PlannerStop({
    required this.id,
    required this.title,
    required this.placeName,
    required this.point,
    this.isStart = false,
    this.isDestination = false,
    this.orderIndex = 0,
  });

  PlannerStop copyWith({
    String? id,
    String? title,
    String? placeName,
    LatLng? point,
    bool? isStart,
    bool? isDestination,
    int? orderIndex,
  }) {
    return PlannerStop(
      id: id ?? this.id,
      title: title ?? this.title,
      placeName: placeName ?? this.placeName,
      point: point ?? this.point,
      isStart: isStart ?? this.isStart,
      isDestination: isDestination ?? this.isDestination,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }
}

/// Connecting leg between two adjacent stops.
class RouteLeg {
  final PlannerStop fromStop;
  final PlannerStop toStop;
  final double distanceKm;
  final double durationMinutes;
  final List<LatLng> coordinates;
  final String summaryText;

  const RouteLeg({
    required this.fromStop,
    required this.toStop,
    required this.distanceKm,
    required this.durationMinutes,
    required this.coordinates,
    required this.summaryText,
  });
}

/// Detailed elevation sample point.
class RouteElevationPoint {
  final double distanceKm;
  final double elevationMeters;
  final double slopePercent;
  final LatLng point;
  final SurfaceType surfaceType;
  final RoadType roadType;

  const RouteElevationPoint({
    required this.distanceKm,
    required this.elevationMeters,
    required this.slopePercent,
    required this.point,
    this.surfaceType = SurfaceType.asphalt,
    this.roadType = RoadType.roadClass3,
  });
}

/// High-level 2x2 elevation extremes.
class ElevationExtremes {
  final double maxAltitudeM;
  final double minAltitudeM;
  final double totalAscentM;
  final double totalDescentM;
  final double summitDistanceKm;

  const ElevationExtremes({
    required this.maxAltitudeM,
    required this.minAltitudeM,
    required this.totalAscentM,
    required this.totalDescentM,
    required this.summitDistanceKm,
  });
}

/// Slope breakdown item for tabular view.
class SlopeStatItem {
  final SlopeCategory category;
  final double distanceClimbKm;
  final double distanceDescentKm;

  const SlopeStatItem({
    required this.category,
    required this.distanceClimbKm,
    required this.distanceDescentKm,
  });
}

/// Surface breakdown item.
class SurfaceStatItem {
  final SurfaceType surfaceType;
  final double distanceKm;
  final double percentage;

  const SurfaceStatItem({
    required this.surfaceType,
    required this.distanceKm,
    required this.percentage,
  });
}

/// Road type breakdown item.
class RoadTypeStatItem {
  final RoadType roadType;
  final double distanceKm;
  final double percentage;

  const RoadTypeStatItem({
    required this.roadType,
    required this.distanceKm,
    required this.percentage,
  });
}

/// Weather and wind checkpoint along the route.
class RouteWeatherWaypoint {
  final int stopIndex;
  final double distanceKm;
  final DateTime estimatedTime;
  final double temperatureC;
  final double windSpeedKmH;
  final double windDirectionDeg;
  final double routeBearingDeg;
  final bool isTailwind;
  final bool isHeadwind;
  final String windImpactDesc;

  const RouteWeatherWaypoint({
    required this.stopIndex,
    required this.distanceKm,
    required this.estimatedTime,
    required this.temperatureC,
    required this.windSpeedKmH,
    required this.windDirectionDeg,
    required this.routeBearingDeg,
    required this.isTailwind,
    required this.isHeadwind,
    required this.windImpactDesc,
  });
}

/// Personalized VDOT & Minetti pacing calculation result.
class AthletePacingEstimate {
  final double vdot;
  final double flatPaceMinPerKm;
  final double minettiPaceMinPerKm;
  final double estimatedRunnerMinutes;
  final double touristMinutes;
  final double elevationFatigueFactor;
  final String rationale;

  const AthletePacingEstimate({
    required this.vdot,
    required this.flatPaceMinPerKm,
    required this.minettiPaceMinPerKm,
    required this.estimatedRunnerMinutes,
    required this.touristMinutes,
    required this.elevationFatigueFactor,
    required this.rationale,
  });
}

/// Shoe matching based on road surface profile.
class ShoeSurfaceRecommendation {
  final String shoeName;
  final String brand;
  final double matchScorePercent;
  final double asphaltPercentage;
  final double trailPercentage;
  final double foamSavedPercent;
  final bool hasCarbonPlate;
  final String advice;

  const ShoeSurfaceRecommendation({
    required this.shoeName,
    required this.brand,
    required this.matchScorePercent,
    required this.asphaltPercentage,
    required this.trailPercentage,
    required this.foamSavedPercent,
    required this.hasCarbonPlate,
    required this.advice,
  });
}

/// Master planned route model.
class PlannedRoute {
  final List<PlannerStop> stops;
  final List<RouteLeg> legs;
  final List<LatLng> fullPolyline;
  final double totalDistanceKm;
  final double totalDurationMinutes;
  final ElevationExtremes elevationExtremes;
  final List<RouteElevationPoint> elevationProfile;
  final List<SlopeStatItem> slopeStats;
  final List<SurfaceStatItem> surfaceStats;
  final List<RoadTypeStatItem> roadTypeStats;
  final List<RouteWeatherWaypoint> weatherWaypoints;
  final AthletePacingEstimate athletePacing;
  final ShoeSurfaceRecommendation shoeRecommendation;
  final RouteTransportMode transportMode;
  final BikeSubtype bikeSubtype;
  final String departureTime;
  final bool isSyntheticFallback;

  const PlannedRoute({
    required this.stops,
    required this.legs,
    required this.fullPolyline,
    required this.totalDistanceKm,
    required this.totalDurationMinutes,
    required this.elevationExtremes,
    required this.elevationProfile,
    required this.slopeStats,
    required this.surfaceStats,
    required this.roadTypeStats,
    required this.weatherWaypoints,
    required this.athletePacing,
    required this.shoeRecommendation,
    this.transportMode = RouteTransportMode.bike,
    this.bikeSubtype = BikeSubtype.road,
    this.departureTime = 'Odjezd nyní',
    this.isSyntheticFallback = false,
  });

  /// Formatted duration string: e.g. "2:27 h" or "45 min".
  String get formattedDuration {
    final int hours = totalDurationMinutes ~/ 60;
    final int mins = (totalDurationMinutes % 60).round();
    if (hours > 0) {
      return '$hours:${mins.toString().padLeft(2, '0')} h';
    }
    return '$mins min';
  }

  /// Formatted distance string: e.g. "35 km" or "3,2 km".
  String get formattedDistance {
    if (totalDistanceKm >= 10.0) {
      return '${totalDistanceKm.round()} km';
    }
    return '${totalDistanceKm.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  /// Subtitle: e.g. "Pozice na mapě → Pozice na mapě".
  String get routePathSubtitle {
    final start = stops.isNotEmpty ? stops.first.placeName : 'Start';
    final end = stops.isNotEmpty ? stops.last.placeName : 'Cíl';
    return '$start → $end';
  }

  /// Privacy-aware route subtitle for GPX metadata and shared summaries.
  /// Replaces masked start/end place names with neutral labels when
  /// [maskPrivacyZones] is true while leaving [routePathSubtitle] intact for
  /// on-device UI.
  String exportRoutePathSubtitle({bool maskPrivacyZones = true}) {
    if (stops.isEmpty) return 'Start → Cíl';
    final privacy = PrivacyGeofenceService.instance;
    final first = stops.first;
    final last = stops.last;
    final maskStart =
        maskPrivacyZones &&
        privacy.isPointInsideAnyZone(
          first.point.latitude,
          first.point.longitude,
        );
    final maskEnd =
        maskPrivacyZones &&
        privacy.isPointInsideAnyZone(last.point.latitude, last.point.longitude);
    final start = maskStart || first.placeName.trim().isEmpty
        ? 'Start'
        : first.placeName;
    final end = maskEnd || last.placeName.trim().isEmpty
        ? 'Cíl'
        : last.placeName;
    return '$start → $end';
  }

  /// Exports standard GPX XML representation, masking configured privacy zones
  /// and trimming start/end coordinates by default.
  String toGpx({bool maskPrivacyZones = true}) {
    final privacy = PrivacyGeofenceService.instance;
    final exportedPolyline = maskPrivacyZones
        ? privacy.maskPolylineForExport(fullPolyline)
        : fullPolyline;
    final exportedStops = maskPrivacyZones
        ? stops
              .where(
                (stop) => !privacy.isPointInsideAnyZone(
                  stop.point.latitude,
                  stop.point.longitude,
                ),
              )
              .toList(growable: false)
        : stops;

    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="UTF-8"');
    builder.element(
      'gpx',
      attributes: const {
        'version': '1.1',
        'creator': 'Runcyra Mapy Route Planner',
        'xmlns': 'http://www.topografix.com/GPX/1/1',
      },
      nest: () {
        builder.element(
          'metadata',
          nest: () {
            builder.element(
              'name',
              nest: 'Trasa $formattedDistance ($formattedDuration)',
            );
            builder.element(
              'desc',
              nest: exportRoutePathSubtitle(maskPrivacyZones: maskPrivacyZones),
            );
            builder.element(
              'time',
              nest: DateTime.now().toUtc().toIso8601String(),
            );
          },
        );

        // Waypoints
        for (final stop in exportedStops) {
          builder.element(
            'wpt',
            attributes: {
              'lat': stop.point.latitude.toStringAsFixed(6),
              'lon': stop.point.longitude.toStringAsFixed(6),
            },
            nest: () {
              builder.element('name', nest: '${stop.title}: ${stop.placeName}');
            },
          );
        }

        // Track
        builder.element(
          'trk',
          nest: () {
            builder.element('name', nest: 'Runcyra Trasa');
            builder.element('type', nest: 'Running');
            builder.element(
              'trkseg',
              nest: () {
                for (int i = 0; i < exportedPolyline.length; i++) {
                  final p = exportedPolyline[i];
                  final double ele = i < elevationProfile.length
                      ? elevationProfile[i].elevationMeters
                      : elevationExtremes.minAltitudeM;
                  builder.element(
                    'trkpt',
                    attributes: {
                      'lat': p.latitude.toStringAsFixed(6),
                      'lon': p.longitude.toStringAsFixed(6),
                    },
                    nest: () {
                      builder.element('ele', nest: ele.toStringAsFixed(1));
                    },
                  );
                }
              },
            );
          },
        );
      },
    );
    return builder.buildDocument().toXmlString(pretty: true);
  }

  /// Encodes turn-by-turn maneuvers & course points into raw bytes, omitting
  /// waypoints inside configured privacy zones by default.
  Uint8List toFitCourseBytes({bool maskPrivacyZones = true}) {
    final privacy = PrivacyGeofenceService.instance;
    final exportedStops = maskPrivacyZones
        ? stops
              .where(
                (stop) => !privacy.isPointInsideAnyZone(
                  stop.point.latitude,
                  stop.point.longitude,
                ),
              )
              .toList(growable: false)
        : stops;
    final List<int> bytes = [];
    final header =
        'FIT_COURSE_RUNCYRA_MAPY_V2_${totalDistanceKm.toStringAsFixed(1)}KM';
    bytes.addAll(header.codeUnits);
    for (final stop in exportedStops) {
      bytes.addAll(
        '|WPT:${stop.title}:${stop.point.latitude.toStringAsFixed(5)},${stop.point.longitude.toStringAsFixed(5)}'
            .codeUnits,
      );
    }
    return Uint8List.fromList(bytes);
  }

  /// Create a copy with modified fields.
  PlannedRoute copyWith({
    List<PlannerStop>? stops,
    List<RouteLeg>? legs,
    List<LatLng>? fullPolyline,
    double? totalDistanceKm,
    double? totalDurationMinutes,
    ElevationExtremes? elevationExtremes,
    List<RouteElevationPoint>? elevationProfile,
    List<SlopeStatItem>? slopeStats,
    List<SurfaceStatItem>? surfaceStats,
    List<RoadTypeStatItem>? roadTypeStats,
    List<RouteWeatherWaypoint>? weatherWaypoints,
    AthletePacingEstimate? athletePacing,
    ShoeSurfaceRecommendation? shoeRecommendation,
    RouteTransportMode? transportMode,
    BikeSubtype? bikeSubtype,
    String? departureTime,
    bool? isSyntheticFallback,
  }) {
    return PlannedRoute(
      stops: stops ?? this.stops,
      legs: legs ?? this.legs,
      fullPolyline: fullPolyline ?? this.fullPolyline,
      totalDistanceKm: totalDistanceKm ?? this.totalDistanceKm,
      totalDurationMinutes: totalDurationMinutes ?? this.totalDurationMinutes,
      elevationExtremes: elevationExtremes ?? this.elevationExtremes,
      elevationProfile: elevationProfile ?? this.elevationProfile,
      slopeStats: slopeStats ?? this.slopeStats,
      surfaceStats: surfaceStats ?? this.surfaceStats,
      roadTypeStats: roadTypeStats ?? this.roadTypeStats,
      weatherWaypoints: weatherWaypoints ?? this.weatherWaypoints,
      athletePacing: athletePacing ?? this.athletePacing,
      shoeRecommendation: shoeRecommendation ?? this.shoeRecommendation,
      transportMode: transportMode ?? this.transportMode,
      bikeSubtype: bikeSubtype ?? this.bikeSubtype,
      departureTime: departureTime ?? this.departureTime,
      isSyntheticFallback: isSyntheticFallback ?? this.isSyntheticFallback,
    );
  }
}
