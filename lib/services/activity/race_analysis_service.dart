import '../../models/synced_activity.dart';
import '../../models/training_session.dart';
import '../../utils/formatters.dart';

class RaceAnalysisService {
  static const List<double> _standardRaceDistancesMeters = <double>[
    100,
    200,
    300,
    400,
    600,
    800,
    1000,
    1500,
    1609.34,
    3000,
    5000,
    10000,
    21097.5,
    42195,
  ];

  static bool canAnalyze(SyncedActivity activity) {
    return activity.activityType.isRunningLike &&
        activity.distanceMeters >= 300 &&
        _distanceSeries(
              rawDistances: activity.distanceBySecond,
              expectedTotalMeters: activity.distanceMeters,
            ).length >=
            5;
  }

  static RaceAnalysisResult? analyze(SyncedActivity activity) {
    if (!canAnalyze(activity)) {
      return null;
    }

    final distances = _distanceSeries(
      rawDistances: activity.distanceBySecond,
      expectedTotalMeters: activity.distanceMeters,
    );
    final targetDistanceMeters = _detectTargetDistanceMeters(
      activity,
      distances,
    );
    if (targetDistanceMeters == null) {
      return null;
    }

    final segment = _findFastestSegment(
      distances: distances,
      targetDistanceMeters: targetDistanceMeters,
    );
    if (segment == null) {
      return null;
    }

    final splitDistanceMeters = _splitDistanceFor(targetDistanceMeters);
    final checkpoints = _buildCheckpoints(
      distances: distances,
      segment: segment,
      splitDistanceMeters: splitDistanceMeters,
    );

    final averagePaceSecondsPerKm =
        segment.durationSeconds / (targetDistanceMeters / 1000.0);
    final firstSplit = checkpoints.isNotEmpty ? checkpoints.first : null;
    final lastSplit = checkpoints.isNotEmpty ? checkpoints.last : null;
    final middleSplits = checkpoints.length > 2
        ? checkpoints.sublist(1, checkpoints.length - 1)
        : const <RaceAnalysisCheckpoint>[];
    final middleAverage = middleSplits.isEmpty
        ? null
        : middleSplits
                  .map((split) => split.durationSeconds)
                  .reduce((a, b) => a + b) /
              middleSplits.length;

    final openingDelta = firstSplit == null
        ? 0.0
        : (firstSplit.durationSeconds - checkpointsAverage(checkpoints)) /
              checkpointsAverage(checkpoints);
    final closingDelta = lastSplit == null
        ? 0.0
        : (lastSplit.durationSeconds - checkpointsAverage(checkpoints)) /
              checkpointsAverage(checkpoints);

    final startedConservative = firstSplit != null && openingDelta > 0.04;
    final startedTooFast =
        firstSplit != null &&
        openingDelta < -0.04 &&
        lastSplit != null &&
        closingDelta > 0.04;
    final fadedLate =
        lastSplit != null &&
        ((middleAverage != null &&
                lastSplit.durationSeconds > middleAverage * 1.05) ||
            closingDelta > 0.04);
    final closedStrong = lastSplit != null && closingDelta < -0.03;

    final headline = _buildHeadline(
      targetDistanceMeters: targetDistanceMeters,
      durationSeconds: segment.durationSeconds,
    );
    final summary = _buildSummaryBullets(
      targetDistanceMeters: targetDistanceMeters,
      segment: segment,
      checkpoints: checkpoints,
      startedConservative: startedConservative,
      startedTooFast: startedTooFast,
      fadedLate: fadedLate,
      closedStrong: closedStrong,
      averagePaceSecondsPerKm: averagePaceSecondsPerKm,
    );
    final trainingFocus = _buildTrainingFocusBullets(
      targetDistanceMeters: targetDistanceMeters,
      startedConservative: startedConservative,
      startedTooFast: startedTooFast,
      fadedLate: fadedLate,
      closedStrong: closedStrong,
    );

    return RaceAnalysisResult(
      headline: headline,
      targetLabel: _formatDistanceLabel(targetDistanceMeters),
      targetDistanceMeters: targetDistanceMeters,
      estimatedStartSeconds: segment.startSeconds,
      estimatedFinishSeconds: segment.finishSeconds,
      durationSeconds: segment.durationSeconds,
      averagePaceSecondsPerKm: averagePaceSecondsPerKm,
      splitDistanceMeters: splitDistanceMeters,
      checkpoints: checkpoints,
      summaryBullets: summary,
      trainingFocusBullets: trainingFocus,
      startedConservative: startedConservative,
      startedTooFast: startedTooFast,
      fadedLate: fadedLate,
      closedStrong: closedStrong,
    );
  }

