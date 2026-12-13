import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/personal_best_level_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PersonalBestLevelSystem', () {
    test('calculates a next target for time-based disciplines', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final snapshot = PersonalBestLevelSystem.buildSnapshot(
        profile,
        DisciplineRecord(
          discipline: '100m',
          entries: [
            RecordEntry(performance: '13.40', date: DateTime(2025, 6, 1)),
          ],
        ),
      );

      expect(snapshot.currentBand.name, isNotEmpty);
      expect(snapshot.nextBand, isNotNull);
      expect(snapshot.formattedNextTarget, isNotNull);
      expect(snapshot.improvementNeeded, isNotNull);
      expect(snapshot.improvementNeeded!, greaterThan(0));
    });

    test('calculates a next target for higher-is-better disciplines', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final snapshot = PersonalBestLevelSystem.buildSnapshot(
        profile,
        DisciplineRecord(
          discipline: 'Long Jump',
          entries: [
            RecordEntry(performance: '5.88', date: DateTime(2025, 6, 1)),
          ],
        ),
      );

      expect(snapshot.currentBand.name, isNotEmpty);
      expect(snapshot.nextBand, isNotNull);
      expect(snapshot.improvementNeeded, isNotNull);
      expect(snapshot.improvementNeeded!, greaterThan(0));
      expect(snapshot.improvementLabel, startsWith('+'));
    });

    test(
      'recognizes world-class ceiling when performance exceeds top tier',
      () {
        final profile = UserProfile(
          name: 'Athlete',
          createdAt: DateTime(2025, 1, 1),
        );
        final snapshot = PersonalBestLevelSystem.buildSnapshot(
          profile,
          DisciplineRecord(
            discipline: '100m',
            entries: [
              RecordEntry(performance: '9.70', date: DateTime(2025, 6, 1)),
            ],
          ),
        );

        expect(snapshot.currentBand.name, 'World Class');
        expect(snapshot.nextBand, isNull);
        expect(snapshot.improvementNeeded, isNull);
      },
    );

    test('personalizes benchmark by gender and age group', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
        gender: AthleteGender.female,
        birthYear: 2010,
      );

      final benchmark = PersonalBestLevelSystem.benchmarkFor(
        profile,
        '100m',
        DateTime(2026, 6, 1),
      );

      expect(benchmark.gender, AthleteGender.female);
      expect(benchmark.ageGroup, AthleteAgeGroup.u18);
      expect(benchmark.noviceMark, greaterThan(17.0));
      expect(benchmark.eliteMark, greaterThan(9.85));
    });

    test('supports cycling power disciplines with watt formatting', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final snapshot = PersonalBestLevelSystem.buildSnapshot(
        profile,
        DisciplineRecord(
          discipline: 'Bike Power 20m',
          entries: [
            RecordEntry(performance: '285 W', date: DateTime(2025, 6, 1)),
          ],
        ),
      );

      expect(snapshot.benchmark.sport, 'Cycling');
      expect(snapshot.benchmark.metricType, BenchmarkMetricType.power);
      expect(snapshot.formattedCurrentMark, '285 W');
      expect(snapshot.improvementLabel, startsWith('+'));
    });

    test('derives running records from uploaded activities', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final session = TrainingSession(
        id: 'run_1',
        dateTime: DateTime(2025, 6, 1),
        distance: 5.0,
        duration: const Duration(minutes: 20),
        movingTime: const Duration(minutes: 20),
        heartRateZone: 3,
        paceZone: 4,
        perceivedExertion: 7,
        activityType: ActivityType.running,
        distanceBySecond: List<double>.generate(
          1201,
          (index) => 5.0 * index / 1200,
        ),
      );

      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        [session],
      );

      final fiveK = snapshots.firstWhere((s) => s.record.discipline == '5000m');
      expect(fiveK.currentEntry?.isActivityDerived, isTrue);
      expect(fiveK.formattedCurrentMark, '20:00.0');
    });

    test('uses interpolation for more precise running best efforts', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      // 4.1 m/s, so the kilometre mark falls at 243.9 s — between two samples.
      // A whole-sample answer would read 244; only interpolation gets the .9.
      const metresPerSecond = 0.0041;
      final session = TrainingSession(
        id: 'run_interp',
        dateTime: DateTime(2025, 6, 1),
        distance: 1.23,
        duration: const Duration(seconds: 300),
        movingTime: const Duration(seconds: 300),
        heartRateZone: 3,
        paceZone: 4,
        perceivedExertion: 7,
        activityType: ActivityType.running,
        distanceBySecond: <double>[
          for (var second = 0; second <= 300; second++)
            second * metresPerSecond,
        ],
      );

      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        [session],
      );

      final oneK = snapshots.firstWhere((s) => s.record.discipline == '1000m');
      expect(oneK.currentEntry?.isActivityDerived, isTrue);
      expect(oneK.currentValue, closeTo(243.9, 0.2));
    });

    test('rejects a best effort no human could have run', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      // A GPS dropout that jumps a kilometre in two seconds used to become a
      // personal best.
      final session = TrainingSession(
        id: 'run_dropout',
        dateTime: DateTime(2025, 6, 1),
        distance: 1.2,
        duration: const Duration(seconds: 250),
        movingTime: const Duration(seconds: 250),
        heartRateZone: 3,
        paceZone: 4,
        perceivedExertion: 7,
        activityType: ActivityType.running,
        distanceBySecond: [0, 0.49, 1.01, 1.2],
      );

      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        [session],
      );

      expect(
        snapshots.any(
          (s) =>
              s.record.discipline == '1000m' &&
              (s.currentEntry?.isActivityDerived ?? false),
        ),
        isFalse,
      );
    });

    test(
      'counts paused time inside activity toward derived running records',
      () {
        final profile = UserProfile(
          name: 'Athlete',
          createdAt: DateTime(2025, 1, 1),
        );
        final distanceBySecond = <double>[
          0.0,
          0.5,
          ...List<double>.filled(600, 0.5),
          1.0,
        ];
        final session = TrainingSession(
          id: 'run_pause',
          dateTime: DateTime(2025, 6, 1),
          distance: 1.0,
          duration: const Duration(seconds: 602),
          movingTime: const Duration(seconds: 2),
          heartRateZone: 4,
          paceZone: 5,
          perceivedExertion: 9,
          activityType: ActivityType.running,
          distanceBySecond: distanceBySecond,
        );

        final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
          profile,
          [session],
        );

        final oneK = snapshots.firstWhere(
          (s) => s.record.discipline == '1000m',
        );
        expect(oneK.currentEntry?.isActivityDerived, isTrue);
        expect(oneK.currentValue, closeTo(602.0, 0.01));
      },
    );

    test('derives cycling power records from uploaded activities', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final session = TrainingSession(
        id: 'ride_1',
        dateTime: DateTime(2025, 6, 1),
        distance: 40,
        duration: const Duration(hours: 1),
        movingTime: const Duration(hours: 1),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 7,
        activityType: ActivityType.cycling,
        powerBySecond: List<double>.filled(3600, 280),
      );

      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        [session],
      );

      final twentyMin = snapshots.firstWhere(
        (s) => s.record.discipline == 'Bike Power 20m',
      );
      expect(twentyMin.currentEntry?.isActivityDerived, isTrue);
      expect(twentyMin.formattedCurrentMark, '280 W');
      expect(twentyMin.percentileLabel, contains('Better than'));
    });

    test('cleans stationary carried power when deriving cycling records', () {
      final profile = UserProfile(
        name: 'Athlete',
        createdAt: DateTime(2025, 1, 1),
      );
      final session = TrainingSession(
        id: 'ride_pause',
        dateTime: DateTime(2025, 6, 1),
        distance: 5,
        duration: const Duration(seconds: 6),
        movingTime: const Duration(seconds: 6),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 7,
        activityType: ActivityType.cycling,
        powerBySecond: const [300, 300, 300, 300, 300, 300],
        speedBySecond: const [35, 35, 35, 0, 0, 35],
        distanceBySecond: const [0, 0.01, 0.02, 0.02, 0.02, 0.03],
      );

      final snapshots = PersonalBestLevelSystem.buildSnapshotsWithActivities(
        profile,
        [session],
      );

      final fiveSec = snapshots.firstWhere(
        (s) => s.record.discipline == 'Bike Power 5s',
      );
      expect(fiveSec.currentValue, 180);
    });
  });
}
