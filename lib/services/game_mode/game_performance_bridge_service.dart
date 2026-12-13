import 'dart:math' as math;

import '../../models/athlete_identity_profile.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/game_performance_bridge_models.dart';
import '../../models/training_session.dart';

class GamePerformanceBridgeService {
  const GamePerformanceBridgeService();

  GamePerformanceBridgeSnapshot build({
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required List<TrainingSession> sessions,
    required int dailyStreak,
    required int weeklyStreak,
    required int nutritionLoggedDays,
    required int hydrationTotalLiters,
    required int proteinGoalDays,
    required Map<String, int> disciplineEntryCountsBySlug,
  }) {
    final now = DateTime.now();
    final recentSessions = sessions
        .where(
          (session) => !session.dateTime.isBefore(
            now.subtract(const Duration(days: 10)),
          ),
        )
        .toList(growable: false);
    final runningLikeCount = recentSessions
        .where((session) => session.activityType.isRunningLike)
        .length;
    final strengthLikeCount = recentSessions
        .where(
          (session) =>
              session.activityType == ActivityType.strengthTraining ||
              session.activityType == ActivityType.workout,
        )
        .length;
    final raceCount = recentSessions.where((session) => session.isRace).length;
    final highIntentCount = recentSessions
        .where((session) => session.perceivedExertion >= 7 || session.isRace)
        .length;
    final recentDistance = recentSessions.fold<double>(
      0,
      (sum, session) => sum + session.distance,
    );
    final focusEvidenceCount = _focusEvidenceCount(
      focusEvent: athlete.focusEvent,
      sessions: recentSessions,
      runningLikeCount: runningLikeCount,
      strengthLikeCount: strengthLikeCount,
      highIntentCount: highIntentCount,
      disciplineEntryCountsBySlug: disciplineEntryCountsBySlug,
    );

    final trainingTransferScore = _trainingTransferScore(
      cadenceSessionsPerWeek: identity.cadenceSessionsPerWeek,
      recentSessionsCount: recentSessions.length,
      dailyStreak: dailyStreak,
      weeklyStreak: weeklyStreak,
      recentDistance: recentDistance,
    );
    final eventFitScore = _eventFitScore(
      focusEvent: athlete.focusEvent,
      recentDistance: recentDistance,
      runningLikeCount: runningLikeCount,
      strengthLikeCount: strengthLikeCount,
      highIntentCount: highIntentCount,
      raceCount: raceCount,
      focusEvidenceCount: focusEvidenceCount,
    );
    final fuelSupportScore = _fuelSupportScore(
      cadenceSessionsPerWeek: identity.cadenceSessionsPerWeek,
      nutritionLoggedDays: nutritionLoggedDays,
      hydrationTotalLiters: hydrationTotalLiters,
      proteinGoalDays: proteinGoalDays,
    );
    final returnPressureScore = _returnPressureScore(
      socialMode: identity.socialMode,
      dailyStreak: dailyStreak,
      raceCount: raceCount,
      eventFitScore: eventFitScore,
    );

    final lanes = <GamePerformanceBridgeLane>[
      GamePerformanceBridgeLane(
        type: GamePerformanceBridgeLaneType.trainingTransfer,
        title: 'Training transfer',
        score: trainingTransferScore,
        status: _statusFor(trainingTransferScore),
        summary:
            '${recentSessions.length} recent session${recentSessions.length == 1 ? '' : 's'} and ${recentDistance.toStringAsFixed(recentDistance >= 100 ? 0 : 1)} km are what the academy can actually convert right now, not the fantasy version of the week.',
      ),
      GamePerformanceBridgeLane(
        type: GamePerformanceBridgeLaneType.eventFit,
        title: 'Focus event fit',
        score: eventFitScore,
        status: _statusFor(eventFitScore),
        summary: _eventFitSummary(
          focusEvent: athlete.focusEvent,
          runningLikeCount: runningLikeCount,
          strengthLikeCount: strengthLikeCount,
          highIntentCount: highIntentCount,
          focusEvidenceCount: focusEvidenceCount,
        ),
      ),
      GamePerformanceBridgeLane(
        type: GamePerformanceBridgeLaneType.fuelSupport,
        title: 'Fuel and support',
        score: fuelSupportScore,
        status: _statusFor(fuelSupportScore),
        summary:
            '$nutritionLoggedDays nutrition days, $proteinGoalDays protein-hit day${proteinGoalDays == 1 ? '' : 's'}, and $hydrationTotalLiters L logged are the support layer behind academy readiness.',
      ),
      GamePerformanceBridgeLane(
        type: GamePerformanceBridgeLaneType.returnPressure,
        title: 'Return pressure',
        score: returnPressureScore,
        status: _statusFor(returnPressureScore),
        summary: _returnPressureSummary(
          socialMode: identity.socialMode,
          dailyStreak: dailyStreak,
          raceCount: raceCount,
        ),
      ),
    ]..sort((a, b) => b.score.compareTo(a.score));

    final syncScore =
        ((trainingTransferScore * 0.34) +
                (eventFitScore * 0.34) +
                (fuelSupportScore * 0.18) +
                (returnPressureScore * 0.14))
            .round()
            .clamp(0, 100);
    final weakestLane = lanes.last;

    return GamePerformanceBridgeSnapshot(
      syncScore: syncScore,
      syncLabel: syncScore >= 80
          ? 'Academy In Sync'
          : syncScore >= 64
          ? 'Bridge Building'
          : 'Academy Drifting',
      summary:
          'This is the missing bridge between the real athlete and the game athlete: when real training, event fit, and support are aligned, the academy feels earned instead of cosmetic.',
      projectedBoostLabel:
          '+${math.max(6, (syncScore * 0.24).round())} academy XP pressure',
      clubImpactLabel:
          '${math.max(4, (syncScore * 0.18).round())} club battle pts potential',
      recommendedAction: weakestLane.title,
      recommendedDetail: _recommendedDetail(
        lane: weakestLane.type,
        focusEvent: athlete.focusEvent,
        cadenceSessionsPerWeek: identity.cadenceSessionsPerWeek,
      ),
      lanes: lanes,
    );
  }

