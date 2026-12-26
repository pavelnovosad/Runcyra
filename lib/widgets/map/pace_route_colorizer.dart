import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../models/training_session.dart';

enum PaceRouteBucket { easy, steady, tempo, fast }

class PaceRouteColorizer {
  const PaceRouteColorizer._();

  static const Color fallbackColor = Color(0xFFFF5E3A);
  static const Color fastColor = Color(0xFFFF453A);
  static const Color tempoColor = Color(0xFFFF9F0A);
  static const Color steadyColor = Color(0xFF30D158);
  static const Color easyColor = Color(0xFF38BDF8);

  static Color colorForBucket(PaceRouteBucket bucket) {
    switch (bucket) {
      case PaceRouteBucket.fast:
        return fastColor;
      case PaceRouteBucket.tempo:
        return tempoColor;
      case PaceRouteBucket.steady:
        return steadyColor;
      case PaceRouteBucket.easy:
        return easyColor;
    }
  }

  static double? computeMedianSample(
    List<double>? samples, {
    required bool isCycling,
  }) {
    if (samples == null || samples.isEmpty) return null;
    final valid =
        samples
            .where(
              (value) =>
                  value.isFinite &&
                  (isCycling
                      ? (value > 2.0 && value < 100.0)
                      : (value > 120.0 && value < 1200.0)),
            )
            .toList()
          ..sort();
    if (valid.length < 4) return null;
    final mid = valid.length ~/ 2;
    if (valid.length.isOdd) return valid[mid];
    return (valid[mid - 1] + valid[mid]) / 2.0;
  }

  static PaceRouteBucket? bucketForSample(
    double value,
    double median, {
    required bool isCycling,
  }) {
    if (!value.isFinite || median <= 0) return null;
    if (isCycling) {
      if (value <= 2.0 || value >= 100.0) return null;
      final ratio = value / median;
      if (ratio >= 1.08) return PaceRouteBucket.fast;
      if (ratio >= 1.02) return PaceRouteBucket.tempo;
      if (ratio >= 0.92) return PaceRouteBucket.steady;
      return PaceRouteBucket.easy;
    } else {
      if (value <= 120.0 || value >= 1200.0) return null;
      final ratio = value / median;
      if (ratio <= 0.92) return PaceRouteBucket.fast;
      if (ratio <= 0.98) return PaceRouteBucket.tempo;
      if (ratio <= 1.08) return PaceRouteBucket.steady;
      return PaceRouteBucket.easy;
    }
  }

  static ({
    double? medianSample,
    List<ll.LatLng> routeLatLngs,
    List<({List<ll.LatLng> points, PaceRouteBucket? bucket})> segments,
  })
  computeRouteColorData({
    required List<LatLng> route,
    List<double>? paceBySecond,
    List<double>? speedBySecond,
    bool isCycling = false,
    bool colorByPace = true,
  }) {
    if (route.isEmpty) {
      return (
        medianSample: null,
        routeLatLngs: const <ll.LatLng>[],
        segments: const <({List<ll.LatLng> points, PaceRouteBucket? bucket})>[],
      );
    }

    final allPoints = route
        .map((point) => ll.LatLng(point.latitude, point.longitude))
        .toList(growable: false);

    final samples = isCycling ? speedBySecond : paceBySecond;
    final median = computeMedianSample(samples, isCycling: isCycling);

    if (allPoints.length < 2) {
      return (
        medianSample: median,
        routeLatLngs: List<ll.LatLng>.unmodifiable(allPoints),
        segments: const <({List<ll.LatLng> points, PaceRouteBucket? bucket})>[],
      );
    }

    if (!colorByPace || samples == null || median == null) {
      return (
        medianSample: median,
        routeLatLngs: List<ll.LatLng>.unmodifiable(allPoints),
        segments: <({List<ll.LatLng> points, PaceRouteBucket? bucket})>[
          (points: allPoints, bucket: null),
        ],
      );
    }

    final segmentCount = allPoints.length - 1;
    final segments = <({List<ll.LatLng> points, PaceRouteBucket? bucket})>[];
    var currentBucket = PaceRouteBucket.steady;
    var activePoints = <ll.LatLng>[allPoints.first];
    PaceRouteBucket? activeBucket;

    for (var i = 0; i < segmentCount; i++) {
      final sampleIndex = segmentCount <= 1
          ? 0
          : ((i * (samples.length - 1)) / (segmentCount - 1)).round().clamp(
              0,
              samples.length - 1,
            );
      final bucket =
          bucketForSample(samples[sampleIndex], median, isCycling: isCycling) ??
          currentBucket;
      currentBucket = bucket;

      if (activeBucket == null) {
        activeBucket = bucket;
        activePoints.add(allPoints[i + 1]);
      } else if (activeBucket == bucket) {
        activePoints.add(allPoints[i + 1]);
      } else {
        segments.add((points: activePoints, bucket: activeBucket));
        // Share boundary vertex allPoints[i] so consecutive colored polylines connect seamlessly.
        activeBucket = bucket;
        activePoints = <ll.LatLng>[allPoints[i], allPoints[i + 1]];
      }
    }

    if (activeBucket != null && activePoints.length >= 2) {
      segments.add((points: activePoints, bucket: activeBucket));
    }

    return (
      medianSample: median,
      routeLatLngs: List<ll.LatLng>.unmodifiable(allPoints),
      segments: segments,
    );
  }

  /// Distinct non-color stroke pattern per pace bucket (WCAG 2.2 SC 1.4.1).
  static StrokePattern strokePatternForBucket(PaceRouteBucket bucket) {
    return switch (bucket) {
      PaceRouteBucket.easy => const StrokePattern.dotted(),
      PaceRouteBucket.steady => StrokePattern.dashed(
        segments: const <double>[8, 5],
      ),
      PaceRouteBucket.tempo => StrokePattern.dashed(
        segments: const <double>[12, 4, 2, 4],
      ),
      PaceRouteBucket.fast => const StrokePattern.solid(),
    };
  }

  static List<Polyline> polylinesFromSegments(
    List<({List<ll.LatLng> points, PaceRouteBucket? bucket})> segments, {
    double strokeWidth = 4.5,
  }) {
    if (segments.isEmpty) return const <Polyline>[];
    return segments
        .map((segment) {
          final bucket = segment.bucket;
          final isFast = bucket == PaceRouteBucket.fast;
          return Polyline(
            points: segment.points,
            color: bucket == null ? fallbackColor : colorForBucket(bucket),
            strokeWidth: isFast ? strokeWidth + 0.8 : strokeWidth,
            pattern: bucket == null
                ? const StrokePattern.solid()
                : strokePatternForBucket(bucket),
            borderColor: isFast
                ? Colors.black.withValues(alpha: 0.75)
                : Colors.transparent,
            borderStrokeWidth: isFast ? 1.6 : 0.0,
          );
        })
        .toList(growable: false);
  }

  static List<Polyline> buildPolylines({
    required List<LatLng> route,
    List<double>? paceBySecond,
    List<double>? speedBySecond,
    bool isCycling = false,
    bool colorByPace = true,
    double strokeWidth = 4.5,
  }) {
    if (route.length < 2) return const <Polyline>[];
    final data = computeRouteColorData(
      route: route,
      paceBySecond: paceBySecond,
      speedBySecond: speedBySecond,
      isCycling: isCycling,
      colorByPace: colorByPace,
    );
    return polylinesFromSegments(data.segments, strokeWidth: strokeWidth);
  }
}
