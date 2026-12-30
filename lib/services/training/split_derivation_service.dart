import '../../models/split_data.dart';
import '../../models/training_session.dart';
import '../preferences/unit_preferences_service.dart';

/// Rebuilds kilometre or mile splits from a session's per-second streams.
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
  /// data does not support it. Pass [force] = true to recompute even if
  /// splits already exist (e.g. after trimming a recorded activity).
  TrainingSession enrich(
    TrainingSession session, {
    bool? isImperial,
    bool force = false,
  }) {
    if (!force && (session.splitsData?.splits.isNotEmpty ?? false)) {
      return session;
    }

    final splits = derive(session, isImperial: isImperial);
    if (splits == null) return session;

    return session.copyWith(splitsData: splits);
  }

  /// Builds [SplitsData] from the session's distance stream, or null.
  SplitsData? derive(TrainingSession session, {bool? isImperial}) {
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

    final useImperial =
        isImperial ?? UnitPreferencesService.instance.isImperial;
    final stepKm = useImperial ? UnitPreferencesService.milesToKm : 1.0;
    final unitSuffix = useImperial ? 'mi' : 'km';
    final splitUnit = useImperial ? SplitUnit.mile : SplitUnit.km;

    final splits = <Split>[];
    var splitNumber = 0;
    var startIndex = 0;
    var startDistanceKm = 0.0;

    final wholeUnits = (totalKm / stepKm).floor();
    for (var unitIndex = 1; unitIndex <= wholeUnits; unitIndex++) {
      final targetKm = unitIndex * stepKm;
      final endIndex = _indexAtDistance(distances, targetKm, startIndex);
      if (endIndex == null) break;

      splitNumber++;
      final distanceKm = targetKm - startDistanceKm;
      splits.add(
        _buildSplit(
          session: session,
          number: splitNumber,
          startIndex: startIndex,
          endIndex: endIndex,
          distanceKm: distanceKm,
          displayDistance: distanceKm / stepKm,
          label: '$unitIndex$unitSuffix',
        ),
      );
      startIndex = endIndex;
      startDistanceKm = targetKm;
    }

    final remainderKm = totalKm - startDistanceKm;
    if (remainderKm >= _minimumPartialSplitKm &&
        startIndex < distances.length - 1) {
      final remainderDisplay = remainderKm / stepKm;
      splitNumber++;
      splits.add(
        _buildSplit(
          session: session,
          number: splitNumber,
          startIndex: startIndex,
          endIndex: distances.length - 1,
          distanceKm: remainderKm,
          displayDistance: remainderDisplay,
          label: '${remainderDisplay.toStringAsFixed(2)}$unitSuffix',
        ),
      );
    }

    if (splits.isEmpty) return null;

    return SplitsData.create(
      splits: splits,
      unit: splitUnit,
      totalTime: session.duration,
      totalDistance: totalKm / stepKm,
    );
  }

  /// Re-buckets kilometer-based [SplitsData] into mile-based [SplitsData]
  /// when per-second distance streams are unavailable.
  static SplitsData convertKmSplitsToMiles(SplitsData source) {
    if (source.unit == SplitUnit.mile || source.splits.isEmpty) {
      return source;
    }

    const mileKm = UnitPreferencesService.milesToKm;
    final mileSplits = <Split>[];

    double bucketKm = 0.0;
    double bucketTimeSec = 0.0;
    double bucketActiveSec = 0.0;
    double elevSum = 0.0;
    bool hasElev = false;
    double hrWeighted = 0.0;
    double hrWeight = 0.0;
    double powerWeighted = 0.0;
    double powerWeight = 0.0;
    double cadenceWeighted = 0.0;
    double cadenceWeight = 0.0;

    void flushBucket({required bool isPartial}) {
      if (bucketKm <= 1e-6 || bucketTimeSec <= 0) return;
      final splitNum = mileSplits.length + 1;
      final displayDist = bucketKm / mileKm;
      final pacePerKm = bucketTimeSec / bucketKm;
      final label = isPartial
          ? '${displayDist.toStringAsFixed(2)}mi'
          : '${splitNum}mi';
      mileSplits.add(
        Split(
          number: splitNum,
          time: Duration(seconds: bucketTimeSec.round()),
          activeTime: Duration(seconds: bucketActiveSec.round()),
          distance: displayDist,
          paceSecondsPerKm: pacePerKm,
          paceSecondsPerMile: pacePerKm * mileKm,
          avgSpeed: (bucketKm / bucketTimeSec) * 3600.0,
          elevationChange: hasElev ? elevSum : null,
          avgHeartRate: hrWeight > 0 ? hrWeighted / hrWeight : null,
          avgPower: powerWeight > 0
              ? (powerWeighted / powerWeight).round()
              : null,
          cadence: cadenceWeight > 0 ? cadenceWeighted / cadenceWeight : null,
          label: label,
        ),
      );
      bucketKm = 0.0;
      bucketTimeSec = 0.0;
      bucketActiveSec = 0.0;
      elevSum = 0.0;
      hasElev = false;
      hrWeighted = 0.0;
      hrWeight = 0.0;
      powerWeighted = 0.0;
      powerWeight = 0.0;
      cadenceWeighted = 0.0;
      cadenceWeight = 0.0;
    }

    for (final split in source.splits) {
      if (split.distance <= 0) continue;
      double remainingKm = split.distance;
      final totalSplitSec = split.time.inSeconds.toDouble();
      final totalActiveSec = (split.activeTime ?? split.time).inSeconds
          .toDouble();
      final totalElev = split.elevationChange;

      while (remainingKm > 1e-6) {
        final neededKm = mileKm - bucketKm;
        final takeKm = remainingKm <= neededKm ? remainingKm : neededKm;
        final frac = takeKm / split.distance;

        bucketKm += takeKm;
        bucketTimeSec += totalSplitSec * frac;
        bucketActiveSec += totalActiveSec * frac;
        if (totalElev != null) {
          elevSum += totalElev * frac;
          hasElev = true;
        }
        final segTime = totalSplitSec * frac;
        if (split.avgHeartRate != null && segTime > 0) {
          hrWeighted += split.avgHeartRate! * segTime;
          hrWeight += segTime;
        }
        if (split.avgPower != null && segTime > 0) {
          powerWeighted += split.avgPower! * segTime;
          powerWeight += segTime;
        }
        if (split.cadence != null && segTime > 0) {
          cadenceWeighted += split.cadence! * segTime;
          cadenceWeight += segTime;
        }

        remainingKm -= takeKm;
        if (bucketKm >= mileKm - 1e-6) {
          flushBucket(isPartial: false);
        }
      }
    }

    if (bucketKm >= _minimumPartialSplitKm) {
      flushBucket(isPartial: true);
    }

    if (mileSplits.isEmpty) {
      return source;
    }

    return SplitsData.create(
      splits: mileSplits,
      unit: SplitUnit.mile,
      totalTime: source.totalTime,
      totalDistance: source.totalDistance / mileKm,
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
    required double displayDistance,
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
      distance: displayDistance,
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