  static bool canAnalyzeSession(TrainingSession session) {
    return session.activityType.isRunningLike &&
        session.distance >= 0.3 &&
        _distanceSeries(
              rawDistances: session.distanceBySecond,
              expectedTotalMeters: session.distance * 1000,
            ).length >=
            5;
  }

  static RaceAnalysisResult? analyzeSession(TrainingSession session) {
    if (!canAnalyzeSession(session)) {
      return null;
    }

    final activity = SyncedActivity(
      id: session.id,
      stravaActivityId: session.id,
      name: session.notes ?? session.resolvedActivityLabel,
      startDate: session.dateTime,
      activityType: session.activityType,
      activityTypeLabel:
          session.activityTypeLabel ?? session.resolvedActivityLabel,
      distanceMeters: session.distance * 1000,
      movingTime: session.movingTime,
      elapsedTime: session.duration,
      averageHeartRate: session.averageHeartRate,
      maxHeartRate: session.maxHeartRate,
      averageSpeed: session.avgSpeed != null ? session.avgSpeed! / 3.6 : null,
      maxSpeed: session.maxSpeed != null ? session.maxSpeed! / 3.6 : null,
      averagePower: session.avgPower?.toDouble(),
      maxPower: session.maxPower?.toDouble(),
      bestPace: session.bestPace,
      routePoints: session.route ?? const [],
      heartRateBySecond: session.heartRateBySecond,
      paceBySecond: session.paceBySecond,
      speedBySecond: session.speedBySecond,
      powerBySecond: session.powerBySecond,
      tymeMinuteVolumeBySecond: session.tymeMinuteVolumeBySecond,
      tymeBreathRateBySecond: session.tymeBreathRateBySecond,
      tymeTidalVolumeBySecond: session.tymeTidalVolumeBySecond,
      elevationBySecond: session.elevationBySecond,
      distanceBySecond: session.distanceBySecond,
    );
    return analyze(activity);
  }

  static List<double> _distanceSeries({
    required List<double>? rawDistances,
    required double expectedTotalMeters,
  }) {
    final raw = rawDistances;
    if (raw == null || raw.isEmpty) {
      return <double>[];
    }

    final scale = _distanceScale(
      rawLastDistance: raw.last,
      expectedTotalMeters: expectedTotalMeters,
    );
    double previous = 0;
    return raw
        .map((value) {
          final scaled = value.isNaN ? previous : value * scale;
          final sanitized = scaled.isNaN
              ? previous
              : scaled.clamp(previous, double.infinity);
          previous = sanitized;
          return sanitized;
        })
        .toList(growable: false);
  }

  static double _distanceScale({
    required double rawLastDistance,
    required double expectedTotalMeters,
  }) {
    if (rawLastDistance <= 0 || expectedTotalMeters <= 0) {
      return 1.0;
    }

    final meterDelta = (rawLastDistance - expectedTotalMeters).abs();
    final kilometerDelta = ((rawLastDistance * 1000) - expectedTotalMeters)
        .abs();
    return kilometerDelta < meterDelta ? 1000.0 : 1.0;
  }

  static double? _detectTargetDistanceMeters(
    SyncedActivity activity,
    List<double> distances,
  ) {
    final hinted = _distanceHintFromName(activity.name);
    final totalDistance = distances.last;

    if (hinted != null &&
        hinted >= 100 &&
        hinted <= totalDistance + _distanceTolerance(hinted)) {
      return hinted;
    }

    double? bestDistance;
    double bestDelta = double.infinity;
    for (final standardDistance in _standardRaceDistancesMeters) {
      final delta = (standardDistance - totalDistance).abs();
      if (delta <= _distanceTolerance(standardDistance) && delta < bestDelta) {
        bestDistance = standardDistance;
        bestDelta = delta;
      }
    }

    if (bestDistance != null) {
      return bestDistance;
    }

    if (totalDistance >= 600 && totalDistance <= 1200) {
      final rounded = (totalDistance / 100).round() * 100.0;
      if ((rounded - totalDistance).abs() <= 75) {
        return rounded;
      }
    }

    return totalDistance >= 1000 ? totalDistance : null;
  }

