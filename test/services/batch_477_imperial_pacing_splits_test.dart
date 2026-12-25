import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_zones.dart';
import 'package:athletics_app/services/audio/ai_pace_audio_coach_service.dart';
import 'package:athletics_app/services/preferences/unit_preferences_service.dart';
import 'package:athletics_app/services/training/race_pacing_strategizer_service.dart';
import 'package:athletics_app/services/training/split_derivation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UnitPreferencesService.instance.setImperial(false);
  });

  tearDown(() async {
    await UnitPreferencesService.instance.setImperial(false);
  });

  test(
    'RacePacingStrategizerService generates mile splits and /mi pace when imperial',
    () async {
      await UnitPreferencesService.instance.setImperial(true);
      const service = RacePacingStrategizerService();

      final plan = service.generatePlan(
        raceDistanceKm: 10.0,
        targetTime: const Duration(minutes: 50),
        strategy: RacePacingStrategyType.evenPacing,
      );

      // 10 km is ~6.2137 miles -> 7 splits (6 full miles + final partial)
      expect(plan.splits.length, equals(7));
      expect(plan.formattedAveragePace, endsWith('/mi'));
      expect(plan.splits.first.formattedPace, endsWith('/mi'));
      expect(plan.splits.last.cumulativeTime.inSeconds, closeTo(3000, 5));
      expect(plan.tacticalBriefing.first, startsWith('MI 1:'));

      // Explicit metric override still produces 10 km splits
      final metricPlan = service.generatePlan(
        raceDistanceKm: 10.0,
        targetTime: const Duration(minutes: 50),
        strategy: RacePacingStrategyType.evenPacing,
        isImperial: false,
      );
      expect(metricPlan.splits.length, equals(10));
      expect(metricPlan.tacticalBriefing.first, startsWith('KM 1:'));
    },
  );

  test('UserZoneConfig.withDefaults honors unit preference', () async {
    expect(UserZoneConfig.withDefaults().paceZoneConfig.unit, equals(1.0));
    await UnitPreferencesService.instance.setImperial(true);
    expect(
      UserZoneConfig.withDefaults().paceZoneConfig.unit,
      closeTo(1.60934, 0.0001),
    );
  });

  test(
    'SyncedActivity.toTrainingSession converts splits to miles in imperial mode',
    () async {
      await UnitPreferencesService.instance.setImperial(true);

      final splits = List<SyncedSplit>.generate(
        5,
        (i) => SyncedSplit(
          splitNumber: i + 1,
          distance: 1000,
          movingTime: const Duration(seconds: 300),
          elapsedTime: const Duration(seconds: 300),
          paceSeconds: 300,
          avgSpeed: 12.0,
          averageHeartRate: 150 + i.toDouble(),
          elevationDifference: 5.0,
        ),
      );

      final synced = SyncedActivity(
        id: 'sync_1',
        stravaActivityId: '12345',
        name: 'Morning Run',
        startDate: DateTime(2026, 12, 20, 8, 0),
        activityType: ActivityType.running,
        activityTypeLabel: 'Run',
        distanceMeters: 5000,
        movingTime: const Duration(seconds: 1500),
        elapsedTime: const Duration(seconds: 1500),
        averageSpeed: 5000 / 1500,
        splits: splits,
      );

      final session = synced.toTrainingSession();
      expect(session.splitsData, isNotNull);
      expect(session.splitsData!.unit, equals(SplitUnit.mile));
      // 5 km = 3.1069 mi -> 4 splits (3 full + 1 partial ~0.11 mi)
      expect(session.splitsData!.splits.length, equals(4));
      expect(session.splitsData!.splits.first.distance, closeTo(1.0, 0.01));
      expect(session.splitsData!.splits.first.time.inSeconds, closeTo(483, 3));
      expect(session.splitsData!.totalTime.inSeconds, equals(1500));

      // Metric mode keeps km splits intact
      await UnitPreferencesService.instance.setImperial(false);
      final metricSession = synced.toTrainingSession();
      expect(metricSession.splitsData!.unit, equals(SplitUnit.km));
      expect(metricSession.splitsData!.splits.length, equals(5));
    },
  );

  test(
    'SplitDerivationService.convertKmSplitsToMiles preserves total distance & time',
    () {
      final kmSplits = SplitsData.create(
        splits: List<Split>.generate(
          4,
          (i) => Split(
            number: i + 1,
            time: const Duration(seconds: 300),
            distance: 1.0,
            paceSecondsPerKm: 300,
            avgHeartRate: 155,
            avgPower: 280,
            elevationChange: 10,
          ),
        ),
        unit: SplitUnit.km,
        totalTime: const Duration(seconds: 1200),
        totalDistance: 4.0,
      );

      final mileSplits = SplitDerivationService.convertKmSplitsToMiles(
        kmSplits,
      );
      expect(mileSplits.unit, equals(SplitUnit.mile));
      expect(mileSplits.splits.length, equals(3));
      expect(
        mileSplits.totalDistance,
        closeTo(4.0 / UnitPreferencesService.milesToKm, 0.01),
      );
      expect(mileSplits.splits.first.avgHeartRate, closeTo(155, 0.1));
      expect(mileSplits.splits.first.avgPower, equals(280));
      expect(mileSplits.splits.first.label, equals('1mi'));
      expect(mileSplits.splits.last.label, endsWith('mi'));
    },
  );

  test(
    'AiPaceAudioCoachService.announcePaceCorrection scales delta to seconds/mile in imperial mode',
    () async {
      final emitted = <AudioCoachEvent>[];
      final coach = AiPaceAudioCoachService.instance;
      coach.resetForTesting();
      coach.setLanguage('en');
      await coach.setEnabled(true);
      await coach.setPaceCorrectionsEnabled(true);
      final sub = coach.events.listen(emitted.add);

      // 10 s/km faster -> ~16 s/mi faster in imperial mode
      await UnitPreferencesService.instance.setImperial(true);
      await coach.announcePaceCorrection(
        currentPaceSecondsPerKm: 290,
        targetPaceSecondsPerKm: 300,
      );
      final imperialEvent = emitted.lastWhere(
        (e) => e.type == AudioCoachEventType.paceCorrection,
      );
      expect(imperialEvent.text, contains('16 seconds faster'));

      emitted.clear();
      await UnitPreferencesService.instance.setImperial(false);
      await coach.announcePaceCorrection(
        currentPaceSecondsPerKm: 290,
        targetPaceSecondsPerKm: 300,
      );
      final metricEvent = emitted.lastWhere(
        (e) => e.type == AudioCoachEventType.paceCorrection,
      );
      expect(metricEvent.text, contains('10 seconds faster'));
      await sub.cancel();
    },
  );
}
