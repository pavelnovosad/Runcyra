import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../../models/training_session.dart';
import '../../models/user_zones.dart';
import '../wellness/platform_health_reader.dart';

/// One heart-rate reading, reduced to what the backfill needs.
@immutable
class HeartRateSample {
  const HeartRateSample({required this.timestamp, required this.bpm});

  final DateTime timestamp;
  final double bpm;
}

/// Fills in the heart-rate stream of a session recorded inside the app.
///
/// The in-app recorder only has GPS: it produces distance, pace and elevation
/// but no heart rate, which meant every self-recorded run fell back to
/// perceived effort for training load, had no zone distribution and could not
/// be used for aerobic-decoupling or VO2max estimates. The watch or band the
/// athlete was wearing has usually already written those samples to Apple
/// Health / Health Connect, so read them back and attach them.
class SessionHeartRateBackfillService {
  const SessionHeartRateBackfillService({PlatformHealthReader? reader})
    : _reader = reader;

  final PlatformHealthReader? _reader;

  PlatformHealthReader get _healthReader =>
      _reader ?? PlatformHealthReader.instance;

  /// Minimum samples before the platform data is worth attaching.
  static const int _minimumSamples = 5;

  /// The samples must span at least this share of the session.
  static const double _minimumCoverage = 0.5;

  /// Plausible human range; anything outside is a sensor artefact.
  static const double _minimumBpm = 30;
  static const double _maximumBpm = 240;

  /// Returns [session] with heart-rate data attached when the platform has it.
  ///
  /// Never throws: a failed or unauthorised read simply leaves the session as
  /// it was.
  Future<TrainingSession> backfill(
    TrainingSession session, {
    UserZoneConfig? zoneConfig,
  }) async {
    if (session.heartRateBySecond?.isNotEmpty ?? false) return session;
    if (session.duration.inSeconds < 60) return session;

    try {
      if (!_healthReader.isSupportedPlatform) return session;
      if (!await _healthReader.hasPlatformAccess()) return session;

      final points = await _healthReader.readHeartRatePoints(
        start: session.dateTime,
        end: session.dateTime.add(session.duration),
      );
      final samples = _toSamples(points);
      return applySamples(session, samples, zoneConfig: zoneConfig);
    } catch (e) {
      debugPrint('[SessionHeartRateBackfill] Skipped: $e');
      return session;
    }
  }

  /// Pure part of the backfill, separated so it can be tested without a device.
  TrainingSession applySamples(
    TrainingSession session,
    List<HeartRateSample> samples, {
    UserZoneConfig? zoneConfig,
  }) {
    if (session.heartRateBySecond?.isNotEmpty ?? false) return session;

    final totalSeconds = session.duration.inSeconds;
    if (totalSeconds < 60) return session;

    final usable =
        samples
            .where(
              (sample) =>
                  sample.bpm >= _minimumBpm &&
                  sample.bpm <= _maximumBpm &&
                  !sample.timestamp.isBefore(session.dateTime) &&
                  !sample.timestamp.isAfter(
                    session.dateTime.add(session.duration),
                  ),
            )
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    if (usable.length < _minimumSamples) return session;

    final spanSeconds = usable.last.timestamp
        .difference(usable.first.timestamp)
        .inSeconds;
    if (spanSeconds < totalSeconds * _minimumCoverage) return session;

    final series = _toPerSecondSeries(
      samples: usable,
      start: session.dateTime,
      totalSeconds: totalSeconds,
    );
    if (series.isEmpty) return session;

    var sum = 0.0;
    var max = 0.0;
    for (final value in series) {
      sum += value;
      if (value > max) max = value;
    }
    final average = sum / series.length;

    return session.copyWith(
      heartRateBySecond: series,
      averageHeartRate: session.averageHeartRate ?? average,
      maxHeartRate: session.maxHeartRate ?? max,
      heartRateZone: zoneConfig == null
          ? session.heartRateZone
          : _zoneForHeartRate(average, zoneConfig),
    );
  }

  List<HeartRateSample> _toSamples(List<HealthDataPoint> points) {
    final samples = <HeartRateSample>[];
    for (final point in points) {
      final value = point.value;
      if (value is! NumericHealthValue) continue;
      samples.add(
        HeartRateSample(
          // Samples usually cover a short window; its middle is the best
          // single timestamp for a per-second series.
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            (point.dateFrom.millisecondsSinceEpoch +
                    point.dateTo.millisecondsSinceEpoch) ~/
                2,
          ),
          bpm: value.numericValue.toDouble(),
        ),
      );
    }
    return samples;
  }

  /// Linear interpolation between samples, held flat outside their range.
  List<double> _toPerSecondSeries({
    required List<HeartRateSample> samples,
    required DateTime start,
    required int totalSeconds,
  }) {
    final offsets = <int>[
      for (final sample in samples)
        sample.timestamp.difference(start).inSeconds.clamp(0, totalSeconds),
    ];

    final series = List<double>.filled(totalSeconds + 1, 0);
    var cursor = 0;
    for (var second = 0; second <= totalSeconds; second++) {
      while (cursor < offsets.length - 1 && offsets[cursor + 1] < second) {
        cursor++;
      }

      if (second <= offsets.first) {
        series[second] = samples.first.bpm;
        continue;
      }
      if (second >= offsets.last) {
        series[second] = samples.last.bpm;
        continue;
      }

      final startOffset = offsets[cursor];
      final endOffset = offsets[cursor + 1];
      final span = endOffset - startOffset;
      if (span <= 0) {
        series[second] = samples[cursor + 1].bpm;
        continue;
      }
      final ratio = (second - startOffset) / span;
      series[second] =
          samples[cursor].bpm +
          (samples[cursor + 1].bpm - samples[cursor].bpm) * ratio;
    }
    return series;
  }

  int _zoneForHeartRate(double bpm, UserZoneConfig config) {
    for (final zone in config.hrZones) {
      if (bpm >= zone.minBpm && bpm <= zone.maxBpm) return zone.zone;
    }
    final maxHr = config.maxHeartRate > 0 ? config.maxHeartRate : 190;
    final fraction = bpm / maxHr;
    if (fraction < 0.6) return 1;
    if (fraction < 0.7) return 2;
    if (fraction < 0.8) return 3;
    if (fraction < 0.9) return 4;
    return 5;
  }
}
