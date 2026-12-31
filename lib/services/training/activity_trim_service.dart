import 'dart:math' as math;

import '../../models/training_session.dart';
import 'activity_recording_service.dart';
import 'split_derivation_service.dart';

/// Pure post-run GPS distance recalculation and numeric start/end trimming.
/// Validation error codes thrown by [ActivityTrimService.trimSession].
enum ActivityTrimErrorCode { negativeTrim, durationTooShort, routeTooShort }

/// Localized-friendly validation error that still satisfies [ArgumentError]
/// contracts for existing callers and tests.
class ActivityTrimValidationException extends ArgumentError {
  ActivityTrimValidationException({
    required this.code,
    required String message,
    this.minimumValue,
  }) : super(message);

  final ActivityTrimErrorCode code;
  final int? minimumValue;
}

class ActivityTrimService {
  const ActivityTrimService();

  static const int minRemainingSeconds = 10;
  static const int minRemainingRoutePoints = 2;
  static const double _earthRadiusMeters = 6371000.0;

  /// Sums plausible Haversine GPS segment lengths across [route] in km.
  static double recalculateGpsDistanceKm(
    List<LatLng> route, {
    double? totalDurationSeconds,
    bool isCyclingLike = false,
  }) {
    if (route.length < 2) return 0.0;
    final avgDt = (totalDurationSeconds != null && totalDurationSeconds > 0)
        ? totalDurationSeconds / (route.length - 1)
        : 1.0;
    var totalMeters = 0.0;
    for (var i = 1; i < route.length; i++) {
      final segMeters = _haversineMeters(route[i - 1], route[i]);
      if (ActivityRecordingService.isPlausibleGpsSegment(
        segmentMeters: segMeters,
        dtSeconds: avgDt > 0 ? avgDt : 1.0,
        isCyclingLike: isCyclingLike,
      )) {
        totalMeters += segMeters;
      }
    }
    return totalMeters / 1000.0;
  }

