import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../models/split_data.dart';
import '../../models/training_session.dart';

@immutable
class SplitComparisonRow {
  const SplitComparisonRow({
    required this.kilometer,
    this.paceASec,
    this.paceBSec,
    this.paceDeltaSec,
    this.hrA,
    this.hrB,
    this.hrDelta,
  });

  final int kilometer;
  final double? paceASec;
  final double? paceBSec;
  final double? paceDeltaSec; // negative => session A was faster
  final double? hrA;
  final double? hrB;
  final double? hrDelta;
}

@immutable
class WorkoutComparisonReport {
  const WorkoutComparisonReport({
    required this.sessionA,
    required this.sessionB,
    required this.distanceDeltaKm,
    required this.durationDelta,
    this.avgPaceASec,
    this.avgPaceBSec,
    this.avgPaceDeltaSec,
    this.avgHrA,
    this.avgHrB,
    this.avgHrDelta,
    this.elevationDeltaM,
    this.efficiencyFactorA,
    this.efficiencyFactorB,
    this.efficiencyDeltaPct,
    required this.splitRows,
    required this.headlineSummary,
  });

  final TrainingSession sessionA;
  final TrainingSession sessionB;
  final double distanceDeltaKm;
  final Duration durationDelta;
  final double? avgPaceASec;
  final double? avgPaceBSec;
  final double? avgPaceDeltaSec; // negative => session A faster per km
  final double? avgHrA;
  final double? avgHrB;
  final double? avgHrDelta;
  final double? elevationDeltaM;
  final double? efficiencyFactorA;
  final double? efficiencyFactorB;
  final double? efficiencyDeltaPct;
  final List<SplitComparisonRow> splitRows;
  final String headlineSummary;
}

class WorkoutComparisonService {
  const WorkoutComparisonService._();

  static double? effectivePaceSecondsPerKm(TrainingSession session) {
    if (session.averagePace != null &&
        session.averagePace!.isFinite &&
        session.averagePace! > 0) {
      return session.averagePace!;
    }
    if (session.distance > 0 && session.duration.inSeconds > 0) {
      return session.duration.inSeconds / session.distance;
    }
    return null;
  }

  static double? computeEfficiencyFactor(TrainingSession session) {
    final hr = session.averageHeartRate;
    if (hr == null || !hr.isFinite || hr <= 30) return null;
    final activeDuration = session.movingTime.inSeconds > 0
        ? session.movingTime
        : session.duration;
    final minutes = activeDuration.inSeconds / 60.0;
    if (minutes <= 0 || session.distance <= 0) return null;
    final metersPerMin = (session.distance * 1000.0) / minutes;
    return metersPerMin / hr;
  }

  static List<TrainingSession> rankComparableCandidates(
    TrainingSession target,
    List<TrainingSession> allSessions,
  ) {
    final candidates = allSessions
        .where((s) => s.id != target.id)
        .toList(growable: false);
    if (candidates.length <= 1) return candidates;

    int familyTier(TrainingSession s) {
      if (s.activityType == target.activityType) return 0;
      if (target.activityType.isRunningLike && s.activityType.isRunningLike) {
        return 1;
      }
      if (target.activityType.isCyclingLike && s.activityType.isCyclingLike) {
        return 1;
      }
      return 2;
    }

    final sorted = List<TrainingSession>.from(candidates);
    sorted.sort((a, b) {
      final tierCmp = familyTier(a).compareTo(familyTier(b));
      if (tierCmp != 0) return tierCmp;
      final distDiffA = (a.distance - target.distance).abs();
      final distDiffB = (b.distance - target.distance).abs();
      final distCmp = distDiffA.compareTo(distDiffB);
      if (distCmp != 0) return distCmp;
      return b.dateTime.compareTo(a.dateTime);
    });
    return sorted;
  }

