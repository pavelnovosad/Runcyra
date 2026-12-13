import 'dart:math' as math;

import '../../models/training_session.dart';
import '../../models/user_zones.dart';

/// Which signal the load estimate for a session was derived from.
///
/// Ordered from most to least trustworthy. Surfaces can use this to tell the
/// athlete how solid a number actually is instead of presenting every estimate
/// with the same confidence.
enum TrainingLoadSource { power, heartRate, perceivedEffort, paceZone }

/// Load classification derived from the acute:chronic workload ratio.
enum TrainingLoadStatus {
  unknown,
  undertraining,
  optimal,
  overreaching,
  danger,
}

/// Load contribution of a single session.
class SessionLoad {
  const SessionLoad({
    required this.sessionId,
    required this.date,
    required this.tss,
    required this.intensityFactor,
    required this.source,
  });

  final String sessionId;
  final DateTime date;

  /// Training-stress-score equivalent: one hour at threshold intensity = 100.
  final double tss;
  final double intensityFactor;
  final TrainingLoadSource source;
}

/// One calendar day of the fitness/fatigue model.
class TrainingLoadDay {
  const TrainingLoadDay({
    required this.date,
    required this.tss,
    required this.ctl,
    required this.atl,
  });

  final DateTime date;
  final double tss;

  /// Chronic training load (fitness), 42-day exponentially weighted average.
  final double ctl;

  /// Acute training load (fatigue), 7-day exponentially weighted average.
  final double atl;

  /// Training stress balance (form).
  double get tsb => ctl - atl;
}

/// Result of projecting a planned session onto the current model state.
class TrainingLoadProjection {
  const TrainingLoadProjection({
    required this.plannedTss,
    required this.ctl,
    required this.atl,
    required this.acwr,
  });

  final double plannedTss;
  final double ctl;
  final double atl;
  final double acwr;

  double get tsb => ctl - atl;

  TrainingLoadStatus get status => TrainingLoadModel.statusForAcwr(acwr);
}

/// Everything a surface needs to talk about training load honestly.
class TrainingLoadSnapshot {
  const TrainingLoadSnapshot({
    required this.referenceDate,
    required this.days,
    required this.sessionLoads,
    required this.ctl,
    required this.atl,
    required this.acuteDailyAverage,
    required this.chronicDailyAverage,
    required this.acwr,
    required this.historyDays,
    required this.sessionCount,
    required this.activeDaysLast28,
    required this.dominantSource,
  });

  final DateTime referenceDate;

  /// Newest last. Length is capped by `displayDays` in [TrainingLoadModel.build].
  final List<TrainingLoadDay> days;
  final List<SessionLoad> sessionLoads;

  final double ctl;
  final double atl;
  final double acuteDailyAverage;
  final double chronicDailyAverage;
  final double acwr;

  /// Days between the first logged session and the reference date.
  final int historyDays;
  final int sessionCount;
  final int activeDaysLast28;
  final TrainingLoadSource? dominantSource;

  double get tsb => ctl - atl;

  bool get hasAnyData => sessionCount > 0;

  /// CTL needs roughly a training month before it stops under-reporting.
  bool get isFitnessReliable => historyDays >= 28 && sessionCount >= 8;

  /// ACWR compares a 7-day window to a 28-day window, so it needs both.
  bool get isAcwrReliable =>
      historyDays >= 28 && chronicDailyAverage > 0 && activeDaysLast28 >= 4;

  TrainingLoadStatus get status => isAcwrReliable
      ? TrainingLoadModel.statusForAcwr(acwr)
      : TrainingLoadStatus.unknown;

  /// How many more days of logging before the fitness curve can be trusted.
  int get daysUntilFitnessReliable => math.max(0, 28 - historyDays);

  /// Non-destructive "what if I do this tomorrow" projection.
  TrainingLoadProjection project(double plannedTss) {
    final planned = plannedTss.clamp(0.0, 1000.0).toDouble();
    final projectedCtl =
        ctl + (planned - ctl) / TrainingLoadModel.ctlTimeConstant;
    final projectedAtl =
        atl + (planned - atl) / TrainingLoadModel.atlTimeConstant;

    // Keep the same ACWR definition as the snapshot: roll the planned day into
    // the acute and chronic windows instead of switching to an ATL/CTL ratio.
    final acuteSum = acuteDailyAverage * 7;
    final chronicSum = chronicDailyAverage * 28;
    final oldestAcuteDay = _tssForOffset(6);
    final oldestChronicDay = _tssForOffset(27);
    final projectedAcute = (acuteSum - oldestAcuteDay + planned) / 7;
    final projectedChronic = (chronicSum - oldestChronicDay + planned) / 28;
    final projectedAcwr = projectedChronic > 0
        ? projectedAcute / projectedChronic
        : (projectedAcute > 0 ? 2.0 : 0.0);

    return TrainingLoadProjection(
      plannedTss: planned,
      ctl: projectedCtl,
      atl: projectedAtl,
      acwr: projectedAcwr,
    );
  }

