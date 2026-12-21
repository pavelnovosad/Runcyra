import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/native/widgetkit_sync_service.dart';
import 'package:athletics_app/services/training/training_log_filter.dart';
import 'package:athletics_app/services/training/workout_comparison_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TrainingSession averagePace unit consistency (09fe95ce)', () {
    TrainingSession makeSession({
      required String id,
      required double averagePace,
      double distance = 10.0,
      Duration duration = const Duration(minutes: 50),
    }) {
      return TrainingSession(
        id: id,
        dateTime: DateTime(2026, 6, 1, 8, 0),
        distance: distance,
        duration: duration,
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        averagePace: averagePace,
        activityType: ActivityType.running,
      );
    }

    test(
      'normalizeAveragePaceMinutesPerKm converts legacy sec/km to min/km',
      () {
        expect(TrainingSession.normalizeAveragePaceMinutesPerKm(null), isNull);
        expect(TrainingSession.normalizeAveragePaceMinutesPerKm(0), isNull);
        expect(TrainingSession.normalizeAveragePaceMinutesPerKm(-5), isNull);
        expect(
          TrainingSession.normalizeAveragePaceMinutesPerKm(double.nan),
          isNull,
        );
        expect(TrainingSession.normalizeAveragePaceMinutesPerKm(5.0), 5.0);
        expect(
          TrainingSession.normalizeAveragePaceMinutesPerKm(300.0),
          closeTo(5.0, 1e-9),
        );
      },
    );

    test(
      'fromJson self-heals legacy persisted sec/km into canonical min/km',
      () {
        final legacy = makeSession(id: 'legacy', averagePace: 300.0);
        final roundTrip = TrainingSession.fromJson(legacy.toJson());
        expect(roundTrip.averagePace, closeTo(5.0, 1e-9));
        expect(roundTrip.averagePaceMinutesPerKm, closeTo(5.0, 1e-9));
        expect(roundTrip.averagePaceSecondsPerKm, closeTo(300.0, 1e-9));

        final canonical = makeSession(id: 'canonical', averagePace: 5.0);
        final roundTripCanonical = TrainingSession.fromJson(canonical.toJson());
        expect(roundTripCanonical.averagePace, closeTo(5.0, 1e-9));
        expect(roundTripCanonical.averagePaceMinutesPerKm, closeTo(5.0, 1e-9));
        expect(
          roundTripCanonical.averagePaceSecondsPerKm,
          closeTo(300.0, 1e-9),
        );
      },
    );

    test('SyncedActivity.toTrainingSession stores canonical min/km', () {
      final synced = SyncedActivity(
        id: 'sa_1',
        stravaActivityId: '123',
        name: 'Morning Run',
        startDate: DateTime(2026, 6, 1, 7, 30),
        activityType: ActivityType.running,
        activityTypeLabel: 'Run',
        distanceMeters: 10000,
        movingTime: const Duration(minutes: 50),
        elapsedTime: const Duration(minutes: 51),
        averageSpeed: 1000 / 300.0,
      );

      final session = synced.toTrainingSession();
      expect(session.averagePace, closeTo(5.0, 1e-9));
      expect(session.averagePaceMinutesPerKm, closeTo(5.0, 1e-9));
      expect(session.averagePaceSecondsPerKm, closeTo(300.0, 1e-9));
    });

    test(
      'WorkoutComparisonService returns sec/km for both canonical and legacy',
      () {
        final canonical = makeSession(id: 'c', averagePace: 5.0);
        final legacy = makeSession(id: 'l', averagePace: 300.0);

        expect(
          WorkoutComparisonService.effectivePaceSecondsPerKm(canonical),
          closeTo(300.0, 1e-9),
        );
        expect(
          WorkoutComparisonService.effectivePaceSecondsPerKm(legacy),
          closeTo(300.0, 1e-9),
        );
      },
    );

    test('TrainingLogFilter compares PB pace fairly across mixed units', () {
      final fasterLegacy = makeSession(
        id: 'fast_legacy',
        averagePace: 270.0, // 4:30/km in legacy sec/km
        distance: 10.0,
        duration: const Duration(minutes: 45),
      );
      final slowerCanonical = makeSession(
        id: 'slow_canonical',
        averagePace: 5.0, // 5:00/km in canonical min/km
        distance: 10.0,
        duration: const Duration(minutes: 50),
      );

      final pbIds = TrainingLogFilter.findPersonalBestSessionIds([
        fasterLegacy,
        slowerCanonical,
      ]);
      expect(pbIds, contains('fast_legacy'));
      expect(pbIds, isNot(contains('slow_canonical')));
    });

    test(
      'WidgetKitSyncService formats both canonical and legacy pace as 5:00 /km',
      () {
        final profile = UserProfile(
          name: 'Test Athlete',
          createdAt: DateTime(2026, 1, 1),
        );
        final canonicalSnapshot = WidgetKitSyncService.buildSnapshot(
          profile: profile,
          sessions: [makeSession(id: 'c', averagePace: 5.0)],
          now: DateTime(2026, 6, 1, 10, 0),
        );
        final legacySnapshot = WidgetKitSyncService.buildSnapshot(
          profile: profile,
          sessions: [makeSession(id: 'l', averagePace: 300.0)],
          now: DateTime(2026, 6, 1, 10, 0),
        );

        expect(
          canonicalSnapshot.presets.first.secondaryMetric,
          'Tempo 5:00 /km',
        );
        expect(legacySnapshot.presets.first.secondaryMetric, 'Tempo 5:00 /km');
      },
    );
  });
}