  static double _distanceTolerance(double distanceMeters) {
    return distanceMeters <= 1000
        ? 90
        : distanceMeters <= 5000
        ? distanceMeters * 0.12
        : distanceMeters * 0.08;
  }

  static double? _distanceHintFromName(String name) {
    final normalized = name.toLowerCase();

    if (normalized.contains('half marathon')) return 21097.5;
    if (normalized.contains('marathon')) return 42195;
    if (normalized.contains('5k')) return 5000;
    if (normalized.contains('10k')) return 10000;
    if (normalized.contains('mile')) return 1609.34;

    final meterMatch = RegExp(
      r'(^|[^0-9])(800|1500|3000|5000|10000)(m)?([^0-9]|$)',
    ).firstMatch(normalized);
    if (meterMatch != null) {
      return double.tryParse(meterMatch.group(2) ?? '');
    }

    return null;
  }

  static _RaceSegment? _findFastestSegment({
    required List<double> distances,
    required double targetDistanceMeters,
  }) {
    _RaceSegment? best;
    var endIndex = 0;

    for (var startIndex = 0; startIndex < distances.length - 1; startIndex++) {
      final startDistance = distances[startIndex];
      while (endIndex < distances.length &&
          distances[endIndex] - startDistance < targetDistanceMeters) {
        endIndex++;
      }

      if (endIndex >= distances.length) {
        break;
      }

      final finishSeconds = _interpolateTimeForDistance(
        distances: distances,
        distanceMeters: startDistance + targetDistanceMeters,
        lowerIndex: endIndex - 1,
      );
      final startSeconds = startIndex.toDouble();
      final durationSeconds = finishSeconds - startSeconds;

      if (durationSeconds <= 0) {
        continue;
      }

      final candidate = _RaceSegment(
        startSeconds: startSeconds,
        finishSeconds: finishSeconds,
        durationSeconds: durationSeconds,
        startDistanceMeters: startDistance,
        finishDistanceMeters: startDistance + targetDistanceMeters,
      );

      if (best == null || candidate.durationSeconds < best.durationSeconds) {
        best = candidate;
      }
    }

    return best;
  }

  static double _interpolateTimeForDistance({
    required List<double> distances,
    required double distanceMeters,
    int? lowerIndex,
  }) {
    var start = (lowerIndex ?? 0).clamp(0, distances.length - 1);
    while (start > 0 && distances[start] >= distanceMeters) {
      start--;
    }

    for (var i = start; i < distances.length - 1; i++) {
      final current = distances[i];
      final next = distances[i + 1];
      if (distanceMeters <= next) {
        final delta = next - current;
        if (delta <= 0) {
          return (i + 1).toDouble();
        }
        final ratio = ((distanceMeters - current) / delta).clamp(0.0, 1.0);
        return i + ratio;
      }
    }

    return (distances.length - 1).toDouble();
  }

  static double _splitDistanceFor(double targetDistanceMeters) {
    if (targetDistanceMeters <= 1200) return 200;
    if (targetDistanceMeters <= 3200) return 400;
    return 1000;
  }

  static List<RaceAnalysisCheckpoint> _buildCheckpoints({
    required List<double> distances,
    required _RaceSegment segment,
    required double splitDistanceMeters,
  }) {
    final checkpoints = <RaceAnalysisCheckpoint>[];
    final splitCount = (segment.distanceMeters / splitDistanceMeters).floor();
    if (splitCount <= 0) {
      return checkpoints;
    }

    double previousTime = segment.startSeconds;
    for (var i = 1; i <= splitCount; i++) {
      final distance = segment.startDistanceMeters + (splitDistanceMeters * i);
      final time = _interpolateTimeForDistance(
        distances: distances,
        distanceMeters: distance,
      );
      final splitSeconds = time - previousTime;
      checkpoints.add(
        RaceAnalysisCheckpoint(
          label: _formatDistanceLabel(splitDistanceMeters * i),
          distanceMeters: splitDistanceMeters * i,
          cumulativeSeconds: time - segment.startSeconds,
          durationSeconds: splitSeconds,
          paceSecondsPerKm: splitSeconds / (splitDistanceMeters / 1000.0),
        ),
      );
      previousTime = time;
    }
    return checkpoints;
  }

