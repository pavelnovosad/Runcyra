import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../models/training_session.dart';

@immutable
class GuidedRouteProgress {
  const GuidedRouteProgress({
    required this.distanceToRouteMeters,
    required this.completedKm,
    required this.remainingKm,
    required this.totalKm,
    required this.progressFraction,
    required this.isOffRoute,
    required this.nearestSegmentIndex,
    required this.shouldAlertOffRoute,
  });

  final double distanceToRouteMeters;
  final double completedKm;
  final double remainingKm;
  final double totalKm;
  final double progressFraction;
  final bool isOffRoute;
  final int nearestSegmentIndex;
  final bool shouldAlertOffRoute;
}

class GuidedRouteTracker {
  GuidedRouteTracker({
    required List<LatLng> route,
    this.routeName,
    this.offRouteThresholdMeters = 45.0,
    this.rejoinThresholdMeters = 30.0,
    this.alertCooldown = const Duration(seconds: 30),
  }) : route = List<LatLng>.unmodifiable(route),
       _cumulativeKm = _buildCumulativeDistancesKm(route);

  final List<LatLng> route;
  final String? routeName;
  final double offRouteThresholdMeters;
  final double rejoinThresholdMeters;
  final Duration alertCooldown;

  final List<double> _cumulativeKm;
  DateTime? _lastAlertAt;
  double _maxCompletedKm = 0.0;
  int _lastMatchedSegmentIndex = -1;

  double get totalKm => _cumulativeKm.isEmpty ? 0.0 : _cumulativeKm.last;

  bool get isValid => route.length >= 2 && totalKm > 0.0;

  GuidedRouteProgress initialProgress() {
    return GuidedRouteProgress(
      distanceToRouteMeters: 0.0,
      completedKm: 0.0,
      remainingKm: totalKm,
      totalKm: totalKm,
      progressFraction: 0.0,
      isOffRoute: false,
      nearestSegmentIndex: 0,
      shouldAlertOffRoute: false,
    );
  }

  GuidedRouteProgress updatePosition(double lat, double lon, {DateTime? now}) {
    if (route.length < 2) {
      return initialProgress();
    }

    final currentTime = now ?? DateTime.now();
    final segCount = route.length - 1;
    var bestDistanceMeters = double.infinity;
    var bestSegmentIndex = 0;
    var bestCompletedKm = 0.0;
    const metersPerDegreeLat = 111320.0;

    void scanRange(int start, int end) {
      for (var i = start; i <= end; i++) {
        final a = route[i];
        final b = route[i + 1];
        final midLatRad = ((a.latitude + b.latitude) / 2.0) * math.pi / 180.0;
        final cosLat = math.cos(midLatRad).clamp(0.1, 1.0);
        final abX = (b.longitude - a.longitude) * metersPerDegreeLat * cosLat;
        final abY = (b.latitude - a.latitude) * metersPerDegreeLat;
        final px = (lon - a.longitude) * metersPerDegreeLat * cosLat;
        final py = (lat - a.latitude) * metersPerDegreeLat;
        final abLenSq = (abX * abX) + (abY * abY);
        final t = abLenSq > 1e-9
            ? ((px * abX + py * abY) / abLenSq).clamp(0.0, 1.0)
            : 0.0;
        final projLat = a.latitude + (b.latitude - a.latitude) * t;
        final projLon = a.longitude + (b.longitude - a.longitude) * t;
        final distMeters = _haversineMeters(lat, lon, projLat, projLon);
        if (distMeters < bestDistanceMeters) {
          bestDistanceMeters = distMeters;
          bestSegmentIndex = i;
          final segLengthKm = _cumulativeKm[i + 1] - _cumulativeKm[i];
          bestCompletedKm = _cumulativeKm[i] + (segLengthKm * t);
        }
      }
    }

    if (_lastMatchedSegmentIndex >= 0 && segCount > 32) {
      final winStart = math.max(0, _lastMatchedSegmentIndex - 8);
      final winEnd = math.min(segCount - 1, _lastMatchedSegmentIndex + 24);
      scanRange(winStart, winEnd);
      if (bestDistanceMeters > math.max(offRouteThresholdMeters, 50.0)) {
        if (winStart > 0) scanRange(0, winStart - 1);
        if (winEnd < segCount - 1) scanRange(winEnd + 1, segCount - 1);
      }
    } else {
      scanRange(0, segCount - 1);
    }
    _lastMatchedSegmentIndex = bestSegmentIndex;

    if (bestDistanceMeters <= offRouteThresholdMeters &&
        bestCompletedKm > _maxCompletedKm) {
      _maxCompletedKm = bestCompletedKm;
    }

    final effectiveCompletedKm = bestDistanceMeters <= offRouteThresholdMeters
        ? math.max(_maxCompletedKm, bestCompletedKm)
        : _maxCompletedKm;
    final clampedCompletedKm = effectiveCompletedKm.clamp(0.0, totalKm);
    final remainingKm = math.max(0.0, totalKm - clampedCompletedKm);
    final progressFraction = totalKm > 0
        ? (clampedCompletedKm / totalKm).clamp(0.0, 1.0)
        : 0.0;

    final isOffRoute = bestDistanceMeters > offRouteThresholdMeters;
    var shouldAlert = false;
    if (bestDistanceMeters <= rejoinThresholdMeters) {
      _lastAlertAt = null;
    } else if (isOffRoute) {
      if (_lastAlertAt == null ||
          currentTime.difference(_lastAlertAt!) >= alertCooldown) {
        shouldAlert = true;
        _lastAlertAt = currentTime;
      }
    }

    return GuidedRouteProgress(
      distanceToRouteMeters: bestDistanceMeters.isFinite
          ? bestDistanceMeters
          : 0.0,
      completedKm: clampedCompletedKm,
      remainingKm: remainingKm,
      totalKm: totalKm,
      progressFraction: progressFraction,
      isOffRoute: isOffRoute,
      nearestSegmentIndex: bestSegmentIndex,
      shouldAlertOffRoute: shouldAlert,
    );
  }

  static List<double> _buildCumulativeDistancesKm(List<LatLng> route) {
    if (route.isEmpty) return const <double>[];
    final result = List<double>.filled(route.length, 0.0);
    for (var i = 1; i < route.length; i++) {
      result[i] =
          result[i - 1] +
          (_haversineMeters(
                route[i - 1].latitude,
                route[i - 1].longitude,
                route[i].latitude,
                route[i].longitude,
              ) /
              1000.0);
    }
    return result;
  }

  static double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final radLat1 = lat1 * math.pi / 180.0;
    final radLat2 = lat2 * math.pi / 180.0;

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(radLat1) *
            math.cos(radLat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }
}
