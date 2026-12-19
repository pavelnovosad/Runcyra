import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/security/app_security_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TrainingService.applySyncBatch', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
    });

    test(
      'applies multiple upserts and deletions cleanly in one batch',
      () async {
        final service = TrainingService();
        await service.clearSessions();

        final s1 = TrainingSession(
          id: 'legacy_1',
          activityType: ActivityType.running,
          dateTime: DateTime.utc(2026, 12, 1, 8, 0),
          duration: const Duration(minutes: 30),
          distance: 5.0,
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          notes: 'Old',
        );
        await service.saveTrainingSessionWithCoachSync(s1, refreshCoach: false);

        final s2 = TrainingSession(
          id: 'strava_100',
          activityType: ActivityType.running,
          dateTime: DateTime.utc(2026, 12, 2, 8, 0),
          duration: const Duration(minutes: 40),
          distance: 8.0,
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          notes: 'Synced A',
        );
        final s3 = TrainingSession(
          id: 'strava_101',
          activityType: ActivityType.running,
          dateTime: DateTime.utc(2026, 12, 3, 8, 0),
          duration: const Duration(minutes: 50),
          distance: 10.0,
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          notes: 'Synced B',
        );

        await service.applySyncBatch(
          upserts: [s2, s3],
          deleteIds: ['legacy_1'],
          refreshCoach: false,
        );

        final loaded = await service.getAllTrainingSessions();
        final ids = loaded.map((s) => s.id).toSet();
        expect(ids, containsAll(['strava_100', 'strava_101']));
        expect(ids, isNot(contains('legacy_1')));
      },
    );
  });

  group('AppSecurityService parallel checks', () {
    test('isDeviceCompromised returns false in debug/test mode', () async {
      expect(
        await AppSecurityService.instance.isDeviceCompromised(
          allowOfflineTesting: true,
        ),
        isFalse,
      );
    });
  });
}