  static List<String> _buildSummaryBullets({
    required double targetDistanceMeters,
    required _RaceSegment segment,
    required List<RaceAnalysisCheckpoint> checkpoints,
    required bool startedConservative,
    required bool startedTooFast,
    required bool fadedLate,
    required bool closedStrong,
    required double averagePaceSecondsPerKm,
  }) {
    final bullets = <String>[
      'Nejrychlejsi usek ${_formatDistanceLabel(targetDistanceMeters)} vychazi od ${_formatClock(segment.startSeconds)} do ${_formatClock(segment.finishSeconds)} a trval ${_formatRaceTime(segment.durationSeconds)}.',
      'Prumerne tempo v tomhle useku bylo ${_formatPace(averagePaceSecondsPerKm)} /km.',
    ];

    if (checkpoints.length >= 2) {
      final first = checkpoints.first;
      final last = checkpoints.last;
      bullets.add(
        'Oteviraci split ${_formatSplitDuration(first.durationSeconds)} vs zaverecny split ${_formatSplitDuration(last.durationSeconds)} ukazuje, jak ses do useku polozil.',
      );
    }

    if (startedTooFast) {
      bullets.add(
        'Rozbeh byl agresivnejsi nez zbytek useku a v zaveru je videt cena za rychly start.',
      );
    } else if (startedConservative) {
      bullets.add(
        'Prvni split byl opatrnejsi, takze ses do zavodniho rytmu dostal az po startu.',
      );
    } else {
      bullets.add(
        'Start useku byl celkem dobre trefeny a neztratil jsi hned na prvnich metrech.',
      );
    }

    if (fadedLate) {
      bullets.add(
        'Posledni cast useku zpomalila, takze v konci dosel rytmus nebo rezerva.',
      );
    } else if (closedStrong) {
      bullets.add(
        'Zaver vypada silne, posledni cast byla rychla a drzel ses az do cile.',
      );
    } else {
      bullets.add('Zaver byl pomerne stabilni bez vyrazneho rozpadu.');
    }

    return bullets;
  }

  static List<String> _buildTrainingFocusBullets({
    required double targetDistanceMeters,
    required bool startedConservative,
    required bool startedTooFast,
    required bool fadedLate,
    required bool closedStrong,
  }) {
    final bullets = <String>[];

    if (startedConservative) {
      bullets.add(
        'V treningu dej prostor rychlejsimu rozbehu do zavodniho tempa, treba 3-5x ${targetDistanceMeters >= 1000 ? '300 m' : '150-200 m'} s plnou kontrolou prvnich kroku.',
      );
    }

    if (startedTooFast) {
      bullets.add(
        'Vyplati se pilovat prvni cast zavodu pod kontrolou. Pomuze pace judgement: rozklusat, pak kratke useky v presnem zavodnim rytmu a ucit se neprepalit prvnich 100-200 m.',
      );
    }

    if (fadedLate) {
      bullets.add(
        'Konec useku chce lepsi odolnost. Zkus treningy, kde bezis zavodni usek po predunave nebo koncis posledni repetition rychleji nez predchozi.',
      );
    }

    if (!startedConservative && !startedTooFast && !fadedLate && closedStrong) {
      bullets.add(
        'Profil useku vypada zdrave. Drz podobny model a v treningu staci ladit detaily: prvni kroky, drzeni rytmu a finish pod unavou.',
      );
    }

    if (bullets.isEmpty) {
      bullets.add(
        'Usek je vyrovnany, takze nejvetsi potencial bude v jemnem zrychleni stredni casti a v opakovanem nacviku zavodniho rytmu.',
      );
    }

    return bullets;
  }

