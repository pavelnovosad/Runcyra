import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/glucose_command_models.dart';
import 'package:athletics_app/models/split_data.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/nutrition/glucose_command_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:athletics_app/services/training/recording_checkpoint_store.dart';
import 'package:athletics_app/services/training/shoe_wear_alert_evaluator.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecordingCheckpointStore & Crash Recovery', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized();
      await SecureStorageService.instance.clear();
    });

    test(
      'round-trips RecordingCheckpoint JSON including route and splits',
      () async {
        const store = RecordingCheckpointStore();
        final now = DateTime.now();
        final checkpoint = RecordingCheckpoint(
          activityType: ActivityType.trailRunning,
          startedAt: now.subtract(const Duration(minutes: 25)),
          savedAt: now,
          activeElapsedSeconds: 1420,
          distanceKm: 5.42,
          elevationGain: 185.0,
          elevationLoss: 170.0,
          minElevation: 220.0,
          maxElevation: 390.0,
          maxSpeedKmh: 16.4,
          maxPowerWatts: 340.0,
          nextAutoSplitKm: 6.0,
          manualLapCount: 1,
          lastSplitElapsedSeconds: 1290,
          lastSplitDistance: 5.0,
          lastSplitElevation: 310.0,
          route: [
            LatLng(latitude: 50.0755, longitude: 14.4378),
            LatLng(latitude: 50.0812, longitude: 14.4420),
          ],
          splits: const [
            Split(
              number: 1,
              time: Duration(seconds: 260),
              distance: 1.0,
              paceSecondsPerKm: 260,
              label: '1 km',
            ),
          ],
        );

        await store.save(checkpoint);
        final loaded = await store.load(
          now: now.add(const Duration(minutes: 2)),
        );
        expect(loaded, isNotNull);
        expect(loaded!.activityType, ActivityType.trailRunning);
        expect(loaded.distanceKm, closeTo(5.42, 0.0001));
        expect(loaded.activeElapsedSeconds, 1420);
        expect(loaded.nextAutoSplitKm, 6.0);
        expect(loaded.manualLapCount, 1);
        expect(loaded.route.length, 2);
        expect(loaded.splits.single.label, '1 km');

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(RecordingCheckpointStore.storageKey), isNull);
      },
    );

    test(
      'discards stale (>24h) or corrupt checkpoints automatically',
      () async {
        const store = RecordingCheckpointStore();
        final staleTime = DateTime.now().subtract(const Duration(hours: 25));
        await store.save(
          RecordingCheckpoint(
            activityType: ActivityType.running,
            startedAt: staleTime,
            savedAt: staleTime,
            activeElapsedSeconds: 600,
            distanceKm: 2.1,
            elevationGain: 20,
            elevationLoss: 15,
          ),
        );

        expect(await store.load(), isNull);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(RecordingCheckpointStore.storageKey), isNull);

        SharedPreferences.setMockInitialValues({
          RecordingCheckpointStore.storageKey: '{not valid json',
        });
        await SecureStorageService.instance.remove(
          RecordingCheckpointStore.storageKey,
        );
        expect(await store.load(), isNull);
        expect(prefs.getString(RecordingCheckpointStore.storageKey), isNull);
      },
    );

    test(
      'GlucoseCommandService and TrainingService never persist health/session data in plaintext SharedPreferences',
      () async {
        TrainingService.clearCache();
        final trainingService = TrainingService();
        await trainingService.saveTrainingSession(
          TrainingSession(
            id: 'secure-session-1',
            activityType: ActivityType.running,
            dateTime: DateTime.now(),
            distance: 5.0,
            duration: const Duration(minutes: 25),
            averagePace: 300,
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 5,
          ),
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList('training_sessions'), isNull);

        final glucoseService = GlucoseCommandService(
          trainingService: trainingService,
        );
        await glucoseService.addTemplateCheckpoint(
          GlucoseTemplateKind.fastingCheck,
        );
        await glucoseService.connectCgm(CgmProvider.dexcom);

        expect(prefs.getStringList('glucose_checkpoints_v1'), isNull);
        expect(prefs.getString('glucose_cgm_connection_v1'), isNull);
        expect((await glucoseService.loadCheckpoints()).length, 1);
        expect(await glucoseService.loadCgmConnection(), isNotNull);
      },
    );

    test(
      'ActivityRecordingService builds, restores, and clears checkpoint on discard',
      () async {
        final service = ActivityRecordingService();
        addTearDown(service.discard);

        final t0 = DateTime.now().subtract(const Duration(minutes: 10));
        service.startForTesting(ActivityType.running, customStart: t0);
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0755,
            timestamp: t0,
            accuracy: 4.0,
            altitude: 210.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.5,
            speedAccuracy: 0.2,
          ),
        );
        service.handlePositionForTesting(
          Position(
            longitude: 14.4378,
            latitude: 50.0805,
            timestamp: t0.add(const Duration(seconds: 150)),
            accuracy: 4.0,
            altitude: 225.0,
            altitudeAccuracy: 1.0,
            heading: 0.0,
            headingAccuracy: 1.0,
            speed: 3.6,
            speedAccuracy: 0.2,
          ),
        );

        await service.saveCheckpointNow();
        final saved = await const RecordingCheckpointStore().load();
        expect(saved, isNotNull);
        expect(saved!.distanceKm, greaterThan(0.5));

        final recovered = ActivityRecordingService();
        addTearDown(recovered.discard);
        final ok = await recovered.restoreFromCheckpoint(
          saved,
          startPaused: true,
        );
        expect(ok, isTrue);
        expect(recovered.isRecording, isTrue);
        expect(recovered.isPaused, isTrue);
        expect(recovered.distanceKm, closeTo(saved.distanceKm, 0.0001));
        expect(recovered.route.length, 2);

        await recovered.discard();
        expect(await const RecordingCheckpointStore().load(), isNull);
      },
    );

    test(
      'AwsBackupService.clearLocalData wipes all SharedPreferences including previously excluded sensitive keys',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setStringList('glucose_checkpoints_v1', ['{"mgDl":95}']);
        await prefs.setString(
          'active_recording_checkpoint_v1',
          '{"distanceKm":1.2}',
        );
        await prefs.setString('strava_tokens', '{"access":"abc"}');
        await SecureStorageService.instance.put('training_sessions', [
          'session1',
        ]);

        await AwsBackupService.instance.clearLocalData();

        expect(prefs.getKeys(), isEmpty);
        expect(
          SecureStorageService.instance.getStringList('training_sessions'),
          isNull,
        );
      },
    );
  });

  group('ShoeWearAlertEvaluator', () {
    test('classifies <85%, 85-99%, and >=100% thresholds cleanly', () {
      final freshShoe = EquipmentItem(
        id: 'shoe-ok',
        name: 'Pegasus 41',
        category: EquipmentCategory.runningShoes,
        totalDistance: 350.0,
        maxDistanceKm: 700.0,
        addedAt: DateTime(2026, 1, 1),
      );
      expect(
        ShoeWearAlertEvaluator.evaluate(freshShoe).level,
        ShoeWearAlertLevel.ok,
      );

      final warningShoe = EquipmentItem(
        id: 'shoe-warn',
        name: 'Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        totalDistance: 315.0,
        isCarbonPlated: true, // effectiveMaxDistanceKm == 350 -> 90%
        addedAt: DateTime(2026, 1, 1),
      );
      final warningAlert = ShoeWearAlertEvaluator.evaluate(warningShoe);
      expect(warningAlert.level, ShoeWearAlertLevel.warning85);
      expect(warningAlert.usagePercent, closeTo(90.0, 0.1));
      expect(warningAlert.headline, contains('Vaporfly 3'));

      final wornShoe = EquipmentItem(
        id: 'shoe-crit',
        name: 'Endorphin Speed',
        category: EquipmentCategory.runningShoes,
        totalDistance: 720.0,
        maxDistanceKm: 700.0,
        addedAt: DateTime(2026, 1, 1),
      );
      final critAlert = ShoeWearAlertEvaluator.evaluate(wornShoe);
      expect(critAlert.level, ShoeWearAlertLevel.critical100);
      expect(critAlert.remainingKm, 0.0);
    });
  });
}
