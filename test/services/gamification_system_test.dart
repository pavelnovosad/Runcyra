import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/gamification/streak_shield_state.dart';
import 'package:athletics_app/models/gamification/streak_wager_models.dart';
import 'package:athletics_app/models/gamification/weekly_league_models.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/gamification/weekly_league_service.dart';
import 'package:athletics_app/services/streak_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MODUL 1: Regenerační štít streaku (Rest Day Shield)', () {
    test('initial state starts with 1 free shield and max capacity 3', () {
      final initial = StreakShieldState.initial();
      expect(initial.shieldCount, 1);
      expect(StreakShieldState.maxCapacity, 3);
      expect(initial.canPurchaseExtra, isTrue);
      expect(initial.isFull, isFalse);
      expect(initial.isProtectedToday, isFalse);
    });

    test(
      'isFreeShieldClaimedForCurrentWeek detects Monday grant correctly',
      () {
        final now = DateTime(2026, 10, 27); // Tuesday
        final monday = DateTime(2026, 10, 26);
        final state = StreakShieldState(
          shieldCount: 1,
          lastFreeShieldGrantedMonday: monday,
        );

        expect(state.isFreeShieldClaimedForCurrentWeek(now), isTrue);

        final nextWeek = DateTime(2026, 11, 3);
        expect(state.isFreeShieldClaimedForCurrentWeek(nextWeek), isFalse);
      },
    );

    test(
      'activateRestDayShield preserves streak and sets activeProtectionDate',
      () async {
        final service = StreakService();
        final initialState = await service.getShieldState();
        expect(initialState.shieldCount, greaterThanOrEqualTo(1));

        final success = await service.activateRestDayShield(
          customReason: 'Superkompenzace po těžkém závodě',
        );
        expect(success, isTrue);

        final updatedState = await service.getShieldState();
        expect(updatedState.isProtectedToday, isTrue);
        expect(
          updatedState.protectionReason,
          'Superkompenzace po těžkém závodě',
        );
      },
    );

    test('capacity is strictly capped at 3 shields', () {
      final state = StreakShieldState(shieldCount: 3);
      expect(state.isFull, isTrue);
      expect(state.canPurchaseExtra, isFalse);
      expect(state.remainingCapacity, 0);

      final overflow = state.copyWith(shieldCount: 5);
      expect(overflow.shieldCount, 3);
    });
  });

  group('MODUL 2: 30členné týdenní atletické ligy (Weekly Cohort Leagues)', () {
    setUp(() {
      WeeklyLeagueService.enableSimulatedCompetitors = true;
    });

    tearDown(() {
      WeeklyLeagueService.enableSimulatedCompetitors = false;
    });

    test(
      'cohort generation creates exactly 30 participants sorted by points',
      () async {
        final service = WeeklyLeagueService.instance;
        final profile = UserProfile(
          name: 'Pavel',
          createdAt: DateTime(2026, 1, 1),
          totalXp: 450,
        );

        final cohort = await service.getCohort(profile: profile);

        expect(cohort.participants.length, 30);
        expect(cohort.currentUser, isNotNull);
        expect(cohort.currentUser!.name, 'Pavel');

        // Verify descending sort order
        for (var i = 0; i < cohort.participants.length - 1; i++) {
          expect(
            cohort.participants[i].weeklyPoints,
            greaterThanOrEqualTo(cohort.participants[i + 1].weeklyPoints),
          );
          expect(cohort.participants[i].rank, i + 1);
        }
      },
    );

    test('zone cutoff rules: Top 5 promotion, Bottom 5 relegation', () async {
      final service = WeeklyLeagueService.instance;
      final profile = UserProfile(
        name: 'Runner',
        createdAt: DateTime(2026, 1, 1),
      );

      final cohort = await service.getCohort(profile: profile);

      // Top 5 must be in promotion zone
      for (var i = 0; i < 5; i++) {
        expect(cohort.participants[i].zone, LeagueZone.promotion);
      }

      // Ranks 6 to 25 must be in safe zone
      for (var i = 5; i < 25; i++) {
        expect(cohort.participants[i].zone, LeagueZone.safe);
      }

      // Ranks 26 to 30 must be in relegation zone
      for (var i = 25; i < 30; i++) {
        expect(cohort.participants[i].zone, LeagueZone.relegation);
      }
    });

    test('tier ladder has 5 tiers: bronze to diamond', () {
      expect(LeagueTier.values.length, 5);
      expect(LeagueTier.bronze.displayName, 'Bronzová liga');
      expect(LeagueTier.silver.displayName, 'Stříbrná liga');
      expect(LeagueTier.gold.displayName, 'Zlatá liga');
      expect(LeagueTier.tartan.displayName, 'Tartanová liga');
      expect(LeagueTier.diamond.displayName, 'Diamantová liga (Elite)');

      expect(LeagueTier.bronze.nextTier, LeagueTier.silver);
      expect(LeagueTier.diamond.nextTier, isNull);
    });
  });

  group('MODUL 4: Sázky na disciplínu (Streak Wagers)', () {
    test('streak wager potential reward is double the wager amount', () {
      final now = DateTime.now();
      final wager = StreakWager(
        id: 'test_wager',
        wagerAmount: 50,
        targetWorkouts: 4,
        completedWorkouts: 2,
        startDate: now.subtract(const Duration(days: 2)),
        endDate: now.add(const Duration(days: 5)),
        createdAt: now,
      );

      expect(wager.potentialReward, 100);
      expect(wager.netProfit, 50);
      expect(wager.progressRatio, 0.5);
      expect(wager.isTargetMet, isFalse);
      expect(wager.remainingWorkouts, 2);
    });

    test('target met is true when completed workouts reaches target', () {
      final now = DateTime.now();
      final wager = StreakWager(
        id: 'test_wager',
        wagerAmount: 50,
        targetWorkouts: 4,
        completedWorkouts: 4,
        startDate: now.subtract(const Duration(days: 5)),
        endDate: now.add(const Duration(days: 2)),
        createdAt: now,
      );

      expect(wager.isTargetMet, isTrue);
      expect(wager.progressRatio, 1.0);
      expect(wager.remainingWorkouts, 0);
    });
  });
}
