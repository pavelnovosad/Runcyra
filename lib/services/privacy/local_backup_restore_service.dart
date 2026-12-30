import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../nutrition/nutrition_service.dart';
import '../training/training_service.dart';
import '../training/volume_goal_service.dart';
import 'privacy_consent_service.dart';

@immutable
class BackupPreview {
  const BackupPreview({
    this.exportDate,
    this.profile,
    required this.sessions,
    required this.meals,
    required this.goals,
    required this.consents,
    this.weeklyGoalKm,
    this.monthlyGoalKm,
  });

  final DateTime? exportDate;
  final UserProfile? profile;
  final List<TrainingSession> sessions;
  final List<FoodEntry> meals;
  final List<NutritionGoal> goals;
  final Map<DataCategory, bool> consents;
  final double? weeklyGoalKm;
  final double? monthlyGoalKm;

  String? get profileName => profile?.name;
  int get sessionCount => sessions.length;
  int get equipmentCount => profile?.equipment.length ?? 0;
  int get mealCount => meals.length;
  int get goalCount => goals.length;
  int get consentCount => consents.length;
}

@immutable
class BackupRestoreResult {
  const BackupRestoreResult({
    required this.importedSessions,
    required this.skippedDuplicateSessions,
    required this.importedEquipment,
    required this.importedMeals,
    required this.importedGoals,
    required this.updatedConsents,
    required this.restoredProfileIdentity,
    this.restoredVolumeGoals = false,
  });

  final int importedSessions;
  final int skippedDuplicateSessions;
  final int importedEquipment;
  final int importedMeals;
  final int importedGoals;
  final int updatedConsents;
  final bool restoredProfileIdentity;
  final bool restoredVolumeGoals;

  int get totalImported =>
      importedSessions +
      importedEquipment +
      importedMeals +
      importedGoals +
      updatedConsents +
      (restoredProfileIdentity ? 1 : 0) +
      (restoredVolumeGoals ? 1 : 0);
}

BackupPreview _parseAndPreviewIsolate(String rawJson) =>
    const LocalBackupRestoreService().parseAndPreview(rawJson);

class LocalBackupRestoreService {
  const LocalBackupRestoreService();

  static const int _isolateThresholdChars = 4096;

  /// Offloads JSON decoding and model parsing to a background isolate when large.
  Future<BackupPreview> parseAndPreviewAsync(String rawJson) {
    if (rawJson.length >= _isolateThresholdChars) {
      return compute(_parseAndPreviewIsolate, rawJson);
    }
    return Future<BackupPreview>.value(parseAndPreview(rawJson));
  }

  static const Set<String> _recognizedKeys = <String>{
    'exportDate',
    'consents',
    'profile',
    'trainingSessions',
    'nutritionMeals',
    'nutritionGoals',
    'volumeGoals',
  };

