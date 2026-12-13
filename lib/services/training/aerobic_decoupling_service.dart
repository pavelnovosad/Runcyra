import '../../models/training_session.dart';

/// Measured aerobic decoupling (Pw:HR / Pa:HR) for one session.
class AerobicDecouplingResult {
  const AerobicDecouplingResult({
    required this.session,
    required this.decouplingPercent,
    required this.heartRateDriftBpm,
    required this.firstHalfEfficiency,
    required this.secondHalfEfficiency,
    required this.firstHalfHeartRate,
    required this.secondHalfHeartRate,
    required this.analysedDuration,
  });

  final TrainingSession session;

  /// Positive means efficiency fell in the second half — the athlete drifted.
  final double decouplingPercent;

  /// Change in average heart rate between the two halves, in bpm.
  final double heartRateDriftBpm;

  /// Speed-per-heartbeat in the first and second half of the analysed block.
  final double firstHalfEfficiency;
  final double secondHalfEfficiency;

  final double firstHalfHeartRate;
  final double secondHalfHeartRate;
  final Duration analysedDuration;
}

/// Computes cardiovascular drift from a session's own heart-rate and speed
/// streams instead of asking the athlete to guess a drift value on a slider.
///
/// Method follows the standard Pa:HR approach: skip the warm-up, split the
/// remaining steady block in half, and compare speed-per-heartbeat between the
/// halves. Under ~5% is considered aerobically coupled.
class AerobicDecouplingService {
  const AerobicDecouplingService();

  /// Warm-up window excluded before the two halves are compared.
  static const int _warmUpSeconds = 600;

  /// Below this the two halves are too short to say anything.
  static const int _minimumAnalysedSeconds = 1200;

  /// Most recent session in [sessions] that supports the measurement.
  AerobicDecouplingResult? latestFor(
    List<TrainingSession> sessions, {
    DateTime? referenceDate,
    int lookbackDays = 60,
  }) {
    final now = referenceDate ?? DateTime.now();
    final cutoff = now.subtract(Duration(days: lookbackDays));

    final candidates =
        sessions
            .where(
              (session) =>
                  session.dateTime.isAfter(cutoff) &&
                  !session.dateTime.isAfter(now),
            )
            .toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    for (final session in candidates) {
      final result = analyze(session);
      if (result != null) return result;
    }
    return null;
  }

  /// Measures decoupling for [session], or null when the data cannot support it.
  AerobicDecouplingResult? analyze(TrainingSession session) {
    final heartRates = session.heartRateBySecond;
    if (heartRates == null || heartRates.length < _minimumAnalysedSeconds) {
      return null;
    }

    final speeds = _speedSeries(session, heartRates.length);
    if (speeds == null) return null;

    final sampleCount = heartRates.length < speeds.length
        ? heartRates.length
        : speeds.length;

    final start = sampleCount > _warmUpSeconds + _minimumAnalysedSeconds
        ? _warmUpSeconds
        : 0;
    final analysed = sampleCount - start;
    if (analysed < _minimumAnalysedSeconds) return null;

    final midpoint = start + analysed ~/ 2;

    final first = _averagePair(heartRates, speeds, start, midpoint);
    final second = _averagePair(heartRates, speeds, midpoint, sampleCount);
    if (first == null || second == null) return null;

    final firstEfficiency = first.speed / first.heartRate;
    final secondEfficiency = second.speed / second.heartRate;
    if (firstEfficiency <= 0) return null;

    return AerobicDecouplingResult(
      session: session,
      decouplingPercent:
          ((firstEfficiency - secondEfficiency) / firstEfficiency) * 100,
      heartRateDriftBpm: second.heartRate - first.heartRate,
      firstHalfEfficiency: firstEfficiency,
      secondHalfEfficiency: secondEfficiency,
      firstHalfHeartRate: first.heartRate,
      secondHalfHeartRate: second.heartRate,
      analysedDuration: Duration(seconds: analysed),
    );
  }

  /// Computes gold-standard terrain-adjusted decoupling using Minetti Grade-Adjusted Pace
  /// and Net Heart Rate Reserve Efficiency Factor (EF_net = v_GAP / (HR - HR_rest)).
  double? computeNetHrrDecouplingPercent(
    TrainingSession session, {
    double restingHeartRate = 50.0,
  }) {
    final heartRates = session.heartRateBySecond;
    if (heartRates == null || heartRates.length < _minimumAnalysedSeconds) {
      return null;
    }

    final speeds = _speedSeries(session, heartRates.length);
    if (speeds == null) return null;

    final sampleCount = heartRates.length < speeds.length
        ? heartRates.length
        : speeds.length;
    final start = sampleCount > _warmUpSeconds + _minimumAnalysedSeconds
        ? _warmUpSeconds
        : 0;
    final analysed = sampleCount - start;
    if (analysed < _minimumAnalysedSeconds) return null;

    final midpoint = start + analysed ~/ 2;
    final first = _averagePair(heartRates, speeds, start, midpoint);
    final second = _averagePair(heartRates, speeds, midpoint, sampleCount);
    if (first == null || second == null) return null;

    final netHr1 = first.heartRate - restingHeartRate;
    final netHr2 = second.heartRate - restingHeartRate;
    if (netHr1 <= 0 || netHr2 <= 0) return null;

    final netEf1 = first.speed / netHr1;
    final netEf2 = second.speed / netHr2;
    if (netEf1 <= 0) return null;

    return (((netEf1 - netEf2) / netEf1) * 10000).round() / 100;
  }

  /// Speed in km/h per second, taken from the speed stream or derived from the
  /// cumulative distance stream.
  ///
  /// Streams can differ in length by a sample or two depending on whether they
  /// came from the recorder or an imported file, so this only requires enough
  /// overlap to analyse; the caller trims to the shorter of the two.
  List<double>? _speedSeries(TrainingSession session, int length) {
    final minimumOverlap = length < _minimumAnalysedSeconds
        ? length
        : _minimumAnalysedSeconds;

    final speeds = session.speedBySecond;
    if (speeds != null && speeds.length >= minimumOverlap) return speeds;

    final distances = session.distanceBySecond;
    if (distances == null || distances.length < minimumOverlap) return null;

    // Smooth over a 30 s window so GPS jitter does not dominate.
    const window = 30;
    final derived = List<double>.filled(distances.length, 0);
    for (var i = 0; i < distances.length; i++) {
      final from = i - window < 0 ? 0 : i - window;
      final seconds = i - from;
      if (seconds <= 0) continue;
      final delta = distances[i] - distances[from];
      if (!delta.isFinite || delta <= 0) continue;
      derived[i] = (delta / seconds) * 3600;
    }
    return derived;
  }

  ({double heartRate, double speed})? _averagePair(
    List<double> heartRates,
    List<double> speeds,
    int start,
    int end,
  ) {
    var hrSum = 0.0;
    var speedSum = 0.0;
    var count = 0;
    for (var i = start; i < end; i++) {
      final hr = heartRates[i];
      final speed = speeds[i];
      // Standing still or a dropped sensor sample tells us nothing about drift.
      if (!hr.isFinite || hr < 60) continue;
      if (!speed.isFinite || speed < 1.0) continue;
      hrSum += hr;
      speedSum += speed;
      count++;
    }
    if (count < 120) return null;
    return (heartRate: hrSum / count, speed: speedSum / count);
  }
}