  double _tssForOffset(int daysAgo) {
    final index = days.length - 1 - daysAgo;
    if (index < 0 || index >= days.length) return 0;
    return days[index].tss;
  }
}

/// Single source of truth for training-load math across the sports surfaces.
///
/// Every screen that talks about fitness, fatigue, form or injury risk should
/// go through this class. Before it existed the app carried four different
/// formulas, so the same week of training produced four different numbers
/// depending on which screen the athlete opened.
///
/// Model:
///  * session load is a TSS equivalent (one hour at threshold = 100),
///  * CTL is a 42-day and ATL a 7-day exponentially weighted moving average,
///    both starting from zero so no fitness is invented for a new athlete,
///  * ACWR compares the 7-day daily average to the 28-day daily average.
class TrainingLoadModel {
  const TrainingLoadModel._();

  static const double ctlTimeConstant = 42.0;
  static const double atlTimeConstant = 7.0;

  /// Longest window the model walks when building the EWMA curves.
  static const int maxHistoryDays = 365;

  static const double _minIntensityFactor = 0.35;
  static const double _maxIntensityFactor = 1.25;

  static TrainingLoadStatus statusForAcwr(double acwr) {
    if (acwr < 0.8) return TrainingLoadStatus.undertraining;
    if (acwr <= 1.3) return TrainingLoadStatus.optimal;
    if (acwr <= 1.5) return TrainingLoadStatus.overreaching;
    return TrainingLoadStatus.danger;
  }

  /// Threshold heart rate used as the reference point for intensity.
  ///
  /// Prefers the lower bound of the athlete's zone 4 (their calibrated
  /// threshold), and falls back to the common 85% of max estimate.
  static double thresholdHeartRate(UserZoneConfig config) {
    final zones = config.hrZones;
    if (zones.length >= 4) {
      final zone4 = zones[3];
      if (zone4.minBpm > 0) return zone4.minBpm.toDouble();
    }
    final maxHr = config.maxHeartRate > 0 ? config.maxHeartRate : 190;
    return maxHr * 0.85;
  }

  /// Functional threshold power, taken from the lower bound of cycling zone 4.
  static double? functionalThresholdPower(UserZoneConfig config) {
    final zones = config.cyclingPowerZones;
    if (zones.length >= 4 && zones[3].minWatts > 0) {
      return zones[3].minWatts.toDouble();
    }
    return null;
  }

  /// Computes peer-reviewed Banister Exponential TRIMP (1991) with exact gender weighting.
  static double computeBanisterTrimp({
    required double durationSeconds,
    required double averageHeartRateBpm,
    required double restingHeartRateBpm,
    required double maxHeartRateBpm,
    bool isFemale = false,
  }) {
    final tMinutes = durationSeconds / 60.0;
    final hrRange = math.max(1.0, maxHeartRateBpm - restingHeartRateBpm);
    final deltaHr = math.min(
      1.0,
      math.max(0.0, (averageHeartRateBpm - restingHeartRateBpm) / hrRange),
    );
    final y = isFemale
        ? 0.86 * math.exp(1.67 * deltaHr)
        : 0.64 * math.exp(1.92 * deltaHr);
    return ((tMinutes * deltaHr * y) * 10).round() / 10;
  }

  /// Computes Coupled EWMA ACWR (Gabbett & Windt 2016) with 7-day and 42-day time constants.
  static double computeCoupledEwmaAcwr({
    required double currentCtl,
    required double currentAtl,
    required double sessionTss,
  }) {
    final lambdaCtl = 1.0 - math.exp(-1.0 / ctlTimeConstant);
    final lambdaAtl = 1.0 - math.exp(-1.0 / atlTimeConstant);
    final newCtl = currentCtl + (lambdaCtl * (sessionTss - currentCtl));
    final newAtl = currentAtl + (lambdaAtl * (sessionTss - currentAtl));
    if (newCtl <= 0) return 1.0;
    return ((newAtl / newCtl) * 100).round() / 100;
  }

  /// TSS-equivalent load of a single session.
  ///
  /// Uses the best signal the session actually carries: cycling power, then
  /// heart rate, then the athlete's RPE, then the stored pace zone.
  static SessionLoad sessionLoad(
    TrainingSession session, {
    UserZoneConfig? zoneConfig,
  }) {
    final config = zoneConfig ?? const UserZoneConfig();
    final seconds = _effectiveSeconds(session);

    if (seconds <= 0) {
      return SessionLoad(
        sessionId: session.id,
        date: session.dateTime,
        tss: 0,
        intensityFactor: 0,
        source: TrainingLoadSource.perceivedEffort,
      );
    }

    final resolved = _resolveIntensity(session, config);
    final intensity = resolved.$1.clamp(
      _minIntensityFactor,
      _maxIntensityFactor,
    );
    final tss = (seconds / 3600) * intensity * intensity * 100;

    return SessionLoad(
      sessionId: session.id,
      date: session.dateTime,
      tss: tss,
      intensityFactor: intensity,
      source: resolved.$2,
    );
  }

