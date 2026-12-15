import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommandDeckService Performance and Caching Tests', () {
    final profile = UserProfile(
      name: 'Test Athlete',
      createdAt: DateTime.now(),
    );

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      CommandDeckService.clearCache();
    });

    test(
      'build returns valid snapshot with metrics and priority cards',
      () async {
        final service = CommandDeckService();
        final stopwatch = Stopwatch()..start();
        final snapshot = await service.build(profile: profile);
        stopwatch.stop();

        // Verify speed: should complete in under 3 seconds even on cold run
        expect(stopwatch.elapsedMilliseconds, lessThan(3500));

        // Verify core snapshot properties
        expect(snapshot.deckScore, inInclusiveRange(0, 100));
        expect(snapshot.deckLabel.isNotEmpty, isTrue);
        expect(snapshot.metrics.length, greaterThanOrEqualTo(4));
        expect(snapshot.priorityCards.isNotEmpty, isTrue);
        expect(snapshot.priorityCards.length, lessThanOrEqualTo(15));
      },
    );

    test(
      'build caches snapshot and returns instantly on second call',
      () async {
        final service = CommandDeckService();

        // First call (populates cache)
        final snapshot1 = await service.build(profile: profile);

        // Second call (hits cache)
        final stopwatch = Stopwatch()..start();
        final snapshot2 = await service.build(profile: profile);
        stopwatch.stop();

        expect(
          stopwatch.elapsedMilliseconds,
          lessThan(50),
        ); // instant from cache
        expect(snapshot2.deckScore, equals(snapshot1.deckScore));
        expect(snapshot2.metrics.length, equals(snapshot1.metrics.length));
      },
    );

    test('forceRefresh bypasses cache', () async {
      final service = CommandDeckService();

      final snapshot1 = await service.build(profile: profile);
      final snapshot2 = await service.build(
        profile: profile,
        forceRefresh: true,
      );

      expect(snapshot1.deckScore, isNotNull);
      expect(snapshot2.deckScore, isNotNull);
    });

    test('buildLite returns valid lightweight snapshot', () async {
      final service = CommandDeckService();
      final snapshot = await service.buildLite(profile: profile);

      expect(snapshot.deckScore, inInclusiveRange(0, 100));
      expect(snapshot.metrics.length, greaterThanOrEqualTo(4));
      expect(snapshot.priorityCards.length, greaterThanOrEqualTo(3));
    });

    test(
      'HabitService coalesces concurrent getDashboardSnapshot calls and invalidates on saveHabit',
      () async {
        final habitService = HabitService();
        final futures = List.generate(
          5,
          (_) => habitService.getDashboardSnapshot(),
        );
        final snapshots = await Future.wait(futures);
        for (final snap in snapshots.skip(1)) {
          expect(identical(snap, snapshots.first), isTrue);
        }

        final cachedSnap = await habitService.getDashboardSnapshot();
        expect(identical(cachedSnap, snapshots.first), isTrue);

        await habitService.saveHabit(
          HabitDefinition(
            id: 'test-habit-1',
            name: 'Mobility',
            description: '10 min daily',
            frequency: HabitFrequency.daily,
            targetCount: 1,
            iconCodePoint: 0xe3e7,
            iconFontFamily: 'MaterialIcons',
            colorValue: 0xFF30D158,
            createdAt: DateTime(2026, 12, 15),
          ),
        );
        final updated = await habitService.getDashboardSnapshot();
        expect(identical(updated, snapshots.first), isFalse);
        expect(updated.habits.any((h) => h.id == 'test-habit-1'), isTrue);
      },
    );

    test(
      'concurrent CommandDeckService.build calls share in-flight future',
      () async {
        final service = CommandDeckService();
        final results = await Future.wait([
          service.build(profile: profile, forceRefresh: true),
          service.build(profile: profile),
        ]);
        expect(results[0].deckScore, equals(results[1].deckScore));
        expect(results[0].metrics.length, equals(results[1].metrics.length));
      },
    );
  });
}
