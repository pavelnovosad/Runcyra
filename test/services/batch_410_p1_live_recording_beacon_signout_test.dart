import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/live/live_activity_service.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:athletics_app/services/training/recording_checkpoint_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
    await ActivityRecordingService.shared.resetForSignOut();
    LiveBeaconService.instance.clearCache();
    LiveActivityService.instance.clearCache();
  });

  group('Batch 410 P1 10e24e11 live recording & beacon sign-out isolation', () {
    test('discard() clears route, telemetry, and bumps sessionEpoch', () async {
      final service = ActivityRecordingService.shared;
      final checkpoint = RecordingCheckpoint(
        activityType: ActivityType.running,
        startedAt: DateTime.now().subtract(const Duration(minutes: 5)),
        savedAt: DateTime.now(),
        activeElapsedSeconds: 300,
        distanceKm: 1.25,
        elevationGain: 15,
        elevationLoss: 10,
        route: [
          LatLng(latitude: 50.08, longitude: 14.43),
          LatLng(latitude: 50.09, longitude: 14.44),
        ],
      );

      final restored = await service.restoreFromCheckpoint(checkpoint);
      expect(restored, isTrue);
      expect(service.route, isNotEmpty);
      expect(service.distanceKm, closeTo(1.25, 1e-6));
      final epochBefore = service.sessionEpoch;

      await service.discard();

      expect(service.sessionEpoch, greaterThan(epochBefore));
      expect(service.isRecording, isFalse);
      expect(service.isPaused, isFalse);
      expect(service.route, isEmpty);
      expect(service.distanceKm, 0.0);
      expect(service.distanceBySecond, isEmpty);
      expect(service.speedBySecond, isEmpty);
      expect(service.paceBySecond, isEmpty);
      expect(service.elevationBySecond, isEmpty);
      expect(service.powerBySecond, isEmpty);
      expect(service.cadenceBySecond, isEmpty);
      expect(service.gapBySecond, isEmpty);
    });

    test(
      'RecordingCheckpointStore.save aborts when shouldAbort returns true',
      () async {
        const store = RecordingCheckpointStore();
        final checkpoint = RecordingCheckpoint(
          activityType: ActivityType.running,
          startedAt: DateTime.now().subtract(const Duration(minutes: 2)),
          savedAt: DateTime.now(),
          activeElapsedSeconds: 120,
          distanceKm: 0.5,
          elevationGain: 5,
          elevationLoss: 2,
          route: [LatLng(latitude: 50.08, longitude: 14.43)],
        );

        await store.save(checkpoint, shouldAbort: () => true);
        expect(
          SecureStorageService.instance.getString(
            RecordingCheckpointStore.storageKey,
          ),
          isNull,
        );
      },
    );

    test(
      'LiveBeaconService.clearCache clears activeBeacon, cheers, and home geofence',
      () {
        final beacon = LiveBeaconService.instance;
        beacon.setHomeGeofence(lat: 50.08, lng: 14.43, radiusMeters: 200);
        expect(beacon.isInsideHomeGeofence(50.08, 14.43), isTrue);

        beacon.startBeacon(athleteName: 'Alice', activityType: 'running');
        expect(beacon.activeBeacon.value, isNotNull);

        beacon.ingestCheersJson([
          {
            'id': 'c1',
            'senderName': 'Bob',
            'message': 'Go Alice!',
            'createdAt': DateTime.now().toIso8601String(),
          },
        ], speakNewCheers: false);
        expect(beacon.receivedCheers.value, hasLength(1));

        beacon.clearCache();
        expect(beacon.activeBeacon.value, isNull);
        expect(beacon.receivedCheers.value, isEmpty);
        expect(beacon.syncState.value, LiveBeaconSyncState.idle);
        expect(beacon.isInsideHomeGeofence(50.08, 14.43), isFalse);
      },
    );

    test(
      'AwsBackupService.clearLocalData wipes recording, checkpoint, beacon, and LiveActivity',
      () async {
        final rec = ActivityRecordingService.shared;
        const store = RecordingCheckpointStore();
        final checkpoint = RecordingCheckpoint(
          activityType: ActivityType.running,
          startedAt: DateTime.now().subtract(const Duration(minutes: 4)),
          savedAt: DateTime.now(),
          activeElapsedSeconds: 240,
          distanceKm: 0.9,
          elevationGain: 8,
          elevationLoss: 4,
          route: [LatLng(latitude: 50.08, longitude: 14.43)],
        );
        await rec.restoreFromCheckpoint(checkpoint);
        await store.save(checkpoint);
        LiveBeaconService.instance.setHomeGeofence(
          lat: 50.08,
          lng: 14.43,
          radiusMeters: 200,
        );
        LiveBeaconService.instance.startBeacon(
          athleteName: 'Alice',
          activityType: 'running',
        );
        await LiveActivityService.instance.startRunningActivity(
          activityType: 'running',
          distanceKm: 0.9,
          pace: '5:00 /km',
          heartRateZone: 3,
          heartRate: 150,
          startTime: DateTime.now(),
        );

        await AwsBackupService.instance.clearLocalData();

        expect(rec.isRecording, isFalse);
        expect(rec.route, isEmpty);
        expect(
          SecureStorageService.instance.getString(
            RecordingCheckpointStore.storageKey,
          ),
          isNull,
        );
        expect(LiveBeaconService.instance.activeBeacon.value, isNull);
        expect(LiveBeaconService.instance.receivedCheers.value, isEmpty);
        expect(
          LiveBeaconService.instance.isInsideHomeGeofence(50.08, 14.43),
          isFalse,
        );
        expect(LiveActivityService.instance.isActive, isFalse);
      },
    );
  });
}
