import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/equipment_intelligence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/shoe_wear_alert_evaluator.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UserProfileService.clearCache();
    EquipmentIntelligenceService.clearCache();
    SecureStorageService.instance.setMockInitialized();
    TrainingService.clearCache();
  });

  test(
    'Batch 494 TrainingService preserves initialDistance and counts older manually assigned runs',
    () async {
      final profileService = UserProfileService();
      final shoe = EquipmentItem(
        id: 'shoe_main',
        name: 'Daily Trainer',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 6, 1),
        initialDistance: 580.0,
        totalDistance: 580.0,
        maxDistanceKm: 700.0,
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
      );
      await profileService.saveProfile(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2026, 1, 1),
          equipment: [shoe],
        ),
      );

      final trainingService = TrainingService();
      final olderManualRun = TrainingSession(
        id: 'run_old_manual',
        dateTime: DateTime(2026, 5, 1), // before shoe.addedAt
        distance: 15.0,
        duration: const Duration(minutes: 75),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
        equipmentId: 'shoe_main',
      );
      final stravaUnmappedRun = TrainingSession(
        id: 'run_strava_unmapped',
        dateTime: DateTime(2026, 7, 1), // after shoe.addedAt
        distance: 10.0,
        duration: const Duration(minutes: 50),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 5,
        equipmentId: 'g998877', // external Strava gear_id not in local profile
      );

      await trainingService.saveTrainingSessionWithCoachSync(
        olderManualRun,
        refreshCoach: false,
        awaitPostSaveEffects: true,
      );
      await trainingService.saveTrainingSessionWithCoachSync(
        stravaUnmappedRun,
        refreshCoach: false,
        awaitPostSaveEffects: true,
      );
      final sessions = await trainingService.getAllTrainingSessions();
      expect(sessions, hasLength(2));

      final updatedProfile = await profileService.getProfile();
      final updatedShoe = updatedProfile.equipment.firstWhere(
        (e) => e.id == 'shoe_main',
      );
      // 580 initial + 15 older manual + 10 remapped Strava = 605 km (86.4% -> warning85)
      expect(updatedShoe.totalDistance, closeTo(605.0, 0.01));
      expect(
        ShoeWearAlertEvaluator.evaluate(updatedShoe).level,
        equals(ShoeWearAlertLevel.warning85),
      );

      final intel = const EquipmentIntelligenceService().build(
        equipment: updatedProfile.equipment,
        sessions: sessions,
        profile: updatedProfile,
        now: DateTime(2026, 7, 2),
      );
      final usage = intel.usageByEquipmentId['shoe_main']!;
      expect(usage.linkedDistanceKm, closeTo(25.0, 0.01));
      expect(usage.displayDistanceKm, closeTo(605.0, 0.01));
    },
  );

  test(
    'Batch 509 TrainingService.applySyncBatch remaps orphan Strava gear_id immediately',
    () async {
      final profileService = UserProfileService();
      final shoe = EquipmentItem(
        id: 'shoe_sync',
        name: 'Sync Trainer',
        category: EquipmentCategory.runningShoes,
        addedAt: DateTime(2026, 6, 1),
        initialDistance: 100.0,
        totalDistance: 100.0,
        maxDistanceKm: 700.0,
        isDefault: true,
        defaultFor: EquipmentDefaultFor.running,
      );
      await profileService.saveProfile(
        UserProfile(
          name: 'Runner',
          createdAt: DateTime(2026, 1, 1),
          equipment: [shoe],
        ),
      );

      final trainingService = TrainingService();
      await trainingService.applySyncBatch(
        upserts: [
          TrainingSession(
            id: 'strava_batch_run',
            dateTime: DateTime(2026, 7, 10),
            distance: 12.0,
            duration: const Duration(minutes: 60),
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 5,
            equipmentId: 'g555111',
          ),
        ],
      );

      final saved = (await trainingService.getAllTrainingSessions()).single;
      expect(saved.equipmentId, equals('shoe_sync'));
      final updatedProfile = await profileService.getProfile();
      final updatedShoe = updatedProfile.equipment.single;
      expect(updatedShoe.totalDistance, closeTo(112.0, 0.01));
    },
  );
}
