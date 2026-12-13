import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/team_challenge.dart';

void main() {
  group('TeamChallenge', () {
    late TeamChallenge activeChallenge;
    late TeamChallenge completedChallenge;
    late TeamChallenge expiredChallenge;

    setUp(() {
      final now = DateTime.now();

      activeChallenge = TeamChallenge(
        id: 'test_1',
        clubId: 'club_1',
        title: 'Červnová Stovka',
        description: 'Naběháme 100 km.',
        targetValue: 100.0,
        currentValue: 67.3,
        metric: 'km',
        startsAt: now.subtract(const Duration(days: 3)),
        endsAt: now.add(const Duration(days: 4)),
        createdAt: now.subtract(const Duration(days: 3)),
      );

      completedChallenge = TeamChallenge(
        id: 'test_2',
        clubId: 'club_1',
        title: 'Hotová výzva',
        targetValue: 50.0,
        currentValue: 55.0,
        metric: 'km',
        startsAt: now.subtract(const Duration(days: 7)),
        endsAt: now.add(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 7)),
      );

      expiredChallenge = TeamChallenge(
        id: 'test_3',
        clubId: 'club_1',
        title: 'Starý challenge',
        targetValue: 100.0,
        currentValue: 40.0,
        metric: 'sessions',
        startsAt: now.subtract(const Duration(days: 14)),
        endsAt: now.subtract(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 14)),
      );
    });

    test('progress is calculated correctly', () {
      expect(activeChallenge.progress, closeTo(0.673, 0.001));
    });

    test('progress is clamped to 1.0 max', () {
      expect(completedChallenge.progress, 1.0);
    });

    test('isActive is true when within date range', () {
      expect(activeChallenge.isActive, isTrue);
    });

    test('isActive is false when past endsAt', () {
      expect(expiredChallenge.isActive, isFalse);
    });

    test('isCompleted is true when currentValue >= targetValue', () {
      expect(completedChallenge.isCompleted, isTrue);
    });

    test('isCompleted is false when currentValue < targetValue', () {
      expect(activeChallenge.isCompleted, isFalse);
    });

    test('daysRemaining returns positive count for active challenge', () {
      // Active challenge ends in ~4 days, but exact value depends on time of day
      expect(activeChallenge.daysRemaining, greaterThanOrEqualTo(3));
      expect(activeChallenge.daysRemaining, lessThanOrEqualTo(4));
    });

    test('daysRemaining is 0 for expired challenge', () {
      expect(expiredChallenge.daysRemaining, 0);
    });

    test('progressLabel formats correctly', () {
      expect(activeChallenge.progressLabel, '67.3 / 100.0 km');
    });

    test('rewardLabel shows target for active, splněno for completed', () {
      expect(activeChallenge.rewardLabel, '🏆 100 km');
      expect(completedChallenge.rewardLabel, '✅ Splněno!');
    });

    test('toJson and fromJson roundtrip', () {
      final json = activeChallenge.toJson();
      final restored = TeamChallenge.fromJson(json);

      expect(restored.id, activeChallenge.id);
      expect(restored.clubId, activeChallenge.clubId);
      expect(restored.title, activeChallenge.title);
      expect(restored.description, activeChallenge.description);
      expect(restored.targetValue, activeChallenge.targetValue);
      expect(restored.currentValue, activeChallenge.currentValue);
      expect(restored.metric, activeChallenge.metric);
    });
  });

  group('ChallengeContribution', () {
    test('fromJson creates valid contribution', () {
      final json = {
        'id': 'contrib_1',
        'challenge_id': 'test_1',
        'user_id': 'user_1',
        'display_name': 'Jan',
        'value': 5.2,
        'contributed_at': DateTime.now().toIso8601String(),
      };

      final contribution = ChallengeContribution.fromJson(json);
      expect(contribution.id, 'contrib_1');
      expect(contribution.displayName, 'Jan');
      expect(contribution.value, 5.2);
    });

    test('toJson roundtrip', () {
      final original = ChallengeContribution(
        id: 'c1',
        challengeId: 'ch1',
        userId: 'u1',
        displayName: 'Petr',
        value: 3.5,
        sessionId: 'session_abc',
        contributedAt: DateTime(2026, 6, 14),
      );

      final json = original.toJson();
      final restored = ChallengeContribution.fromJson(json);

      expect(restored.id, original.id);
      expect(restored.displayName, original.displayName);
      expect(restored.value, original.value);
      expect(restored.sessionId, original.sessionId);
    });
  });
}