  int _trainingTransferScore({
    required int cadenceSessionsPerWeek,
    required int recentSessionsCount,
    required int dailyStreak,
    required int weeklyStreak,
    required double recentDistance,
  }) {
    final sessionTarget = math.max(3, cadenceSessionsPerWeek + 1);
    final volumeTarget = math.max(18, cadenceSessionsPerWeek * 8).toDouble();
    final sessionScore = (recentSessionsCount / sessionTarget * 100)
        .clamp(0, 100)
        .round();
    final streakScore = math.min(
      100,
      26 + (dailyStreak * 7) + (weeklyStreak * 4),
    );
    final volumeScore = (recentDistance / volumeTarget * 100)
        .clamp(0, 100)
        .round();
    return ((sessionScore * 0.5) + (streakScore * 0.3) + (volumeScore * 0.2))
        .round()
        .clamp(0, 100);
  }

  int _eventFitScore({
    required String focusEvent,
    required double recentDistance,
    required int runningLikeCount,
    required int strengthLikeCount,
    required int highIntentCount,
    required int raceCount,
    required int focusEvidenceCount,
  }) {
    switch (_eventBucket(focusEvent)) {
      case _EventBucket.sprint:
      case _EventBucket.hurdles:
      case _EventBucket.jumps:
        return ((runningLikeCount / 4 * 34) +
                (strengthLikeCount / 2 * 28) +
                (highIntentCount / 2 * 22) +
                (focusEvidenceCount / 3 * 16))
            .round()
            .clamp(0, 100);
      case _EventBucket.middleDistance:
        return ((runningLikeCount / 5 * 36) +
                (recentDistance / 38 * 28) +
                (highIntentCount / 2 * 16) +
                (raceCount / 1 * 10) +
                (focusEvidenceCount / 3 * 10))
            .round()
            .clamp(0, 100);
      case _EventBucket.throws:
        return ((strengthLikeCount / 3 * 40) +
                (highIntentCount / 2 * 20) +
                (focusEvidenceCount / 3 * 24) +
                (runningLikeCount / 2 * 16))
            .round()
            .clamp(0, 100);
    }
  }