  BackupPreview parseAndPreview(String rawJson) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw FormatException('Backup file does not contain valid JSON.'.tr());
    }
    if (decoded is! Map) {
      throw FormatException('Backup file must be a valid JSON object.'.tr());
    }

    final map = Map<String, dynamic>.from(decoded);
    if (!map.keys.any(_recognizedKeys.contains)) {
      throw FormatException('File does not contain RUNCYRA backup data.'.tr());
    }

    final exportDate = map['exportDate'] is String
        ? DateTime.tryParse(map['exportDate'] as String)
        : null;

    UserProfile? profile;
    if (map['profile'] is Map) {
      try {
        profile = UserProfile.fromJson(
          Map<String, dynamic>.from(map['profile'] as Map),
        );
      } catch (_) {
        profile = null;
      }
    }

    final sessions = <TrainingSession>[];
    if (map['trainingSessions'] is List) {
      for (final item in map['trainingSessions'] as List) {
        if (item is Map) {
          try {
            sessions.add(
              TrainingSession.fromJson(Map<String, dynamic>.from(item)),
            );
          } catch (_) {
            // Skip corrupted session entry rather than aborting entire restore.
          }
        }
      }
    }

    final meals = <FoodEntry>[];
    if (map['nutritionMeals'] is List) {
      for (final item in map['nutritionMeals'] as List) {
        if (item is Map) {
          try {
            meals.add(FoodEntry.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {
            // Skip malformed meal entry.
          }
        }
      }
    }

    final goals = <NutritionGoal>[];
    if (map['nutritionGoals'] is List) {
      for (final item in map['nutritionGoals'] as List) {
        if (item is Map) {
          try {
            goals.add(NutritionGoal.fromJson(Map<String, dynamic>.from(item)));
          } catch (_) {
            // Skip malformed goal entry.
          }
        }
      }
    }

    final consents = <DataCategory, bool>{};
    if (map['consents'] is Map) {
      final rawConsents = map['consents'] as Map;
      for (final category in DataCategory.values) {
        final rawVal = rawConsents[category.name];
        if (rawVal is bool) {
          consents[category] = rawVal;
        }
      }
    }

    double? weeklyGoalKm;
    double? monthlyGoalKm;
    if (map['volumeGoals'] is Map) {
      final rawVol = map['volumeGoals'] as Map;
      final w = rawVol['weeklyGoalKm'];
      final m = rawVol['monthlyGoalKm'];
      if (w is num && w > 0) weeklyGoalKm = w.toDouble();
      if (m is num && m > 0) monthlyGoalKm = m.toDouble();
    }

    return BackupPreview(
      exportDate: exportDate,
      profile: profile,
      sessions: List<TrainingSession>.unmodifiable(sessions),
      meals: List<FoodEntry>.unmodifiable(meals),
      goals: List<NutritionGoal>.unmodifiable(goals),
      consents: Map<DataCategory, bool>.unmodifiable(consents),
      weeklyGoalKm: weeklyGoalKm,
      monthlyGoalKm: monthlyGoalKm,
    );
  }

  Future<BackupRestoreResult> applyRestore(
    BackupPreview preview, {
    TrainingService? trainingService,
    UserProfileService? profileService,
    NutritionService? nutritionService,
    VolumeGoalService? volumeGoalService,
    Future<void> Function(DataCategory category, bool granted)? onSetConsent,
  }) async {
    final resolvedTraining = trainingService ?? TrainingService();
    final existingSessions = await resolvedTraining.getAllTrainingSessions();
    final existingSessionIds = existingSessions.map((s) => s.id).toSet();

    final sessionsToImport = <TrainingSession>[];
    for (final session in preview.sessions) {
      if (existingSessionIds.add(session.id)) {
        sessionsToImport.add(session);
      }
    }
    final skippedDuplicateSessions =
        preview.sessions.length - sessionsToImport.length;

    if (sessionsToImport.isNotEmpty) {
      await resolvedTraining.saveTrainingSessionsBatchWithCoachSync(
        sessionsToImport,
        refreshCoach: true,
        reason: 'local_backup_restore',
      );
    }

    var importedEquipment = 0;
    var restoredProfileIdentity = false;
    final backupProfile = preview.profile;
    if (backupProfile != null) {
      final resolvedProfileService = profileService ?? UserProfileService();
      final current = await resolvedProfileService.getProfile();
      final existingEquipIds = current.equipment.map((e) => e.id).toSet();
      final newEquipment = backupProfile.equipment
          .where((item) => existingEquipIds.add(item.id))
          .toList();
      importedEquipment = newEquipment.length;

      final shouldRestoreName =
          (current.name.trim().isEmpty || current.name == 'Athlete') &&
          backupProfile.name.trim().isNotEmpty &&
          backupProfile.name != 'Athlete';
      final shouldRestoreBirthYear =
          current.birthYear == null && backupProfile.birthYear != null;
      final shouldRestoreGender =
          current.gender == AthleteGender.undisclosed &&
          backupProfile.gender != AthleteGender.undisclosed;

      restoredProfileIdentity =
          shouldRestoreName || shouldRestoreBirthYear || shouldRestoreGender;

      if (importedEquipment > 0 || restoredProfileIdentity) {
        final mergedProfile = current.copyWith(
          name: shouldRestoreName ? backupProfile.name : current.name,
          birthYear: shouldRestoreBirthYear
              ? backupProfile.birthYear
              : current.birthYear,
          gender: shouldRestoreGender ? backupProfile.gender : current.gender,
          equipment: <EquipmentItem>[...current.equipment, ...newEquipment],
        );
        await resolvedProfileService.saveProfile(mergedProfile);
      }
    }

    var importedMeals = 0;
    var importedGoals = 0;
    if (preview.meals.isNotEmpty || preview.goals.isNotEmpty) {
      final resolvedNutrition =
          nutritionService ?? await NutritionService.init();
      if (preview.meals.isNotEmpty) {
        final existingMeals = await resolvedNutrition.getMealEntries();
        final existingMealIds = existingMeals.map((m) => m.id).toSet();
        final mealsToImport = <FoodEntry>[];
        for (final meal in preview.meals) {
          if (existingMealIds.add(meal.id)) {
            mealsToImport.add(meal);
          }
        }
        if (mealsToImport.isNotEmpty) {
          await resolvedNutrition.saveMealEntriesBatch(mealsToImport);
          importedMeals = mealsToImport.length;
        }
      }
      if (preview.goals.isNotEmpty) {
        await resolvedNutrition.saveGoalsBatch(preview.goals);
        importedGoals = preview.goals.length;
      }
    }

    var updatedConsents = 0;
    if (preview.consents.isNotEmpty) {
      if (onSetConsent == null) {
        await PrivacyConsentService.instance.setConsentsBatch(preview.consents);
        updatedConsents = preview.consents.length;
      } else {
        await Future.wait(
          preview.consents.entries.map(
            (entry) => onSetConsent(entry.key, entry.value),
          ),
        );
        updatedConsents = preview.consents.length;
      }
    }

    var restoredVolumeGoals = false;
    if (preview.weeklyGoalKm != null || preview.monthlyGoalKm != null) {
      final resolvedVol = volumeGoalService ?? const VolumeGoalService();
      final existingVol = await resolvedVol.load();
      if (existingVol.weeklyGoalKm == null && preview.weeklyGoalKm != null) {
        await resolvedVol.saveWeeklyGoal(preview.weeklyGoalKm);
        restoredVolumeGoals = true;
      }
      if (existingVol.monthlyGoalKm == null && preview.monthlyGoalKm != null) {
        await resolvedVol.saveMonthlyGoal(preview.monthlyGoalKm);
        restoredVolumeGoals = true;
      }
    }

    return BackupRestoreResult(
      importedSessions: sessionsToImport.length,
      skippedDuplicateSessions: skippedDuplicateSessions,
      importedEquipment: importedEquipment,
      importedMeals: importedMeals,
      importedGoals: importedGoals,
      updatedConsents: updatedConsents,
      restoredProfileIdentity: restoredProfileIdentity,
      restoredVolumeGoals: restoredVolumeGoals,
    );
  }
}