  static (double, TrainingLoadSource) _resolveIntensity(
    TrainingSession session,
    UserZoneConfig config,
  ) {
    if (session.activityType.isCyclingLike && session.avgPower != null) {
      final ftp = functionalThresholdPower(config);
      if (ftp != null && ftp > 0 && session.avgPower! > 0) {
        return (session.avgPower! / ftp, TrainingLoadSource.power);
      }
    }

    final avgHr = session.averageHeartRate;
    if (avgHr != null && avgHr > 0) {
      final lthr = thresholdHeartRate(config);
      if (lthr > 0) {
        return (avgHr / lthr, TrainingLoadSource.heartRate);
      }
    }

    final rpe = session.perceivedExertion;
    if (rpe > 0) {
      // RPE 1 maps to a very easy 0.60 IF, RPE 10 to a maximal 1.05.
      return (0.55 + 0.05 * rpe, TrainingLoadSource.perceivedEffort);
    }

    final paceZone = session.paceZone.clamp(1, 5);
    return (0.55 + paceZone * 0.09, TrainingLoadSource.paceZone);
  }

  static int _effectiveSeconds(TrainingSession session) {
    final moving = session.movingTime.inSeconds;
    final elapsed = session.duration.inSeconds;
    final seconds = moving > 0 ? moving : elapsed;
    // Guard against corrupt imports claiming multi-day sessions.
    return seconds.clamp(0, 86400);
  }

  /// Builds the full fitness/fatigue/form model from the athlete's sessions.
  ///
  /// [displayDays] controls how many trailing days end up in
  /// [TrainingLoadSnapshot.days]; the EWMA itself always walks the full
  /// available history so the curves are not seeded with invented values.
  static TrainingLoadSnapshot build({
    required List<TrainingSession> sessions,
    DateTime? referenceDate,
    UserZoneConfig? zoneConfig,
    int displayDays = 30,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final loads = <SessionLoad>[];
    final tssByDay = <DateTime, double>{};
    DateTime? firstSessionDay;

    for (final session in sessions) {
      final day = DateTime(
        session.dateTime.year,
        session.dateTime.month,
        session.dateTime.day,
      );
      if (day.isAfter(today)) continue;
      if (today.difference(day).inDays > maxHistoryDays) continue;

      final load = sessionLoad(session, zoneConfig: zoneConfig);
      if (load.tss <= 0) continue;

      loads.add(load);
      tssByDay[day] = (tssByDay[day] ?? 0) + load.tss;
      if (firstSessionDay == null || day.isBefore(firstSessionDay)) {
        firstSessionDay = day;
      }
    }

    final startDay = firstSessionDay ?? today;
    final historyDays = today.difference(startDay).inDays;
    final windowDays = math.max(historyDays, displayDays - 1);

    // Walk forward from the first session so both averages start at zero.
    var ctl = 0.0;
    var atl = 0.0;
    final allDays = <TrainingLoadDay>[];

    for (var offset = windowDays; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final dayTss = tssByDay[day] ?? 0.0;
      ctl += (dayTss - ctl) / ctlTimeConstant;
      atl += (dayTss - atl) / atlTimeConstant;
      allDays.add(TrainingLoadDay(date: day, tss: dayTss, ctl: ctl, atl: atl));
    }

    final days = allDays.length > displayDays
        ? allDays.sublist(allDays.length - displayDays)
        : allDays;

    var acuteSum = 0.0;
    var chronicSum = 0.0;
    var activeDaysLast28 = 0;
    for (var offset = 0; offset < 28; offset++) {
      final day = today.subtract(Duration(days: offset));
      final dayTss = tssByDay[day] ?? 0.0;
      chronicSum += dayTss;
      if (dayTss > 0) activeDaysLast28++;
      if (offset < 7) acuteSum += dayTss;
    }

    final acuteDailyAverage = acuteSum / 7;
    final chronicDailyAverage = chronicSum / 28;
    final acwr = chronicDailyAverage > 0
        ? acuteDailyAverage / chronicDailyAverage
        : (acuteDailyAverage > 0 ? 2.0 : 0.0);

    return TrainingLoadSnapshot(
      referenceDate: today,
      days: days,
      sessionLoads: loads,
      ctl: ctl,
      atl: atl,
      acuteDailyAverage: acuteDailyAverage,
      chronicDailyAverage: chronicDailyAverage,
      acwr: acwr,
      historyDays: historyDays,
      sessionCount: loads.length,
      activeDaysLast28: activeDaysLast28,
      dominantSource: _dominantSource(loads),
    );
  }

  static TrainingLoadSource? _dominantSource(List<SessionLoad> loads) {
    if (loads.isEmpty) return null;
    final counts = <TrainingLoadSource, int>{};
    for (final load in loads) {
      counts[load.source] = (counts[load.source] ?? 0) + 1;
    }
    var best = counts.entries.first;
    for (final entry in counts.entries) {
      if (entry.value > best.value) best = entry;
    }
    return best.key;
  }
}
