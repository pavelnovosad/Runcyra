import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../models/map_area.dart';

/// Heatmap color scheme options inspired by Strava Metro & Apple Fitness.
enum HeatmapPalette {
  /// Iconic Strava-style fiery heat: Crimson -> Orange -> Golden white
  fire,

  /// Clean Apple / Cyan neon: Deep Azure -> Bright Cyan -> Electric white
  electricCyan,

  /// Acid Purple / Cyberpunk: Deep Violet -> Neon Magenta -> Radiant Yellow
  solarPurple,
}

extension HeatmapPaletteX on HeatmapPalette {
  String get displayName {
    switch (this) {
      case HeatmapPalette.fire:
        return 'Strava Fire 🔥';
      case HeatmapPalette.electricCyan:
        return 'Neon Cyan ⚡';
      case HeatmapPalette.solarPurple:
        return 'Solar Violet 🔮';
    }
  }

  Color get outerGlowColor {
    switch (this) {
      case HeatmapPalette.fire:
        return const Color(0x33FF3B30); // 20% alpha
      case HeatmapPalette.electricCyan:
        return const Color(0x33007AFF);
      case HeatmapPalette.solarPurple:
        return const Color(0x339333EA);
    }
  }

  Color get middleGlowColor {
    switch (this) {
      case HeatmapPalette.fire:
        return const Color(0x77FF9500); // ~47% alpha
      case HeatmapPalette.electricCyan:
        return const Color(0x7738BDF8);
      case HeatmapPalette.solarPurple:
        return const Color(0x77EC4899);
    }
  }

  Color get coreColor {
    switch (this) {
      case HeatmapPalette.fire:
        return const Color(0xEEFFCC00); // 93% alpha golden
      case HeatmapPalette.electricCyan:
        return const Color(0xEE54D6FF);
      case HeatmapPalette.solarPurple:
        return const Color(0xEEFDE047);
    }
  }
}

/// Statistics for the personal global running heatmap.
class PersonalHeatmapStats {
  final int totalRoutes;
  final int totalGpsPoints;
  final double estimatedTotalDistanceKm;
  final ll.LatLng? centerPoint;

  const PersonalHeatmapStats({
    required this.totalRoutes,
    required this.totalGpsPoints,
    required this.estimatedTotalDistanceKm,
    this.centerPoint,
  });

  static const empty = PersonalHeatmapStats(
    totalRoutes: 0,
    totalGpsPoints: 0,
    estimatedTotalDistanceKm: 0.0,
  );
}

/// Service that generates Strava-grade high-density glowing heatmap layers
/// from historical runner GPS routes.
class PersonalHeatmapService {
  PersonalHeatmapService._();
  static final PersonalHeatmapService instance = PersonalHeatmapService._();

  HeatmapPalette _currentPalette = HeatmapPalette.fire;
  HeatmapPalette get currentPalette => _currentPalette;

  void setPalette(HeatmapPalette palette) {
    _currentPalette = palette;
  }

  /// Calculates aggregate metadata for all mapped routes.
  PersonalHeatmapStats calculateStats(List<GpsRoute> routes) {
    if (routes.isEmpty) return PersonalHeatmapStats.empty;

    int totalPoints = 0;
    double totalDistKm = 0.0;
    double latSum = 0.0;
    double lngSum = 0.0;

    for (final r in routes) {
      final pts = r.points;
      totalPoints += pts.length;
      if (pts.isNotEmpty) {
        for (int i = 0; i < pts.length; i++) {
          latSum += pts[i].latitude;
          lngSum += pts[i].longitude;
          if (i > 0) {
            totalDistKm += _approxDistanceKm(pts[i - 1], pts[i]);
          }
        }
      }
    }

    final center = totalPoints > 0
        ? ll.LatLng(latSum / totalPoints, lngSum / totalPoints)
        : null;

    return PersonalHeatmapStats(
      totalRoutes: routes.length,
      totalGpsPoints: totalPoints,
      estimatedTotalDistanceKm: totalDistKm,
      centerPoint: center,
    );
  }

  /// Builds a multi-pass glowing polyline layer for [FlutterMap].
  ///
  /// Pass 1: Broad diffuse glow (spreads luminous atmospheric haze).
  /// Pass 2: Mid-tier thermal saturation (heats up repeatedly run corridors).
  /// Pass 3: Core laser filament (sharp street/trail tracking precision).
  List<Polyline> buildHeatmapPolylines(
    List<GpsRoute> routes, {
    double currentZoom = 13.0,
    HeatmapPalette? paletteOverride,
  }) {
    if (routes.isEmpty) return const [];

    final palette = paletteOverride ?? _currentPalette;
    final polylines = <Polyline>[];

    // Scale widths gracefully based on zoom level
    final zoomFactor = (currentZoom / 14.0).clamp(0.6, 2.0);
    final outerWidth = (8.0 * zoomFactor).clamp(4.0, 14.0);
    final middleWidth = (4.0 * zoomFactor).clamp(2.0, 7.5);
    final coreWidth = (1.8 * zoomFactor).clamp(1.0, 3.5);

    // Pass 1: Outer glow
    for (final route in routes) {
      if (route.points.length < 2) continue;
      polylines.add(
        Polyline(
          points: route.points,
          color: palette.outerGlowColor,
          strokeWidth: outerWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    // Pass 2: Middle thermal glow
    for (final route in routes) {
      if (route.points.length < 2) continue;
      polylines.add(
        Polyline(
          points: route.points,
          color: palette.middleGlowColor,
          strokeWidth: middleWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    // Pass 3: Core laser filament
    for (final route in routes) {
      if (route.points.length < 2) continue;
      polylines.add(
        Polyline(
          points: route.points,
          color: palette.coreColor,
          strokeWidth: coreWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    return polylines;
  }

  double _approxDistanceKm(ll.LatLng p1, ll.LatLng p2) {
    const r = 6371.0; // Earth radius km
    final dLat = (p2.latitude - p1.latitude) * math.pi / 180.0;
    final dLng = (p2.longitude - p1.longitude) * math.pi / 180.0;
    final lat1 = p1.latitude * math.pi / 180.0;
    final lat2 = p2.latitude * math.pi / 180.0;

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.sin(dLng / 2) *
            math.sin(dLng / 2) *
            math.cos(lat1) *
            math.cos(lat2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }
}