  static WorkoutComparisonReport compare(
    TrainingSession sessionA,
    TrainingSession sessionB,
  ) {
    final distanceDeltaKm = sessionA.distance - sessionB.distance;
    final durationDelta = sessionA.duration - sessionB.duration;

    final avgPaceASec = effectivePaceSecondsPerKm(sessionA);
    final avgPaceBSec = effectivePaceSecondsPerKm(sessionB);
    final avgPaceDeltaSec = (avgPaceASec != null && avgPaceBSec != null)
        ? (avgPaceASec - avgPaceBSec)
        : null;

    final avgHrA =
        sessionA.averageHeartRate != null && sessionA.averageHeartRate! > 0
        ? sessionA.averageHeartRate
        : null;
    final avgHrB =
        sessionB.averageHeartRate != null && sessionB.averageHeartRate! > 0
        ? sessionB.averageHeartRate
        : null;
    final avgHrDelta = (avgHrA != null && avgHrB != null)
        ? (avgHrA - avgHrB)
        : null;

    final elevationDeltaM =
        (sessionA.elevationGain != null && sessionB.elevationGain != null)
        ? (sessionA.elevationGain! - sessionB.elevationGain!)
        : null;

    final efA = computeEfficiencyFactor(sessionA);
    final efB = computeEfficiencyFactor(sessionB);
    final efDeltaPct = (efA != null && efB != null && efB > 0)
        ? (((efA - efB) / efB) * 100.0)
        : null;

    final splitsA = sessionA.splitsData?.splits ?? const <Split>[];
    final splitsB = sessionB.splitsData?.splits ?? const <Split>[];
    final maxSplits = math.max(splitsA.length, splitsB.length);
    final rows = <SplitComparisonRow>[];

    for (var i = 0; i < maxSplits; i++) {
      final sA = i < splitsA.length ? splitsA[i] : null;
      final sB = i < splitsB.length ? splitsB[i] : null;
      final pA = sA?.computedPaceSecondsPerKm;
      final pB = sB?.computedPaceSecondsPerKm;
      final pDelta = (pA != null && pB != null) ? (pA - pB) : null;
      final hA = sA?.avgHeartRate;
      final hB = sB?.avgHeartRate;
      final hDelta = (hA != null && hB != null) ? (hA - hB) : null;

      rows.add(
        SplitComparisonRow(
          kilometer: i + 1,
          paceASec: pA,
          paceBSec: pB,
          paceDeltaSec: pDelta,
          hrA: hA,
          hrB: hB,
          hrDelta: hDelta,
        ),
      );
    }

    final headlineSummary = _buildHeadlineSummary(
      avgPaceDeltaSec: avgPaceDeltaSec,
      avgHrDelta: avgHrDelta,
      efficiencyDeltaPct: efDeltaPct,
      distanceDeltaKm: distanceDeltaKm,
    );

    return WorkoutComparisonReport(
      sessionA: sessionA,
      sessionB: sessionB,
      distanceDeltaKm: distanceDeltaKm,
      durationDelta: durationDelta,
      avgPaceASec: avgPaceASec,
      avgPaceBSec: avgPaceBSec,
      avgPaceDeltaSec: avgPaceDeltaSec,
      avgHrA: avgHrA,
      avgHrB: avgHrB,
      avgHrDelta: avgHrDelta,
      elevationDeltaM: elevationDeltaM,
      efficiencyFactorA: efA,
      efficiencyFactorB: efB,
      efficiencyDeltaPct: efDeltaPct,
      splitRows: List<SplitComparisonRow>.unmodifiable(rows),
      headlineSummary: headlineSummary,
    );
  }

  static String _buildHeadlineSummary({
    double? avgPaceDeltaSec,
    double? avgHrDelta,
    double? efficiencyDeltaPct,
    required double distanceDeltaKm,
  }) {
    if (avgPaceDeltaSec != null) {
      final absPace = avgPaceDeltaSec.abs().round();
      if (absPace < 2 &&
          efficiencyDeltaPct != null &&
          efficiencyDeltaPct.abs() >= 1.0) {
        final efSign = efficiencyDeltaPct > 0 ? '+' : '';
        return 'Stejné tempo • EF $efSign${efficiencyDeltaPct.toStringAsFixed(1)} %';
      }
      if (avgPaceDeltaSec <= -2) {
        final hrNote = avgHrDelta != null && avgHrDelta < -1
            ? ' při nižším tepu (${avgHrDelta.round()} bpm)'
            : '';
        return 'Trénink A byl o $absPace s/km rychlejší$hrNote';
      }
      if (avgPaceDeltaSec >= 2) {
        final hrNote = avgHrDelta != null && avgHrDelta < -1
            ? ' s úsporou ${avgHrDelta.abs().round()} bpm'
            : '';
        return 'Trénink A byl o $absPace s/km volnější$hrNote';
      }
    }
    final distSign = distanceDeltaKm >= 0 ? '+' : '';
    return 'Rozdíl vzdálenosti $distSign${distanceDeltaKm.toStringAsFixed(2)} km';
  }
}
