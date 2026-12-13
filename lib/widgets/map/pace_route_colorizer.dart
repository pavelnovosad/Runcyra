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

  static List<Polyline> buildPolylines({
    required List<LatLng> route,
    List<double>? paceBySecond,
    List<double>? speedBySecond,
    bool isCycling = false,
    bool colorByPace = true,
    double strokeWidth = 4.5,
  }) {
    if (route.length < 2) return const <Polyline>[];

    final allPoints = route
        .map((point) => ll.LatLng(point.latitude, point.longitude))
        .toList(growable: false);

    final samples = isCycling ? speedBySecond : paceBySecond;
    final median = colorByPace
        ? computeMedianSample(samples, isCycling: isCycling)
        : null;

    if (!colorByPace || samples == null || median == null) {
      return <Polyline>[
        Polyline(
          points: allPoints,
          color: fallbackColor,
          strokeWidth: strokeWidth,
        ),
      ];
    }

    final segmentCount = allPoints.length - 1;
    final polylines = <Polyline>[];
    var currentBucket = PaceRouteBucket.steady;
    var activePoints = <ll.LatLng>[allPoints.first];
    Color? activeColor;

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
      final segmentColor = colorForBucket(bucket);

      if (activeColor == null) {
        activeColor = segmentColor;
        activePoints.add(allPoints[i + 1]);
      } else if (activeColor == segmentColor) {
        activePoints.add(allPoints[i + 1]);
      } else {
        polylines.add(
          Polyline(
            points: activePoints,
            color: activeColor,
            strokeWidth: strokeWidth,
          ),
        );
        // Share boundary vertex allPoints[i] so consecutive colored polylines connect seamlessly.
        activeColor = segmentColor;
        activePoints = <ll.LatLng>[allPoints[i], allPoints[i + 1]];
      }
    }

    if (activeColor != null && activePoints.length >= 2) {
      polylines.add(
        Polyline(
          points: activePoints,
          color: activeColor,
          strokeWidth: strokeWidth,
        ),
      );
    }

    return polylines;
  }
}
