import '../../models/split_data.dart';
import '../../models/training_session.dart';

/// Rebuilds kilometre splits from a session's per-second streams.
///
/// Splits used to arrive only with imported files (GPX/FIT/TCX) and Strava
/// sync, so a run recorded inside the app — or one typed in manually and later
/// enriched with streams — had an empty splits table, no fastest/slowest
/// kilometre, and lost the best input the VO2max estimator has.
///
/// The derivation is deliberately conservative: if the distance stream is
/// missing, too short or not usable, it returns null and the session keeps
/// whatever it already had.
class SplitDerivationService {
  const SplitDerivationService();

  /// Minimum samples before a stream is worth splitting at all.
  static const int _minimumSamples = 10;

  /// Ignore trailing fragments shorter than this (metres) — they are noise,
  /// not a split the athlete cares about.
  static const double _minimumPartialSplitKm = 0.05;

  /// Returns [session] with derived splits, or the original session when the
  /// data does not support it.
  TrainingSession enrich(TrainingSession session) {
    if (session.splitsData?.splits.isNotEmpty ?? false) {
      return session;
    }

    final splits = derive(session);
    if (splits == null) return session;

    return session.copyWith(splitsData: splits);
  }

  /// Builds [SplitsData] from the session's distance stream, or null.
  SplitsData? derive(TrainingSession session) {
    final distances = session.distanceBySecond;
    if (distances == null || distances.length < _minimumSamples) return null;

    // The stream must actually progress; a stationary or corrupt stream has
    // nothing to split.
    final totalKm = distances.last;
    if (!totalKm.isFinite || totalKm < 0.2) return null;

    // Guard against streams stored in metres by mistake: a "distance" of
    // 12000 for a 12 km run would silently produce 12000 splits.
    if (session.distance > 0 && totalKm > session.distance * 10) return null;

    // Split times are read off the stream index, so the stream has to actually
    // be one sample per second. Some device files store one sample per record
    // instead, which would stretch or compress every split.
    if (!_isPerSecondStream(session, distances.length)) return null;

    final splits = <Split>[];
    var splitNumber = 0;
    var startIndex = 0;
    var startDistance = 0.0;

    final wholeKilometres = totalKm.floor();
    for (var km = 1; km <= wholeKilometres; km++) {
      final endIndex = _indexAtDistance(distances, km.toDouble(), startIndex);
      if (endIndex == null) break;

      splitNumber++;
      splits.add(
        _buildSplit(
          session: session,
          number: splitNumber,
          startIndex: startIndex,
          endIndex: endIndex,
          distanceKm: km - startDistance,
          label: '${km}km',
        ),
      );
      startIndex = endIndex;
      startDistance = km.toDouble();
    }

    final remainder = totalKm - startDistance;
    if (remainder >= _minimumPartialSplitKm &&
        startIndex < distances.length - 1) {
      splitNumber++;
      splits.add(
        _buildSplit(
          session: session,
          number: splitNumber,
          startIndex: startIndex,
          endIndex: distances.length - 1,
          distanceKm: remainder,
          label: '${remainder.toStringAsFixed(2)}km',
        ),
      );
    }

    if (splits.isEmpty) return null;

    return SplitsData.create(
      splits: splits,
      unit: SplitUnit.km,
      totalTime: session.duration,
      totalDistance: totalKm,
    );
  }

  /// True when the stream length matches either the moving or the elapsed
  /// time closely enough to treat the index as elapsed seconds.
  bool _isPerSecondStream(TrainingSession session, int sampleCount) {
    const tolerance = 0.2;
    for (final seconds in <int>[
      session.movingTime.inSeconds,
      session.duration.inSeconds,
    ]) {
      if (seconds <= 0) continue;
      final ratio = sampleCount / seconds;
      if (ratio >= 1 - tolerance && ratio <= 1 + tolerance) return true;
    }
    return false;
  }

  /// First index at which the cumulative stream reaches [targetKm].
  int? _indexAtDistance(
    List<double> distances,
    double targetKm,
    int fromIndex,
  ) {
    for (var i = fromIndex; i < distances.length; i++) {
      final value = distances[i];
      if (value.isFinite && value >= targetKm) return i;
    }
    return null;
  }

  Split _buildSplit({
    required TrainingSession session,
    required int number,
    required int startIndex,
    required int endIndex,
    required double distanceKm,
    required String label,
  }) {
    // Stream index equals elapsed seconds, so the index delta is the duration.
    final seconds = (endIndex - startIndex).clamp(1, 86400);
    final time = Duration(seconds: seconds);

    final avgHeartRate = _averageOf(
      session.heartRateBySecond,
      startIndex,
      endIndex,
    );
    final avgPower = _averageOf(session.powerBySecond, startIndex, endIndex);
    final elevationChange = _deltaOf(
      session.elevationBySecond,
      startIndex,
      endIndex,
    );
    final activeSeconds = _movingSeconds(
      session.distanceBySecond,
      startIndex,
      endIndex,
    );

    return Split(
      number: number,
      time: time,
      distance: distanceKm,
      paceSecondsPerKm: distanceKm > 0 ? seconds / distanceKm : null,
      elevationChange: elevationChange,
      avgHeartRate: avgHeartRate,
      avgSpeed: distanceKm > 0 ? (distanceKm / seconds) * 3600 : null,
      avgPower: avgPower?.round(),
      activeTime: Duration(seconds: activeSeconds),
      label: label,
    );
  }

  double? _averageOf(List<double>? series, int startIndex, int endIndex) {
    if (series == null || series.isEmpty) return null;
    var sum = 0.0;
    var count = 0;
    final end = endIndex.clamp(0, series.length - 1);
    for (var i = startIndex.clamp(0, series.length - 1); i <= end; i++) {
      final value = series[i];
      if (!value.isFinite || value <= 0) continue;
      sum += value;
      count++;
    }
    if (count == 0) return null;
    return sum / count;
  }

  double? _deltaOf(List<double>? series, int startIndex, int endIndex) {
    if (series == null || series.length < 2) return null;
    final start = series[startIndex.clamp(0, series.length - 1)];
    final end = series[endIndex.clamp(0, series.length - 1)];
    if (!start.isFinite || !end.isFinite) return null;
    return end - start;
  }

  int _movingSeconds(List<double>? distances, int startIndex, int endIndex) {
    if (distances == null || distances.length < 2) {
      return (endIndex - startIndex).clamp(1, 86400);
    }
    var moving = 0;
    final end = endIndex.clamp(1, distances.length - 1);
    for (
      var i = (startIndex + 1).clamp(1, distances.length - 1);
      i <= end;
      i++
    ) {
      // 0.14 m/s ≈ 0.5 km/h: anything slower counts as standing still.
      if (distances[i] - distances[i - 1] > 0.00014) moving++;
    }
    return moving > 0 ? moving : (endIndex - startIndex).clamp(1, 86400);
  }
}
