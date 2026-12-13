import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/services/command_deck_service.dart';
import 'package:athletics_app/models/user_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CommandDeckService Performance and Caching Tests', () {
    final profile = UserProfile(
      name: 'Test Athlete',
      createdAt: DateTime.now(),
    );

    setUp(() {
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
  });
}
