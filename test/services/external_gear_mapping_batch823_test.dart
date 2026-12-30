import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/synced_activity.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    UserProfileService.clearCache();
    TrainingService.clearCache();
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
  });

  test(
    'SyncedActivity preserves gearId and gearName as externalGearId/Name on TrainingSession',
    () {
      final synced = SyncedActivity.fromJson(<String, dynamic>{
        'id': 'strava_101',
        'stravaActivityId': '101',
        'name': 'Tempo Run',
        'startDate': '2026-12-01T08:00:00Z',
        'activityType': 'Run',
        'activityTypeLabel': 'Run',
        'distance': 10000,
        'movingTime': 2700,
        'elapsedTime': 2700,
        'gear_id': 'g123456',
        'gear': <String, dynamic>{'id': 'g123456', 'name': 'Vaporfly 3'},
      });

      expect(synced.gearId, 'g123456');
      expect(synced.gearName, 'Vaporfly 3');

      final session = synced.toTrainingSession();
      expect(session.equipmentId, 'g123456');
      expect(session.externalGearId, 'g123456');
      expect(session.externalGearName, 'Vaporfly 3');

      final roundTripped = TrainingSession.fromJson(session.toJson());
      expect(roundTripped.externalGearId, 'g123456');
      expect(roundTripped.externalGearName, 'Vaporfly 3');
    },
  );

  test(
    'bulk sync preserves unmapped externalGearId, resolves mapped externalGearId, and falls back only when empty',
    () async {
      final profileService = UserProfileService();
      final defaultShoe = EquipmentItem(
        id: 'shoe_default',
        name: 'Pegasus 41',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
      );
      final raceShoe = EquipmentItem(
        id: 'shoe_race',
        name: 'Vaporfly 3',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 1, 1),
        externalGearId: 'g_mapped',
      );
      await profileService.saveProfile(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2025, 1, 1),
          equipment: [defaultShoe, raceShoe],
        ),
      );

      final trainingService = TrainingService();
      await trainingService.applySyncBatch(
        upserts: [
          TrainingSession(
            id: 'strava_mapped',
            dateTime: DateTime(2026, 7, 1),
            distance: 10.0,
            duration: const Duration(minutes: 40),
            heartRateZone: 4,
            paceZone: 4,
            perceivedExertion: 7,
            equipmentId: 'g_mapped',
            externalGearId: 'g_mapped',
            externalGearName: 'Vaporfly 3',
          ),
          TrainingSession(
            id: 'strava_unmapped',
            dateTime: DateTime(2026, 7, 2),
            distance: 12.0,
            duration: const Duration(minutes: 55),
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 5,
            equipmentId: 'g_unmapped',
            externalGearId: 'g_unmapped',
            externalGearName: 'Superblast 2',
          ),
          TrainingSession(
            id: 'strava_no_gear',
            dateTime: DateTime(2026, 7, 3),
            distance: 8.0,
            duration: const Duration(minutes: 42),
            heartRateZone: 2,
            paceZone: 2,
            perceivedExertion: 4,
          ),
        ],
      );

      final sessions = await trainingService.getAllTrainingSessions();
      final byId = {for (final s in sessions) s.id: s};
      expect(byId['strava_mapped']!.equipmentId, 'shoe_race');
      expect(byId['strava_unmapped']!.equipmentId, 'g_unmapped');
      expect(byId['strava_unmapped']!.externalGearId, 'g_unmapped');
      expect(byId['strava_no_gear']!.equipmentId, 'shoe_default');

      final updatedProfile = await profileService.getProfile();
      final updatedDefault = updatedProfile.equipment.firstWhere(
        (e) => e.id == 'shoe_default',
      );
      final updatedRace = updatedProfile.equipment.firstWhere(
        (e) => e.id == 'shoe_race',
      );
      expect(updatedDefault.totalDistance, closeTo(8.0, 0.01));
      expect(updatedRace.totalDistance, closeTo(10.0, 0.01));

      final unlinked = await trainingService.getUnlinkedExternalGearSummaries();
      expect(unlinked, hasLength(1));
      expect(unlinked.single.externalGearId, 'g_unmapped');
      expect(unlinked.single.displayName, 'Superblast 2');
      expect(unlinked.single.sessionCount, 1);
      expect(unlinked.single.totalDistanceKm, closeTo(12.0, 0.01));
    },
  );

  test(
    'linkExternalGearToEquipment retroactively links all matching runs and updates totalDistance',
    () async {
      final profileService = UserProfileService();
      final shoe = EquipmentItem(
        id: 'shoe_target',
        name: 'Superblast 2',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 6, 1),
        initialDistance: 20.0,
        totalDistance: 20.0,
      );
      await profileService.saveProfile(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2025, 1, 1),
          equipment: [shoe],
        ),
      );

      final trainingService = TrainingService();
      await trainingService.applySyncBatch(
        upserts: [
          TrainingSession(
            id: 'run_a',
            dateTime: DateTime(2026, 4, 1), // before addedAt
            distance: 15.0,
            duration: const Duration(minutes: 70),
            heartRateZone: 2,
            paceZone: 2,
            perceivedExertion: 4,
            equipmentId: 'g_sb2',
            externalGearId: 'g_sb2',
          ),
          TrainingSession(
            id: 'run_b',
            dateTime: DateTime(2026, 7, 1),
            distance: 10.0,
            duration: const Duration(minutes: 45),
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 5,
            equipmentId: 'g_sb2',
            externalGearId: 'g_sb2',
          ),
        ],
      );

      final linkResult = await trainingService.linkExternalGearToEquipment(
        externalGearId: 'g_sb2',
        equipmentId: 'shoe_target',
      );
      expect(linkResult.updatedSessions, 2);
      expect(linkResult.totalDistanceKm, closeTo(45.0, 0.01));

      final sessions = await trainingService.getAllTrainingSessions();
      expect(sessions.every((s) => s.equipmentId == 'shoe_target'), isTrue);

      final unlinkedAfter = await trainingService
          .getUnlinkedExternalGearSummaries();
      expect(unlinkedAfter, isEmpty);
    },
  );

  test(
    'recalculateEquipmentMileage assigns historical runs after moving shoe addedAt earlier',
    () async {
      final profileService = UserProfileService();
      final shoe = EquipmentItem(
        id: 'shoe_hist',
        name: 'Daily Shoe',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 7, 1),
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
      );
      await profileService.saveProfile(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2025, 1, 1),
          equipment: [shoe],
        ),
      );

      final trainingService = TrainingService();
      await trainingService.applySyncBatch(
        upserts: [
          TrainingSession(
            id: 'run_before',
            dateTime: DateTime(2026, 3, 15),
            distance: 14.0,
            duration: const Duration(minutes: 68),
            heartRateZone: 2,
            paceZone: 2,
            perceivedExertion: 4,
          ),
        ],
      );

      var loaded = (await trainingService.getAllTrainingSessions()).single;
      expect(loaded.equipmentId, isNull);

      await profileService.updateEquipment(
        shoe.copyWith(addedAt: DateTime(2026, 1, 1)),
      );
      await trainingService.recalculateEquipmentMileage();

      loaded = (await trainingService.getAllTrainingSessions()).single;
      expect(loaded.equipmentId, 'shoe_hist');

      final updatedProfile = await profileService.getProfile();
      expect(
        updatedProfile.equipment.single.totalDistance,
        closeTo(14.0, 0.01),
      );
    },
  );
}