  int _fuelSupportScore({
    required int cadenceSessionsPerWeek,
    required int nutritionLoggedDays,
    required int hydrationTotalLiters,
    required int proteinGoalDays,
  }) {
    final nutritionTarget = math.max(4, cadenceSessionsPerWeek);
    final proteinTarget = math.max(3, cadenceSessionsPerWeek - 1);
    final hydrationTarget = math.max(10, cadenceSessionsPerWeek * 3);
    final nutritionScore = (nutritionLoggedDays / nutritionTarget * 100)
        .clamp(0, 100)
        .round();
    final proteinScore = (proteinGoalDays / proteinTarget * 100)
        .clamp(0, 100)
        .round();
    final hydrationScore = (hydrationTotalLiters / hydrationTarget * 100)
        .clamp(0, 100)
        .round();
    return ((nutritionScore * 0.38) +
            (proteinScore * 0.34) +
            (hydrationScore * 0.28))
        .round()
        .clamp(0, 100);
  }

  int _returnPressureScore({
    required String socialMode,
    required int dailyStreak,
    required int raceCount,
    required int eventFitScore,
  }) {
    final socialBias = switch (socialMode) {
      'Rival pressure' => 78,
      'Team battle' => 82,
      'Shareable wins' => 72,
      _ => 60,
    };
    final streakContribution = math.min(100, 28 + (dailyStreak * 8));
    final raceContribution = math.min(100, 30 + (raceCount * 24));
    return ((socialBias * 0.4) +
            (streakContribution * 0.28) +
            (raceContribution * 0.12) +
            (eventFitScore * 0.2))
        .round()
        .clamp(0, 100);
  }

  int _focusEvidenceCount({
    required String focusEvent,
    required List<TrainingSession> sessions,
    required int runningLikeCount,
    required int strengthLikeCount,
    required int highIntentCount,
    required Map<String, int> disciplineEntryCountsBySlug,
  }) {
    final normalizedFocus = _normalizedSlug(focusEvent);
    final disciplineHits = disciplineEntryCountsBySlug.entries
        .where((entry) => _normalizedSlug(entry.key) == normalizedFocus)
        .fold<int>(0, (sum, entry) => sum + entry.value);
    final taggedSessions = sessions.where((session) {
      final tag = session.trainingTag?.toLowerCase() ?? '';
      return tag.contains(focusEvent.toLowerCase()) ||
          tag.contains(_eventKeyword(focusEvent));
    }).length;
    switch (_eventBucket(focusEvent)) {
      case _EventBucket.middleDistance:
        return taggedSessions + runningLikeCount + disciplineHits;
      case _EventBucket.throws:
        return taggedSessions + strengthLikeCount + disciplineHits;
      case _EventBucket.sprint:
      case _EventBucket.hurdles:
      case _EventBucket.jumps:
        return taggedSessions + highIntentCount + disciplineHits;
    }
  }

