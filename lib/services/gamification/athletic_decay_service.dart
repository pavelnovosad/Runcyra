import 'dart:math' as math;
import '../../models/gamification/athletic_decay_models.dart';
import '../../models/training_session.dart';

/// Service analyzing training logs to evaluate physiological skill retention
/// using scientific Half-Life Regression ($p = 2^{-\Delta t / h}$).
class AthleticDecayService {
  const AthleticDecayService();

  /// Evaluates the complete athletic decay state across all 3 key capacities.
  AthleticDecayState evaluateDecay({
    required List<TrainingSession> sessions,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();

    DateTime? lastSpeedDate;
    DateTime? lastLactateDate;
    DateTime? lastAerobicDate;

    // Sort sessions newest to oldest
    final sorted = List<TrainingSession>.from(sessions)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    for (final session in sorted) {
      if (session.dateTime.isAfter(now)) continue; // skip future sessions

      // 1. Check for Speed & Neuromuscular stimulus
      if (lastSpeedDate == null && _isSpeedStimulus(session)) {
        lastSpeedDate = session.dateTime;
      }

      // 2. Check for Lactate & Threshold stimulus
      if (lastLactateDate == null && _isLactateStimulus(session)) {
        lastLactateDate = session.dateTime;
      }

      // 3. Check for Aerobic Base stimulus
      if (lastAerobicDate == null && _isAerobicBaseStimulus(session)) {
        lastAerobicDate = session.dateTime;
      }

      // Early break if all 3 stimuli dates are identified
      if (lastSpeedDate != null &&
          lastLactateDate != null &&
          lastAerobicDate != null) {
        break;
      }
    }

    final speedDays = _daysBetween(lastSpeedDate, now, defaultDays: 5);
    final lactateDays = _daysBetween(lastLactateDate, now, defaultDays: 4);
    final aerobicDays = _daysBetween(lastAerobicDate, now, defaultDays: 2);

    final speedStatus = CapacityStatus.calculate(
      type: AthleticCapacityType.speed,
      daysSinceLastStimulus: speedDays,
      lastStimulusDate: lastSpeedDate,
      customRecommendation:
          'Doporučeno zítra: 4× 60m rovinky s důrazem na techniku a frekvenci',
    );

    final lactateStatus = CapacityStatus.calculate(
      type: AthleticCapacityType.lactate,
      daysSinceLastStimulus: lactateDays,
      lastStimulusDate: lastLactateDate,
      customRecommendation:
          'Doporučeno: 3× 2km v tempu 10k (pauza 2 min klus) pro stabilizaci laktátu',
    );

    final aerobicStatus = CapacityStatus.calculate(
      type: AthleticCapacityType.aerobicBase,
      daysSinceLastStimulus: aerobicDays,
      lastStimulusDate: lastAerobicDate,
      customRecommendation:
          'Doporučeno: 75min lehký vytrvalostní běh v Zóně 2 pro obnovu mitochondrií',
    );

    return AthleticDecayState(
      speed: speedStatus,
      lactate: lactateStatus,
      aerobicBase: aerobicStatus,
      evaluatedAt: now,
    );
  }

  /// Speed stimulus: strides, track work, sprints, short high-cadence reps.
  bool _isSpeedStimulus(TrainingSession session) {
    if (!session.activityType.isRunningLike) return false;

    final tag = (session.trainingTag ?? '').toLowerCase();
    final notes = (session.notes ?? '').toLowerCase();

    if (tag.contains('sprint') ||
        tag.contains('track') ||
        tag.contains('dráh') ||
        tag.contains('rovink') ||
        tag.contains('strides') ||
        tag.contains('interval') ||
        tag.contains('úseky') ||
        notes.contains('sprint') ||
        notes.contains('rovinky')) {
      return true;
    }

    // Fast pace (< 3:45 /km) or high speed
    if (session.bestPace != null && session.bestPace! < 3.75) {
      return true;
    }

    // Very fast average pace with shorter distance
    if (session.averagePaceMinutesPerKm != null &&
        session.averagePaceMinutesPerKm! < 4.0 &&
        session.distance <= 5.0) {
      return true;
    }

    // Splits detection: any individual km split under 3:50/km
    if (session.splitsData != null) {
      final fastSplit = session.splitsData!.splits.any((s) {
        final pace = s.paceSecondsPerKm;
        return pace != null && pace < 230; // 3:50/km = 230s
      });
      if (fastSplit) return true;
    }

    return false;
  }

  /// Lactate stimulus: threshold runs, tempo pace, Zone 4 sustained efforts.
  bool _isLactateStimulus(TrainingSession session) {
    if (!session.activityType.isRunningLike) return false;

    final tag = (session.trainingTag ?? '').toLowerCase();
    final notes = (session.notes ?? '').toLowerCase();

    if (tag.contains('tempo') ||
        tag.contains('threshold') ||
        tag.contains('práh') ||
        tag.contains('laktát') ||
        notes.contains('tempo') ||
        notes.contains('práh')) {
      return true;
    }

    if (session.heartRateZone == 4 || session.paceZone == 4) {
      return true;
    }

    // Perceived exertion 7-9 (high threshold effort)
    if (session.perceivedExertion >= 7 && session.perceivedExertion <= 9) {
      return true;
    }

    // Sustained 25+ min run with solid pace
    if (session.duration.inMinutes >= 25 &&
        session.averagePaceMinutesPerKm != null &&
        session.averagePaceMinutesPerKm! <= 4.5 &&
        session.distance >= 5.0) {
      return true;
    }

    return false;
  }

  /// Aerobic base stimulus: long runs, Zone 2 volume, endurance over 45 minutes.
  bool _isAerobicBaseStimulus(TrainingSession session) {
    if (!session.activityType.isRunningLike &&
        session.activityType != ActivityType.cycling) {
      return false;
    }

    final tag = (session.trainingTag ?? '').toLowerCase();
    final notes = (session.notes ?? '').toLowerCase();

    if (tag.contains('long') ||
        tag.contains('dlouh') ||
        tag.contains('base') ||
        tag.contains('objem') ||
        tag.contains('vytrvalost') ||
        tag.contains('základ') ||
        notes.contains('dlouhý běh')) {
      return true;
    }

    // Distance threshold: >= 8.0 km
    if (session.distance >= 8.0) {
      return true;
    }

    // Duration threshold: >= 45 minutes
    if (session.duration.inMinutes >= 45) {
      return true;
    }

    // Zone 2 / Zone 1 easy base volume >= 35 minutes
    if (session.heartRateZone == 2 && session.duration.inMinutes >= 35) {
      return true;
    }

    return false;
  }

  int _daysBetween(DateTime? from, DateTime to, {required int defaultDays}) {
    if (from == null) return defaultDays;
    final cleanFrom = DateTime(from.year, from.month, from.day);
    final cleanTo = DateTime(to.year, to.month, to.day);
    return math.max(0, cleanTo.difference(cleanFrom).inDays);
  }
}
