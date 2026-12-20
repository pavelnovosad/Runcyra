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

  final Map<String, ({int length, LatLngBounds bounds})> _routeBoundsCache =
      <String, ({int length, LatLngBounds bounds})>{};

  void setPalette(HeatmapPalette palette) {
    _currentPalette = palette;
  }

  void clearCache() {
    _routeBoundsCache.clear();
  }

  LatLngBounds? boundsForRoute(GpsRoute route) {
    final pts = route.points;
    if (pts.isEmpty) return null;
    final cached = _routeBoundsCache[route.id];
    if (cached != null && cached.length == pts.length) {
      return cached.bounds;
    }
    double minLat = pts.first.latitude;
    double maxLat = pts.first.latitude;
    double minLng = pts.first.longitude;
    double maxLng = pts.first.longitude;
    for (int i = 1; i < pts.length; i++) {
      final p = pts[i];
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final bounds = LatLngBounds(
      ll.LatLng(minLat, minLng),
      ll.LatLng(maxLat, maxLng),
    );
    _routeBoundsCache[route.id] = (length: pts.length, bounds: bounds);
    return bounds;
  }

  static bool boundsIntersect(LatLngBounds a, LatLngBounds b) {
    return !(a.east < b.west ||
        a.west > b.east ||
        a.north < b.south ||
        a.south > b.north);
  }

  static List<ll.LatLng> simplifyForZoom(
    List<ll.LatLng> points,
    double currentZoom,
  ) {
    if (points.length <= 2) return points;
    final double minDegSq;
    final int maxPoints;
    if (currentZoom >= 15.0) {
      minDegSq = 0.00004 * 0.00004;
      maxPoints = 600;
    } else if (currentZoom >= 13.0) {
      minDegSq = 0.00012 * 0.00012;
      maxPoints = 320;
    } else if (currentZoom >= 11.0) {
      minDegSq = 0.00035 * 0.00035;
      maxPoints = 160;
    } else {
      minDegSq = 0.0009 * 0.0009;
      maxPoints = 80;
    }

    if (points.length <= 24 && points.length <= maxPoints) {
      return points;
    }

    final result = <ll.LatLng>[points.first];
    var prev = points.first;
    final lastIdx = points.length - 1;
    final stride = points.length > maxPoints * 4
        ? (points.length ~/ (maxPoints * 2)).clamp(1, 16)
        : 1;

    for (int i = stride; i < lastIdx; i += stride) {
      final p = points[i];
      final dLat = p.latitude - prev.latitude;
      final dLng = p.longitude - prev.longitude;
      if (dLat * dLat + dLng * dLng >= minDegSq) {
        result.add(p);
        prev = p;
        if (result.length >= maxPoints - 1) break;
      }
    }
    result.add(points.last);
    return result;
  }

  /// Isolate-safe entry point for computing aggregate route statistics off the UI isolate.
  static PersonalHeatmapStats calculateStatsIsolate(List<GpsRoute> routes) {
    return instance.calculateStats(routes);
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
    LatLngBounds? viewportBounds,
  }) {
    if (routes.isEmpty) return const [];

    final palette = paletteOverride ?? _currentPalette;
    final visiblePoints = <List<ll.LatLng>>[];

    for (final route in routes) {
      if (route.points.length < 2) continue;
      if (viewportBounds != null) {
        final bounds = boundsForRoute(route);
        if (bounds == null || !boundsIntersect(bounds, viewportBounds)) {
          continue;
        }
      }
      visiblePoints.add(simplifyForZoom(route.points, currentZoom));
    }

    if (visiblePoints.isEmpty) return const [];

    final polylines = <Polyline>[];

    // Scale widths gracefully based on zoom level
    final zoomFactor = (currentZoom / 14.0).clamp(0.6, 2.0);
    final outerWidth = (8.0 * zoomFactor).clamp(4.0, 14.0);
    final middleWidth = (4.0 * zoomFactor).clamp(2.0, 7.5);
    final coreWidth = (1.8 * zoomFactor).clamp(1.0, 3.5);

    // Pass 1: Outer glow
    for (final pts in visiblePoints) {
      polylines.add(
        Polyline(
          points: pts,
          color: palette.outerGlowColor,
          strokeWidth: outerWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    // Pass 2: Middle thermal glow
    for (final pts in visiblePoints) {
      polylines.add(
        Polyline(
          points: pts,
          color: palette.middleGlowColor,
          strokeWidth: middleWidth,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    // Pass 3: Core laser filament
    for (final pts in visiblePoints) {
      polylines.add(
        Polyline(
          points: pts,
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