  String _eventFitSummary({
    required String focusEvent,
    required int runningLikeCount,
    required int strengthLikeCount,
    required int highIntentCount,
    required int focusEvidenceCount,
  }) {
    switch (_eventBucket(focusEvent)) {
      case _EventBucket.sprint:
        return '$focusEvent needs speed, stiffness, and intent. Right now the bridge sees $runningLikeCount running sessions, $strengthLikeCount strength touches, and $highIntentCount hard efforts.';
      case _EventBucket.hurdles:
        return '$focusEvent works best when rhythm and intent stay visible. The bridge sees $runningLikeCount running sessions and $focusEvidenceCount event-shaped signals.';
      case _EventBucket.jumps:
        return '$focusEvent should feed on explosive support, not only generic mileage. The bridge sees $strengthLikeCount strength sessions and $focusEvidenceCount jump-adjacent signals.';
      case _EventBucket.middleDistance:
        return '$focusEvent wants repeatable aerobic work plus race-shaping touches. The bridge sees $runningLikeCount running sessions and $focusEvidenceCount event-relevant signals.';
      case _EventBucket.throws:
        return '$focusEvent needs strength and technical intent more than random volume. The bridge currently sees $strengthLikeCount strength sessions and $focusEvidenceCount throw-specific signals.';
    }
  }

  String _returnPressureSummary({
    required String socialMode,
    required int dailyStreak,
    required int raceCount,
  }) {
    final socialLine = switch (socialMode) {
      'Rival pressure' => 'Rivals are the strongest return hook in this setup.',
      'Team battle' =>
        'Club battle is the strongest return hook in this setup.',
      'Shareable wins' =>
        'Shareable proof is the strongest return hook in this setup.',
      _ => 'Private consistency is still doing most of the retention work.',
    };
    return '$socialLine The bridge also sees a $dailyStreak-day streak and $raceCount recent race-pressure signal${raceCount == 1 ? '' : 's'}.';
  }

  String _recommendedDetail({
    required GamePerformanceBridgeLaneType lane,
    required String focusEvent,
    required int cadenceSessionsPerWeek,
  }) {
    switch (lane) {
      case GamePerformanceBridgeLaneType.trainingTransfer:
        return 'Close the real weekly rhythm first. ${math.max(3, cadenceSessionsPerWeek)} clean sessions will move the academy more honestly than browsing upgrades.';
      case GamePerformanceBridgeLaneType.eventFit:
        return 'Make the next real-world block look more like $focusEvent. The academy gets sharper when the evidence matches the focus event, not just the fantasy lane.';
      case GamePerformanceBridgeLaneType.fuelSupport:
        return 'Tighten nutrition, hydration, and protein closure so the game readiness number is backed by a real support floor.';
      case GamePerformanceBridgeLaneType.returnPressure:
        return 'Keep one rival, club, or shareable outcome alive so tomorrow has a visible reason to pull the athlete back in.';
    }
  }

  String _statusFor(int score) {
    if (score >= 80) return 'Locked';
    if (score >= 64) return 'Building';
    return 'Thin';
  }

  _EventBucket _eventBucket(String focusEvent) {
    if (focusEvent == '800m' ||
        focusEvent == '1500m' ||
        focusEvent == '3000m Steeplechase') {
      return _EventBucket.middleDistance;
    }
    if (focusEvent.contains('Hurdles')) {
      return _EventBucket.hurdles;
    }
    if (focusEvent == 'Long Jump' ||
        focusEvent == 'Triple Jump' ||
        focusEvent == 'High Jump' ||
        focusEvent == 'Pole Vault') {
      return _EventBucket.jumps;
    }
    if (focusEvent == 'Shot Put' ||
        focusEvent == 'Discus' ||
        focusEvent == 'Hammer Throw' ||
        focusEvent == 'Javelin') {
      return _EventBucket.throws;
    }
    return _EventBucket.sprint;
  }

  String _eventKeyword(String focusEvent) {
    switch (_eventBucket(focusEvent)) {
      case _EventBucket.middleDistance:
        return 'tempo';
      case _EventBucket.hurdles:
        return 'hurdle';
      case _EventBucket.jumps:
        return 'jump';
      case _EventBucket.throws:
        return 'throw';
      case _EventBucket.sprint:
        return 'speed';
    }
  }

  String _normalizedSlug(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
}

enum _EventBucket { sprint, hurdles, jumps, middleDistance, throws }
