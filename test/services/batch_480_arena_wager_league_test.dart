import 'package:athletics_app/models/gamification/streak_wager_models.dart';
import 'package:athletics_app/models/gamification/weekly_league_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/xp_transaction.dart';
import 'package:athletics_app/services/gamification/streak_wager_service.dart';
import 'package:athletics_app/services/gamification/weekly_league_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryUserProfileService extends UserProfileService {
  _InMemoryUserProfileService(this._profile);

  UserProfile _profile;

  @override
  Future<UserProfile> getProfile() async => _profile;

  @override
  Future<void> addXpTransaction(
    XpTransaction transaction, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    _profile = _profile.copyWith(
      totalXp: _profile.totalXp + transaction.amount,
      xpHistory: <XpTransaction>[..._profile.xpHistory, transaction],
    );
  }
}

TrainingSession _sessionOn(String id, DateTime dateTime) {
  return TrainingSession(
    id: id,
    dateTime: dateTime,
    distance: 5.0,
    duration: const Duration(minutes: 25),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: 6,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    StreakWagerService.instance.clearCache();
    WeeklyLeagueService.instance.clearCache();
    WeeklyLeagueService.enableSimulatedCompetitors = false;
  });

  group('Batch 480 StreakWagerService lifecycle', () {
    test(
      'syncWagerProgress increments workouts and pays out 2x XP after Sunday when target met',
      () async {
        final profileService = _InMemoryUserProfileService(
          UserProfile(
            name: 'Runner',
            createdAt: DateTime(2026, 1, 1),
            totalXp: 300,
          ),
        );
        final service = StreakWagerService.instance;
        final monday = DateTime(2026, 12, 14, 9, 0);

        final placed = await service.placeWager(
          amount: 100,
          targetWorkouts: 2,
          profileService: profileService,
          now: monday,
        );
        expect(placed, isTrue);
        expect((await profileService.getProfile()).totalXp, equals(200));

        // 1 workout on Monday inclusive
        final midWeek = await service.syncWagerProgress(
          sessions: <TrainingSession>[
            _sessionOn('s1', DateTime(2026, 12, 14, 0, 0)),
          ],
          profileService: profileService,
          now: DateTime(2026, 12, 16, 12, 0),
        );
        expect(midWeek!.status, equals(StreakWagerStatus.active));
        expect(midWeek.completedWorkouts, equals(1));

        // Past Sunday with 2 workouts -> won, 200 XP payout, archived
        final resolved = await service.syncWagerProgress(
          sessions: <TrainingSession>[
            _sessionOn('s1', DateTime(2026, 12, 14, 0, 0)),
            _sessionOn('s2', DateTime(2026, 12, 20, 23, 59, 59)),
          ],
          profileService: profileService,
          now: DateTime(2026, 12, 21, 8, 0),
        );
        expect(resolved!.status, equals(StreakWagerStatus.won));
        expect(resolved.completedWorkouts, equals(2));
        expect((await profileService.getProfile()).totalXp, equals(400));
        expect(await service.getActiveWager(), isNull);
      },
    );

    test(
      'syncWagerProgress forfeits wager past Sunday when target not met and placeWager auto-resolves expired wager',
      () async {
        final profileService = _InMemoryUserProfileService(
          UserProfile(
            name: 'Runner',
            createdAt: DateTime(2026, 1, 1),
            totalXp: 300,
          ),
        );
        final service = StreakWagerService.instance;

        await service.placeWager(
          amount: 100,
          targetWorkouts: 3,
          profileService: profileService,
          now: DateTime(2026, 12, 14, 9, 0),
        );
        expect((await profileService.getProfile()).totalXp, equals(200));

        // Next week Monday: placing a new wager auto-resolves the expired lost wager instead of blocking
        final placedNextWeek = await service.placeWager(
          amount: 50,
          targetWorkouts: 2,
          profileService: profileService,
          existingSessions: <TrainingSession>[
            _sessionOn('s1', DateTime(2026, 12, 15, 7, 0)),
          ],
          now: DateTime(2026, 12, 21, 9, 0),
        );
        expect(placedNextWeek, isTrue);
        expect((await profileService.getProfile()).totalXp, equals(150));
        final active = await service.getActiveWager();
        expect(active, isNotNull);
        expect(active!.wagerAmount, equals(50));
      },
    );

    test(
      'cancelActiveWager refunds XP when 0 workouts logged and refuses cancellation after workout',
      () async {
        final profileService = _InMemoryUserProfileService(
          UserProfile(
            name: 'Runner',
            createdAt: DateTime(2026, 1, 1),
            totalXp: 200,
          ),
        );
        final service = StreakWagerService.instance;
        final monday = DateTime(2026, 12, 14, 9, 0);

        await service.placeWager(
          amount: 75,
          targetWorkouts: 2,
          profileService: profileService,
          now: monday,
        );
        expect((await profileService.getProfile()).totalXp, equals(125));

        final cancelled = await service.cancelActiveWager(profileService);
        expect(cancelled, isTrue);
        expect((await profileService.getProfile()).totalXp, equals(200));
        expect(await service.getActiveWager(), isNull);

        await service.placeWager(
          amount: 75,
          targetWorkouts: 2,
          profileService: profileService,
          now: monday,
        );
        await service.syncWagerProgress(
          sessions: <TrainingSession>[
            _sessionOn('s1', DateTime(2026, 12, 14, 18, 0)),
          ],
          profileService: profileService,
          now: DateTime(2026, 12, 14, 19, 0),
        );

        final refused = await service.cancelActiveWager(profileService);
        expect(refused, isFalse);
        expect((await profileService.getProfile()).totalXp, equals(125));
      },
    );
  });

  group('Batch 480 WeeklyLeagueService solo promotion guards', () {
    test(
      'solo cohort does NOT promote 0-XP user after Sunday cutoff',
      () async {
        final service = WeeklyLeagueService.instance;
        final profile = UserProfile(
          name: 'SoloRunner',
          createdAt: DateTime(2026, 1, 1),
          totalXp: 0,
        );

        final cohort = await service.getCohort(profile: profile);
        expect(cohort.participants.length, equals(1));
        expect(await service.getCurrentTier(), equals(LeagueTier.bronze));

        final resolved = await service.checkAndResolveSundayCut(
          profile: profile,
          now: cohort.weekEndDate.add(const Duration(hours: 2)),
        );
        expect(resolved, isTrue);
        expect(await service.getCurrentTier(), equals(LeagueTier.bronze));
      },
    );

    test(
      'solo cohort promotes when weekly XP reaches soloPromotionXpThreshold',
      () async {
        final service = WeeklyLeagueService.instance;
        final now = DateTime.now();
        final monday = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(Duration(days: now.weekday - 1));
        final profile = UserProfile(
          name: 'ActiveSolo',
          createdAt: DateTime(2026, 1, 1),
          totalXp: 200,
          xpHistory: <XpTransaction>[
            XpTransaction(
              id: 'xp_1',
              amount: WeeklyLeagueService.soloPromotionXpThreshold(
                LeagueTier.bronze,
              ),
              title: 'Weekly run XP',
              timestamp: monday.add(const Duration(hours: 10)),
              type: XpTransactionType.other,
            ),
          ],
        );

        final cohort = await service.getCohort(profile: profile);
        expect(cohort.participants.length, equals(1));

        final resolved = await service.checkAndResolveSundayCut(
          profile: profile,
          now: cohort.weekEndDate.add(const Duration(hours: 2)),
        );
        expect(resolved, isTrue);
        expect(await service.getCurrentTier(), equals(LeagueTier.silver));
      },
    );
  });
}
