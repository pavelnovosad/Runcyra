import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/nutrition_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/nutrition/nutrition_service.dart';
import 'package:athletics_app/services/privacy/local_backup_restore_service.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const restoreService = LocalBackupRestoreService();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    UserProfileService.clearCache();
    AwsBackupService.instance.disableSyncForTesting = true;
  });

  tearDown(() {
    AwsBackupService.instance.cancelTimers();
  });

  TrainingSession makeSession(String id, {double distanceKm = 10.0}) {
    return TrainingSession(
      id: id,
      dateTime: DateTime(2026, 11, 20, 8, 0),
      activityType: ActivityType.running,
      distance: distanceKm,
      duration: const Duration(minutes: 50),
      averagePace: 300,
      heartRateZone: 3,
      paceZone: 3,
      perceivedExertion: 6,
    );
  }

  FoodEntry makeMeal(String id) {
    return FoodEntry(
      id: id,
      food: Food(
        id: 'food_$id',
        name: 'Ovesná kaše',
        calories: 350,
        protein: 12,
        carbs: 60,
        fat: 6,
      ),
      amount: 100,
      timestamp: DateTime(2026, 11, 20, 7, 30),
      mealType: MealType.breakfast,
    );
  }

  EquipmentItem makeShoe(String id, String name) {
    return EquipmentItem(
      id: id,
      name: name,
      category: EquipmentCategory.runningShoes,
      addedAt: DateTime(2026, 1, 10),
      maxDistanceKm: 700,
    );
  }

  group('LocalBackupRestoreService.parseAndPreview', () {
    test('rejects invalid JSON or unrelated payloads', () {
      expect(
        () => restoreService.parseAndPreview('not json'),
        throwsFormatException,
      );
      expect(
        () => restoreService.parseAndPreview('[1, 2, 3]'),
        throwsFormatException,
      );
      expect(
        () => restoreService.parseAndPreview('{"hello":"world"}'),
        throwsFormatException,
      );
    });

    test(
      'parses valid GDPR export payload and skips corrupted entries gracefully',
      () {
        final profile = UserProfile(
          name: 'Petra Nováková',
          birthYear: 1994,
          gender: AthleteGender.female,
          equipment: <EquipmentItem>[
            makeShoe('shoe_1', 'Vaporfly 3'),
            makeShoe('shoe_2', 'Pegasus 41'),
          ],
          createdAt: DateTime(2025, 3, 1),
        );

        final payload = <String, dynamic>{
          'exportDate': '2026-11-23T12:00:00Z',
          'consents': <String, dynamic>{
            'activityTracking': true,
            'analytics': false,
            'unknownKey': true,
          },
          'profile': profile.toJson(),
          'trainingSessions': <dynamic>[
            makeSession('s_1', distanceKm: 12.5).toJson(),
            <String, dynamic>{'broken': true},
          ],
          'nutritionMeals': <dynamic>[makeMeal('m_1').toJson()],
          'nutritionGoals': <dynamic>[
            NutritionGoal(
              metric: MacroMetric.protein,
              targetValue: 130,
            ).toJson(),
          ],
        };

        final preview = restoreService.parseAndPreview(jsonEncode(payload));
        expect(preview.profileName, 'Petra Nováková');
        expect(preview.sessionCount, 1);
        expect(preview.equipmentCount, 2);
        expect(preview.mealCount, 1);
        expect(preview.goalCount, 1);
        expect(preview.consentCount, 2);
        expect(preview.consents[DataCategory.activityTracking], isTrue);
        expect(preview.consents[DataCategory.analytics], isFalse);
      },
    );
  });

  group('LocalBackupRestoreService.applyRestore', () {
    test(
      'merges sessions, equipment, meals, goals, and consents without duplicates',
      () async {
        final trainingService = TrainingService();
        final profileService = UserProfileService();
        final nutritionService = await NutritionService.init();

        // Pre-populate existing data (one overlapping session, shoe, and meal)
        await trainingService.saveTrainingSession(
          makeSession('s_1', distanceKm: 10),
        );
        await profileService.saveProfile(
          UserProfile(
            name: 'Athlete',
            equipment: <EquipmentItem>[makeShoe('shoe_1', 'Existing Shoe')],
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        await nutritionService.saveMealEntry(makeMeal('m_1'));

        final backupProfile = UserProfile(
          name: 'Tomáš Maratonec',
          birthYear: 1991,
          gender: AthleteGender.male,
          equipment: <EquipmentItem>[
            makeShoe('shoe_1', 'Duplicate Shoe Name'),
            makeShoe('shoe_2', 'Alphafly 3'),
          ],
          createdAt: DateTime(2025, 1, 1),
        );

        final payload = jsonEncode(<String, dynamic>{
          'exportDate': '2026-11-23T12:00:00Z',
          'consents': <String, dynamic>{
            'activityTracking': true,
            'aiPersonalisation': true,
          },
          'profile': backupProfile.toJson(),
          'trainingSessions': <dynamic>[
            makeSession('s_1', distanceKm: 10).toJson(),
            makeSession('s_2', distanceKm: 21.1).toJson(),
          ],
          'nutritionMeals': <dynamic>[
            makeMeal('m_1').toJson(),
            makeMeal('m_2').toJson(),
          ],
          'nutritionGoals': <dynamic>[
            NutritionGoal(metric: MacroMetric.carbs, targetValue: 320).toJson(),
          ],
        });

        final consentWrites = <DataCategory, bool>{};
        final preview = restoreService.parseAndPreview(payload);
        final result = await restoreService.applyRestore(
          preview,
          trainingService: trainingService,
          profileService: profileService,
          nutritionService: nutritionService,
          onSetConsent: (cat, granted) async {
            consentWrites[cat] = granted;
          },
        );

        expect(result.importedSessions, 1);
        expect(result.skippedDuplicateSessions, 1);
        expect(result.importedEquipment, 1);
        expect(result.importedMeals, 1);
        expect(result.importedGoals, 1);
        expect(result.updatedConsents, 2);
        expect(result.restoredProfileIdentity, isTrue);

        final allSessions = await trainingService.getAllTrainingSessions();
        expect(
          allSessions.map((s) => s.id),
          unorderedEquals(<String>['s_1', 's_2']),
        );

        final updatedProfile = await profileService.getProfile();
        expect(updatedProfile.name, 'Tomáš Maratonec');
        expect(updatedProfile.birthYear, 1991);
        expect(updatedProfile.gender, AthleteGender.male);
        expect(updatedProfile.equipment.length, 2);
        expect(updatedProfile.equipment.first.name, 'Existing Shoe');
        expect(updatedProfile.equipment.last.id, 'shoe_2');

        final meals = await nutritionService.getMealEntries();
        expect(meals.map((m) => m.id), unorderedEquals(<String>['m_1', 'm_2']));

        final goals = await nutritionService.getGoals();
        expect(
          goals.any(
            (g) => g.metric == MacroMetric.carbs && g.targetValue == 320,
          ),
          isTrue,
        );

        expect(consentWrites[DataCategory.activityTracking], isTrue);
        expect(consentWrites[DataCategory.aiPersonalisation], isTrue);
      },
    );

    test(
      'preserves customized local profile identity during equipment merge',
      () async {
        final profileService = UserProfileService();
        await profileService.saveProfile(
          UserProfile(
            name: 'Stávající Běžec',
            birthYear: 1988,
            gender: AthleteGender.male,
            createdAt: DateTime(2024, 1, 1),
          ),
        );

        final backupJson = jsonEncode(<String, dynamic>{
          'profile': UserProfile(
            name: 'Jiný Profil',
            birthYear: 1999,
            gender: AthleteGender.female,
            equipment: <EquipmentItem>[makeShoe('shoe_x', 'Cloudboom')],
            createdAt: DateTime(2025, 1, 1),
          ).toJson(),
        });

        final preview = restoreService.parseAndPreview(backupJson);
        final result = await restoreService.applyRestore(
          preview,
          profileService: profileService,
        );

        expect(result.importedEquipment, 1);
        expect(result.restoredProfileIdentity, isFalse);

        final saved = await profileService.getProfile();
        expect(saved.name, 'Stávající Běžec');
        expect(saved.birthYear, 1988);
        expect(saved.equipment.single.id, 'shoe_x');
      },
    );
  });
}