  /// Trims [trimStartSeconds] and [trimEndSeconds] from [session], slicing
  /// route points and per-second telemetry streams proportionally, zero-basing
  /// `distanceBySecond`, and rebuilding `splitsData` via
  /// [SplitDerivationService.enrich].
  ///
  /// Throws [ArgumentError] when the remaining activity would be shorter than
  /// [minRemainingSeconds] or fewer than [minRemainingRoutePoints] GPS points.
  TrainingSession trimSession(
    TrainingSession session, {
    required int trimStartSeconds,
    required int trimEndSeconds,
    bool? isImperial,
  }) {
    if (trimStartSeconds < 0 || trimEndSeconds < 0) {
      throw ActivityTrimValidationException(
        code: ActivityTrimErrorCode.negativeTrim,
        message: 'Trim values must be non-negative.',
      );
    }
    final totalSec = session.duration.inSeconds;
    final remainingSec = totalSec - trimStartSeconds - trimEndSeconds;
    if (remainingSec < minRemainingSeconds) {
      throw ActivityTrimValidationException(
        code: ActivityTrimErrorCode.durationTooShort,
        message:
            'Trimmed activity must retain at least $minRemainingSeconds seconds.',
        minimumValue: minRemainingSeconds,
      );
    }
    if (trimStartSeconds == 0 && trimEndSeconds == 0) {
      return session;
    }

    final startFrac = totalSec > 0 ? trimStartSeconds / totalSec : 0.0;
    final endFrac = totalSec > 0 ? (totalSec - trimEndSeconds) / totalSec : 1.0;

    List<LatLng>? nextRoute;
    if (session.route != null && session.route!.isNotEmpty) {
      final route = session.route!;
      final startIdx = (route.length * startFrac).floor().clamp(
        0,
        route.length - 1,
      );
      final endIdx = (route.length * endFrac).ceil().clamp(
        startIdx + 1,
        route.length,
      );
      final sliced = route.sublist(startIdx, endIdx);
      if (sliced.length < minRemainingRoutePoints) {
        throw ActivityTrimValidationException(
          code: ActivityTrimErrorCode.routeTooShort,
          message:
              'Trimmed route must retain at least $minRemainingRoutePoints GPS points.',
          minimumValue: minRemainingRoutePoints,
        );
      }
      nextRoute = sliced;
    }

    List<double>? sliceStream(List<double>? stream) {
      if (stream == null || stream.isEmpty) return null;
      final startIdx = (stream.length * startFrac).floor().clamp(
        0,
        stream.length - 1,
      );
      final endIdx = (stream.length * endFrac).ceil().clamp(
        startIdx + 1,
        stream.length,
      );
      return stream.sublist(startIdx, endIdx);
    }

    final nextDistanceStream = sliceStream(session.distanceBySecond);
    List<double>? rebasedDistanceStream;
    if (nextDistanceStream != null && nextDistanceStream.isNotEmpty) {
      final origin = nextDistanceStream.first;
      rebasedDistanceStream = nextDistanceStream
          .map((d) => math.max(0.0, d - origin))
          .toList(growable: false);
    }

    double nextDistanceKm;
    if (rebasedDistanceStream != null && rebasedDistanceStream.length >= 2) {
      nextDistanceKm = rebasedDistanceStream.last;
    } else if (nextRoute != null && nextRoute.length >= 2) {
      nextDistanceKm = recalculateGpsDistanceKm(
        nextRoute,
        totalDurationSeconds: remainingSec.toDouble(),
        isCyclingLike: session.activityType.isCyclingLike,
      );
    } else {
      nextDistanceKm = session.distance * (remainingSec / totalSec);
    }

    final nextDuration = Duration(seconds: remainingSec);
    final nextAvgPace = (nextDistanceKm > 0 && remainingSec > 0)
        ? (remainingSec / 60.0) / nextDistanceKm
        : null;

    final nextHr = sliceStream(session.heartRateBySecond);
    final nextAvgHr = (nextHr != null && nextHr.isNotEmpty)
        ? nextHr.reduce((a, b) => a + b) / nextHr.length
        : session.averageHeartRate;
    final nextMaxHr = (nextHr != null && nextHr.isNotEmpty)
        ? nextHr.reduce(math.max)
        : session.maxHeartRate;

    final trimmed = session.copyWith(
      dateTime: session.dateTime.add(Duration(seconds: trimStartSeconds)),
      distance: nextDistanceKm,
      duration: nextDuration,
      movingTime: nextDuration,
      averagePace: nextAvgPace,
      averageHeartRate: nextAvgHr,
      maxHeartRate: nextMaxHr,
      route: nextRoute,
      heartRateBySecond: nextHr,
      paceBySecond: sliceStream(session.paceBySecond),
      speedBySecond: sliceStream(session.speedBySecond),
      powerBySecond: sliceStream(session.powerBySecond),
      tymeMinuteVolumeBySecond: sliceStream(session.tymeMinuteVolumeBySecond),
      tymeBreathRateBySecond: sliceStream(session.tymeBreathRateBySecond),
      tymeTidalVolumeBySecond: sliceStream(session.tymeTidalVolumeBySecond),
      elevationBySecond: sliceStream(session.elevationBySecond),
      distanceBySecond: rebasedDistanceStream,
      clearSplitsData: true,
      clearZoneBreakdown: true,
    );

    return const SplitDerivationService().enrich(
      trimmed,
      isImperial: isImperial,
      force: true,
    );
  }

  static double _haversineMeters(LatLng a, LatLng b) {
    final dLat = _toRad(b.latitude - a.latitude);
    final dLon = _toRad(b.longitude - a.longitude);
    final lat1 = _toRad(a.latitude);
    final lat2 = _toRad(b.latitude);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
    final c = 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    return _earthRadiusMeters * c;
  }

  static double _toRad(double deg) => deg * (math.pi / 180.0);
}
