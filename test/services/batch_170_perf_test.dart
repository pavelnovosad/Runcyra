import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/social/feed_models.dart';
import 'package:athletics_app/services/habits/habit_impact_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/social/feed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FeedService loop fix and cap (98b1b500)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FeedService.instance.clearCache();
    });

    test('getFeed on empty feed does not emit on feedStream', () async {
      var emissions = 0;
      final sub = FeedService.instance.feedStream.listen((_) => emissions++);
      addTearDown(sub.cancel);

      final first = await FeedService.instance.getFeed();
      final second = await FeedService.instance.getFeed();
      await Future<void>.delayed(Duration.zero);

      expect(first, isEmpty);
      expect(second, isEmpty);
      expect(emissions, 0);
    });

    test('cacheFeed caps entries at maxCachedEntries', () async {
      final now = DateTime.utc(2026, 12, 18, 12, 0);
      final entries = List.generate(
        FeedService.maxCachedEntries + 25,
        (i) => FeedActivityEntry(
          id: 'feed_$i',
          userId: 'u1',
          userName: 'Runner',
          title: 'Run $i',
          activityType: 'running',
          distanceKm: 5.0,
          duration: const Duration(minutes: 25),
          kudosCount: 0,
          comments: const [],
          likedByUsers: const [],
          timestamp: now.subtract(Duration(minutes: i)),
        ),
      );
      await FeedService.instance.cacheFeed(entries);
      final loaded = await FeedService.instance.getFeed();
      expect(loaded.length, FeedService.maxCachedEntries);
    });
  });

  group('HabitService O(1) streak index & cache (099fcbc7)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      HabitService.clearCache();
      HabitImpactService.instance.clearCache();
    });

    test('computes daily streak and weekly consistency accurately', () async {
      final service = HabitService();
      final habits = await service.getHabits();
      final dailyHabit = habits.first;
      final today = DateTime.now();

      for (var d = 0; d < 3; d++) {
        await service.logHabit(
          habitId: dailyHabit.id,
          date: today.subtract(Duration(days: d)),
          completedCount: dailyHabit.targetCount,
        );
      }

      final snapshot = await service.getDashboardSnapshot();
      final progress = snapshot.progress.firstWhere(
        (p) => p.habit.id == dailyHabit.id,
      );
      expect(progress.currentStreak, 3);
      expect(progress.weeklyConsistency, closeTo(3 / 7, 0.001));

      final cached = await service.getDashboardSnapshot();
      expect(identical(snapshot, cached), isTrue);
    });

    test('HabitImpactService caches check-ins and updates on save', () async {
      final service = HabitImpactService.instance;
      final entry = HabitCheckInEntry(
        date: DateTime(2026, 12, 19),
        magnesiumSupplements: true,
      );
      await service.saveCheckIn(entry);
      final first = await service.getCheckIns();
      final second = await service.getCheckIns();
      expect(first, hasLength(1));
      expect(second, hasLength(1));
      expect(second.first.magnesiumSupplements, isTrue);
    });
  });
}