  static String _buildHeadline({
    required double targetDistanceMeters,
    required double durationSeconds,
  }) {
    return '${_formatDistanceLabel(targetDistanceMeters)} za ${_formatRaceTime(durationSeconds)}';
  }

  static String _formatDistanceLabel(double distanceMeters) {
    if ((distanceMeters - 1609.34).abs() < 2) return '1 mile';
    if ((distanceMeters - 21097.5).abs() < 5) return 'half marathon';
    if ((distanceMeters - 42195).abs() < 5) return 'marathon';
    if (distanceMeters >= 1000 && distanceMeters % 1000 == 0) {
      return '${(distanceMeters / 1000).toStringAsFixed(0)} km';
    }
    return '${distanceMeters.toStringAsFixed(0)} m';
  }

  static String _formatClock(double seconds) {
    final total = seconds.round();
    final minutes = total ~/ 60;
    final remainder = total % 60;
    return '$minutes:${remainder.toString().padLeft(2, '0')}';
  }

  static String _formatRaceTime(double seconds) {
    final totalHundredths = (seconds * 100).round();
    final totalSeconds = totalHundredths ~/ 100;
    final hundredths = totalHundredths % 100;
    final minutes = totalSeconds ~/ 60;
    final remainder = totalSeconds % 60;
    if (minutes > 0) {
      return '$minutes:${remainder.toString().padLeft(2, '0')}.${hundredths.toString().padLeft(2, '0')}';
    }
    return '$remainder.${hundredths.toString().padLeft(2, '0')} s';
  }

  static String _formatPace(double secondsPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secondsPerKm,
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }

  static String _formatSplitDuration(double seconds) {
    final rounded = seconds.round();
    final minutes = rounded ~/ 60;
    final remainder = rounded % 60;
    if (minutes == 0) {
      return '${remainder}s';
    }
    return '$minutes:${remainder.toString().padLeft(2, '0')}';
  }
}

double checkpointsAverage(List<RaceAnalysisCheckpoint> checkpoints) {
  if (checkpoints.isEmpty) return 1;
  return checkpoints
          .map((split) => split.durationSeconds)
          .reduce((a, b) => a + b) /
      checkpoints.length;
}

class RaceAnalysisResult {
  final String headline;
  final String targetLabel;
  final double targetDistanceMeters;
  final double estimatedStartSeconds;
  final double estimatedFinishSeconds;
  final double durationSeconds;
  final double averagePaceSecondsPerKm;
  final double splitDistanceMeters;
  final List<RaceAnalysisCheckpoint> checkpoints;
  final List<String> summaryBullets;
  final List<String> trainingFocusBullets;
  final bool startedConservative;
  final bool startedTooFast;
  final bool fadedLate;
  final bool closedStrong;

  const RaceAnalysisResult({
    required this.headline,
    required this.targetLabel,
    required this.targetDistanceMeters,
    required this.estimatedStartSeconds,
    required this.estimatedFinishSeconds,
    required this.durationSeconds,
    required this.averagePaceSecondsPerKm,
    required this.splitDistanceMeters,
    required this.checkpoints,
    required this.summaryBullets,
    required this.trainingFocusBullets,
    required this.startedConservative,
    required this.startedTooFast,
    required this.fadedLate,
    required this.closedStrong,
  });
}

class RaceAnalysisCheckpoint {
  final String label;
  final double distanceMeters;
  final double cumulativeSeconds;
  final double durationSeconds;
  final double paceSecondsPerKm;

  const RaceAnalysisCheckpoint({
    required this.label,
    required this.distanceMeters,
    required this.cumulativeSeconds,
    required this.durationSeconds,
    required this.paceSecondsPerKm,
  });
}

class _RaceSegment {
  final double startSeconds;
  final double finishSeconds;
  final double durationSeconds;
  final double startDistanceMeters;
  final double finishDistanceMeters;

  const _RaceSegment({
    required this.startSeconds,
    required this.finishSeconds,
    required this.durationSeconds,
    required this.startDistanceMeters,
    required this.finishDistanceMeters,
  });

  double get distanceMeters => finishDistanceMeters - startDistanceMeters;
}
