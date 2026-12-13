import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/gamification/gamification_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/gamification/athletic_decay_service.dart';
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

  group('MODUL 3: Fyziologický poločas rozpadu formy (Athletic HLR Engine)', () {
    test('Half-Life math: p = 2^(-delta_t / h)', () {
      // At delta_t = 0 -> p = 1.0 (100%)
      final speedDay0 = CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 0,
      );
      expect(speedDay0.retention, closeTo(1.0, 0.001));
      expect(speedDay0.percentageInt, 100);
      expect(speedDay0.isDecayed, isFalse);

      // At delta_t = half-life (4 days for speed) -> p = 0.5 (50%)
      final speedDay4 = CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 4,
      );
      expect(speedDay4.retention, closeTo(0.5, 0.001));
      expect(speedDay4.percentageInt, 50);
      expect(speedDay4.isDecayed, isTrue);

      // At delta_t = 5 days -> p = 2^(-5/4) = 0.4204
      final speedDay5 = CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 5,
      );
      expect(
        speedDay5.retention,
        closeTo(math.pow(2.0, -5 / 4).toDouble(), 0.001),
      );
      expect(speedDay5.isDecayed, isTrue);
    });

    test('decay threshold 75% detects under-stimulated capacities', () {
      // 1 day without speed: p = 2^(-1/4) = ~0.84 (84% > 75%) -> not decayed
      final day1 = CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 1,
      );
      expect(day1.retention, greaterThan(0.75));
      expect(day1.isDecayed, isFalse);

      // 2 days without speed: p = 2^(-2/4) = ~0.707 (71% < 75%) -> DECAYED!
      final day2 = CapacityStatus.calculate(
        type: AthleticCapacityType.speed,
        daysSinceLastStimulus: 2,
      );
      expect(day2.retention, lessThan(0.75));
      expect(day2.isDecayed, isTrue);
    });

    test(
      'session classifier correctly detects speed, lactate and aerobic stimuli',
      () {
        const service = AthleticDecayService();
        final now = DateTime(2026, 10, 27, 12, 0);

        final sessions = [
          // Long run 2 days ago (Aerobic)
          TrainingSession(
            id: 's_aerobic',
            dateTime: now.subtract(const Duration(days: 2)),
            distance: 14.5,
            duration: const Duration(minutes: 75),
            heartRateZone: 2,
            paceZone: 2,
            perceivedExertion: 4,
            activityType: ActivityType.running,
            trainingTag: 'Dlouhý vytrvalostní běh Z2',
          ),
          // Tempo run 4 days ago (Lactate)
          TrainingSession(
            id: 's_lactate',
            dateTime: now.subtract(const Duration(days: 4)),
            distance: 7.0,
            duration: const Duration(minutes: 32),
            heartRateZone: 4,
            paceZone: 4,
            perceivedExertion: 8,
            activityType: ActivityType.running,
            trainingTag: 'Tempo práh',
          ),
          // Track strides 6 days ago (Speed)
          TrainingSession(
            id: 's_speed',
            dateTime: now.subtract(const Duration(days: 6)),
            distance: 3.5,
            duration: const Duration(minutes: 18),
            heartRateZone: 3,
            paceZone: 5,
            perceivedExertion: 7,
            bestPace: 3.2,
            activityType: ActivityType.running,
            trainingTag: '6x 100m rovinky',
          ),
        ];

        final state = service.evaluateDecay(
          sessions: sessions,
          referenceDate: now,
        );

        expect(state.aerobicBase.daysSinceLastStimulus, 2);
        expect(state.lactate.daysSinceLastStimulus, 4);
        expect(state.speed.daysSinceLastStimulus, 6);

        // Speed after 6 days (h=4) is deeply decayed
        expect(state.speed.isDecayed, isTrue);
        expect(state.hasAnyDecay, isTrue);
        expect(state.mostUrgentCapacity?.type, AthleticCapacityType.speed);
      },
    );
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
