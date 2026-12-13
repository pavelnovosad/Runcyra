import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/game_performance_bridge_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/game_mode/game_performance_bridge_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GamePerformanceBridgeService', () {
    test('builds a strong bridge when real work matches sprint focus', () {
      final service = GamePerformanceBridgeService();

      final snapshot = service.build(
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel')
            .copyWith(
              athleteType: 'Explosive sprinter',
              seasonTarget: 'Set a breakthrough PB',
              socialMode: 'Rival pressure',
            ),
        athlete: GameModeAthlete.defaultFor(
          'Pavel',
        ).copyWith(focusEvent: '100m', trainingSessions: 18, prestige: 140),
        sessions: <TrainingSession>[
          _session(ActivityType.running, 6, 7, tag: '100m speed session'),
          _session(ActivityType.running, 8, 8, tag: 'block starts'),
          _session(ActivityType.strengthTraining, 0, 6, tag: 'power gym'),
          _session(ActivityType.workout, 0, 7, tag: 'plyometric jumps'),
          _session(ActivityType.running, 5, 5, race: true, tag: '100m race'),
        ],
        dailyStreak: 6,
        weeklyStreak: 2,
        nutritionLoggedDays: 5,
        hydrationTotalLiters: 16,
        proteinGoalDays: 4,
        disciplineEntryCountsBySlug: const <String, int>{'100m': 2},
      );

      expect(snapshot.syncScore, greaterThanOrEqualTo(70));
      expect(snapshot.syncLabel, isNot('Academy Drifting'));
      expect(
        snapshot.lanes.first.score,
        greaterThan(snapshot.lanes.last.score),
      );
      expect(
        snapshot.lanes
            .firstWhere(
              (lane) => lane.type == GamePerformanceBridgeLaneType.eventFit,
            )
            .status,
        anyOf('Locked', 'Building'),
      );
    });

    test(
      'surfaces event-fit weakness when work does not match throw focus',
      () {
        final service = GamePerformanceBridgeService();

        final snapshot = service.build(
          identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel')
              .copyWith(
                athleteType: 'All-round builder',
                socialMode: 'Private focus',
              ),
          athlete: GameModeAthlete.defaultFor(
            'Pavel',
          ).copyWith(focusEvent: 'Javelin'),
          sessions: <TrainingSession>[
            _session(ActivityType.walking, 3, 3),
            _session(ActivityType.running, 5, 4),
          ],
          dailyStreak: 1,
          weeklyStreak: 0,
          nutritionLoggedDays: 1,
          hydrationTotalLiters: 3,
          proteinGoalDays: 0,
          disciplineEntryCountsBySlug: const <String, int>{},
        );

        expect(snapshot.syncScore, lessThan(64));
        expect(snapshot.recommendedAction, contains('Focus event fit'));
        expect(snapshot.recommendedDetail, contains('Javelin'));
        expect(
          snapshot.lanes
              .firstWhere(
                (lane) => lane.type == GamePerformanceBridgeLaneType.eventFit,
              )
              .score,
          lessThan(50),
        );
      },
    );
  });
}

TrainingSession _session(
  ActivityType activityType,
  double distance,
  int perceivedExertion, {
  bool race = false,
  String? tag,
}) {
  return TrainingSession(
    id: '$activityType-$distance-$perceivedExertion-${race ? 1 : 0}',
    dateTime: DateTime.now().subtract(const Duration(days: 2)),
    distance: distance,
    duration: const Duration(minutes: 40),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: perceivedExertion,
    activityType: activityType,
    isRace: race,
    trainingTag: tag,
  );
}
