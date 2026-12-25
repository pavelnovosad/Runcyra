import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../../models/nutrition_models.dart';
import '../../models/training/training_plan_scan_models.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../nutrition/nutrition_service.dart';
import '../aws/aws_backup_service.dart';
import 'training_service.dart';
import '../security/secure_storage_service.dart';
import '../../utils/formatters.dart';
import 'live_interval_controller.dart';

List<String> _encodeWeeklyPlansIsolate(List<WeeklyPlan> plans) =>
    plans.map((p) => jsonEncode(p.toJson())).toList(growable: false);

String _encodeSingleWeeklyPlanIsolate(WeeklyPlan plan) =>
    jsonEncode(plan.toJson());

({List<WeeklyPlan> plans, Map<String, String> encodedById})
_decodeAndSortPlansIsolate(List<String> rawPlans) {
  final plans = <WeeklyPlan>[];
  final byId = <String, String>{};
  for (final raw in rawPlans) {
    final plan = TrainingPlanService._decodeWeeklyPlanSafe(raw);
    if (plan != null) {
      plans.add(plan);
      byId[plan.id] = raw;
    }
  }
  plans.sort((a, b) => b.weekStartDate.compareTo(a.weekStartDate));
  return (plans: plans, encodedById: byId);
}

CoachPlanBlueprint _buildCoachPlanIsolate(
  ({
    CoachAthleteProfile profile,
    List<TrainingSession> recentSessions,
    List<WeeklyPlan> weeklyPlans,
    CoachConnectedSnapshot snapshot,
    DateTime weekStart,
  })
  args,
) {
  return TrainingPlanService().buildCoachPlan(
    profile: args.profile,
    recentSessions: args.recentSessions,
    weeklyPlans: args.weeklyPlans,
    snapshot: args.snapshot,
    weekStart: args.weekStart,
  );
}

dynamic _decodeRawPlanJson(String encoded) => encoded.startsWith('{')
    ? jsonDecode(encoded)
    : jsonDecode(Uri.decodeFull(encoded));

class TrainingPlanService {
  static const String _weeklyPlansKey = 'weekly_plans';
  static const String _coachProfileKey = 'coach_profile_v2';
  static const String _coachDataChangedAtKey = 'coach_data_changed_at_v1';
  static const String _coachReplanReasonKey = 'coach_replan_reason_v1';
  static const String _coachCheckInsKey = 'coach_daily_checkins_v1';

  static List<String>? _cachedRawPlans;
  static List<WeeklyPlan>? _cachedDecodedPlans;
  static Map<String, String>? _cachedEncodedById;
  static String? _cachedRawCoachProfile;
  static CoachAthleteProfile? _cachedCoachProfile;
  static String? _cachedRawCoachCheckIns;
  static Map<String, dynamic>? _cachedCoachCheckInsMap;
  static int _cacheEpoch = 0;

  static int get cacheEpoch => _cacheEpoch;

  static String? _lastCoachPlanMemoKey;
  static CoachPlanBlueprint? _lastCoachPlanMemoResult;

  static void clearCache() {
    _cacheEpoch++;
    _inFlightAutoRefresh = null;
    _lastCoachPlanMemoKey = null;
    _lastCoachPlanMemoResult = null;
    _cachedRawPlans = null;
    _cachedDecodedPlans = null;
    _cachedEncodedById = null;
    _cachedRawCoachProfile = null;
    _cachedCoachProfile = null;
    _cachedRawCoachCheckIns = null;
    _cachedCoachCheckInsMap = null;
  }

  static bool _stringListsEqual(List<String>? a, List<String> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static WeeklyPlan? _decodeWeeklyPlanSafe(String encoded) {
    try {
      final decoded = _decodeRawPlanJson(encoded);
      if (decoded is Map<String, dynamic>) {
        return WeeklyPlan.fromJson(decoded);
      }
      if (decoded is Map) {
        return WeeklyPlan.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static List<WeeklyPlan> _decodeAndSortPlans(List<String> rawPlans) {
    if (_cachedDecodedPlans != null &&
        _stringListsEqual(_cachedRawPlans, rawPlans)) {
      return _cachedDecodedPlans!;
    }
    final prevByRaw = <String, WeeklyPlan>{};
    if (_cachedRawPlans != null && _cachedDecodedPlans != null) {
      final prevRaw = _cachedRawPlans!;
      final prevDecoded = _cachedDecodedPlans!;
      if (prevRaw.length == prevDecoded.length) {
        for (var i = 0; i < prevRaw.length; i++) {
          prevByRaw[prevRaw[i]] = prevDecoded[i];
        }
      }
    }
    final plans = <WeeklyPlan>[];
    final byId = <String, String>{};
    for (final raw in rawPlans) {
      final reused = prevByRaw[raw];
      final plan = reused ?? _decodeWeeklyPlanSafe(raw);
      if (plan != null) {
        plans.add(plan);
        byId[plan.id] = raw;
      }
    }
    plans.sort((a, b) => b.weekStartDate.compareTo(a.weekStartDate));
    _cachedRawPlans = List<String>.of(rawPlans, growable: false);
    _cachedDecodedPlans = List<WeeklyPlan>.unmodifiable(plans);
    _cachedEncodedById = byId;
    return _cachedDecodedPlans!;
  }

  static Future<List<WeeklyPlan>> _decodeAndSortPlansAsync(
    List<String> rawPlans,
  ) async {
    if (_cachedDecodedPlans != null &&
        _stringListsEqual(_cachedRawPlans, rawPlans)) {
      return _cachedDecodedPlans!;
    }
    var totalChars = 0;
    for (final s in rawPlans) {
      totalChars += s.length;
    }
    if (rawPlans.length < 6 && totalChars < 16384) {
      return _decodeAndSortPlans(rawPlans);
    }
    final epoch = _cacheEpoch;
    final decoded = await compute(_decodeAndSortPlansIsolate, rawPlans);
    if (epoch == _cacheEpoch) {
      _cachedRawPlans = List<String>.of(rawPlans, growable: false);
      _cachedDecodedPlans = List<WeeklyPlan>.unmodifiable(decoded.plans);
      _cachedEncodedById = decoded.encodedById;
    }
    return decoded.plans;
  }

  Future<String?> _readValue(String key) async {
    await SecureStorageService.instance.init();
    return SecureStorageService.instance.getString(key);
  }

  Future<List<String>?> _readValueList(String key) async {
    await SecureStorageService.instance.init();
    return SecureStorageService.instance.getStringList(key);
  }

  Future<void> _writeValue(
    String key,
    dynamic value, {
    bool scheduleBackup = true,
    int? expectedEpoch,
  }) async {
    await SecureStorageService.instance.init();
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
    await SecureStorageService.instance.put(key, value);
    if (expectedEpoch != null && expectedEpoch != _cacheEpoch) return;
    if (scheduleBackup) {
      AwsBackupService.instance.scheduleSync();
    }
  }

  /// Save a weekly plan
  Future<void> saveWeeklyPlan(WeeklyPlan plan, {int? expectedEpoch}) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    final plansJson = List<String>.from(
      await _readValueList(_weeklyPlansKey) ?? const [],
    );
    if (epoch != _cacheEpoch) return;

    final cachedDecoded = await _decodeAndSortPlansAsync(plansJson);
    if (epoch != _cacheEpoch) return;
    final prevEncoded = _cachedEncodedById?[plan.id];
    final existingIndex = prevEncoded != null
        ? plansJson.indexOf(prevEncoded)
        : plansJson.indexWhere((jsonStr) {
            final decoded = _decodeRawPlanJson(jsonStr);
            return decoded is Map && decoded['id'] == plan.id;
          });

    final planJson = plan.workouts.length >= 4
        ? await compute(_encodeSingleWeeklyPlanIsolate, plan)
        : _encodeSingleWeeklyPlanIsolate(plan);
    if (epoch != _cacheEpoch) return;
    if (existingIndex >= 0) {
      plansJson[existingIndex] = planJson;
    } else {
      plansJson.add(planJson);
    }

    await _writeValue(_weeklyPlansKey, plansJson, expectedEpoch: epoch);
    if (epoch == _cacheEpoch) {
      final updatedPlans = [
        for (final p in cachedDecoded)
          if (p.id != plan.id) p,
        plan,
      ]..sort((a, b) => b.weekStartDate.compareTo(a.weekStartDate));
      _cachedRawPlans = List<String>.of(plansJson, growable: false);
      _cachedDecodedPlans = List<WeeklyPlan>.unmodifiable(updatedPlans);
      _cachedEncodedById = {...?_cachedEncodedById, plan.id: planJson};
    }
  }

  /// Saves multiple weekly plans in a single read-decode-encode-write cycle,
  /// avoiding O(W^2) Hive rewrites and repeated backup sync triggers.
  Future<void> saveWeeklyPlansBatch(List<WeeklyPlan> plans) async {
    if (plans.isEmpty) return;

    final epoch = _cacheEpoch;
    final plansJson = List<String>.from(
      await _readValueList(_weeklyPlansKey) ?? const [],
    );
    if (epoch != _cacheEpoch) return;
    final cachedDecoded = await _decodeAndSortPlansAsync(plansJson);
    if (epoch != _cacheEpoch) return;
    final idToIndex = <String, int>{};
    final knownById = _cachedEncodedById ?? const <String, String>{};
    if (knownById.length == plansJson.length) {
      for (final entry in knownById.entries) {
        final idx = plansJson.indexOf(entry.value);
        if (idx >= 0) idToIndex[entry.key] = idx;
      }
    }
    if (idToIndex.length != plansJson.length) {
      idToIndex.clear();
      for (var i = 0; i < plansJson.length; i++) {
        final decoded = _decodeRawPlanJson(plansJson[i]);
        final id = decoded is Map ? decoded['id']?.toString() : null;
        if (id != null) {
          idToIndex[id] = i;
        }
      }
    }

    final nextEncodedById = Map<String, String>.from(knownById);
    final updatedById = <String, WeeklyPlan>{
      for (final p in cachedDecoded) p.id: p,
    };

    final snapshot = List<WeeklyPlan>.from(plans, growable: false);
    final encodedList = snapshot.length >= 3
        ? await compute(_encodeWeeklyPlansIsolate, snapshot)
        : _encodeWeeklyPlansIsolate(snapshot);
    if (epoch != _cacheEpoch) return;

    for (var i = 0; i < plans.length; i++) {
      final plan = plans[i];
      final encoded = encodedList[i];
      final existingIndex = idToIndex[plan.id];
      if (existingIndex != null) {
        plansJson[existingIndex] = encoded;
      } else {
        idToIndex[plan.id] = plansJson.length;
        plansJson.add(encoded);
      }
      nextEncodedById[plan.id] = encoded;
      updatedById[plan.id] = plan;
    }

    await _writeValue(_weeklyPlansKey, plansJson, expectedEpoch: epoch);
    if (epoch == _cacheEpoch) {
      final sorted = updatedById.values.toList()
        ..sort((a, b) => b.weekStartDate.compareTo(a.weekStartDate));
      _cachedRawPlans = List<String>.of(plansJson, growable: false);
      _cachedDecodedPlans = List<WeeklyPlan>.unmodifiable(sorted);
      _cachedEncodedById = nextEncodedById;
    }
  }

  /// Persists a scanned custom training plan by converting it into [WeeklyPlan] entities.
  Future<void> saveScannedPlan(ScannedTrainingPlan scannedPlan) async {
    final epoch = _cacheEpoch;
    final weeklyPlans = scannedPlan.toWeeklyPlans();
    await saveWeeklyPlansBatch(weeklyPlans);
    if (_cacheEpoch != epoch) return;
    await markCoachDataChanged(
      'Uložen naskenovaný plán: ${scannedPlan.title}',
      expectedEpoch: epoch,
    );
  }

  /// Get all weekly plans
  Future<List<WeeklyPlan>> getAllWeeklyPlans() async {
    final plansJson = await _readValueList(_weeklyPlansKey) ?? const [];
    return List<WeeklyPlan>.from(await _decodeAndSortPlansAsync(plansJson));
  }

  /// Get weekly plan for a specific date
  Future<WeeklyPlan?> getWeekPlan(DateTime date) async {
    final plans = await getAllWeeklyPlans();
    final startOfWeek = date.subtract(Duration(days: date.weekday - 1));

    for (final plan in plans) {
      final planWeekStart = DateTime(
        plan.weekStartDate.year,
        plan.weekStartDate.month,
        plan.weekStartDate.day,
      );
      final targetWeekStart = DateTime(
        startOfWeek.year,
        startOfWeek.month,
        startOfWeek.day,
      );

      if (planWeekStart == targetWeekStart) {
        return plan;
      }
    }
    return null;
  }

  /// Delete a weekly plan
  Future<void> deleteWeeklyPlan(String planId) async {
    final epoch = _cacheEpoch;
    final plansJson = await _readValueList(_weeklyPlansKey) ?? const [];
    final cachedDecoded = _decodeAndSortPlans(plansJson);
    final targetEncoded = _cachedEncodedById?[planId];

    final filteredPlans = targetEncoded != null
        ? plansJson.where((jsonStr) => jsonStr != targetEncoded).toList()
        : plansJson.where((jsonStr) {
            final decoded = _decodeRawPlanJson(jsonStr);
            return decoded is! Map || decoded['id'] != planId;
          }).toList();

    await _writeValue(_weeklyPlansKey, filteredPlans, expectedEpoch: epoch);
    if (epoch == _cacheEpoch) {
      final remaining = cachedDecoded
          .where((p) => p.id != planId)
          .toList(growable: false);
      _cachedRawPlans = List<String>.of(filteredPlans, growable: false);
      _cachedDecodedPlans = List<WeeklyPlan>.unmodifiable(remaining);
      _cachedEncodedById = Map<String, String>.from(_cachedEncodedById ?? {})
        ..remove(planId);
    }
  }

  /// Mark a workout as completed
  Future<void> markWorkoutCompleted({
    required String planId,
    required String workoutId,
    required String actualSessionId,
  }) async {
    final epoch = _cacheEpoch;
    final plans = await getAllWeeklyPlans();
    if (_cacheEpoch != epoch) return;
    final planIndex = plans.indexWhere((p) => p.id == planId);

    if (planIndex < 0) return;

    final plan = plans[planIndex];
    final workoutIndex = plan.workouts.indexWhere((w) => w.id == workoutId);

    if (workoutIndex < 0) return;

    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    updatedWorkouts[workoutIndex] = updatedWorkouts[workoutIndex].copyWith(
      isCompleted: true,
      actualSessionId: actualSessionId,
    );

    final updatedPlan = plan.copyWith(workouts: updatedWorkouts);
    await saveWeeklyPlan(updatedPlan);
  }

  /// Matches a stored [candidateId] against [targetId], accepting both exact
  /// equality and `coach_<epoch>_<targetId>` IDs written by `exportCoachWeek`.
  static bool matchesWorkoutId(String candidateId, String targetId) {
    return candidateId == targetId ||
        (candidateId.startsWith('coach_') &&
            candidateId.endsWith('_$targetId'));
  }

  /// Finds the weekly plan and workout matching [workoutId] (exact or
  /// `coach_<epoch>_`-prefixed). When [preferredWeekStart] is supplied, plans
  /// matching that week's Monday start date are checked first so rolling
  /// horizons never bind to the wrong week.
  Future<({WeeklyPlan plan, PlannedWorkout workout})?> findPlanForWorkoutId(
    String workoutId, {
    DateTime? preferredWeekStart,
  }) async {
    final plans = await getAllWeeklyPlans();
    if (preferredWeekStart != null) {
      final normalized = DateTime(
        preferredWeekStart.year,
        preferredWeekStart.month,
        preferredWeekStart.day,
      );
      final monday = normalized.subtract(
        Duration(days: normalized.weekday - DateTime.monday),
      );
      for (final plan in plans) {
        final pm = DateTime(
          plan.weekStartDate.year,
          plan.weekStartDate.month,
          plan.weekStartDate.day,
        );
        if (pm == monday) {
          for (final workout in plan.workouts) {
            if (matchesWorkoutId(workout.id, workoutId)) {
              return (plan: plan, workout: workout);
            }
          }
        }
      }
    }
    for (final plan in plans) {
      for (final workout in plan.workouts) {
        if (matchesWorkoutId(workout.id, workoutId)) {
          return (plan: plan, workout: workout);
        }
      }
    }
    return null;
  }

  /// Finds the weekly plan containing [workoutId] (exact or `coach_`-prefixed)
  /// and links [actualSessionId], marking the planned workout completed.
  /// Returns `true` if a plan matched.
  Future<bool> markWorkoutCompletedById({
    required String workoutId,
    required String actualSessionId,
    DateTime? preferredWeekStart,
  }) async {
    final epoch = _cacheEpoch;
    final match = await findPlanForWorkoutId(
      workoutId,
      preferredWeekStart: preferredWeekStart,
    );
    if (match == null || _cacheEpoch != epoch) return false;
    final workoutIndex = match.plan.workouts.indexWhere(
      (w) => w.id == match.workout.id,
    );
    if (workoutIndex < 0) return false;
    final updatedWorkouts = List<PlannedWorkout>.from(match.plan.workouts);
    updatedWorkouts[workoutIndex] = updatedWorkouts[workoutIndex].copyWith(
      isCompleted: true,
      actualSessionId: actualSessionId,
    );
    await saveWeeklyPlan(
      match.plan.copyWith(workouts: updatedWorkouts),
      expectedEpoch: epoch,
    );
    return true;
  }

  /// Moves a planned workout to [targetDay] inside [planId].
  Future<bool> moveWorkoutToDay({
    required String planId,
    required String workoutId,
    required WeekDay targetDay,
  }) async {
    final epoch = _cacheEpoch;
    final plan = await getWeeklyPlanById(planId);
    if (plan == null || _cacheEpoch != epoch) return false;
    final workoutIndex = plan.workouts.indexWhere((w) => w.id == workoutId);
    if (workoutIndex < 0) return false;
    final existing = plan.workouts[workoutIndex];
    if (existing.isCompleted) return false;
    if (existing.day == targetDay) return true;

    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    updatedWorkouts[workoutIndex] = existing.copyWith(day: targetDay);
    await saveWeeklyPlan(
      plan.copyWith(workouts: updatedWorkouts),
      expectedEpoch: epoch,
    );
    if (_cacheEpoch != epoch) return false;
    await markCoachDataChanged('Workout rescheduled', expectedEpoch: epoch);
    return true;
  }

  /// Swaps the scheduled [WeekDay] of two planned workouts in [planId].
  Future<bool> swapWorkoutDays({
    required String planId,
    required String firstWorkoutId,
    required String secondWorkoutId,
  }) async {
    final epoch = _cacheEpoch;
    final plan = await getWeeklyPlanById(planId);
    if (plan == null || _cacheEpoch != epoch) return false;
    final firstIndex = plan.workouts.indexWhere((w) => w.id == firstWorkoutId);
    final secondIndex = plan.workouts.indexWhere(
      (w) => w.id == secondWorkoutId,
    );
    if (firstIndex < 0 || secondIndex < 0) return false;
    final first = plan.workouts[firstIndex];
    final second = plan.workouts[secondIndex];
    if (first.isCompleted || second.isCompleted) return false;
    if (firstIndex == secondIndex) return true;

    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    updatedWorkouts[firstIndex] = first.copyWith(day: second.day);
    updatedWorkouts[secondIndex] = second.copyWith(day: first.day);
    await saveWeeklyPlan(
      plan.copyWith(workouts: updatedWorkouts),
      expectedEpoch: epoch,
    );
    if (_cacheEpoch != epoch) return false;
    await markCoachDataChanged('Workouts swapped', expectedEpoch: epoch);
    return true;
  }

  /// Marks a planned workout as skipped (converts it to a rest slot while
  /// preserving its original title in the description for auditability).
  Future<bool> skipWorkout({
    required String planId,
    required String workoutId,
    String? reason,
  }) async {
    final epoch = _cacheEpoch;
    final plan = await getWeeklyPlanById(planId);
    if (plan == null || _cacheEpoch != epoch) return false;
    final workoutIndex = plan.workouts.indexWhere((w) => w.id == workoutId);
    if (workoutIndex < 0) return false;

    final existing = plan.workouts[workoutIndex];
    if (existing.isCompleted) return false;
    final note = (reason != null && reason.trim().isNotEmpty)
        ? 'Skipped (${existing.title}): ${reason.trim()}'
        : 'Skipped (${existing.title})';
    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    updatedWorkouts[workoutIndex] = existing.copyWith(
      type: TrainingType.rest,
      isCompleted: false,
      description: note,
    );
    await saveWeeklyPlan(
      plan.copyWith(workouts: updatedWorkouts),
      expectedEpoch: epoch,
    );
    if (_cacheEpoch != epoch) return false;
    await markCoachDataChanged('Workout skipped', expectedEpoch: epoch);
    return true;
  }

  Future<void> saveWorkoutReview({
    required String planId,
    required String workoutId,
    required WorkoutReview review,
    bool markCompleted = true,
  }) async {
    final epoch = _cacheEpoch;
    final plans = await getAllWeeklyPlans();
    if (_cacheEpoch != epoch) return;
    final planIndex = plans.indexWhere((p) => p.id == planId);
    if (planIndex < 0) return;

    final plan = plans[planIndex];
    final workoutIndex = plan.workouts.indexWhere((w) => w.id == workoutId);
    if (workoutIndex < 0) return;

    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    final existing = updatedWorkouts[workoutIndex];
    updatedWorkouts[workoutIndex] = existing.copyWith(
      isCompleted: markCompleted ? true : existing.isCompleted,
      review: review,
    );

    final updatedPlan = plan.copyWith(workouts: updatedWorkouts);
    await saveWeeklyPlan(updatedPlan, expectedEpoch: epoch);
    if (_cacheEpoch != epoch) return;
    await markCoachDataChanged('Workout review saved', expectedEpoch: epoch);
  }

  /// Get weekly plan by ID
  Future<WeeklyPlan?> getWeeklyPlanById(String planId) async {
    final plans = await getAllWeeklyPlans();
    try {
      return plans.firstWhere((p) => p.id == planId);
    } catch (_) {
      return null;
    }
  }

  Future<CoachAthleteProfile> getCoachProfile() async {
    final epoch = _cacheEpoch;
    final raw = await _readValue(_coachProfileKey);
    if (raw == null) return _defaultCoachProfile();
    if (_cachedCoachProfile != null && _cachedRawCoachProfile == raw) {
      return _cachedCoachProfile!;
    }

    try {
      final parsed = CoachAthleteProfile.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (epoch == _cacheEpoch) {
        _cachedRawCoachProfile = raw;
        _cachedCoachProfile = parsed;
      }
      return parsed;
    } catch (_) {
      return _defaultCoachProfile();
    }
  }

  Future<void> saveCoachProfile(CoachAthleteProfile profile) async {
    final epoch = _cacheEpoch;
    final encoded = jsonEncode(profile.toJson());
    await _writeValue(_coachProfileKey, encoded, expectedEpoch: epoch);
    if (epoch == _cacheEpoch) {
      _cachedRawCoachProfile = encoded;
      _cachedCoachProfile = profile;
    }
  }

  Future<void> markCoachDataChanged(
    String reason, {
    bool scheduleBackup = true,
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    await Future.wait([
      _writeValue(
        _coachDataChangedAtKey,
        DateTime.now().toIso8601String(),
        scheduleBackup: false,
        expectedEpoch: epoch,
      ),
      _writeValue(
        _coachReplanReasonKey,
        reason,
        scheduleBackup: false,
        expectedEpoch: epoch,
      ),
    ]);
    if (scheduleBackup && epoch == _cacheEpoch) {
      AwsBackupService.instance.scheduleSync();
    }
  }

  Future<CoachDailyCheckIn?> getCoachCheckIn(DateTime date) async {
    final epoch = _cacheEpoch;
    final raw = await _readValue(_coachCheckInsKey);
    if (raw == null) return null;

    try {
      final Map<String, dynamic> decoded;
      if (_cachedCoachCheckInsMap != null && _cachedRawCoachCheckIns == raw) {
        decoded = _cachedCoachCheckInsMap!;
      } else {
        decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (epoch == _cacheEpoch) {
          _cachedRawCoachCheckIns = raw;
          _cachedCoachCheckInsMap = decoded;
        }
      }
      final record = decoded[_ymd(date)];
      if (record is! Map<String, dynamic>) return null;
      return CoachDailyCheckIn.fromJson(record);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCoachCheckIn(CoachDailyCheckIn checkIn) async {
    final epoch = _cacheEpoch;
    Map<String, dynamic> decoded = <String, dynamic>{};
    final raw = await _readValue(_coachCheckInsKey);
    if (raw != null) {
      try {
        decoded =
            (_cachedCoachCheckInsMap != null && _cachedRawCoachCheckIns == raw)
            ? Map<String, dynamic>.from(_cachedCoachCheckInsMap!)
            : jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        decoded = <String, dynamic>{};
      }
    }
    decoded[_ymd(checkIn.date)] = checkIn.toJson();
    final encoded = jsonEncode(decoded);
    await _writeValue(_coachCheckInsKey, encoded, expectedEpoch: epoch);
    if (epoch == _cacheEpoch) {
      _cachedRawCoachCheckIns = encoded;
      _cachedCoachCheckInsMap = decoded;
    }
  }

  Future<CoachConnectedSnapshot> buildConnectedSnapshot(
    List<TrainingSession> recentSessions,
  ) async {
    final results = await Future.wait<dynamic>([
      UserProfileService().getProfile(),
      _buildNutritionSnapshot(),
      _readValue(_coachDataChangedAtKey),
      _readValue(_coachReplanReasonKey),
    ]);
    final userProfile = results[0] as UserProfile;
    final nutritionSnapshot = results[1] as _NutritionCoachSnapshot;
    final changedAtRaw = results[2] as String?;
    final reason = results[3] as String?;
    return _buildConnectedSnapshot(
      recentSessions,
      userProfile,
      nutritionSnapshot,
      lastDataChangeAt: changedAtRaw != null
          ? DateTime.tryParse(changedAtRaw)
          : null,
      lastReplanReason: reason,
    );
  }

  CoachAthleteProfile _defaultCoachProfile() {
    return const CoachAthleteProfile(
      athleteName: 'Athlete',
      discipline: CoachDiscipline.hybrid,
      level: CoachLevel.developing,
      goal: CoachGoal.halfMarathon,
      intensityModel: CoachIntensityModel.pyramidal,
      focusAreas: [
        CoachFocusArea.aerobicBase,
        CoachFocusArea.threshold,
        CoachFocusArea.strength,
      ],
      runningDaysPerWeek: 4,
      cyclingDaysPerWeek: 2,
      strengthDaysPerWeek: 2,
      currentWeeklyRunKm: 38,
      currentWeeklyRideHours: 3,
      longestRunKm: 16,
      longestRideHours: 2.5,
      workoutDayOne: WeekDay.tuesday,
      workoutDayTwo: WeekDay.thursday,
      longSessionDay: WeekDay.saturday,
      restDay: WeekDay.monday,
      injurySensitive: false,
      weeklyAvailability: [
        CoachDayAvailability(day: WeekDay.monday, parts: []),
        CoachDayAvailability(
          day: WeekDay.tuesday,
          parts: [CoachDayPart.afternoon],
        ),
        CoachDayAvailability(
          day: WeekDay.wednesday,
          parts: [CoachDayPart.afternoon],
        ),
        CoachDayAvailability(
          day: WeekDay.thursday,
          parts: [CoachDayPart.afternoon],
        ),
        CoachDayAvailability(
          day: WeekDay.friday,
          parts: [CoachDayPart.afternoon],
        ),
        CoachDayAvailability(
          day: WeekDay.saturday,
          parts: [CoachDayPart.morning],
        ),
        CoachDayAvailability(
          day: WeekDay.sunday,
          parts: [CoachDayPart.morning],
        ),
      ],
    );
  }

  List<CoachTargetEvent> _sortedTargetEvents(CoachAthleteProfile profile) {
    final events = [...profile.targetEvents];
    events.sort((a, b) {
      if (a.isPriority != b.isPriority) return a.isPriority ? -1 : 1;
      if (a.tier != b.tier) return a.tier.index.compareTo(b.tier.index);
      return a.date.compareTo(b.date);
    });
    return events;
  }

  bool _isMajorRace(CoachTargetEvent event) => event.tier == CoachEventTier.a;
  bool _isMinorRace(CoachTargetEvent event) => event.tier == CoachEventTier.c;

  CoachTargetEvent? _activeTargetEvent(
    CoachAthleteProfile profile,
    DateTime anchorDate,
  ) {
    final normalizedAnchor = DateTime(
      anchorDate.year,
      anchorDate.month,
      anchorDate.day,
    );
    final events = _sortedTargetEvents(profile);
    for (final event in events) {
      final normalizedEvent = DateTime(
        event.date.year,
        event.date.month,
        event.date.day,
      );
      if (!normalizedEvent.isBefore(normalizedAnchor)) {
        return event;
      }
    }
    if (events.isNotEmpty) return events.first;
    if (profile.targetDate != null) {
      return CoachTargetEvent(
        name: profile.targetEventName ?? profile.goal.displayName,
        date: profile.targetDate!,
      );
    }
    return null;
  }

  CoachConnectedSnapshot _buildConnectedSnapshot(
    List<TrainingSession> recentSessions,
    UserProfile userProfile,
    _NutritionCoachSnapshot nutritionSnapshot, {
    DateTime? lastDataChangeAt,
    String? lastReplanReason,
  }) {
    final now = DateTime.now();
    final last7 = recentSessions
        .where(
          (session) =>
              session.dateTime.isAfter(now.subtract(const Duration(days: 7))),
        )
        .toList();
    final last28 = recentSessions
        .where(
          (session) =>
              session.dateTime.isAfter(now.subtract(const Duration(days: 28))),
        )
        .toList();
    final runningSessions = recentSessions
        .where((session) => session.activityType.isRunningLike)
        .toList();
    final cyclingSessions = recentSessions
        .where((session) => session.activityType.isCyclingLike)
        .toList();

    final recentRunKm = last28
        .where((session) => session.activityType.isRunningLike)
        .fold<double>(0, (sum, session) => sum + session.distance);
    final recentRideHours = last28
        .where((session) => session.activityType.isCyclingLike)
        .fold<double>(
          0,
          (sum, session) => sum + session.duration.inMinutes / 60,
        );

    final acuteLoad = _calculateLoadScore(last7, userProfile.zoneConfig);
    final chronicLoadRaw = _calculateLoadScore(last28, userProfile.zoneConfig);
    final chronicLoad = (chronicLoadRaw / 4).round();
    final fatigueScore =
        (acuteLoad > chronicLoad && chronicLoad > 0
                ? ((acuteLoad / chronicLoad) * 45)
                : (acuteLoad * 0.6))
            .clamp(15, 95)
            .round();
    final consistencyDays = recentSessions
        .map(
          (session) => DateTime(
            session.dateTime.year,
            session.dateTime.month,
            session.dateTime.day,
          ),
        )
        .toSet()
        .length;
    final readinessBase =
        78 - (fatigueScore * 0.45) + (consistencyDays.clamp(0, 10) * 2.4);
    final readinessScore = readinessBase.clamp(20, 96).round();

    final thresholdPaceSeconds = _estimateThresholdPaceSeconds(
      runningSessions,
      userProfile.zoneConfig,
    );
    final runningCriticalPower = _estimateRunningCriticalPower(runningSessions);
    final cyclingFtp = _estimateCyclingFtp(cyclingSessions);
    final hasPowerData = recentSessions.any(
      (session) =>
          (session.avgPower ?? 0) > 0 ||
          (session.powerBySecond?.isNotEmpty ?? false),
    );
    final hasHeartRateData = recentSessions.any(
      (session) =>
          (session.averageHeartRate ?? 0) > 0 ||
          (session.heartRateBySecond?.isNotEmpty ?? false),
    );
    final hasSyncedData = recentSessions.any(
      (session) => session.id.startsWith('strava_'),
    );
    final detectedDiscipline = _detectDiscipline(recentRunKm, recentRideHours);
    final primarySource = hasSyncedData
        ? 'Strava sync + local history'
        : (recentSessions.isNotEmpty
              ? 'Local training history'
              : 'Profile defaults');
    final racePrediction = _buildRacePrediction(
      recentSessions: recentSessions,
      disciplineRecords: userProfile.disciplineRecords,
      thresholdPaceSeconds: thresholdPaceSeconds,
    );
    final easyHrRange = _hrRangeLabelForZone(userProfile.zoneConfig.hrZones, 2);
    final thresholdHrRange = _hrRangeLabelForZone(
      userProfile.zoneConfig.hrZones,
      4,
    );
    final easyPaceRange = _preferredPaceRangeForZone(
      userProfile.zoneConfig.paceZones,
      2,
      favorFastSide: true,
    );
    final thresholdPaceRange = _preferredPaceRangeForZone(
      userProfile.zoneConfig.paceZones,
      4,
    );
    final runningEasyPowerRange = _powerRangeLabelForZone(
      userProfile.zoneConfig.runningPowerZones,
      2,
    );
    final runningThresholdPowerRange = _powerRangeLabelForZone(
      userProfile.zoneConfig.runningPowerZones,
      4,
    );
    final cyclingEndurancePowerRange = _powerRangeLabelForZone(
      userProfile.zoneConfig.cyclingPowerZones,
      2,
    );
    final cyclingThresholdPowerRange = _powerRangeLabelForZone(
      userProfile.zoneConfig.cyclingPowerZones,
      4,
    );

    return CoachConnectedSnapshot(
      athleteName: userProfile.name,
      recentSessions: recentSessions.length,
      consistencyDays: consistencyDays,
      readinessScore: readinessScore,
      fatigueScore: fatigueScore,
      acuteLoad: acuteLoad,
      chronicLoad: chronicLoad,
      maxHeartRate: userProfile.zoneConfig.maxHeartRate,
      recentRunKm: double.parse(recentRunKm.toStringAsFixed(1)),
      recentRideHours: double.parse(recentRideHours.toStringAsFixed(1)),
      thresholdPaceSeconds: thresholdPaceSeconds,
      runningCriticalPower: runningCriticalPower,
      cyclingFtp: cyclingFtp,
      easyHrRange: easyHrRange,
      thresholdHrRange: thresholdHrRange,
      easyPaceRange: easyPaceRange,
      thresholdPaceRange: thresholdPaceRange,
      runningEasyPowerRange: runningEasyPowerRange,
      runningThresholdPowerRange: runningThresholdPowerRange,
      cyclingEndurancePowerRange: cyclingEndurancePowerRange,
      cyclingThresholdPowerRange: cyclingThresholdPowerRange,
      hasPowerData: hasPowerData,
      hasHeartRateData: hasHeartRateData,
      hasSyncedData: hasSyncedData,
      primarySource: primarySource,
      detectedDiscipline: detectedDiscipline,
      nutritionScore: nutritionSnapshot.nutritionScore,
      hydrationScore: nutritionSnapshot.hydrationScore,
      proteinTargetHitPercent: nutritionSnapshot.proteinTargetHitPercent,
      carbTargetHitPercent: nutritionSnapshot.carbTargetHitPercent,
      hydrationTargetHitPercent: nutritionSnapshot.hydrationTargetHitPercent,
      predictedRace: racePrediction?.race,
      predictedRaceTime: racePrediction?.predictedTime,
      goalPace: racePrediction?.goalPace,
      lastDataChangeAt: lastDataChangeAt,
      lastReplanReason: lastReplanReason,
      summary:
          '$primarySource detected ${recentSessions.length} recent sessions, readiness $readinessScore/100 and fatigue $fatigueScore/100.',
      userContext: userProfile.context,
    );
  }

  CoachAthleteProfile _applyConnectedData(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
  ) {
    final focusAreas = _dedupeFocusAreas([
      ...profile.focusAreas,
      if (snapshot.fatigueScore >= 72) CoachFocusArea.recovery,
      if (snapshot.thresholdPaceSeconds != null) CoachFocusArea.threshold,
    ]);

    return profile.copyWith(
      athleteName: profile.athleteName == 'Athlete'
          ? snapshot.athleteName
          : profile.athleteName,
      discipline: profile.discipline,
      focusAreas: focusAreas,
      currentWeeklyRunKm: snapshot.recentRunKm > 0
          ? double.parse((snapshot.recentRunKm / 4).toStringAsFixed(1))
          : profile.currentWeeklyRunKm,
      currentWeeklyRideHours: snapshot.recentRideHours > 0
          ? double.parse((snapshot.recentRideHours / 4).toStringAsFixed(1))
          : profile.currentWeeklyRideHours,
    );
  }

  Future<_NutritionCoachSnapshot> _buildNutritionSnapshot() async {
    try {
      final now = DateTime.now();
      final nutritionService = await NutritionService.init();
      final results = await Future.wait<dynamic>([
        nutritionService.getGoals(),
        nutritionService.getMealEntries(date: now),
        nutritionService.getHydrationEntries(date: now),
        nutritionService.getProfile(),
      ]);
      final goals = results[0] as List<NutritionGoal>;
      final meals = results[1] as List<FoodEntry>;
      final hydration = results[2] as List<HydrationEntry>;
      final profile = results[3] as UserNutritionProfile?;

      final proteinGoal = _goalFor(goals, MacroMetric.protein);
      final carbGoal = _goalFor(goals, MacroMetric.carbs);
      final waterGoal =
          _goalFor(goals, MacroMetric.water) ??
          (profile != null ? math.max(2000, profile.weightKg * 35) : 2500);

      final proteinTotal = meals.fold<double>(
        0,
        (sum, entry) => sum + entry.protein,
      );
      final carbTotal = meals.fold<double>(
        0,
        (sum, entry) => sum + entry.carbs,
      );
      final hydrationTotal = hydration.fold<double>(
        0,
        (sum, entry) => sum + entry.amountMl,
      );

      final proteinHit = proteinGoal == null || proteinGoal <= 0
          ? 0.0
          : (proteinTotal / proteinGoal * 100).clamp(0, 150);
      final carbHit = carbGoal == null || carbGoal <= 0
          ? 0.0
          : (carbTotal / carbGoal * 100).clamp(0, 150);
      final hydrationHit = (hydrationTotal / waterGoal * 100).clamp(0, 150);

      return _NutritionCoachSnapshot(
        nutritionScore: ((proteinHit * 0.45) + (carbHit * 0.55))
            .clamp(0, 100)
            .round(),
        hydrationScore: hydrationHit.clamp(0, 100).round(),
        proteinTargetHitPercent: proteinHit.toDouble(),
        carbTargetHitPercent: carbHit.toDouble(),
        hydrationTargetHitPercent: hydrationHit.toDouble(),
      );
    } catch (_) {
      return const _NutritionCoachSnapshot(
        nutritionScore: 0,
        hydrationScore: 0,
        proteinTargetHitPercent: 0,
        carbTargetHitPercent: 0,
        hydrationTargetHitPercent: 0,
      );
    }
  }

  double? _goalFor(List<NutritionGoal> goals, MacroMetric metric) {
    for (final goal in goals) {
      if (goal.metric == metric) return goal.targetValue;
    }
    return null;
  }

  List<CoachFocusArea> _dedupeFocusAreas(List<CoachFocusArea> areas) {
    final set = <CoachFocusArea>{...areas};
    return set.toList();
  }

  CoachDiscipline _detectDiscipline(double runKm, double rideHours) {
    if (runKm > 0 && rideHours > 1.5) return CoachDiscipline.hybrid;
    if (rideHours > 2 && runKm < 12) return CoachDiscipline.cycling;
    return CoachDiscipline.running;
  }

  int _calculateLoadScore(
    List<TrainingSession> sessions,
    UserZoneConfig zoneConfig,
  ) {
    var total = 0.0;
    for (final session in sessions) {
      final durationHours = session.duration.inMinutes / 60;
      final intensityFactor = _intensityFactorForSession(
        session,
        zoneConfig,
      ).clamp(0.55, 1.5);
      total += durationHours * intensityFactor * intensityFactor * 100;
    }
    return total.round();
  }

  double _intensityFactorForSession(
    TrainingSession session,
    UserZoneConfig zoneConfig,
  ) {
    if (session.avgPower != null && session.activityType.isCyclingLike) {
      final ftp = _estimateSessionBasedFtp(session) ?? 250;
      return (session.avgPower! / ftp).clamp(0.55, 1.4);
    }
    final thresholdPace = _estimatePaceFromZones(zoneConfig.paceZones);
    final paceSec = session.averagePaceSecondsPerKm;
    if (paceSec != null &&
        thresholdPace != null &&
        session.activityType.isRunningLike) {
      return (thresholdPace / paceSec).clamp(0.55, 1.35);
    }
    if (session.averageHeartRate != null && zoneConfig.maxHeartRate > 0) {
      return (session.averageHeartRate! / zoneConfig.maxHeartRate).clamp(
        0.55,
        1.2,
      );
    }
    return (0.62 + session.paceZone * 0.08).clamp(0.55, 1.2);
  }

  double? _estimatePaceFromZones(List<PaceZone> paceZones) {
    if (paceZones.isEmpty) return null;
    final thresholdZone = paceZones.where((zone) => zone.zone == 4);
    if (thresholdZone.isNotEmpty) {
      final zone = thresholdZone.first;
      return (zone.minPace + zone.maxPace) / 2;
    }
    return null;
  }

  double? _estimateThresholdPaceSeconds(
    List<TrainingSession> runningSessions,
    UserZoneConfig zoneConfig,
  ) {
    final thresholdCandidates = runningSessions
        .where((session) => session.averagePaceSecondsPerKm != null)
        .where(
          (session) =>
              session.distance >= 4 ||
              session.duration.inMinutes >= 20 ||
              session.paceZone >= 3,
        )
        .toList();
    if (thresholdCandidates.isNotEmpty) {
      thresholdCandidates.sort(
        (a, b) => (a.averagePaceSecondsPerKm ?? 999).compareTo(
          b.averagePaceSecondsPerKm ?? 999,
        ),
      );
      final fastest = thresholdCandidates.first.averagePaceSecondsPerKm!;
      return double.parse((fastest * 1.06).toStringAsFixed(0));
    }
    final zoneEstimate = _estimatePaceFromZones(zoneConfig.paceZones);
    if (zoneEstimate != null) {
      return double.parse(zoneEstimate.toStringAsFixed(0));
    }
    return null;
  }

  int? _estimateRunningCriticalPower(List<TrainingSession> runningSessions) {
    final powerValues = runningSessions
        .map((session) => session.avgPower)
        .whereType<int>()
        .where((value) => value > 0)
        .toList();
    if (powerValues.isEmpty) return null;
    powerValues.sort();
    return powerValues[(powerValues.length * 0.7).floor()];
  }

  int? _estimateCyclingFtp(List<TrainingSession> cyclingSessions) {
    final powerValues = cyclingSessions
        .map((session) => _estimateSessionBasedFtp(session))
        .whereType<int>()
        .where((value) => value > 0)
        .toList();
    if (powerValues.isEmpty) return null;
    powerValues.sort();
    return powerValues[(powerValues.length * 0.7).floor()];
  }

  int? _estimateSessionBasedFtp(TrainingSession session) {
    final avgPower = session.avgPower;
    if (avgPower == null || avgPower <= 0) return null;
    final durationMinutes = session.duration.inMinutes;
    if (durationMinutes >= 35) return avgPower;
    if (durationMinutes >= 20) return (avgPower * 0.95).round();
    return (avgPower * 0.9).round();
  }

  /// Synthesizes a [CoachPlanBlueprint] off the main UI isolate and memoizes
  /// unchanged inputs within the current cache epoch.
  Future<CoachPlanBlueprint> buildCoachPlanAsync({
    required CoachAthleteProfile profile,
    required List<TrainingSession> recentSessions,
    List<WeeklyPlan> weeklyPlans = const [],
    required CoachConnectedSnapshot snapshot,
    required DateTime weekStart,
  }) async {
    final epoch = _cacheEpoch;
    final normalizedWeekStart = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day,
    );
    final memoKey = _coachPlanMemoKey(
      epoch: epoch,
      profile: profile,
      recentSessions: recentSessions,
      weeklyPlans: weeklyPlans,
      snapshot: snapshot,
      weekStart: normalizedWeekStart,
    );
    final cached = _lastCoachPlanMemoResult;
    if (_lastCoachPlanMemoKey == memoKey && cached != null) {
      return cached;
    }
    final result = await compute(_buildCoachPlanIsolate, (
      profile: profile,
      recentSessions: recentSessions,
      weeklyPlans: weeklyPlans,
      snapshot: snapshot,
      weekStart: normalizedWeekStart,
    ));
    if (_cacheEpoch == epoch) {
      _lastCoachPlanMemoKey = memoKey;
      _lastCoachPlanMemoResult = result;
    }
    return result;
  }

  String _coachPlanMemoKey({
    required int epoch,
    required CoachAthleteProfile profile,
    required List<TrainingSession> recentSessions,
    required List<WeeklyPlan> weeklyPlans,
    required CoachConnectedSnapshot snapshot,
    required DateTime weekStart,
  }) {
    final latestSession = recentSessions.isEmpty
        ? ''
        : '${recentSessions.first.id}:${recentSessions.first.distance.toStringAsFixed(2)}';
    final latestPlan = weeklyPlans.isEmpty ? '' : weeklyPlans.first.id;
    return '$epoch|${weekStart.toIso8601String()}|'
        '${profile.athleteName}:${profile.discipline.name}:${profile.level.name}:'
        '${profile.goal.name}:${profile.intensityModel.name}:'
        '${profile.runningDaysPerWeek}:${profile.cyclingDaysPerWeek}:${profile.strengthDaysPerWeek}:'
        '${profile.currentWeeklyRunKm.toStringAsFixed(1)}:${profile.longSessionDay.name}:'
        '${profile.restDay.name}:${profile.injurySensitive}:'
        '${profile.targetDate?.toIso8601String() ?? ''}:'
        '${recentSessions.length}:$latestSession|'
        '${weeklyPlans.length}:$latestPlan|'
        '${snapshot.readinessScore}:${snapshot.fatigueScore}:'
        '${snapshot.acuteLoad}:${snapshot.chronicLoad}:'
        '${snapshot.recentRunKm.toStringAsFixed(1)}:${snapshot.recentRideHours.toStringAsFixed(1)}:'
        '${snapshot.summary.hashCode}';
  }

  CoachPlanBlueprint buildCoachPlan({
    required CoachAthleteProfile profile,
    required List<TrainingSession> recentSessions,
    List<WeeklyPlan> weeklyPlans = const [],
    required CoachConnectedSnapshot snapshot,
    required DateTime weekStart,
  }) {
    final normalizedWeekStart = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day,
    );
    final effectiveProfile = _applyConnectedData(profile, snapshot);

    // Auto-Deload logic if readinessScore is extremely low (< 45)
    final bool isDeloadActive = snapshot.readinessScore < 45;
    final runKmBaseline =
        _inferRunningBaseline(effectiveProfile, recentSessions, snapshot) *
        (isDeloadActive ? 0.7 : 1.0);
    final rideHoursBaseline =
        _inferCyclingBaseline(effectiveProfile, recentSessions, snapshot) *
        (isDeloadActive ? 0.7 : 1.0);

    final CoachConnectedSnapshot effectiveSnapshot = isDeloadActive
        ? snapshot.copyWith(
            summary:
                'Auto-Deload aktivní! Nízké wellness skóre (${snapshot.readinessScore}/100) - tréninkové zatížení sníženo o 30 % k prevenci zranění.',
            lastReplanReason:
                'Nízký wellness index (${snapshot.readinessScore}/100). Plán byl odlehčen o 30 %.',
          )
        : snapshot;

    final learning = _buildAthleteLearning(
      recentSessions,
      effectiveSnapshot,
      weeklyPlans: weeklyPlans,
    );
    final phase = _determinePhase(effectiveProfile, normalizedWeekStart);
    final weeks = List<CoachWeek>.generate(3, (index) {
      final generatedWeekStart = normalizedWeekStart.add(
        Duration(days: index * 7),
      );
      final existingPlan = _weeklyPlanForStart(weeklyPlans, generatedWeekStart);
      return _buildWeek(
        profile: effectiveProfile,
        baselineRunKm: runKmBaseline,
        baselineRideHours: rideHoursBaseline,
        weekStart: generatedWeekStart,
        weekOffset: index,
        snapshot: effectiveSnapshot,
        learning: learning,
        reality: _buildWeekReality(existingPlan, generatedWeekStart),
      );
    });

    final insights = _buildInsights(
      effectiveProfile,
      effectiveSnapshot,
      weeks.first,
    );
    final headline = isDeloadActive
        ? 'Aktivní Auto-Deload: Plán byl regeneračně odlehčen na základě aktuální únavy.'
        : '${effectiveProfile.goal.displayName} coach, built around ${effectiveProfile.discipline.displayName.toLowerCase()}.';
    final subheadline = _buildSubheadline(
      effectiveProfile,
      snapshot,
      phase,
      weeks.first,
    );

    return CoachPlanBlueprint(
      generatedAt: DateTime.now(),
      profile: effectiveProfile,
      snapshot: snapshot,
      headline: headline,
      subheadline: subheadline,
      currentPhase: phase,
      phaseSummary: _phaseSummary(phase, effectiveProfile),
      insights: insights,
      guardrails: _buildGuardrails(effectiveProfile, snapshot, weeks.first),
      knowledgeNotes: _buildKnowledgeNotes(effectiveProfile, snapshot),
      proUpgradeBuckets: _buildProUpgradeBuckets(effectiveProfile, snapshot),
      weeks: weeks,
    );
  }

  CoachTodayRecommendation buildCoachTodayRecommendation({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required DateTime focusDate,
    CoachDailyCheckIn? checkIn,
  }) {
    final normalizedDate = DateTime(
      focusDate.year,
      focusDate.month,
      focusDate.day,
    );
    final dayPlan =
        coachWeek.days
            .where((day) => _sameDay(day.date, normalizedDate))
            .firstOrNull ??
        coachWeek.days.first;
    final workouts = dayPlan.workouts;
    final hasKeySession = workouts.any((workout) => workout.isKeySession);
    final hasHighStrain =
        dayPlan.strain == CoachStrain.high ||
        dayPlan.strain == CoachStrain.peak;

    final effectiveReadiness =
        (snapshot.readinessScore + (checkIn?.readinessAdjustment ?? 0))
            .clamp(5, 99)
            .toInt();
    final effectiveFatigue =
        (snapshot.fatigueScore + (checkIn?.fatigueAdjustment ?? 0))
            .clamp(0, 99)
            .toInt();

    final action = _resolveRecommendationAction(
      effectiveReadiness: effectiveReadiness,
      effectiveFatigue: effectiveFatigue,
      hasHighStrain: hasHighStrain,
      hasPain: checkIn?.hasPain ?? false,
      feelsIll: checkIn?.feelsIll ?? false,
    );
    final activeEvent = _activeTargetEvent(profile, normalizedDate);
    final daysToTarget = activeEvent == null
        ? null
        : DateTime(
            activeEvent.date.year,
            activeEvent.date.month,
            activeEvent.date.day,
          ).difference(normalizedDate).inDays;

    return CoachTodayRecommendation(
      focusDate: normalizedDate,
      action: action,
      effectiveReadiness: effectiveReadiness,
      effectiveFatigue: effectiveFatigue,
      headline: _recommendationHeadline(
        action,
        hasKeySession: hasKeySession,
        dayPlan: dayPlan,
        daysToTarget: daysToTarget,
      ),
      summary: _recommendationSummary(
        action: action,
        dayPlan: dayPlan,
        checkIn: checkIn,
        effectiveReadiness: effectiveReadiness,
        effectiveFatigue: effectiveFatigue,
        daysToTarget: daysToTarget,
      ),
      adjustments: _recommendationAdjustments(
        action: action,
        dayPlan: dayPlan,
        hasPain: checkIn?.hasPain ?? false,
        feelsIll: checkIn?.feelsIll ?? false,
        daysToTarget: daysToTarget,
      ),
      athleteSignals: _recommendationSignals(
        snapshot: snapshot,
        checkIn: checkIn,
      ),
    );
  }

  CoachWeek? coachWeekForDate(CoachPlanBlueprint coachPlan, DateTime date) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    for (final week in coachPlan.weeks) {
      final weekEnd = week.startDate.add(const Duration(days: 6));
      if (!normalizedDate.isBefore(week.startDate) &&
          !normalizedDate.isAfter(weekEnd)) {
        return week;
      }
    }
    return coachPlan.weeks.firstOrNull;
  }

  List<CoachDayPlan> buildRollingCoachDays({
    required CoachPlanBlueprint coachPlan,
    required DateTime focusDate,
    int horizonDays = 7,
  }) {
    final normalizedFocusDate = DateTime(
      focusDate.year,
      focusDate.month,
      focusDate.day,
    );
    final allDays = coachPlan.weeks.expand((week) => week.days).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final startIndex = allDays.indexWhere(
      (day) => _sameDay(day.date, normalizedFocusDate),
    );
    if (startIndex < 0) {
      return allDays.take(horizonDays).toList();
    }
    return allDays.skip(startIndex).take(horizonDays).toList();
  }

  CoachWeek buildRollingCoachWeek({
    required CoachPlanBlueprint coachPlan,
    required DateTime focusDate,
    CoachWeek? fallbackWeek,
    int horizonDays = 7,
  }) {
    final resolvedFallback =
        fallbackWeek ??
        coachWeekForDate(coachPlan, focusDate) ??
        coachPlan.weeks.first;
    final days = buildRollingCoachDays(
      coachPlan: coachPlan,
      focusDate: focusDate,
      horizonDays: horizonDays,
    );
    if (days.isEmpty) return resolvedFallback;

    final runDistance = days.fold<double>(
      0,
      (sum, day) =>
          sum +
          day.workouts.fold<double>(
            0,
            (inner, workout) =>
                inner + (workout.sport == 'Run' ? workout.distanceKm ?? 0 : 0),
          ),
    );
    final bikeDurationHours = days.fold<double>(
      0,
      (sum, day) =>
          sum +
          day.workouts.fold<double>(
            0,
            (inner, workout) =>
                inner +
                ((workout.sport == 'Bike' || workout.sport == 'Bike + Run')
                    ? workout.duration.inMinutes / 60
                    : 0),
          ),
    );
    final strengthTarget = days.fold<int>(
      0,
      (sum, day) =>
          sum +
          day.workouts
              .where((workout) => workout.type == TrainingType.strength)
              .length,
    );

    return CoachWeek(
      startDate: days.first.date,
      phase: resolvedFallback.phase,
      theme: resolvedFallback.theme,
      runningKmTarget: double.parse(runDistance.toStringAsFixed(1)),
      cyclingHoursTarget: double.parse(bikeDurationHours.toStringAsFixed(1)),
      strengthSessionsTarget: strengthTarget,
      intensityDistribution: resolvedFallback.intensityDistribution,
      adaptationTargets: resolvedFallback.adaptationTargets,
      days: days,
    );
  }

  /// Applies persisted [WeeklyPlan] Move, Swap, and Skip overrides onto a
  /// regenerated [CoachPlanBlueprint] so the Coach UI stays aligned with the
  /// calendar after rescheduling actions.
  CoachPlanBlueprint reconcileCoachPlanWithWeeklyPlans({
    required CoachPlanBlueprint coachPlan,
    required List<WeeklyPlan> weeklyPlans,
  }) {
    if (coachPlan.weeks.isEmpty || weeklyPlans.isEmpty) return coachPlan;

    var anyWeekChanged = false;
    final reconciledWeeks = <CoachWeek>[];

    for (final week in coachPlan.weeks) {
      final matchedPlan = _weeklyPlanForStart(weeklyPlans, week.startDate);
      if (matchedPlan == null ||
          matchedPlan.workouts.isEmpty ||
          week.days.isEmpty) {
        reconciledWeeks.add(week);
        continue;
      }

      final byId = <String, PlannedWorkout>{
        for (final w in matchedPlan.workouts) w.id: w,
      };
      final byTitle = <String, List<PlannedWorkout>>{};
      for (final w in matchedPlan.workouts) {
        (byTitle[w.title] ??= <PlannedWorkout>[]).add(w);
      }

      final slotsByDayIndex = <int, List<CoachWorkoutSlot>>{
        for (final day in week.days) day.date.weekday - 1: <CoachWorkoutSlot>[],
      };
      final consumedIds = <String>{};
      var weekChanged = false;

      for (final day in week.days) {
        final origIdx = day.date.weekday - 1;
        for (final slot in day.slots) {
          PlannedWorkout? persisted = byId[slot.workout.id];
          if (persisted != null && !consumedIds.add(persisted.id)) {
            persisted = null;
          }
          if (persisted == null) {
            final prefixedTitle =
                '${slot.partOfDay.displayName} • ${slot.workout.title}';
            final candidates = [
              ...?byTitle[prefixedTitle],
              ...?byTitle[slot.workout.title],
            ];
            for (final c in candidates) {
              if (!consumedIds.contains(c.id)) {
                persisted = c;
                consumedIds.add(c.id);
                break;
              }
            }
          }

          if (persisted == null) {
            slotsByDayIndex
                .putIfAbsent(origIdx, () => <CoachWorkoutSlot>[])
                .add(slot);
            continue;
          }

          final isSkipped =
              persisted.type == TrainingType.rest &&
              (persisted.description ?? '').startsWith('Skipped (');
          if (isSkipped) {
            weekChanged = true;
            continue;
          }

          final targetIdx = slotsByDayIndex.containsKey(persisted.day.index)
              ? persisted.day.index
              : origIdx;
          if (targetIdx != origIdx) {
            weekChanged = true;
          }
          slotsByDayIndex
              .putIfAbsent(targetIdx, () => <CoachWorkoutSlot>[])
              .add(slot);
        }
      }

      if (!weekChanged) {
        reconciledWeeks.add(week);
        continue;
      }

      anyWeekChanged = true;
      final reconciledDays = <CoachDayPlan>[];
      for (final day in week.days) {
        final idx = day.date.weekday - 1;
        final newSlots = slotsByDayIndex[idx] ?? const <CoachWorkoutSlot>[];
        final newWorkouts = [for (final s in newSlots) s.workout];
        final hasActive = newWorkouts.any((w) => w.type != TrainingType.rest);
        reconciledDays.add(
          CoachDayPlan(
            date: day.date,
            title: hasActive ? day.title : 'Rest & recovery',
            subtitle: hasActive
                ? day.subtitle
                : 'Updated from your weekly schedule.',
            strain: hasActive ? day.strain : CoachStrain.off,
            workouts: newWorkouts,
            slots: newSlots,
            checkpoints: day.checkpoints,
          ),
        );
      }

      reconciledWeeks.add(
        CoachWeek(
          startDate: week.startDate,
          phase: week.phase,
          theme: week.theme,
          runningKmTarget: week.runningKmTarget,
          cyclingHoursTarget: week.cyclingHoursTarget,
          strengthSessionsTarget: week.strengthSessionsTarget,
          intensityDistribution: week.intensityDistribution,
          adaptationTargets: week.adaptationTargets,
          days: reconciledDays,
        ),
      );
    }

    if (!anyWeekChanged) return coachPlan;
    return CoachPlanBlueprint(
      generatedAt: coachPlan.generatedAt,
      profile: coachPlan.profile,
      snapshot: coachPlan.snapshot,
      headline: coachPlan.headline,
      subheadline: coachPlan.subheadline,
      currentPhase: coachPlan.currentPhase,
      phaseSummary: coachPlan.phaseSummary,
      insights: coachPlan.insights,
      guardrails: coachPlan.guardrails,
      knowledgeNotes: coachPlan.knowledgeNotes,
      proUpgradeBuckets: coachPlan.proUpgradeBuckets,
      weeks: reconciledWeeks,
    );
  }

  WeeklyPlan? buildRollingExecutionPlan({
    required CoachWeek rollingWeek,
    required List<WeeklyPlan> historicalPlans,
  }) {
    if (rollingWeek.days.isEmpty) return null;

    final matchedWorkouts = <PlannedWorkout>[];
    for (final day in rollingWeek.days) {
      final weekStart = _mondayOf(day.date);
      final plan = _weeklyPlanForStart(historicalPlans, weekStart);
      if (plan == null) continue;

      final slots = _slotsForDay(day);
      for (final slot in slots) {
        final titledWorkout =
            '${slot.partOfDay.displayName} • ${slot.workout.title}';
        final matched = plan.workouts.where((workout) {
          return workout.day == WeekDay.values[day.date.weekday - 1] &&
              workout.type == slot.workout.type &&
              (workout.title == titledWorkout ||
                  workout.title == slot.workout.title);
        }).toList();
        if (matched.isEmpty) continue;
        matchedWorkouts.add(matched.first);
      }
    }

    if (matchedWorkouts.isEmpty) return null;

    final totalDistance = matchedWorkouts.fold<double>(
      0,
      (sum, workout) => sum + (workout.plannedDistance ?? 0),
    );
    final totalDuration = matchedWorkouts.fold<Duration>(
      Duration.zero,
      (sum, workout) => sum + (workout.plannedDuration ?? Duration.zero),
    );

    return WeeklyPlan(
      id: 'coach-horizon-${rollingWeek.startDate.toIso8601String()}',
      name: 'Coach horizon',
      weekStartDate: rollingWeek.startDate,
      workouts: matchedWorkouts,
      totalPlannedDistance: totalDistance,
      totalPlannedDuration: totalDuration,
    );
  }

  CoachWeekExecutionSummary? buildWeekExecutionSummary(WeeklyPlan? plan) {
    if (plan == null || plan.workouts.isEmpty) return null;

    final totalCount = plan.workouts.length;
    final completed = plan.workouts.where((w) => w.isCompleted).toList();
    final reviewed = plan.workouts.where((w) => w.review != null).toList();
    final skipped = plan.workouts
        .where(
          (w) =>
              w.review?.whatDidntWork?.toLowerCase().contains('skip') ?? false,
        )
        .length;
    final completionRate = completed.length / totalCount;
    final reviewRate = reviewed.length / totalCount;
    final effortValues = reviewed
        .map((w) => w.review?.perceivedEffort)
        .whereType<int>()
        .toList();
    final averagePerceivedEffort = effortValues.isEmpty
        ? null
        : effortValues.reduce((a, b) => a + b) / effortValues.length;
    final executionScore =
        ((completionRate * 62) +
                (reviewRate * 18) +
                ((averagePerceivedEffort == null
                            ? 7
                            : (11 - averagePerceivedEffort.clamp(1, 10))) /
                        10) *
                    20)
            .round()
            .clamp(0, 100);

    return CoachWeekExecutionSummary(
      completedCount: completed.length,
      totalCount: totalCount,
      reviewedCount: reviewed.length,
      skippedCount: skipped,
      executionScore: executionScore,
      completionRate: completionRate,
      reviewRate: reviewRate,
      averagePerceivedEffort: averagePerceivedEffort,
      actualDuration: plan.totalActualDuration,
      plannedDuration: plan.totalPlannedDuration,
      actualDistance: plan.totalActualDistance,
      plannedDistance: plan.totalPlannedDistance,
    );
  }

  List<String> buildCoachDebrief({
    required WeeklyPlan? plan,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
  }) {
    final summary = buildWeekExecutionSummary(plan);
    if (summary == null) {
      return [
        'The week has not been exported or logged yet, so the coach cannot audit execution quality.',
        'Export the week to calendar and review each key session to unlock coaching feedback.',
      ];
    }

    final notes = <String>[
      'Execution score is ${summary.executionScore}/100 with ${summary.completedCount} of ${summary.totalCount} planned sessions marked complete.',
    ];

    if (summary.reviewedCount < summary.completedCount) {
      notes.add(
        'Several completed sessions still need debrief notes. Logging what actually happened will improve future replanning.',
      );
    }

    if (summary.completionRate >= 0.8) {
      notes.add(
        'Consistency is strong. The main job now is keeping easy work honest so key sessions stay high quality.',
      );
    } else if (summary.completionRate >= 0.55) {
      notes.add(
        'The week is holding together, but the coach should protect rhythm more aggressively and reduce optional cost.',
      );
    } else {
      notes.add(
        'Completion is too fragmented for aggressive progression. Bias the next block toward absorbable, lower-friction work.',
      );
    }

    if (summary.averagePerceivedEffort != null &&
        summary.averagePerceivedEffort! >= 8) {
      notes.add(
        'Average perceived effort is high. That usually means the week looked harder in the body than it did on paper.',
      );
    }

    if (snapshot.fatigueScore >= 70) {
      notes.add(
        'Baseline fatigue is already elevated, so the next week should preserve quality instead of chasing missed volume.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      notes.add(
        'This phase rewards restraint. Freshness and emotional calm matter more than one extra “good” session.',
      );
    }

    return notes;
  }

  CoachRaceStrategy? buildRaceStrategy({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachPhase phase,
  }) {
    final activeEvent = _activeTargetEvent(profile, DateTime.now());
    if (!_isRaceGoal(profile.goal) &&
        activeEvent == null &&
        snapshot.predictedRace == null) {
      return null;
    }

    final eventLabel =
        activeEvent?.name ?? snapshot.predictedRace ?? profile.goal.displayName;
    final eventMeta = activeEvent == null
        ? null
        : [
            activeEvent.disciplineLabel,
            activeEvent.tier.displayName,
            activeEvent.venue.displayName,
            activeEvent.surface.displayName,
            if (activeEvent.travelDaysBefore > 0)
              'travel ${activeEvent.travelDaysBefore} d',
            if (activeEvent.isPriority) 'Priority',
          ].whereType<String>().join(' • ');
    final outcomeBand = snapshot.predictedRaceTime != null
        ? '${snapshot.predictedRaceTime} on a good day, with cleaner execution deciding whether you land slightly under or over that mark.'
        : 'The current block is still building enough information that the best outcome band is process-first: disciplined pacing, controlled effort, and no major fade.';

    final pacingHeadline = switch (profile.goal) {
      CoachGoal.specialist400m =>
        'Build heat patiently, hit the first bend tall, and save your real fight for the final 120 m.',
      CoachGoal.specialist800m =>
        'Get to position early, then race the second lap with posture instead of panic.',
      CoachGoal.specialist1500m =>
        'Stay smooth through the opening laps so the decisive move still finds a body that can answer.',
      CoachGoal.specialist3000m =>
        'Keep the first half honest but calm, then let rhythm and posture decide how late you can squeeze.',
      CoachGoal.first5k || CoachGoal.faster5k =>
        'Open with control, settle fast, and only race hard once the middle is stable.',
      CoachGoal.faster10k || CoachGoal.halfMarathon =>
        'Protect the first third so the race really starts when others begin leaking pace.',
      CoachGoal.marathon || CoachGoal.ultra =>
        'The best marathon and ultra pacing feels conservative early and competitive late.',
      CoachGoal.granFondo || CoachGoal.climbingBlock || CoachGoal.bikeBase =>
        'Ride under control on terrain changes and save matches for sections that actually matter.',
      CoachGoal.duathlon =>
        'Race the bike with enough restraint that the second half of the run still looks deliberate.',
      _ =>
        'Keep the opening controlled, build rhythm, and avoid spending energy emotionally instead of mechanically.',
    };

    return CoachRaceStrategy(
      eventLabel: eventLabel,
      eventMeta: eventMeta,
      outcomeBand: outcomeBand,
      pacingHeadline: pacingHeadline,
      splitCues: _raceSplitCues(profile.goal, phase, snapshot.goalPace),
      checklist: _raceChecklist(profile.goal, phase),
      seasonContext: [
        if (activeEvent != null)
          'This block is being shaped around ${activeEvent.tier.displayName.toLowerCase()} demands for ${activeEvent.disciplineLabel ?? activeEvent.name}.',
        if (activeEvent != null && activeEvent.travelDaysBefore > 0)
          'Travel load is part of the race-week cost here, so the coach is protecting freshness earlier instead of pretending the race starts only at the gun.',
        if (activeEvent != null)
          'Race setting: ${activeEvent.venue.displayName.toLowerCase()} • ${activeEvent.surface.displayName.toLowerCase()}.',
        if (activeEvent?.notes != null && activeEvent!.notes!.trim().isNotEmpty)
          'Coach note: ${activeEvent.notes!}',
        if (profile.targetEvents.length > 1)
          'There are ${profile.targetEvents.length} target events in the current season map, so the coach is protecting the larger season, not just this single day.',
      ],
    );
  }

  CoachSeasonRoadmap? buildSeasonRoadmap({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
  }) {
    final events = _sortedTargetEvents(profile);
    if (events.isEmpty) return null;

    final today = DateTime.now();
    final items = <CoachSeasonRoadmapItem>[];
    CoachTargetEvent? previous;

    for (final event in events) {
      final daysToEvent = DateTime(
        event.date.year,
        event.date.month,
        event.date.day,
      ).difference(DateTime(today.year, today.month, today.day)).inDays;
      final subtitleParts = <String>[
        event.disciplineLabel ?? profile.goal.displayName,
        event.tier.displayName,
        event.venue.displayName,
        event.surface.displayName,
        if (event.travelDaysBefore > 0) 'travel ${event.travelDaysBefore} d',
      ];
      if (event.notes != null && event.notes!.trim().isNotEmpty) {
        subtitleParts.add(event.notes!.trim());
      }

      final phaseIntent = previous == null
          ? (event.tier == CoachEventTier.a
                ? 'Build toward a full peak and protect the final taper.'
                : event.tier == CoachEventTier.b
                ? 'Sharpen enough to compete well without spending the whole block.'
                : 'Use the start as a rhythm checkpoint, not a full peak.')
          : 'Bridge from ${previous.name} into ${event.name} without throwing away freshness or rebuilding from zero.';

      final timing = daysToEvent >= 0
          ? '$daysToEvent days out'
          : '${daysToEvent.abs()} days ago';

      items.add(
        CoachSeasonRoadmapItem(
          title: event.name,
          subtitle: subtitleParts.join(' • '),
          phaseIntent: phaseIntent,
          timing: timing,
        ),
      );
      previous = event;
    }

    final headline = events.length == 1
        ? 'Single-race block'
        : 'Season race map';
    final principles = <String>[
      if (events.any((event) => event.tier == CoachEventTier.a))
        'A races get the full freshness protection and taper discipline.',
      if (events.any((event) => event.tier == CoachEventTier.b))
        'B races are treated as supported performances, not full peaks.',
      if (events.any((event) => event.tier == CoachEventTier.c))
        'C races stay in the training flow and should not break the block.',
      'Current coach phase: ${phase.displayName}.',
    ];

    return CoachSeasonRoadmap(
      headline: headline,
      seasonPrinciples: principles,
      items: items,
    );
  }

  CoachNutritionIntervention buildNutritionIntervention({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
  }) {
    final lowNutrition = snapshot.nutritionScore < 65;
    final lowHydration = snapshot.hydrationScore < 65;
    final qualityDay =
        recommendation.action == CoachRecommendationAction.execute &&
        recommendation.effectiveFatigue < 70;

    final headline = qualityDay
        ? 'Fuel to protect quality, not just to survive the session.'
        : 'Use nutrition to make recovery cheaper and tomorrow more usable.';
    final summary =
        'Nutrition is ${snapshot.nutritionScore}/100 and hydration is ${snapshot.hydrationScore}/100. The coach is treating fueling as part of the training prescription, not an optional extra.';
    final actions = <String>[
      if (qualityDay)
        'Take a carb-first snack before the main session so the first quality block is not fueled by stress alone.'
      else
        'Bias the day toward steady protein, carbs, and fluids instead of trying to “earn” underfueling.',
      if (lowNutrition)
        'Protein and carbohydrate support are lagging. Bring the next meal closer to the session and make it obvious, not aspirational.',
      if (lowHydration)
        'Hydration is below target, so front-load fluids earlier in the day instead of panic-drinking right before training.',
      if (recommendation.effectiveFatigue >= 72)
        'High fatigue raises the cost of low glycogen. Recovery carbs tonight matter more than squeezing body-composition wins out of one evening.',
    ];

    return CoachNutritionIntervention(
      headline: headline,
      summary: summary,
      actions: actions,
    );
  }

  CoachRecoveryProtocol buildRecoveryProtocol({
    required CoachTodayRecommendation recommendation,
    required CoachConnectedSnapshot snapshot,
    CoachDailyCheckIn? checkIn,
  }) {
    final action = recommendation.action;
    final headline = switch (action) {
      CoachRecommendationAction.execute =>
        'Recover well enough that today helps tomorrow instead of borrowing from it.',
      CoachRecommendationAction.reduce =>
        'The reduced session only pays off if the rest of the day keeps the cost low.',
      CoachRecommendationAction.swap =>
        'The goal now is to lower mechanical cost while keeping rhythm and confidence intact.',
      CoachRecommendationAction.recover =>
        'Treat recovery as the main workout and make the whole day support it.',
    };
    final summary =
        'Effective readiness is ${recommendation.effectiveReadiness}/100 and fatigue is ${recommendation.effectiveFatigue}/100. Recovery recommendations are being biased by that signal${checkIn == null ? '' : ' plus your subjective check-in'}.';
    final actions = <String>[
      if (action == CoachRecommendationAction.execute)
        'Cool down properly, eat early, and avoid turning post-session momentum into extra junk load.',
      if (action == CoachRecommendationAction.reduce)
        'Keep the evening quiet: lighter mobility, earlier food, and no bonus intensity hiding in daily life.',
      if (action == CoachRecommendationAction.swap)
        'Choose low-impact aerobic work, then spend 10-15 minutes on mobility where the body feels most blocked.',
      if (action == CoachRecommendationAction.recover)
        'Prioritize full rest or easy walking, hydration, and an earlier bedtime over trying to salvage training density.',
      if (snapshot.fatigueScore >= 70)
        'Baseline fatigue is elevated, so the coach wants the next 24 hours to feel boring and restorative rather than productive.',
      if (checkIn?.hasPain ?? false)
        'Because a pain flag is present, the protocol should stay below the threshold where mechanics start compensating.',
      if (checkIn?.feelsIll ?? false)
        'Illness signal present: the recovery protocol wins over any aerobic maintenance instincts.',
    ];

    return CoachRecoveryProtocol(
      headline: headline,
      summary: summary,
      actions: actions,
    );
  }

  CoachTransparencySnapshot buildTransparencySnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    CoachDailyCheckIn? checkIn,
  }) {
    var confidence = 52;
    final inputs = <String>[
      snapshot.primarySource,
      'Recent sessions ${snapshot.recentSessions}',
      'Readiness ${snapshot.readinessScore}/100',
      'Fatigue ${snapshot.fatigueScore}/100',
    ];
    final assumptions = <String>[];
    final unknowns = <String>[];
    final waysToImprove = <String>[];

    if (snapshot.hasHeartRateData) {
      confidence += 10;
      inputs.add('Heart-rate history');
    } else {
      unknowns.add('No strong heart-rate context.');
      waysToImprove.add('Log sessions with heart-rate data.');
    }

    if (snapshot.hasPowerData || snapshot.thresholdPaceSeconds != null) {
      confidence += 10;
      inputs.add(
        snapshot.hasPowerData
            ? 'Power-based calibration'
            : 'Threshold pace estimate',
      );
    } else {
      assumptions.add(
        'Intensity guidance is relying more on generic progression logic than calibration.',
      );
      waysToImprove.add(
        'Complete one threshold-style session with clean data.',
      );
    }

    if (snapshot.nutritionScore > 0 || snapshot.hydrationScore > 0) {
      confidence += 8;
      inputs.add('Nutrition and hydration signal');
    } else {
      unknowns.add('Fueling compliance is mostly invisible right now.');
      waysToImprove.add('Log food and hydration more consistently.');
    }

    if (checkIn != null) {
      confidence += 12;
      inputs.add('Daily readiness check-in');
    } else {
      assumptions.add(
        'Today\'s recommendation is inferring how you feel from training load, not from a same-day check-in.',
      );
      waysToImprove.add('Log a readiness check-in before key sessions.');
    }

    if (snapshot.recentSessions < 6) {
      confidence -= 10;
      unknowns.add(
        'The recent training sample is small, so trend detection is weaker.',
      );
      waysToImprove.add('Build 2-3 weeks of consistently logged sessions.');
    }

    if (recommendation.action == CoachRecommendationAction.recover &&
        checkIn == null) {
      assumptions.add(
        'The conservative call is being made without same-day symptom confirmation.',
      );
    }

    final clamped = confidence.clamp(20, 96).toInt();
    return CoachTransparencySnapshot(
      confidenceScore: clamped,
      confidenceLabel: _confidenceLabel(clamped),
      dataInputs: inputs,
      assumptions: assumptions,
      unknowns: unknowns,
      waysToImprove: waysToImprove,
    );
  }

  List<CoachFallbackOption> buildFallbackOptions({
    required CoachTodayRecommendation recommendation,
    required CoachWeek coachWeek,
  }) {
    final dayPlan =
        coachWeek.days
            .where((day) => _sameDay(day.date, recommendation.focusDate))
            .firstOrNull ??
        coachWeek.days.first;
    final primary = dayPlan.workouts.firstOrNull;
    return switch (recommendation.action) {
      CoachRecommendationAction.execute => [
        CoachFallbackOption(
          title: 'Keep the session, trim the edges',
          description:
              'If the warm-up feels off, keep the main objective but cut 10-15% of total volume.',
        ),
        CoachFallbackOption(
          title: 'Switch to controlled aerobic',
          description:
              'Turn ${primary?.title ?? 'the day'} into 40-60 min easy aerobic work if control never really arrives.',
        ),
      ],
      CoachRecommendationAction.reduce => [
        CoachFallbackOption(
          title: 'Shortened main set',
          description:
              'Keep the structure, but remove the final block or last 15-20% of duration.',
        ),
        CoachFallbackOption(
          title: 'Easy-only version',
          description:
              'Swap to 35-50 min easy movement plus mobility if the reduced version still feels expensive.',
        ),
      ],
      CoachRecommendationAction.swap => [
        CoachFallbackOption(
          title: 'Low-impact aerobic replacement',
          description:
              'Bike, elliptical, or brisk walk for 45-60 min at conversational effort.',
        ),
        CoachFallbackOption(
          title: 'Movement-only day',
          description:
              'If the body still feels edgy, downgrade further to walking and mobility instead of forcing aerobic volume.',
        ),
      ],
      CoachRecommendationAction.recover => [
        CoachFallbackOption(
          title: 'Full rest',
          description:
              'No structured training. Make recovery quality the only job today.',
        ),
        CoachFallbackOption(
          title: 'Very light reset',
          description:
              'If total rest increases anxiety, do 20-30 min walking and gentle mobility only.',
        ),
      ],
    };
  }

  List<CoachRiskAlert> buildRiskAlerts({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final alerts = <CoachRiskAlert>[];

    if (checkIn?.feelsIll ?? false) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'High',
          title: 'Illness signal',
          body:
              'Systemic symptoms are present, so forcing training is more likely to extend the problem than protect fitness.',
        ),
      );
    }

    if (checkIn?.hasPain ?? false) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'High',
          title: 'Mechanical pain flag',
          body:
              'A pain signal means the coach should bias toward substitutions before normal training strain turns into compensation.',
        ),
      );
    }

    if (snapshot.fatigueScore >= 78 || recommendation.effectiveFatigue >= 80) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'High',
          title: 'Accumulated fatigue',
          body:
              'Fatigue is high enough that extra ambition this week is more likely to degrade the next key session than create adaptation.',
        ),
      );
    }

    if (snapshot.nutritionScore < 60 || snapshot.hydrationScore < 60) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'Medium',
          title: 'Fueling support is lagging',
          body:
              'Low nutrition or hydration support makes quality work look harder than it should and distorts how much load you can safely absorb.',
        ),
      );
    }

    if (weekSummary != null &&
        weekSummary.reviewedCount < weekSummary.completedCount) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'Medium',
          title: 'Missing review data',
          body:
              'The coach is losing accuracy because completed sessions are not being debriefed, so next-week decisions are partly blind.',
        ),
      );
    }

    if (snapshot.recentSessions < 5) {
      alerts.add(
        const CoachRiskAlert(
          severity: 'Low',
          title: 'Thin training sample',
          body:
              'The system is still learning your current rhythm, so conservative guidance is more trustworthy than aggressive precision.',
        ),
      );
    }

    return alerts;
  }

  List<CoachPriorityItem> buildPriorityStack({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final priorities = <CoachPriorityItem>[
      CoachPriorityItem(
        label: 'Now',
        title: _priorityTitleForAction(recommendation.action),
        body: _priorityBodyForAction(recommendation.action, recommendation),
      ),
    ];

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      priorities.add(
        const CoachPriorityItem(
          label: 'Support',
          title: 'Stabilize fueling and hydration',
          body:
              'The fastest way to make the plan feel more absorbable is to improve basic support before chasing more work.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      priorities.add(
        const CoachPriorityItem(
          label: 'Feedback',
          title: 'Close the review loop',
          body:
              'Log post-workout reviews so the coach can stop guessing which sessions were productive and which only looked good on paper.',
        ),
      );
    }

    if (checkIn == null) {
      priorities.add(
        const CoachPriorityItem(
          label: 'Signal',
          title: 'Give the coach a same-day readiness signal',
          body:
              'A 20-second check-in improves the quality of decisions more than another generic metric card.',
        ),
      );
    }

    if (snapshot.predictedRace != null || snapshot.goalPace != null) {
      priorities.add(
        const CoachPriorityItem(
          label: 'Race',
          title: 'Protect execution over ego',
          body:
              'The next level is not adding random hardness, it is making pacing, fueling, and restraint more automatic under pressure.',
        ),
      );
    }

    return priorities.take(4).toList();
  }

  CoachProgressSnapshot buildProgressSnapshot({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final wins = <String>[];
    final gaps = <String>[];
    final focus = <String>[];

    if (snapshot.consistencyDays >= 4) {
      wins.add(
        'Consistency is becoming a real asset. ${snapshot.consistencyDays} recent training days gives the coach something stable to build on.',
      );
    } else {
      gaps.add(
        'Consistency is still too fragile. The block needs more repeatable weeks before bigger progression becomes honest.',
      );
    }

    if (snapshot.readinessScore >= 72 && snapshot.fatigueScore <= 68) {
      wins.add(
        'Readiness is solid relative to fatigue, which means the current load is at least partly absorbable.',
      );
    } else if (snapshot.fatigueScore >= 72) {
      gaps.add(
        'Fatigue is outrunning freshness. Right now the coach should protect quality rather than stack more work.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      wins.add(
        'Fueling support is helping the plan instead of quietly sabotaging it.',
      );
    } else {
      gaps.add(
        'Nutrition and hydration are still costing the block more than they should. Better support would make the same training feel cleaner.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      wins.add(
        'Execution quality is trending well. The plan is not only being scheduled, it is being carried out with useful follow-through.',
      );
    } else if (weekSummary != null) {
      gaps.add(
        'Execution quality is leaving value on the table. The next jump will come from cleaner completion and review discipline, not from more complexity.',
      );
    }

    if (snapshot.predictedRace != null && snapshot.goalPace != null) {
      wins.add(
        'The coach has a living race benchmark for ${snapshot.predictedRace}, which gives pacing and session targeting more specificity.',
      );
    } else {
      gaps.add(
        'Race specificity is still limited by thin benchmark data, so some precision is being estimated rather than proven.',
      );
    }

    focus.add(_focusForPhase(coachWeek.phase));
    if (profile.focusAreas.contains(CoachFocusArea.threshold)) {
      focus.add(
        'Keep threshold work controlled enough that it upgrades race pace instead of just inflating fatigue.',
      );
    }
    if (profile.focusAreas.contains(CoachFocusArea.durability) ||
        coachWeek.phase == CoachPhase.peak) {
      focus.add(
        'Protect durability by making long sessions and recovery habits reinforce each other instead of competing.',
      );
    }
    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      focus.add(
        'Raise fueling reliability so the next block is limited by training capacity, not support quality.',
      );
    }

    return CoachProgressSnapshot(
      phaseBrief: _phaseBriefing(profile, snapshot, coachWeek, weekSummary),
      biggestWins: wins.take(3).toList(),
      biggestGaps: gaps.take(3).toList(),
      nextBlockFocus: focus.take(3).toList(),
    );
  }

  CoachExecutionRobustness buildExecutionRobustness({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final protections = <String>[
      'Protect ${coachWeek.days.where((day) => day.workouts.any((workout) => workout.isKeySession)).length} key-session day(s) by keeping the 24 hours before them cleaner than the rest of the week.',
      'Do not let easy days become hidden moderate days, because that is the fastest way to flatten the sessions that actually drive the block.',
    ];

    if (recommendation.action != CoachRecommendationAction.execute) {
      protections.add(
        'Today is not a green-light day, so the coach should defend the next key session instead of chasing what this session was supposed to be.',
      );
    }

    if (snapshot.fatigueScore >= 72) {
      protections.add(
        'Fatigue is already elevated, so key-session protection matters more than volume completion this week.',
      );
    }

    final friction = <String>[
      'Quality day one is anchored on ${profile.workoutDayOne.fullName} and quality day two on ${profile.workoutDayTwo.fullName}. If life regularly collides with those slots, the plan will keep losing value in the same place.',
    ];

    if (profile.workoutDayOne == profile.workoutDayTwo) {
      friction.add(
        'Both quality anchors currently collide on the same weekday, which compresses stress and raises execution risk.',
      );
    }

    if (profile.restDay == profile.longSessionDay) {
      friction.add(
        'Rest day and long-session day are competing conceptually. That usually means the weekly architecture is being forced against real life.',
      );
    }

    if (profile.runningDaysPerWeek >= 6 && snapshot.consistencyDays < 4) {
      friction.add(
        'The planned frequency may be more ambitious than the current lifestyle rhythm can hold consistently.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate < 0.65) {
      friction.add(
        'The recent completion rate suggests the plan may be stronger on paper than it is inside the user’s actual week.',
      );
    }

    final rescue = <String>[
      'When the week starts slipping, save the primary quality session, one long anchor, and one true recovery day before anything else.',
      'Use the fallback options early. Rescue works best before frustration turns one missed session into three compromised ones.',
    ];

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      rescue.add(
        'Close the review loop immediately after completed sessions so the coach can simplify next decisions instead of compounding uncertainty.',
      );
    }

    if (snapshot.consistencyDays < 4) {
      rescue.add(
        'For the next 7-10 days, bias toward sessions that are easy to start and easy to finish well. Consistency rescue is a behavior problem before it is a physiology problem.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      rescue.add(
        'After a bad-signal day, the rescue goal is to re-enter rhythm cleanly tomorrow rather than making today look heroic.',
      );
    }

    return CoachExecutionRobustness(
      keySessionProtections: protections.take(3).toList(),
      scheduleFrictionPoints: friction.take(3).toList(),
      consistencyRescuePlan: rescue.take(3).toList(),
    );
  }

  List<CoachHabitItem> buildHabitPlan({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final habits = <CoachHabitItem>[
      CoachHabitItem(
        label: 'Daily',
        title: 'Log the real signal before the important part of the day',
        body:
            'A same-day readiness check-in usually improves coaching quality more than another generic metric because it captures what the body feels like right now.',
      ),
    ];

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      habits.add(
        const CoachHabitItem(
          label: 'Support',
          title: 'Win the first fueling decision',
          body:
              'The easiest nutrition upgrade is not perfection, it is making the first meal and first hydration block of the day automatic.',
        ),
      );
    } else {
      habits.add(
        const CoachHabitItem(
          label: 'Support',
          title: 'Protect the basics that are already helping',
          body:
              'Keep protein, carbs, and fluids steady so the coach can trust that good sessions are being supported instead of guessed through.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.65) {
      habits.add(
        const CoachHabitItem(
          label: 'Feedback',
          title: 'Debrief the session while it is still fresh',
          body:
              'A two-minute post-workout review closes the loop before memory softens and gives the next recommendation far better context.',
        ),
      );
    } else {
      habits.add(
        const CoachHabitItem(
          label: 'Rhythm',
          title: 'Keep easy days emotionally easy',
          body:
              'Do not turn feeling good into bonus load. The habit that protects progress is leaving easy work easy enough to make quality repeatable.',
        ),
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      habits.add(
        const CoachHabitItem(
          label: 'Reset',
          title: 'Re-enter the week with the smallest clean win',
          body:
              'After a compromised day, the fastest route back is a simple, low-friction session done well rather than trying to instantly “make up” confidence.',
        ),
      );
    }

    return habits.take(4).toList();
  }

  List<CoachMicroLesson> buildMicroLessons({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
  }) {
    final lessons = <CoachMicroLesson>[
      CoachMicroLesson(
        title: '${coachWeek.phase.displayName} phase lens',
        body: _phaseLesson(coachWeek.phase),
      ),
    ];

    if (profile.goal == CoachGoal.marathon ||
        profile.goal == CoachGoal.halfMarathon ||
        profile.goal == CoachGoal.faster10k ||
        profile.goal == CoachGoal.faster5k) {
      lessons.add(
        const CoachMicroLesson(
          title: 'Why controlled starts win',
          body:
              'Most endurance races and key sessions are damaged in the first segment, not saved there. Controlled openings preserve mechanics, fueling rhythm, and decision quality for the part that actually decides the outcome.',
        ),
      );
    }

    if (_isTrackGoal(profile.goal)) {
      lessons.add(
        CoachMicroLesson(
          title: profile.goal == CoachGoal.specialist400m
              ? 'Why sharp does not mean tired'
              : 'Why lap two is set up on lap one',
          body: profile.goal == CoachGoal.specialist400m
              ? '400 m work improves when speed, posture, and elastic contacts stay high quality. Extra fatigue often just makes the athlete slower and teaches the wrong rhythm.'
              : 'The best 800 m races are built by calm rhythm in the first lap. Good posture and pace judgment usually create a stronger finish than emotional early speed.',
        ),
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      lessons.add(
        const CoachMicroLesson(
          title: 'Why fueling changes how training feels',
          body:
              'Low support does not just reduce recovery. It also changes pacing discipline, mood, and how much of the week feels psychologically expensive. Better fueling often looks like better fitness before fitness even changes.',
        ),
      );
    }

    if (recommendation.action == CoachRecommendationAction.reduce ||
        recommendation.action == CoachRecommendationAction.swap ||
        recommendation.action == CoachRecommendationAction.recover) {
      lessons.add(
        const CoachMicroLesson(
          title: 'Why restraint is a performance skill',
          body:
              'Advanced athletes are not the ones who can suffer through every bad signal. They are the ones who can downgrade early enough that the whole week still works.',
        ),
      );
    }

    return lessons.take(3).toList();
  }

  List<CoachSuccessMarker> buildSuccessMarkers({
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final markers = <CoachSuccessMarker>[
      const CoachSuccessMarker(
        title: 'Easy work stays easy',
        successDefinition:
            'The easy and support days feel emotionally controlled enough that the key sessions still arrive with some freshness left.',
        failureTrap:
            'Moderate creep on easy days quietly steals the value of the week without creating useful adaptation.',
      ),
      const CoachSuccessMarker(
        title: 'The main sessions stay clean',
        successDefinition:
            'Key sessions end with technical control still visible and without the need to over-negotiate the final reps.',
        failureTrap:
            'Forcing a messy quality day because it was “scheduled” turns one bad decision into a three-day cost.',
      ),
    ];

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      markers.add(
        const CoachSuccessMarker(
          title: 'Support quality improves',
          successDefinition:
              'Fueling and hydration are good enough that sessions feel more stable before fitness itself has even changed.',
          failureTrap:
              'Trying to judge the plan while underfueling usually creates fake fatigue and fake doubt at the same time.',
        ),
      );
    } else if (weekSummary != null && weekSummary.reviewRate >= 0.65) {
      markers.add(
        const CoachSuccessMarker(
          title: 'The loop stays closed',
          successDefinition:
              'Completed sessions are reviewed quickly, so the coach keeps learning from the week instead of drifting into generic advice.',
          failureTrap:
              'When reviews stop, the plan starts looking more precise than it actually is.',
        ),
      );
    } else {
      markers.add(
        const CoachSuccessMarker(
          title: 'The week remains absorbable',
          successDefinition:
              'By the back half of the week, the body still believes the plan is manageable rather than merely survivable.',
          failureTrap:
              'A week that requires bargaining every day is already too expensive even if the sessions technically get done.',
        ),
      );
    }

    return markers.take(3).toList();
  }

  List<CoachDecisionWindow> buildDecisionWindows({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeek coachWeek,
  }) {
    final windows = <CoachDecisionWindow>[
      CoachDecisionWindow(
        label: 'Morning',
        focus: 'Before the first meaningful training decision',
        decisionRule:
            'If readiness feels worse than the plan expected, downgrade before the session starts rather than midway through after cost is already paid.',
      ),
      CoachDecisionWindow(
        label: 'Pre-key',
        focus: '24 hours before the next key session',
        decisionRule:
            'Protect sleep, fueling, and emotional calm more aggressively than training density. The key session should inherit freshness, not cleanup duty.',
      ),
    ];

    final longDay = coachWeek.days.firstWhere(
      (day) => day.date.weekday - 1 == profile.longSessionDay.index,
      orElse: () => coachWeek.days.last,
    );
    windows.add(
      CoachDecisionWindow(
        label: 'Long day',
        focus:
            'Before ${DateFormat('EEE').format(longDay.date)} long-session execution',
        decisionRule:
            snapshot.fatigueScore >= 72 ||
                recommendation.action == CoachRecommendationAction.recover
            ? 'Trim the long session early if the body feels flat. Long-term durability improves faster from a controlled long day than from one overdrawn session.'
            : 'Keep the opening deliberately patient and make the decision to progress only after rhythm and fueling are clearly settled.',
      ),
    );

    if (snapshot.predictedRace != null || snapshot.goalPace != null) {
      windows.add(
        const CoachDecisionWindow(
          label: 'Race pace',
          focus: 'Whenever the week asks for race-specific control',
          decisionRule:
              'Race pace should feel repeatable and organized. If it only appears through stress and force, the session is teaching the wrong lesson.',
        ),
      );
    }

    return windows.take(4).toList();
  }

  CoachTomorrowPreview buildTomorrowPreview({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachConnectedSnapshot snapshot,
  }) {
    final todayIndex = coachWeek.days.indexWhere(
      (day) => _sameDay(day.date, recommendation.focusDate),
    );
    final nextDay = todayIndex >= 0 && todayIndex < coachWeek.days.length - 1
        ? coachWeek.days[todayIndex + 1]
        : coachWeek.days.first;
    final keyTomorrow = nextDay.workouts.any((w) => w.isKeySession);
    final tomorrowSlots = nextDay.slots.isEmpty
        ? nextDay.workouts
              .map(
                (workout) => CoachWorkoutSlot(
                  partOfDay: CoachDayPart.afternoon,
                  workout: workout,
                ),
              )
              .toList()
        : nextDay.slots;
    final tomorrowHeadline = tomorrowSlots.isEmpty
        ? nextDay.title
        : tomorrowSlots
              .map(
                (slot) =>
                    '${slot.partOfDay.displayName.toLowerCase()}: ${slot.workout.title}',
              )
              .join(' | ');
    final title = keyTomorrow
        ? 'Tomorrow carries meaningful training value.'
        : 'Tomorrow is mostly about rhythm and absorbability.';
    final body = keyTomorrow
        ? 'The next day includes a higher-signal session, so what you do after today should make that workout easier to execute cleanly. Tomorrow is built as: $tomorrowHeadline.'
        : 'The next day is not supposed to be dramatic. Its job is to keep the block stable and reduce unnecessary cost. Tomorrow is built as: $tomorrowHeadline.';

    final cues = <String>[
      if (keyTomorrow)
        'Protect sleep, fueling, and emotional calm tonight so tomorrow does not inherit cleanup from today.'
      else
        'Do not overreact tonight. A calm, boring evening usually helps the next easy day do its real job.',
      if (recommendation.action == CoachRecommendationAction.recover ||
          recommendation.action == CoachRecommendationAction.swap)
        'After a compromised day, tomorrow should feel like a clean re-entry, not a compensation day.',
      if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70)
        'Tomorrow will feel more trustworthy if basic fueling and hydration are already handled before training starts.',
      'Planned focus: ${nextDay.title.toLowerCase()} - ${nextDay.subtitle.toLowerCase()}',
    ];

    return CoachTomorrowPreview(
      title: title,
      body: body,
      cues: cues.take(3).toList(),
    );
  }

  List<CoachScenarioRule> buildScenarioRules({
    required CoachTodayRecommendation recommendation,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final rules = <CoachScenarioRule>[
      const CoachScenarioRule(
        scenario: 'If the warm-up already feels wrong',
        response:
            'Downgrade in the first 10-15 minutes instead of waiting for proof through suffering. Early restraint usually saves more of the week.',
      ),
      const CoachScenarioRule(
        scenario: 'If a session gets missed completely',
        response:
            'Do not try to paste it onto the next hard day. Save the next key session and let the missed work stay missed unless the coach explicitly rebuilds around it.',
      ),
    ];

    if (recommendation.action == CoachRecommendationAction.execute) {
      rules.add(
        const CoachScenarioRule(
          scenario: 'If today feels surprisingly great',
          response:
              'Keep the session clean and finish on script. Extra work done from excitement usually steals from tomorrow more than it adds to the block.',
        ),
      );
    } else {
      rules.add(
        const CoachScenarioRule(
          scenario: 'If today feels slightly better than expected',
          response:
              'Move up only one step, not all the way back to the original plan. The goal is better signal, not emotional overcorrection.',
        ),
      );
    }

    if (snapshot.fatigueScore >= 72 ||
        (weekSummary != null && weekSummary.completionRate < 0.65)) {
      rules.add(
        const CoachScenarioRule(
          scenario: 'If the week starts unraveling',
          response:
              'Shrink the plan back to one key session, one long anchor, and one real recovery day. Save the spine of the week before you save volume.',
        ),
      );
    }

    return rules.take(4).toList();
  }

  CoachTrendSnapshot buildTrendSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final readinessTrend = recommendation.effectiveReadiness >= 75
        ? 'Readiness is trending supportive.'
        : recommendation.effectiveReadiness >= 58
        ? 'Readiness is usable but not generous.'
        : 'Readiness is trending protective.';

    final loadBalance = snapshot.acuteLoad <= snapshot.chronicLoad
        ? 'Load balance is under control.'
        : snapshot.fatigueScore >= 72
        ? 'Acute load is running ahead of absorbability.'
        : 'Load is elevated but still manageable if execution stays disciplined.';

    final consistencyTrend = weekSummary == null
        ? (snapshot.consistencyDays >= 4
              ? 'Consistency trend is promising.'
              : 'Consistency trend is still fragile.')
        : weekSummary.completionRate >= 0.8
        ? 'Consistency trend is reinforcing the block.'
        : weekSummary.completionRate >= 0.6
        ? 'Consistency trend is mixed.'
        : 'Consistency trend is unstable.';

    final summary =
        '$readinessTrend $loadBalance $consistencyTrend The coach should read these together, not as isolated scores.';

    return CoachTrendSnapshot(
      readinessTrend: readinessTrend,
      loadBalance: loadBalance,
      consistencyTrend: consistencyTrend,
      summary: summary,
    );
  }

  CoachDataAudit buildDataAudit({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var coverageScore = 36;
    final reliableSignals = <String>[
      'Recent training history: ${snapshot.recentSessions} sessions are available to anchor the coach.',
      'Baseline load context is visible through readiness ${snapshot.readinessScore}/100 and fatigue ${snapshot.fatigueScore}/100.',
    ];
    final precisionBlockers = <String>[];

    if (snapshot.hasHeartRateData) {
      coverageScore += 14;
      reliableSignals.add(
        'Heart-rate data is present, so aerobic control and drift calls are more trustworthy.',
      );
    } else {
      precisionBlockers.add(
        'Missing heart-rate data makes it harder to tell whether easy work is actually staying easy.',
      );
    }

    if (snapshot.hasPowerData || snapshot.thresholdPaceSeconds != null) {
      coverageScore += 12;
      reliableSignals.add(
        snapshot.hasPowerData
            ? 'Power calibration is available for cleaner intensity translation.'
            : 'Threshold pace calibration gives the coach a usable intensity anchor.',
      );
    } else {
      precisionBlockers.add(
        'There is no strong calibration workout yet, so quality-session precision is still capped.',
      );
    }

    if (snapshot.nutritionScore > 0 || snapshot.hydrationScore > 0) {
      coverageScore += 10;
      reliableSignals.add(
        'Fueling and hydration signals are available, so the coach can judge absorbability with more context.',
      );
    } else {
      precisionBlockers.add(
        'Fueling is mostly invisible right now, which weakens recovery and long-session decision quality.',
      );
    }

    if (checkIn != null) {
      coverageScore += 12;
      reliableSignals.add(
        'A same-day readiness check-in gives the coach a direct subjective signal instead of pure inference.',
      );
    } else {
      precisionBlockers.add(
        'No same-day check-in means today is being coached from load patterns more than from how you actually feel.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate >= 0.6) {
      coverageScore += 10;
      reliableSignals.add(
        'Post-workout review coverage is solid enough to learn from execution, not just completion.',
      );
    } else {
      precisionBlockers.add(
        'Low review coverage hides whether sessions were well executed, merely survived, or mis-paced.',
      );
    }

    if (snapshot.recentSessions < 6) {
      coverageScore -= 8;
      precisionBlockers.add(
        'The recent sample is still small, so trends can flip too quickly on a single unusual session.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover &&
        !(checkIn?.feelsIll ?? false) &&
        !(checkIn?.hasPain ?? false) &&
        snapshot.fatigueScore < 70) {
      precisionBlockers.add(
        'The conservative recommendation is partly protective because symptom certainty is limited.',
      );
    }

    final clamped = coverageScore.clamp(18, 98).toInt();
    final qualityLabel = switch (clamped) {
      >= 80 => 'High precision',
      >= 62 => 'Good enough',
      >= 45 => 'Developing',
      _ => 'Needs more signal',
    };

    return CoachDataAudit(
      qualityLabel: qualityLabel,
      coverageScore: clamped,
      reliableSignals: reliableSignals.take(4).toList(),
      precisionBlockers: precisionBlockers.take(5).toList(),
    );
  }

  List<CoachLoggingPriority> buildLoggingPriorities({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachDataAudit audit,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final priorities = <CoachLoggingPriority>[];

    if (checkIn == null) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Today',
          title: 'Log the readiness check-in before the next key session',
          body:
              'Sleep, soreness, stress, motivation, pain, and illness flags are the fastest way to turn generic load logic into a real coaching decision.',
        ),
      );
    }

    if (!snapshot.hasHeartRateData) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Sensor',
          title: 'Capture heart-rate data on easy and long runs',
          body:
              'That is the cleanest upgrade for spotting drift, fake easy days, and rising fatigue before it becomes a bad week.',
        ),
      );
    }

    if (!snapshot.hasPowerData && snapshot.thresholdPaceSeconds == null) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Calibration',
          title: 'Log one clean threshold-style session',
          body:
              'A single well-paced benchmark gives the coach a real anchor for intensity instead of relying mostly on generic progression rules.',
        ),
      );
    }

    if (snapshot.nutritionScore <= 0 || snapshot.hydrationScore <= 0) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Fuel',
          title: 'Track fueling and hydration around demanding days',
          body:
              'When the coach cannot see how you fueled, it is much harder to separate poor readiness from simple underfueling.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Review',
          title: 'Complete post-workout reviews on key sessions',
          body:
              'Execution notes are where the coach learns whether the plan worked, not just whether the workout was checked off.',
        ),
      );
    }

    if (snapshot.recentSessions < 6) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Base',
          title: 'Build two steady weeks of logged training',
          body:
              'Right now the engine still needs a bigger recent sample before trend calls can become truly stable.',
        ),
      );
    }

    if (audit.coverageScore < 50 &&
        recommendation.action != CoachRecommendationAction.recover) {
      priorities.add(
        const CoachLoggingPriority(
          label: 'Trust',
          title: 'Improve signal quality before chasing extra complexity',
          body:
              'The next performance gain comes more from cleaner inputs than from adding more workouts or more aggressive adjustments.',
        ),
      );
    }

    return priorities.take(4).toList();
  }

  CoachReplanWatch buildReplanWatch({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeek coachWeek,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var riskScore = 26;
    final holdSteadyReasons = <String>[];
    final replanTriggers = <String>[];

    if (recommendation.action == CoachRecommendationAction.execute &&
        recommendation.effectiveReadiness >= 68) {
      riskScore -= 6;
      holdSteadyReasons.add(
        'Today still looks coachable without rebuilding the whole week. Execution discipline is more valuable than fresh complexity.',
      );
    }

    if (snapshot.acuteLoad <= snapshot.chronicLoad + 8) {
      riskScore -= 4;
      holdSteadyReasons.add(
        'Load is not obviously running away from absorbability, so the week still has a stable backbone.',
      );
    } else {
      riskScore += 12;
      replanTriggers.add(
        'Acute load is starting to outrun the chronic base, which raises the cost of keeping the original density.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate >= 0.75) {
      riskScore -= 4;
      holdSteadyReasons.add(
        'Recent execution is still good enough that the current structure deserves a chance to keep working.',
      );
    } else if (weekSummary != null && weekSummary.completionRate < 0.55) {
      riskScore += 14;
      replanTriggers.add(
        'Completion is breaking down, so the problem is no longer one bad day. The weekly structure itself may need simplification.',
      );
    }

    if ((checkIn?.hasPain ?? false) || (checkIn?.feelsIll ?? false)) {
      riskScore += 18;
      replanTriggers.add(
        'Pain or illness signal present: this is the kind of context change that should beat schedule loyalty.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      holdSteadyReasons.add(
        'Consistency is still alive, which means the coach can often rescue quality by trimming, not by rebuilding from scratch.',
      );
    } else {
      riskScore += 8;
      replanTriggers.add(
        'Consistency is fragile enough that the week may need fewer moving parts and a simpler target.',
      );
    }

    final keySessionCount = coachWeek.days
        .expand((day) => day.workouts)
        .where(
          (workout) =>
              workout.isKeySession ||
              workout.title.toLowerCase().contains('tempo') ||
              workout.title.toLowerCase().contains('interval') ||
              workout.title.toLowerCase().contains('long'),
        )
        .length;
    if (keySessionCount >= 3 &&
        recommendation.action != CoachRecommendationAction.execute) {
      riskScore += 8;
      replanTriggers.add(
        'The week contains multiple key demands, so one compromised day can justify shifting structure instead of forcing continuity.',
      );
    }

    if (holdSteadyReasons.isEmpty) {
      holdSteadyReasons.add(
        'There is still enough structure in place that the first response should be trimming or swapping, not rebuilding on emotion.',
      );
    }

    if (replanTriggers.isEmpty) {
      replanTriggers.add(
        'A real replan becomes justified if symptom severity rises, execution keeps slipping, or the next key day would need to be forced.',
      );
    }

    final clamped = riskScore.clamp(8, 96).toInt();
    final stabilityLabel = switch (clamped) {
      < 30 => 'Stable week',
      < 50 => 'Watch closely',
      < 70 => 'Replan likely',
      _ => 'Replan now',
    };

    return CoachReplanWatch(
      stabilityLabel: stabilityLabel,
      replanRiskScore: clamped,
      holdSteadyReasons: holdSteadyReasons.take(4).toList(),
      replanTriggers: replanTriggers.take(4).toList(),
    );
  }

  List<CoachAdaptationOpportunity> buildAdaptationOpportunities({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final opportunities = <CoachAdaptationOpportunity>[];

    if (recommendation.action == CoachRecommendationAction.execute &&
        recommendation.effectiveReadiness >= 76) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Upgrade',
          title: 'Let quality stay clean instead of adding more',
          body:
              'The main opportunity is not more volume today. It is executing the key work with restraint so the adaptation actually lands.',
        ),
      );
    }

    if ((weekSummary == null || weekSummary.reviewRate < 0.6) &&
        snapshot.recentSessions >= 4) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Review',
          title: 'Turn more sessions into learning signal',
          body:
              'Better post-workout reviews would improve the coach faster than adding another hard session because the engine still lacks execution truth.',
        ),
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Fuel',
          title: 'Unlock absorbability through better fueling support',
          body:
              'The next step up is likely nutritional, not structural. Cleaner fueling will make hard days more repeatable and recovery more honest.',
        ),
      );
    }

    if (profile.injurySensitive &&
        recommendation.action != CoachRecommendationAction.execute) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Protect',
          title: 'Bias toward durability over heroic continuity',
          body:
              'For an injury-sensitive athlete, the best adaptation opportunity is often preserving rhythm with lower mechanical cost rather than forcing the original session.',
        ),
      );
    }

    if (snapshot.hasHeartRateData &&
        snapshot.consistencyDays >= 4 &&
        recommendation.effectiveFatigue < 60) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Precision',
          title: 'Use the current stability to sharpen pacing discipline',
          body:
              'You have enough signal and enough consistency right now to make execution quality more precise, especially on aerobic and threshold work.',
        ),
      );
    }

    if (opportunities.isEmpty) {
      opportunities.add(
        const CoachAdaptationOpportunity(
          label: 'Base',
          title: 'Protect routine and gather cleaner signal',
          body:
              'This is not the moment for aggressive upgrading. The highest-value move is to stabilize the week and give the coach better evidence.',
        ),
      );
    }

    return opportunities.take(4).toList();
  }

  CoachPlanStability buildPlanStability({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    required CoachReplanWatch replanWatch,
  }) {
    final stabilizers = <String>[
      if (snapshot.consistencyDays >= 4)
        'Recent consistency gives the week enough rhythm that small setbacks do not automatically require a rebuild.',
      if (snapshot.acuteLoad <= snapshot.chronicLoad + 8)
        'Load is close enough to the chronic base that the plan can still be absorbed with disciplined execution.',
      if (weekSummary == null || weekSummary.completionRate >= 0.7)
        'Execution has not collapsed, so the current structure still deserves to be protected.',
      if (recommendation.action == CoachRecommendationAction.execute)
        'The current daily call still supports normal execution, which keeps the weekly spine intact.',
    ];

    final fragilities = <String>[
      if (snapshot.fatigueScore >= 72)
        'High fatigue makes even a well-built week brittle because one extra push can change the whole cost profile.',
      if (weekSummary != null && weekSummary.reviewRate < 0.5)
        'Low review coverage reduces the coachs ability to detect whether the week is working or just being survived.',
      if (recommendation.action == CoachRecommendationAction.swap ||
          recommendation.action == CoachRecommendationAction.recover)
        'Once the coach is already protecting today, the margin for keeping the whole week unchanged gets smaller.',
      if (replanWatch.replanRiskScore >= 55)
        'Multiple instability signals are stacking at once, so stubbornly preserving the original order may cost more than a measured rebuild.',
    ];

    if (stabilizers.isEmpty) {
      stabilizers.add(
        'The current plan still has at least a minimal backbone, but it needs disciplined day-to-day decisions to stay useful.',
      );
    }

    if (fragilities.isEmpty) {
      fragilities.add(
        'The main fragility right now is overreacting to normal training noise instead of waiting for real evidence that the structure has stopped working.',
      );
    }

    final headline = replanWatch.replanRiskScore < 40
        ? 'The current week is stable enough to protect.'
        : replanWatch.replanRiskScore < 65
        ? 'The current week is workable, but only if decisions stay disciplined.'
        : 'The current week is becoming fragile and may need structural change.';

    final summary =
        '$headline The coach should separate normal day-to-day noise from actual evidence that the week has stopped being absorbable.';

    return CoachPlanStability(
      headline: headline,
      summary: summary,
      stabilizers: stabilizers.take(4).toList(),
      fragilities: fragilities.take(4).toList(),
    );
  }

  CoachWeeklyStrategyMemo buildWeeklyStrategyMemo({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final mustWinMoments = <String>[
      'Protect the ${coachWeek.phase.displayName.toLowerCase()} phase objective: ${_focusForPhase(coachWeek.phase).toLowerCase()}',
      if (recommendation.action == CoachRecommendationAction.execute)
        'Win the next key session through control, not by adding extras when the day feels good.'
      else
        'Win the week by honoring the current coach call instead of trying to force the original script back into place.',
      if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70)
        'Treat fueling and hydration as part of the workout, because absorbability is one of the biggest leverage points this week.',
      if (weekSummary == null || weekSummary.reviewRate < 0.6)
        'Capture at least one honest post-workout review from a key session so the coach learns from execution, not assumptions.',
    ];

    final avoidableMistakes = <String>[
      'Do not convert easy days into gray-zone work just because motivation is high or pace feels cheap.',
      if (recommendation.action != CoachRecommendationAction.execute)
        'Do not chase missed work by stacking it on top of the next demanding day.',
      if (coachWeek.phase == CoachPhase.taper ||
          coachWeek.phase == CoachPhase.race)
        'Do not confuse freshness with lost fitness. This phase rewards restraint more than extra training.',
      if (profile.injurySensitive)
        'Do not negotiate with pain signals just because the calendar says the session matters.',
      if (snapshot.fatigueScore >= 72)
        'Do not spend the week trying to prove toughness when the real requirement is to lower cost.',
    ];

    final headline = switch (coachWeek.phase) {
      CoachPhase.reset => 'Stabilize the floor before chasing growth.',
      CoachPhase.base => 'Make boring consistency the weekly win.',
      CoachPhase.build =>
        'Convert fitness into durable work, not random hardness.',
      CoachPhase.peak => 'Protect quality and freshness at the same time.',
      CoachPhase.taper => 'Remove noise so sharpness can show up.',
      CoachPhase.race => 'Arrive calm, fueled, and mechanically simple.',
      CoachPhase.transition => 'Let recovery become productive again.',
    };

    final summary =
        '$headline The point of this week is not to win every session. It is to win the handful of decisions that determine whether the block keeps moving forward.';

    return CoachWeeklyStrategyMemo(
      headline: headline,
      summary: summary,
      mustWinMoments: mustWinMoments.take(4).toList(),
      avoidableMistakes: avoidableMistakes.take(4).toList(),
    );
  }

  List<CoachPhaseGuardrail> buildPhaseGuardrails({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
  }) {
    final phase = coachWeek.phase;
    final guardrails = <CoachPhaseGuardrail>[
      CoachPhaseGuardrail(
        title: 'Primary job of this phase',
        body: _focusForPhase(phase),
      ),
      CoachPhaseGuardrail(
        title: 'What not to overdo',
        body: switch (phase) {
          CoachPhase.reset =>
            'Do not overfill the week. Recovery rhythm and tissue confidence matter more than volume right now.',
          CoachPhase.base =>
            'Do not make the base phase exciting by turning easy work into medium-hard work.',
          CoachPhase.build =>
            'Do not let intensity spread everywhere. Build works only if hard days stay specific and easy days stay easy.',
          CoachPhase.peak =>
            'Do not spend freshness just because fitness feels high. Peak phase is fragile when ego starts freelancing.',
          CoachPhase.taper =>
            'Do not panic-add training to compensate for reduced volume. The goal is arrival, not reassurance.',
          CoachPhase.race =>
            'Do not create new stress with experiments, last-minute gear changes, or overcomplicated decisions.',
          CoachPhase.transition =>
            'Do not rush back into structure before energy and motivation have actually come back.',
        },
      ),
      CoachPhaseGuardrail(
        title: 'Coach bias this week',
        body: recommendation.action == CoachRecommendationAction.execute
            ? 'The coach bias is to preserve structure and ask for cleaner execution.'
            : 'The coach bias is to protect absorbability first and rebuild only what the body can really use.',
      ),
    ];

    if (profile.injurySensitive || snapshot.fatigueScore >= 72) {
      guardrails.add(
        const CoachPhaseGuardrail(
          title: 'Durability guardrail',
          body:
              'Mechanical and recovery cost matter as much as session quality this week. A technically smaller session can still be the smarter one.',
        ),
      );
    }

    return guardrails.take(4).toList();
  }

  CoachRaceReadinessSnapshot buildRaceReadinessSnapshot({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    var score = 34;
    final supportingSignals = <String>[];
    final missingPieces = <String>[];

    if (snapshot.predictedRace != null || profile.targetDate != null) {
      score += 12;
      supportingSignals.add(
        'There is a real race target on the board, so specificity can be judged against something concrete.',
      );
    } else {
      missingPieces.add(
        'No clear target event is set yet, so readiness is being judged more generally than specifically.',
      );
    }

    if (snapshot.goalPace != null || snapshot.predictedRaceTime != null) {
      score += 12;
      supportingSignals.add(
        'The coach has a pace or time benchmark, which sharpens readiness judgments beyond vague fitness feel.',
      );
    } else {
      missingPieces.add(
        'A stronger race benchmark would make readiness calls much more precise.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      score += 10;
      supportingSignals.add(
        'Recent consistency supports transfer of fitness into race execution.',
      );
    } else {
      missingPieces.add(
        'Consistency is still too uneven for race confidence to feel fully trustworthy.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      score += 8;
      supportingSignals.add(
        'Fueling support is helping the training look race-ready rather than under-supported.',
      );
    } else {
      missingPieces.add(
        'Fueling support is still a limiter, which matters because race readiness is more than raw fitness.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 10;
      supportingSignals.add(
        'Execution quality suggests the athlete is turning the plan into usable performance instead of just accumulating sessions.',
      );
    } else if (weekSummary != null) {
      missingPieces.add(
        'Execution quality is still too mixed to call readiness confidently.',
      );
    }

    if (recommendation.effectiveReadiness >= 72 &&
        recommendation.effectiveFatigue <= 66) {
      score += 10;
      supportingSignals.add(
        'Current readiness is supportive enough that performance can show up if execution stays disciplined.',
      );
    } else if (recommendation.effectiveFatigue >= 72) {
      missingPieces.add(
        'Fatigue is still too expensive right now to call the athlete fully race-ready.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      score += 6;
      supportingSignals.add(
        'The plan is already moving into race-specific timing, where freshness matters more directly.',
      );
    }

    final readinessScore = score.clamp(20, 96).toInt();
    final readinessLabel = switch (readinessScore) {
      >= 82 => 'Race-ready',
      >= 68 => 'Moving well',
      >= 52 => 'Building toward readiness',
      _ => 'Foundation first',
    };

    final summary =
        '$readinessLabel: the athlete is not judged only by fitness, but by whether fitness, freshness, execution, and support are lining up at the same time.';

    return CoachRaceReadinessSnapshot(
      readinessLabel: readinessLabel,
      readinessScore: readinessScore,
      summary: summary,
      supportingSignals: supportingSignals.take(4).toList(),
      missingPieces: missingPieces.take(4).toList(),
    );
  }

  CoachFreshnessBudget buildFreshnessBudget({
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    var reserveScore = 58;
    final protectMoments = <String>[];
    final leakRisks = <String>[];
    final keyDays = coachWeek.days
        .where((day) => day.workouts.any((workout) => workout.isKeySession))
        .toList();

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      reserveScore += 10;
      protectMoments.add(
        'This phase rewards freshness directly, so sleep, fueling, and emotional calm before key days matter more than sneaking in extra work.',
      );
    }

    if (snapshot.fatigueScore >= 72) {
      reserveScore -= 12;
      leakRisks.add(
        'Baseline fatigue is already high, so freshness can leak from even small acts of impatience this week.',
      );
    } else {
      protectMoments.add(
        'Current fatigue is manageable enough that good restraint can keep key sessions feeling protected rather than expensive.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      protectMoments.add(
        'Today does not need emotional overcorrection. Keeping the planned cost clean protects freshness better than adding volume.',
      );
    } else {
      reserveScore -= 8;
      leakRisks.add(
        'A protective coach call means freshness is already under some pressure, so forcing continuity would spend reserve too quickly.',
      );
    }

    if (keyDays.length >= 2) {
      protectMoments.add(
        'There are ${keyDays.length} key-session days in this week, so the 24 hours before them should stay quieter than the rest of the calendar.',
      );
      leakRisks.add(
        'Stacking non-essential strain before key days is the fastest way to make the week look full but feel flat.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate < 0.6) {
      reserveScore -= 6;
      leakRisks.add(
        'Low completion usually means the athlete is already paying hidden freshness costs outside the visible plan.',
      );
    }

    final clamped = reserveScore.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 76 => 'Freshness reserve is in a healthy place.',
      >= 58 => 'Freshness reserve is usable, but it needs protection.',
      >= 40 => 'Freshness reserve is thin.',
      _ => 'Freshness reserve is at risk.',
    };

    if (protectMoments.isEmpty) {
      protectMoments.add(
        'The simplest way to preserve reserve is to keep easy days emotionally easy and avoid adding invisible cost between sessions.',
      );
    }
    if (leakRisks.isEmpty) {
      leakRisks.add(
        'The main leak risk is spending freshness on unnecessary extra work instead of saving it for the sessions that actually define the week.',
      );
    }

    return CoachFreshnessBudget(
      headline: headline,
      reserveScore: clamped,
      protectMoments: protectMoments.take(4).toList(),
      leakRisks: leakRisks.take(4).toList(),
    );
  }

  List<CoachKeySessionMapEntry> buildKeySessionMap({
    required CoachWeek coachWeek,
  }) {
    final keyDays = coachWeek.days
        .where((day) => day.workouts.any((workout) => workout.isKeySession))
        .toList();

    if (keyDays.isEmpty) {
      return const [
        CoachKeySessionMapEntry(
          label: 'Anchor',
          title: 'No explicit key session this week',
          role:
              'This looks like a lighter or support-oriented week where rhythm, recovery, and technical cleanliness matter more than a single headline workout.',
          protectionRule:
              'Protect consistency and resist inventing extra intensity just because the week feels less dramatic.',
        ),
      ];
    }

    return keyDays.take(4).map((day) {
      final primary = day.workouts.firstWhere(
        (workout) => workout.isKeySession,
        orElse: () => day.workouts.first,
      );
      return CoachKeySessionMapEntry(
        label: DateFormat('EEE').format(day.date),
        title: primary.title,
        role: primary.objective,
        protectionRule:
            'Protect this day by keeping the lead-in calm and refusing to turn the previous day into leftover compensation.',
      );
    }).toList();
  }

  CoachLoadDistributionSnapshot buildLoadDistributionSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
  }) {
    final highDays = coachWeek.days
        .where(
          (day) =>
              day.strain == CoachStrain.high || day.strain == CoachStrain.peak,
        )
        .length;
    final lowDays = coachWeek.days
        .where(
          (day) =>
              day.strain == CoachStrain.off || day.strain == CoachStrain.low,
        )
        .length;
    final moderateDays = coachWeek.days
        .where((day) => day.strain == CoachStrain.moderate)
        .length;

    final loadCalls = <String>[
      'Weekly strain shape: $highDays high/peak day(s), $moderateDays moderate day(s), $lowDays low/off day(s).',
      if (highDays <= 2)
        'The week keeps hard stress reasonably concentrated instead of smearing intensity across every day.'
      else
        'The week carries multiple demanding days, so the easy slots need to stay genuinely easy to keep the structure honest.',
      if (snapshot.acuteLoad > snapshot.chronicLoad)
        'Acute load is currently ahead of chronic load, which makes distribution discipline more important than normal.'
      else
        'Load is close enough to the base that good distribution should be absorbable if execution stays clean.',
    ];

    final rebalancingIdeas = <String>[
      if (recommendation.action != CoachRecommendationAction.execute)
        'Use the current coach call to remove cost from the edges of the week before you consider rewriting the center.',
      if (highDays >= 3)
        'If the week starts feeling crowded, trim a moderate day before touching the true key session day.',
      if (lowDays <= 1)
        'There may not be enough visible low-cost space in the week, so recovery has to be protected on purpose.',
      if (moderateDays >= 3)
        'Watch for too many middle-cost days. They often create fatigue without providing a clear adaptation return.',
    ];

    if (rebalancingIdeas.isEmpty) {
      rebalancingIdeas.add(
        'The current distribution is reasonably clean. The highest-value move is to execute it faithfully rather than make it busier.',
      );
    }

    final headline = highDays <= 2 && lowDays >= 2
        ? 'The weekly load shape is fairly clean.'
        : 'The weekly load shape needs deliberate discipline.';

    return CoachLoadDistributionSnapshot(
      headline: headline,
      loadCalls: loadCalls.take(4).toList(),
      rebalancingIdeas: rebalancingIdeas.take(4).toList(),
    );
  }

  CoachConfidencePulse buildConfidencePulse({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 52;
    final builders = <String>[];
    final drains = <String>[];

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 14;
      builders.add(
        'Execution quality is supporting trust in the process, not just adding completed boxes.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score -= 12;
      drains.add(
        'Mixed execution is making the week feel less trustworthy, even before fitness becomes the issue.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      score += 8;
      builders.add(
        'The current coach call still supports normal training, which helps confidence stay calm instead of defensive.',
      );
    } else {
      score -= 8;
      drains.add(
        'A protective coach call can feel like lost momentum if it is not reframed as intelligent control.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      score += 8;
      builders.add(
        'Recent consistency gives the athlete something real to trust beyond mood swings from one session.',
      );
    } else {
      score -= 6;
      drains.add(
        'Low recent consistency makes confidence easier to shake because the block still feels fragile.',
      );
    }

    if (checkIn != null && checkIn.motivation >= 4) {
      score += 6;
      builders.add(
        'Motivation is still present, which gives the coach something to work with emotionally.',
      );
    }
    if (checkIn != null && (checkIn.hasPain || checkIn.feelsIll)) {
      score -= 10;
      drains.add(
        'Pain or illness signals naturally drain confidence because they change what “normal” training even means.',
      );
    }

    final clamped = score.clamp(22, 94).toInt();
    final label = switch (clamped) {
      >= 80 => 'Stable confidence',
      >= 64 => 'Usable confidence',
      >= 48 => 'Fragile confidence',
      _ => 'Confidence rebuild needed',
    };
    final summary =
        '$label: the coach should protect trust in the process, especially when one bad day tries to rewrite the whole story of the block.';

    if (builders.isEmpty) {
      builders.add(
        'Confidence will rebuild fastest through one clean, ordinary session done on script rather than through a heroic correction.',
      );
    }
    if (drains.isEmpty) {
      drains.add(
        'The main confidence risk right now is overreacting emotionally to normal training variability.',
      );
    }

    return CoachConfidencePulse(
      confidenceLabel: label,
      confidenceScore: clamped,
      summary: summary,
      confidenceBuilders: builders.take(4).toList(),
      confidenceDrains: drains.take(4).toList(),
    );
  }

  CoachRecoveryLadder buildRecoveryLadder({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeek coachWeek,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final primaryKey = coachWeek.days
        .expand((day) => day.workouts)
        .firstWhere(
          (workout) => workout.isKeySession,
          orElse: () =>
              coachWeek.days.first.workouts.firstOrNull ??
              const CoachWorkout(
                id: 'fallback',
                title: 'Easy support',
                sport: 'General',
                type: TrainingType.recovery,
                duration: Duration(minutes: 30),
                distanceKm: null,
                intensityLabel: 'Easy',
                strain: CoachStrain.low,
                isKeySession: false,
                objective: 'Keep rhythm',
                structure: 'Move easily.',
                executionCue: 'Stay relaxed.',
                fueling: 'Normal fueling.',
                fallback: 'Walk instead.',
              ),
        );

    final headline = recommendation.action == CoachRecommendationAction.execute
        ? 'Use the ladder only if the day starts degrading.'
        : 'The ladder gives you a controlled way back instead of an all-or-nothing reaction.';

    final stepDownOptions = <String>[
      'Step 1: Keep the session objective, but trim the final 10-15% of total load.',
      'Step 2: Convert ${primaryKey.title.toLowerCase()} into controlled aerobic work with clean mechanics and no emotional chasing.',
      'Step 3: Replace the session with easy movement plus mobility if the body is absorbing cost worse than expected.',
      'Step 4: Use full rest and recovery support if symptoms, pain, or mounting fatigue make even the easy option look expensive.',
    ];

    final returnRules = <String>[
      'Return to normal flow only after one session feels mechanically normal again, not just mentally urgent.',
      if (weekSummary != null && weekSummary.completionRate < 0.6)
        'After a shaky week, the first win is restoring rhythm, not instantly restoring total volume.',
      if (snapshot.fatigueScore >= 72)
        'When baseline fatigue is high, one decent day is not proof that the whole week is suddenly cheap again.',
      'A clean next session is a stronger recovery signal than a bravely messy one.',
    ];

    return CoachRecoveryLadder(
      headline: headline,
      stepDownOptions: stepDownOptions,
      returnToFlowRules: returnRules.take(4).toList(),
    );
  }

  CoachSupportPressureSnapshot buildSupportPressureSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final wins = <String>[];
    final leaks = <String>[];

    if (snapshot.nutritionScore >= 70) {
      wins.add(
        'Nutrition support is helping the week instead of quietly making quality days feel more costly.',
      );
    } else {
      leaks.add(
        'Nutrition support is still leaking value from the block by making readiness and recovery less trustworthy.',
      );
    }

    if (snapshot.hydrationScore >= 70) {
      wins.add(
        'Hydration support is stable enough that it should not be distorting training feel too much.',
      );
    } else {
      leaks.add(
        'Hydration support is lagging, which can make pacing, mood, and session control look worse than they really are.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate >= 0.6) {
      wins.add(
        'Review coverage is giving the coach useful truth about how training actually felt.',
      );
    } else {
      leaks.add(
        'Low review coverage means support problems may stay hidden behind completion alone.',
      );
    }

    if (checkIn != null && checkIn.sleepQuality >= 4) {
      wins.add(
        'Sleep signal is helping support the week rather than forcing the coach to guess around fatigue.',
      );
    } else if (checkIn != null && checkIn.sleepQuality <= 2) {
      leaks.add(
        'Poor sleep is increasing support pressure and can make otherwise reasonable training feel disproportionately hard.',
      );
    }

    final headline = leaks.length <= 1
        ? 'Support load looks mostly under control.'
        : 'Support quality is putting real pressure on the block.';

    if (wins.isEmpty) {
      wins.add(
        'The easiest support win would be making meals, hydration, and sleep more predictable around key days.',
      );
    }
    if (leaks.isEmpty) {
      leaks.add(
        'The main remaining support risk is becoming casual with the basics once the week starts feeling better.',
      );
    }

    return CoachSupportPressureSnapshot(
      headline: headline,
      supportWins: wins.take(4).toList(),
      supportLeaks: leaks.take(4).toList(),
    );
  }

  List<CoachFrictionMapItem> buildFrictionMap({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot snapshot,
    required CoachWeek coachWeek,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final items = <CoachFrictionMapItem>[
      CoachFrictionMapItem(
        label: 'Schedule',
        title: 'Quality anchors may be colliding with real life',
        body:
            'Quality day one sits on ${profile.workoutDayOne.fullName} and quality day two on ${profile.workoutDayTwo.fullName}. If those are chronically high-friction weekdays, the week keeps losing value in the same place.',
      ),
    ];

    if (profile.workoutDayOne == profile.workoutDayTwo) {
      items.add(
        const CoachFrictionMapItem(
          label: 'Compression',
          title: 'Two quality anchors are competing for the same slot',
          body:
              'That tends to compress stress and turn the week into recovery catch-up instead of useful progression.',
        ),
      );
    }

    if (profile.restDay == profile.longSessionDay) {
      items.add(
        const CoachFrictionMapItem(
          label: 'Architecture',
          title: 'Rest and long-session logic are fighting each other',
          body:
              'When the recovery day and the biggest demand conceptually compete, the whole weekly structure starts working against the user instead of with them.',
        ),
      );
    }

    if (snapshot.consistencyDays < 4 ||
        (weekSummary != null && weekSummary.completionRate < 0.65)) {
      items.add(
        const CoachFrictionMapItem(
          label: 'Rhythm',
          title: 'The plan may be harder to start than it is to finish',
          body:
              'When recent consistency is fragile, friction often appears before the workout even begins. Entry cost matters as much as training design.',
        ),
      );
    }

    if (coachWeek.days
            .where((day) => day.workouts.any((w) => w.isKeySession))
            .length >=
        3) {
      items.add(
        const CoachFrictionMapItem(
          label: 'Density',
          title: 'The week has multiple key demands',
          body:
              'That is not automatically bad, but it makes support and recovery discipline much less negotiable.',
        ),
      );
    }

    return items.take(4).toList();
  }

  CoachConsistencyRescueSnapshot buildConsistencyRescueSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final priorities = <String>[
      'Save one key session, one long anchor, and one true recovery day before you try to save total volume.',
      'Use the fallback version early. Rescue works better before frustration turns one compromised day into three.',
    ];

    final simplifiers = <String>[
      'Bias toward sessions that are easy to start and easy to finish well for the next 7-10 days.',
      'Shorten the edges of demanding days before touching the core objective of the week.',
    ];

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      priorities.add(
        'Close the review loop immediately after sessions so the next recommendation can get simpler, not fuzzier.',
      );
    }

    if (snapshot.consistencyDays < 4) {
      simplifiers.add(
        'Lower the start friction: prepare kit, time slot, and first 10 minutes so there is less room for negotiation.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      priorities.add(
        'After a bad-signal day, the rescue target is a clean re-entry tomorrow, not a heroic attempt to make today look normal.',
      );
    }

    final headline = (weekSummary != null && weekSummary.completionRate >= 0.75)
        ? 'Consistency is mostly intact, so rescue should stay small and precise.'
        : 'Consistency needs protection through simplification before progression.';

    return CoachConsistencyRescueSnapshot(
      headline: headline,
      rescuePriorities: priorities.take(4).toList(),
      simplifiers: simplifiers.take(4).toList(),
    );
  }

  List<CoachAutopilotCue> buildAutopilotCues({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeek coachWeek,
  }) {
    final cues = <CoachAutopilotCue>[
      const CoachAutopilotCue(
        trigger: 'When the warm-up feels uncertain',
        cue:
            'Stay with the plan only through the first 10-15 minutes, then downgrade one level if control still has not arrived.',
      ),
      const CoachAutopilotCue(
        trigger: 'When an easy day starts feeling exciting',
        cue:
            'Keep it easy anyway. Feeling good is a reason to preserve the next session, not to add surprise cost.',
      ),
    ];

    if (recommendation.action != CoachRecommendationAction.execute) {
      cues.add(
        const CoachAutopilotCue(
          trigger: 'When the day does not match the original script',
          cue:
              'Follow the coach call, not the calendar ego. Trim or swap early instead of proving toughness late.',
        ),
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      cues.add(
        const CoachAutopilotCue(
          trigger: 'Before a demanding session',
          cue:
              'Handle food and hydration first, then decide how aggressive the workout should be.',
        ),
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      cues.add(
        const CoachAutopilotCue(
          trigger: 'When taper energy feels strange',
          cue:
              'Do not spend freshness trying to reassure yourself. Preserve rhythm, not training volume.',
        ),
      );
    }

    return cues.take(4).toList();
  }

  CoachBlockMomentumSnapshot buildBlockMomentumSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 52;
    final tailwinds = <String>[];
    final headwinds = <String>[];

    if (snapshot.consistencyDays >= 4) {
      score += 10;
      tailwinds.add(
        'Recent consistency is giving the block a real runway instead of forcing progress to restart every few days.',
      );
    } else {
      score -= 10;
      headwinds.add(
        'Low recent consistency is making momentum fragile because the block keeps paying restart costs.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 12;
      tailwinds.add(
        'Execution quality is turning planned work into usable adaptation rather than just calendar activity.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score -= 12;
      headwinds.add(
        'Execution quality is leaking momentum because sessions are not landing cleanly enough to reinforce each other.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      score += 8;
      tailwinds.add(
        'Support quality is helping the block move forward instead of quietly draining recovery capacity.',
      );
    } else {
      score -= 8;
      headwinds.add(
        'Nutrition or hydration support is still slowing the block by making normal training feel more expensive than it should.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      score += 8;
      tailwinds.add(
        'The current daily signal still supports forward motion without needing structural protection today.',
      );
    } else {
      score -= 8;
      headwinds.add(
        'A protective coach call means the block needs controlled management today, not blind continuation.',
      );
    }

    if (checkIn != null && checkIn.hasPain) {
      score -= 10;
      headwinds.add(
        'Pain signal reduces momentum because durability now matters as much as planned progression.',
      );
    }

    final clamped = score.clamp(20, 94).toInt();
    final label = switch (clamped) {
      >= 80 => 'Strong momentum',
      >= 64 => 'Healthy momentum',
      >= 48 => 'Uneven momentum',
      _ => 'Momentum at risk',
    };
    final summary =
        '$label: the coach should judge momentum by whether good weeks keep reinforcing each other, not by whether one day felt impressive.';

    if (tailwinds.isEmpty) {
      tailwinds.add(
        'The best way to rebuild momentum is one clean week of repeatable work, not one oversized day.',
      );
    }
    if (headwinds.isEmpty) {
      headwinds.add(
        'The main momentum risk right now is spending energy on noise instead of protecting the few inputs that keep the block compounding.',
      );
    }

    return CoachBlockMomentumSnapshot(
      momentumLabel: label,
      momentumScore: clamped,
      summary: summary,
      tailwinds: tailwinds.take(4).toList(),
      headwinds: headwinds.take(4).toList(),
    );
  }

  List<CoachBenchmarkGap> buildBenchmarkGaps({
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final gaps = <CoachBenchmarkGap>[];

    if (snapshot.predictedRace == null || snapshot.predictedRaceTime == null) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'Race',
          title: 'A stronger race benchmark is still missing',
          body:
              'Without a live race estimate or recent benchmark, some pacing and progression decisions are still being inferred rather than calibrated.',
        ),
      );
    }

    if (!snapshot.hasHeartRateData) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'HR',
          title: 'Aerobic control benchmark is thin',
          body:
              'Missing heart-rate context makes it harder to distinguish true easy work from hidden moderate strain.',
        ),
      );
    }

    if (!snapshot.hasPowerData && snapshot.thresholdPaceSeconds == null) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'Threshold',
          title: 'Intensity anchor is still soft',
          body:
              'A cleaner threshold-style benchmark would make session targets and race guidance substantially more precise.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'Review',
          title: 'Execution truth is still incomplete',
          body:
              'The coach still lacks enough post-workout evidence to know whether benchmark sessions were absorbed, overcooked, or just survived.',
        ),
      );
    }

    if (checkIn == null) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'Readiness',
          title: 'Same-day readiness calibration is missing',
          body:
              'Without a direct same-day signal, the engine has to infer more of the decision from load history than from lived reality.',
        ),
      );
    }

    if (gaps.isEmpty) {
      gaps.add(
        const CoachBenchmarkGap(
          label: 'Signal',
          title: 'Benchmark coverage is reasonably healthy',
          body:
              'The current benchmark picture is good enough that the next gains come more from execution quality than from adding totally new metrics.',
        ),
      );
    }

    return gaps.take(4).toList();
  }

  List<CoachNextBestAction> buildNextBestActions({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    required CoachBlockMomentumSnapshot momentum,
    CoachDailyCheckIn? checkIn,
  }) {
    final actions = <CoachNextBestAction>[];

    if (checkIn == null) {
      actions.add(
        const CoachNextBestAction(
          label: 'Signal',
          title:
              'Log the next readiness check-in before the hard part of the day',
          body:
              'That is the fastest way to improve decision quality without changing the actual training plan.',
        ),
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      actions.add(
        const CoachNextBestAction(
          label: 'Protect',
          title: 'Follow the current coach call early, not late',
          body:
              'The next best move is to trim or swap before the session becomes costly, not after it already drifted off script.',
        ),
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      actions.add(
        const CoachNextBestAction(
          label: 'Support',
          title: 'Stabilize the first fueling and hydration decision',
          body:
              'The next gain likely comes from making support automatic enough that good training is actually absorbable.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      actions.add(
        const CoachNextBestAction(
          label: 'Feedback',
          title: 'Close the loop on one key session review',
          body:
              'One honest post-workout review will improve the next recommendation more than another generic insight card.',
        ),
      );
    }

    if (momentum.momentumScore < 58) {
      actions.add(
        const CoachNextBestAction(
          label: 'Momentum',
          title: 'Prioritize one clean, repeatable week over one ambitious day',
          body:
              'Momentum rebuilds through compounding, not through emotional catch-up attempts.',
        ),
      );
    }

    if (actions.isEmpty) {
      actions.add(
        const CoachNextBestAction(
          label: 'Execute',
          title: 'Keep the current week boring and precise',
          body:
              'The best action now is disciplined execution with no extra complexity, because the system already has enough signal to benefit from clean follow-through.',
        ),
      );
    }

    return actions.take(4).toList();
  }

  CoachDecisionDebtSnapshot buildDecisionDebtSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final debts = <String>[];
    final paydownMoves = <String>[];

    if (checkIn == null) {
      debts.add(
        'The coach is still carrying same-day uncertainty because readiness was not logged before the meaningful part of the day.',
      );
      paydownMoves.add(
        'Log the next readiness check-in before the next key session so the engine stops borrowing certainty from old data.',
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      debts.add(
        'The plan is carrying review debt because not enough finished sessions have been turned into learning signal.',
      );
      paydownMoves.add(
        'Close one key session review the same day it happens so the next recommendation has cleaner truth.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      debts.add(
        'Today is already asking for protection, which means delayed decisions will usually become more expensive decisions.',
      );
      paydownMoves.add(
        'Pay the decision early by trimming or swapping before the session drifts into damage control.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      debts.add(
        'Support debt is still present, so the plan keeps paying extra cost for decisions that should have been made around food and hydration.',
      );
      paydownMoves.add(
        'Make the first fueling and hydration decision automatic on demanding days so support stops draining execution quality.',
      );
    }

    if (debts.isEmpty) {
      debts.add(
        'Decision debt is currently low. The bigger risk now is overcomplicating the week when simple execution would be enough.',
      );
      paydownMoves.add(
        'Keep decisions boring and early. The best paydown move now is disciplined follow-through.',
      );
    }

    final headline = debts.length <= 1
        ? 'Decision debt is mostly under control.'
        : 'Unpaid small decisions are starting to cost the week.';

    return CoachDecisionDebtSnapshot(
      headline: headline,
      debts: debts.take(4).toList(),
      paydownMoves: paydownMoves.take(4).toList(),
    );
  }

  List<CoachSessionCostItem> buildSessionCostMap({
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
  }) {
    final items = <CoachSessionCostItem>[];
    for (final day in coachWeek.days) {
      for (final workout in day.workouts.where((w) => w.isKeySession).take(1)) {
        items.add(
          CoachSessionCostItem(
            label: DateFormat('EEE').format(day.date),
            title: workout.title,
            body: workout.strain == CoachStrain.peak
                ? 'This is one of the highest-cost sessions in the week. It earns protection from the 24 hours around it.'
                : 'This session carries meaningful adaptation value, so the hidden cost usually comes from what happens before and after it.',
          ),
        );
      }
    }

    if (items.isEmpty) {
      final day = coachWeek.days.first;
      items.add(
        CoachSessionCostItem(
          label: DateFormat('EEE').format(day.date),
          title: day.title,
          body:
              'This week is not built around one expensive centerpiece, so the main cost risk is turning support work into unnecessary strain.',
        ),
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      items.add(
        const CoachSessionCostItem(
          label: 'Today',
          title: 'Today has become a higher-cost decision point',
          body:
              'The session itself may not be maximal, but the cost of choosing too late is higher than normal because the coach is already signaling protection.',
        ),
      );
    }

    return items.take(4).toList();
  }

  CoachTaperShield buildTaperShield({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
  }) {
    final protectors = <String>[
      'Protect sleep, fueling, and emotional calm more aggressively than training volume when the week approaches a race or freshness-sensitive phase.',
      'Keep easy sessions easy enough that rhythm survives without spending freshness.',
    ];
    final saboteurs = <String>[
      'Do not chase reassurance through extra work. That is one of the fastest ways to turn fitness into tiredness.',
      'Do not let one strange-feeling taper day convince you that fitness has disappeared.',
    ];

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      protectors.add(
        'This is explicitly a freshness-first phase, so simple logistics and calm execution now matter more than additional stress.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      saboteurs.add(
        'Under-supporting food or hydration in taper/race-adjacent timing can make normal nerves and sharpness feel like a performance problem.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      saboteurs.add(
        'Ignoring a protective coach call late in the block is usually more damaging than the athlete expects because freshness is the last adaptation left.',
      );
    }

    final headline =
        (coachWeek.phase == CoachPhase.taper ||
            coachWeek.phase == CoachPhase.race)
        ? 'Taper shield is active: protect freshness from false urgency.'
        : 'Use taper-style discipline on freshness-sensitive days even before the formal taper begins.';

    return CoachTaperShield(
      headline: headline,
      protectors: protectors.take(4).toList(),
      saboteurs: saboteurs.take(4).toList(),
    );
  }

  CoachComplianceForecast buildComplianceForecast({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 56;
    final tailwinds = <String>[];
    final risks = <String>[];

    if (snapshot.consistencyDays >= 4) {
      score += 10;
      tailwinds.add(
        'Recent consistency suggests the athlete can still carry a normal week without fighting every session from scratch.',
      );
    } else {
      score -= 10;
      risks.add(
        'Consistency has been fragile, so the remaining week is less likely to succeed if it depends on perfect discipline.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate >= 0.75) {
      score += 10;
      tailwinds.add(
        'Recent completion supports the idea that the current structure is realistic enough to finish well.',
      );
    } else if (weekSummary != null && weekSummary.completionRate < 0.6) {
      score -= 12;
      risks.add(
        'Completion has already been unstable, so the week needs simplification more than added ambition.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      score += 8;
      tailwinds.add(
        'Today still looks coachable on script, which supports a healthier forecast for the rest of the week.',
      );
    } else {
      score -= 8;
      risks.add(
        'A protective coach call means the forecast should assume less margin for sloppy decisions.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      score -= 6;
      risks.add(
        'Support basics are still inconsistent enough that the week can get derailed by avoidable under-recovery.',
      );
    } else {
      tailwinds.add(
        'Support quality is strong enough to improve the odds that ordinary training remains absorbable.',
      );
    }

    if (checkIn != null && (checkIn.hasPain || checkIn.feelsIll)) {
      score -= 12;
      risks.add(
        'Pain or illness signal reduces the realism of carrying the rest of the week unchanged.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'High compliance forecast',
      >= 62 => 'Good compliance forecast',
      >= 46 => 'Conditional compliance forecast',
      _ => 'Fragile compliance forecast',
    };

    if (tailwinds.isEmpty) {
      tailwinds.add(
        'The best forecast booster now is simplifying the next few decisions so the athlete does not need perfect energy to stay on track.',
      );
    }
    if (risks.isEmpty) {
      risks.add(
        'The main forecast risk is getting casual because the week looks manageable on paper.',
      );
    }

    return CoachComplianceForecast(
      headline: headline,
      forecastScore: clamped,
      tailwinds: tailwinds.take(4).toList(),
      risks: risks.take(4).toList(),
    );
  }

  List<CoachSignalBlindSpot> buildSignalBlindSpots({
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final items = <CoachSignalBlindSpot>[];

    if (!snapshot.hasHeartRateData) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'HR',
          title: 'Aerobic control is partly invisible',
          body:
              'Without heart-rate data, the coach has less confidence distinguishing truly easy work from quietly expensive easy days.',
        ),
      );
    }

    if (!snapshot.hasPowerData && snapshot.thresholdPaceSeconds == null) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'Anchor',
          title: 'Intensity calibration is still soft',
          body:
              'The engine still lacks a strong anchor for how race-adjacent or threshold work should feel and pace right now.',
        ),
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'Review',
          title: 'Execution quality has blind spots',
          body:
              'The coach still cannot see enough of how sessions actually landed, which weakens downstream decisions even when completion is known.',
        ),
      );
    }

    if (checkIn == null) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'Today',
          title: 'Same-day feeling is inferred, not confirmed',
          body:
              'The current day is being coached more from load history than from a direct readiness signal.',
        ),
      );
    }

    if (snapshot.nutritionScore <= 0 || snapshot.hydrationScore <= 0) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'Fuel',
          title: 'Support behavior is only partly visible',
          body:
              'When fueling and hydration are thinly logged, the engine can misread support problems as pure fitness or motivation problems.',
        ),
      );
    }

    if (items.isEmpty) {
      items.add(
        const CoachSignalBlindSpot(
          label: 'Low',
          title: 'Current blind spots are relatively small',
          body:
              'The coach now has enough coverage that cleaner execution matters more than chasing brand-new data channels.',
        ),
      );
    }

    return items.take(4).toList();
  }

  CoachOperatingMode buildOperatingMode({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final priorities = <String>[];
    final avoidances = <String>[];

    String modeLabel;
    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      modeLabel = 'Protective mode';
      priorities.add(
        'Protect absorbability first and let structure rebuild around what the body can still use.',
      );
      avoidances.add(
        'Avoid trying to prove continuity by forcing the original session at full cost.',
      );
    } else if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      modeLabel = 'Freshness mode';
      priorities.add(
        'Protect calm, rhythm, and freshness so fitness can actually show up.',
      );
      avoidances.add(
        'Avoid trading freshness for reassurance through extra work or emotional pacing.',
      );
    } else if (snapshot.consistencyDays < 4 ||
        (weekSummary != null && weekSummary.completionRate < 0.6)) {
      modeLabel = 'Stabilize mode';
      priorities.add(
        'Make the week easier to complete well before trying to make it more ambitious.',
      );
      avoidances.add(
        'Avoid building a plan that needs perfect energy or motivation to work.',
      );
    } else {
      modeLabel = 'Build mode';
      priorities.add(
        'Use the current stability to execute precisely and let sessions compound cleanly.',
      );
      avoidances.add(
        'Avoid adding junk load just because the week looks healthy.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      priorities.add(
        'Treat support behavior as part of the operating mode, not as a side quest.',
      );
    }
    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      priorities.add(
        'Close the review loop quickly so the coach keeps learning at the same speed the block is moving.',
      );
    }
    if (coachWeek.phase == CoachPhase.peak) {
      avoidances.add(
        'Avoid confusing high fitness with permission to spend freshness casually.',
      );
    }

    final summary =
        '$modeLabel is the right lens for this week. The coach should make decisions that reinforce that mode instead of mixing conflicting agendas.';

    return CoachOperatingMode(
      modeLabel: modeLabel,
      summary: summary,
      priorities: priorities.take(4).toList(),
      avoidances: avoidances.take(4).toList(),
    );
  }

  CoachAdaptationScorecard buildAdaptationScorecard({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final gains = <String>[
      'Planned adaptation targets this week: ${coachWeek.adaptationTargets.take(2).join(' • ')}.',
    ];
    final leaks = <String>[];

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      gains.add(
        'Execution quality is high enough that the intended stimulus is more likely to become real adaptation instead of noise.',
      );
    } else if (weekSummary != null) {
      leaks.add(
        'Execution quality is leaving adaptation on the table because the week is not being carried out cleanly enough.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      gains.add(
        'Support quality is helping the block absorb work instead of merely survive it.',
      );
    } else {
      leaks.add(
        'Fueling and hydration are still leaking adaptation by making the same work more expensive than it needs to be.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      gains.add(
        'Consistency is giving the week enough rhythm that adaptation can compound across sessions.',
      );
    } else {
      leaks.add(
        'The week is paying too much restart cost, which limits how much of the intended stimulus can actually stack.',
      );
    }

    if (leaks.isEmpty) {
      leaks.add(
        'The main remaining leak risk is adding extra junk load that does not improve the intended adaptation target.',
      );
    }

    return CoachAdaptationScorecard(
      headline:
          'This scorecard shows whether the week is creating the adaptation it was built for, not just accumulating training.',
      gains: gains.take(4).toList(),
      leaks: leaks.take(4).toList(),
    );
  }

  CoachMicroCycleVerdict buildMicroCycleVerdict({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final reasons = <String>[];
    String verdictLabel;

    final executionGood =
        weekSummary == null || weekSummary.executionScore >= 70;
    final supportGood =
        snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70;
    final loadOkay = snapshot.acuteLoad <= snapshot.chronicLoad + 8;
    final protective =
        recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap;

    if (executionGood && supportGood && loadOkay && !protective) {
      verdictLabel = 'Working micro-cycle';
      reasons.add(
        'Execution, support, and load are aligned well enough that the week is doing what it was designed to do.',
      );
    } else if (protective || !loadOkay) {
      verdictLabel = 'Fragile micro-cycle';
      reasons.add(
        'The week still has value, but only if the coach keeps protecting absorbability and stops small problems from compounding.',
      );
    } else {
      verdictLabel = 'Mixed micro-cycle';
      reasons.add(
        'The week is partly productive, but too much value is still leaking through support or execution inconsistency.',
      );
    }

    if (!executionGood) {
      reasons.add(
        'Execution quality is not yet strong enough to call the week cleanly successful.',
      );
    }
    if (!supportGood) {
      reasons.add(
        'Support quality is reducing how much of the planned stimulus is actually becoming adaptation.',
      );
    }
    if (!loadOkay) {
      reasons.add(
        'Acute stress is running ahead of the base, which narrows the margin for the rest of the week.',
      );
    }
    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      reasons.add(
        'This late-phase week should be judged more by freshness and sharpness than by volume or hardness.',
      );
    }

    final summary =
        '$verdictLabel: the coach should judge this micro-cycle by what it is actually producing, not by how busy it looks.';

    return CoachMicroCycleVerdict(
      verdictLabel: verdictLabel,
      summary: summary,
      verdictReasons: reasons.take(4).toList(),
    );
  }

  CoachStressBalanceSnapshot buildStressBalanceSnapshot({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    var score = 56;
    final supportiveFactors = <String>[];
    final imbalanceSignals = <String>[];

    if (snapshot.acuteLoad <= snapshot.chronicLoad + 8) {
      score += 12;
      supportiveFactors.add(
        'Acute load is close enough to the chronic base that the week still looks absorbable.',
      );
    } else {
      score -= 12;
      imbalanceSignals.add(
        'Acute stress is getting ahead of the base, so even ordinary decisions now carry more cost.',
      );
    }

    if (snapshot.fatigueScore <= 68) {
      score += 8;
      supportiveFactors.add(
        'Fatigue is not yet overwhelming the week, which leaves room for cleaner training decisions.',
      );
    } else {
      score -= 10;
      imbalanceSignals.add(
        'Fatigue is high enough that stress balance can tip quickly if the next few decisions are casual.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 8;
      supportiveFactors.add(
        'Good execution means the current stress is at least being translated efficiently into usable work.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score -= 8;
      imbalanceSignals.add(
        'Poor execution raises the cost of stress because the athlete pays for work without getting full value back.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      score += 6;
      supportiveFactors.add(
        'The current daily signal does not require emergency protection, which supports a healthier stress balance.',
      );
    } else {
      score -= 8;
      imbalanceSignals.add(
        'A protective daily call means the system is already warning that stress and absorbability are drifting apart.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'Stress balance is strong.',
      >= 62 => 'Stress balance is workable.',
      >= 46 => 'Stress balance is delicate.',
      _ => 'Stress balance is off.',
    };

    if (supportiveFactors.isEmpty) {
      supportiveFactors.add(
        'The best support for stress balance now is reducing avoidable cost instead of trying to out-train it.',
      );
    }
    if (imbalanceSignals.isEmpty) {
      imbalanceSignals.add(
        'The main risk is assuming the current balance is automatic and spending it on non-essential strain.',
      );
    }

    return CoachStressBalanceSnapshot(
      headline: headline,
      balanceScore: clamped,
      supportiveFactors: supportiveFactors.take(4).toList(),
      imbalanceSignals: imbalanceSignals.take(4).toList(),
    );
  }

  CoachFocusLadder buildFocusLadder({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final primary = <String>[
      'Primary phase focus: ${_focusForPhase(coachWeek.phase)}',
    ];
    final secondary = <String>[];
    final deprioritize = <String>[
      'Do not chase extra complexity if it does not directly improve the current phase objective.',
    ];

    if (recommendation.action != CoachRecommendationAction.execute) {
      primary.add(
        'Protect absorbability first. Today should not be allowed to steal from the next useful session.',
      );
      deprioritize.add(
        'Deprioritize ego-driven continuity. The wrong session done stubbornly is less valuable than the right adjustment done early.',
      );
    } else {
      secondary.add(
        'Use the current green light to execute precisely instead of making the week busier.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      secondary.add(
        'Support quality is a real focus item this week because underfueling can blur both performance and recovery signals.',
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      secondary.add(
        'Close the review loop on key sessions so the coach can keep adapting the block with cleaner truth.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      deprioritize.add(
        'Deprioritize volume reassurance. Late-phase weeks win through freshness and clarity, not through more training.',
      );
    }

    if (secondary.isEmpty) {
      secondary.add(
        'Secondary focus is simply preserving rhythm around the primary objective without adding hidden cost.',
      );
    }

    return CoachFocusLadder(
      headline:
          'The ladder keeps the week honest by showing what deserves top attention first, what matters second, and what should stop stealing energy.',
      primaryFocus: primary.take(3).toList(),
      secondaryFocus: secondary.take(3).toList(),
      deprioritize: deprioritize.take(3).toList(),
    );
  }

  List<CoachReadinessWindow> buildReadinessWindows({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
  }) {
    final windows = <CoachReadinessWindow>[];
    for (final day in coachWeek.days.take(4)) {
      final isKey = day.workouts.any((w) => w.isKeySession);
      final label = DateFormat('EEE').format(day.date);
      if (isKey) {
        windows.add(
          CoachReadinessWindow(
            label: label,
            title: '${day.title} is a high-value readiness window',
            body:
                'This day carries key work, so sleep, fueling, and emotional calm in the lead-in matter more than extra background effort.',
          ),
        );
      } else if (day.strain == CoachStrain.off ||
          day.strain == CoachStrain.low) {
        windows.add(
          CoachReadinessWindow(
            label: label,
            title: '${day.title} is a restore window',
            body:
                'This is where the block regains readiness. The goal is to make the next demanding day feel cheaper, not to make this day feel productive.',
          ),
        );
      } else {
        windows.add(
          CoachReadinessWindow(
            label: label,
            title: '${day.title} is a manage-carefully window',
            body:
                'This day can support the block well if it stays controlled, but it should not quietly drift upward in cost.',
          ),
        );
      }
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      windows.insert(
        0,
        const CoachReadinessWindow(
          label: 'Today',
          title: 'Today is a protection window',
          body:
              'The best use of today is keeping the next useful session available, not proving the original plan can still happen unchanged.',
        ),
      );
    }

    return windows.take(4).toList();
  }

  CoachBlockNarrative buildBlockNarrative({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final beats = <String>[
      'The block is currently in ${coachWeek.phase.displayName.toLowerCase()} phase for a ${profile.goal.displayName.toLowerCase()} goal.',
    ];

    if (snapshot.consistencyDays >= 4) {
      beats.add(
        'Consistency is giving the story a believable backbone instead of forcing every week to restart from zero.',
      );
    } else {
      beats.add(
        'Consistency is still fragile, so the story is more about stabilizing rhythm than accelerating complexity.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      beats.add(
        'Execution quality suggests the athlete is not just following the plan, but actually turning it into usable progress.',
      );
    } else if (weekSummary != null) {
      beats.add(
        'Execution quality is still mixed, so the story is not yet fully about fitness. It is partly about cleaner follow-through.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      beats.add(
        'Right now the story includes a protective chapter: saving the block through intelligent restraint instead of stubborn continuation.',
      );
    } else {
      beats.add(
        'Right now the story is about compounding clean weeks rather than hunting one dramatic breakthrough day.',
      );
    }

    final headline =
        coachWeek.phase == CoachPhase.taper ||
            coachWeek.phase == CoachPhase.race
        ? 'The block is narrowing toward expression.'
        : 'The block is still being built through repeatable weeks.';

    final summary =
        '$headline The coach should keep reminding the athlete what kind of story this phase is supposed to tell, so daily decisions stay aligned with the bigger arc.';

    return CoachBlockNarrative(
      headline: headline,
      summary: summary,
      storylineBeats: beats.take(4).toList(),
    );
  }

  CoachStimulusCoverage buildStimulusCoverage({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final covered = <String>[];
    final missing = <String>[];
    final keySessions = coachWeek.days
        .expand((day) => day.workouts)
        .where((workout) => workout.isKeySession)
        .toList();

    if (keySessions.any(
      (w) => w.objective.toLowerCase().contains('threshold'),
    )) {
      covered.add(
        'Threshold-style stimulus is represented, so the week is not relying only on generic aerobic volume.',
      );
    }

    if (keySessions.any(
          (w) => w.objective.toLowerCase().contains('durability'),
        ) ||
        keySessions.any((w) => w.title.toLowerCase().contains('long'))) {
      covered.add(
        'Durability stimulus is present through long-session or fatigue-resistance work.',
      );
    } else {
      missing.add(
        'Durability stimulus is thin this week, so the block may need to protect long-range resilience elsewhere.',
      );
    }

    if (keySessions.any((w) => w.objective.toLowerCase().contains('speed')) ||
        keySessions.any((w) => w.objective.toLowerCase().contains('economy'))) {
      covered.add(
        'Neuromuscular or speed-support stimulus is showing up, which helps prevent the week from becoming one-paced.',
      );
    } else {
      missing.add(
        'There is limited sharpness or economy stimulus visible, so the week may become too one-dimensional if this pattern repeats.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      covered.add(
        'Support stimulus is also covered because fueling and hydration are strong enough to help the planned work actually land.',
      );
    } else {
      missing.add(
        'Support coverage is incomplete. The plan may include the right workouts, but not enough support to absorb them fully.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore < 60) {
      missing.add(
        'Execution quality is too mixed to assume all planned stimuli are actually becoming training effect.',
      );
    }

    if (covered.isEmpty) {
      covered.add(
        'Basic aerobic and routine-support stimulus is present, which still gives the week a useful floor.',
      );
    }
    if (missing.isEmpty) {
      missing.add(
        'The main remaining risk is not missing a stimulus entirely, but blurring it through messy execution or extra junk load.',
      );
    }

    return CoachStimulusCoverage(
      headline:
          'This section checks whether the week is covering the kinds of training effect it claims to be building.',
      coveredStimuli: covered.take(4).toList(),
      missingStimuli: missing.take(4).toList(),
    );
  }

  CoachDurabilityWatch buildDurabilityWatch({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 58;
    final durableSignals = <String>[];
    final fragilitySignals = <String>[];

    if (coachWeek.days.any(
      (day) => day.workouts.any((w) => w.title.toLowerCase().contains('long')),
    )) {
      score += 8;
      durableSignals.add(
        'The week still contains a durability anchor, which helps the block keep a long-range structural signal.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      score += 8;
      durableSignals.add(
        'Recent consistency supports durability because the body is being asked to absorb work rhythmically rather than sporadically.',
      );
    } else {
      score -= 8;
      fragilitySignals.add(
        'Fragile consistency limits durability because the block keeps restarting instead of layering stress predictably.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      score -= 8;
      fragilitySignals.add(
        'A protective daily call means durability is currently being guarded, not assumed.',
      );
    }

    if ((checkIn?.hasPain ?? false) || snapshot.fatigueScore >= 72) {
      score -= 12;
      fragilitySignals.add(
        'Pain or high fatigue signal reduces the margin where durability can keep compounding safely.',
      );
    } else {
      durableSignals.add(
        'Current fatigue is not yet overwhelming the week, which leaves more room for useful durability carryover.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 8;
      durableSignals.add(
        'Good execution quality supports durability because the athlete is not spending extra cost on messy sessions.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score -= 8;
      fragilitySignals.add(
        'Messy execution weakens durability because cost rises faster than useful adaptation.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'Durability is compounding well.',
      >= 62 => 'Durability is being maintained.',
      >= 46 => 'Durability is fragile.',
      _ => 'Durability needs protection.',
    };

    if (durableSignals.isEmpty) {
      durableSignals.add(
        'The best durability signal right now is keeping the week repeatable instead of trying to make it impressive.',
      );
    }
    if (fragilitySignals.isEmpty) {
      fragilitySignals.add(
        'The main durability risk is spending freshness on unnecessary strain between the sessions that matter.',
      );
    }

    return CoachDurabilityWatch(
      headline: headline,
      durabilityScore: clamped,
      durableSignals: durableSignals.take(4).toList(),
      fragilitySignals: fragilitySignals.take(4).toList(),
    );
  }

  CoachContradictionCheck buildContradictionCheck({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    required CoachOperatingMode operatingMode,
  }) {
    final aligned = <String>[
      'The current operating mode and daily coach call are being checked together so the week is not asked to do two different things at once.',
    ];
    final tensions = <String>[];

    if (operatingMode.modeLabel == 'Protective mode' &&
        recommendation.action == CoachRecommendationAction.execute) {
      tensions.add(
        'Protective mode with an execute call may confuse the athlete unless the coach explains that the broader week is fragile even if today is usable.',
      );
    } else {
      aligned.add(
        'Daily call and operating mode are broadly aligned, so the athlete is not being pulled in opposite strategic directions.',
      );
    }

    if ((coachWeek.phase == CoachPhase.taper ||
            coachWeek.phase == CoachPhase.race) &&
        snapshot.acuteLoad > snapshot.chronicLoad + 8) {
      tensions.add(
        'Late-phase freshness goals are in tension with an acute load that is still running hot.',
      );
    } else if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      aligned.add(
        'Phase timing and freshness logic are aligned well enough that restraint should still make sense to the athlete.',
      );
    }

    if (weekSummary != null &&
        weekSummary.reviewRate < 0.6 &&
        recommendation.action != CoachRecommendationAction.execute) {
      tensions.add(
        'Low review coverage plus a protective day means the coach is asking for caution while still lacking full execution truth.',
      );
    } else {
      aligned.add(
        'Current data quality is sufficient for the main strategic calls being made this week.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      tensions.add(
        'The plan may be asking for quality that support behavior is not yet fully backing up.',
      );
    }

    if (tensions.isEmpty) {
      tensions.add(
        'No major contradiction is obvious right now. The main risk is introducing one by adding extra work or mixed signals manually.',
      );
    }

    return CoachContradictionCheck(
      headline:
          'This check makes sure the coach is not asking the athlete to follow conflicting strategic messages at the same time.',
      alignedCalls: aligned.take(4).toList(),
      tensionPoints: tensions.take(4).toList(),
    );
  }

  CoachRecoveryConfidence buildRecoveryConfidence({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 54;
    final signals = <String>[];
    final blockers = <String>[];

    if (snapshot.fatigueScore <= 68) {
      score += 10;
      signals.add(
        'Fatigue is not overwhelming the week, so the coach can reasonably expect recovery behaviors to move the needle.',
      );
    } else {
      score -= 12;
      blockers.add(
        'Fatigue is already high enough that recovery will need to be protected intentionally, not assumed.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      score += 8;
      signals.add(
        'Fueling and hydration support are strong enough to make recovery feel believable rather than hopeful.',
      );
    } else {
      score -= 8;
      blockers.add(
        'Recovery confidence is limited because support quality is still inconsistent around training demand.',
      );
    }

    if (checkIn != null && checkIn.sleepQuality >= 4) {
      score += 8;
      signals.add(
        'Sleep signal is supportive, which gives the coach a cleaner reason to trust short-term recovery.',
      );
    } else if (checkIn != null && checkIn.sleepQuality <= 2) {
      score -= 8;
      blockers.add(
        'Poor sleep reduces how much recovery confidence the coach can assign to the next 24-48 hours.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      signals.add(
        'The current coach call is already biasing toward protection, which increases the chance that recovery can catch up if the athlete follows it early.',
      );
    } else {
      blockers.add(
        'A normal execution day still requires restraint, otherwise recovery can be spent faster than it is rebuilt.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore < 58) {
      blockers.add(
        'Recent messy execution lowers recovery confidence because the athlete may still be carrying hidden cost from prior sessions.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'Recovery confidence is strong.',
      >= 62 => 'Recovery confidence is workable.',
      >= 46 => 'Recovery confidence is cautious.',
      _ => 'Recovery confidence is limited.',
    };

    if (signals.isEmpty) {
      signals.add(
        'The best recovery confidence signal now is reducing avoidable cost before trying to add anything else.',
      );
    }
    if (blockers.isEmpty) {
      blockers.add(
        'The main blocker is getting casual with the basics because the week starts feeling normal again.',
      );
    }

    return CoachRecoveryConfidence(
      headline: headline,
      confidenceScore: clamped,
      confidenceSignals: signals.take(4).toList(),
      blockers: blockers.take(4).toList(),
    );
  }

  CoachExecutionSimplicity buildExecutionSimplicity({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final simplifiers = <String>[
      'Keep the week centered on the few sessions that actually carry adaptation instead of treating everything as equally important.',
    ];
    final leaks = <String>[];

    final keyDays = coachWeek.days
        .where((day) => day.workouts.any((workout) => workout.isKeySession))
        .length;
    if (keyDays <= 2) {
      simplifiers.add(
        'The week has a manageable number of key demands, so clean execution should matter more than extra planning complexity.',
      );
    } else {
      leaks.add(
        'Multiple key-session days increase complexity, which means the week needs stronger protection around recovery and support.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      simplifiers.add(
        'The current coach call simplifies decisions by clearly asking for protection over negotiation.',
      );
    } else {
      leaks.add(
        'A green-light day can still create complexity if the athlete interprets it as permission to improvise or add work.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate < 0.65) {
      leaks.add(
        'Recent completion suggests the current week may still be harder to execute consistently than it looks on paper.',
      );
    } else {
      simplifiers.add(
        'Recent completion suggests the week is structurally realistic enough to stay simple if the athlete does not over-edit it midstream.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      leaks.add(
        'Weak support behavior makes execution feel more complicated because the athlete keeps having to solve avoidable problems in real time.',
      );
    }

    if (leaks.isEmpty) {
      leaks.add(
        'The biggest complexity risk now is adding extra decisions that were never required by the plan itself.',
      );
    }

    return CoachExecutionSimplicity(
      headline:
          'This section checks whether the athlete can execute the week cleanly without needing heroic attention management.',
      simplifiers: simplifiers.take(4).toList(),
      complexityLeaks: leaks.take(4).toList(),
    );
  }

  CoachEventProximityPressure buildEventProximityPressure({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
  }) {
    var score = 32;
    final helpful = <String>[];
    final risky = <String>[];

    final targetDate = profile.targetDate;
    if (targetDate != null) {
      final daysToEvent = targetDate.difference(coachWeek.startDate).inDays;
      if (daysToEvent <= 21) {
        score += 26;
        helpful.add(
          'The target is close enough that clarity and restraint naturally become more valuable than additional volume.',
        );
        risky.add(
          'The event is close enough that urgency can easily trick the athlete into spending freshness instead of protecting it.',
        );
      } else if (daysToEvent <= 56) {
        score += 16;
        helpful.add(
          'The event is near enough to sharpen decisions without forcing panic if the week stays disciplined.',
        );
      } else {
        helpful.add(
          'The target is still far enough away that the coach can prioritize compounding and not just countdown pressure.',
        );
      }
    } else {
      risky.add(
        'Without a concrete target date, pressure can become fuzzy and emotionally inconsistent instead of strategically useful.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      score += 18;
      helpful.add(
        'Late-phase timing makes proximity pressure useful when it protects calm, logistics, and freshness.',
      );
      risky.add(
        'Late-phase pressure becomes dangerous if it turns into reassurance workouts or last-minute experimentation.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      risky.add(
        'A protective daily signal means pressure should not be allowed to override current reality just because the event feels important.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      helpful.add(
        'Good support behavior turns event pressure into something productive rather than chaotic.',
      );
    } else {
      risky.add(
        'Weak support behavior makes event pressure harder to use well because basics still need solving first.',
      );
    }

    final clamped = score.clamp(10, 94).toInt();
    final headline = switch (clamped) {
      >= 70 => 'Event proximity pressure is high.',
      >= 46 => 'Event proximity pressure is meaningful.',
      _ => 'Event proximity pressure is still low.',
    };

    if (helpful.isEmpty) {
      helpful.add(
        'The best use of event pressure now is simply making the next few decisions cleaner, not louder.',
      );
    }
    if (risky.isEmpty) {
      risky.add(
        'The biggest risk is inventing urgency before the calendar actually requires it.',
      );
    }

    return CoachEventProximityPressure(
      headline: headline,
      pressureScore: clamped,
      helpfulPressures: helpful.take(4).toList(),
      riskyPressures: risky.take(4).toList(),
    );
  }

  CoachPhaseExitCriteria buildPhaseExitCriteria({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final ready = <String>[];
    final holdBack = <String>[];

    if (snapshot.consistencyDays >= 4) {
      ready.add(
        'Consistency is strong enough that the next phase would have a stable floor to stand on.',
      );
    } else {
      holdBack.add(
        'Consistency is still too fragile to justify moving on just because the calendar says so.',
      );
    }

    if (weekSummary == null || weekSummary.executionScore >= 70) {
      ready.add(
        'Execution quality is good enough that the current phase is being absorbed rather than merely survived.',
      );
    } else {
      holdBack.add(
        'Execution quality is still leaking too much value to call the phase complete with confidence.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      ready.add(
        'Support behavior is strong enough that the next phase would not immediately inherit avoidable recovery problems.',
      );
    } else {
      holdBack.add(
        'Support quality is still a hold-back signal because the next phase would amplify current recovery weaknesses.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      holdBack.add(
        'A protective coach call suggests the block still needs stabilization before progressing its demands.',
      );
    } else {
      ready.add(
        'The current daily signal still supports normal execution, which is a healthy sign for phase progression.',
      );
    }

    if (ready.isEmpty) {
      ready.add(
        'The main ready signal right now is that the athlete still has enough structure to keep improving if the basics remain disciplined.',
      );
    }
    if (holdBack.isEmpty) {
      holdBack.add(
        'There is no major hold-back signal at the moment; the main risk is rushing forward without keeping execution quality as the gate.',
      );
    }

    return CoachPhaseExitCriteria(
      headline:
          'This check asks whether the athlete is actually ready to leave the current phase, not just whether enough days have passed.',
      readySignals: ready.take(4).toList(),
      holdBackSignals: holdBack.take(4).toList(),
    );
  }

  CoachLoadHonestyCheck buildLoadHonestyCheck({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final honest = <String>[];
    final distorted = <String>[];

    if (snapshot.acuteLoad <= snapshot.chronicLoad + 8) {
      honest.add(
        'Acute load is close enough to the base that the current stress picture probably reflects reality reasonably well.',
      );
    } else {
      distorted.add(
        'Acute load is running ahead of the base, so simple load numbers may look more manageable than they actually feel.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      honest.add(
        'Good execution suggests the recorded load is being turned into useful work rather than inflated by messy sessions.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      distorted.add(
        'Messy execution can make the week look honest on paper while hiding extra mechanical and emotional cost.',
      );
    }

    if (coachWeek.days
            .where((day) => day.strain == CoachStrain.moderate)
            .length >=
        3) {
      distorted.add(
        'Too many moderate-cost days can blur load honesty because the week quietly feels harder than it looks.',
      );
    } else {
      honest.add(
        'The weekly strain shape is reasonably clear, which helps the coach trust what the load picture is actually saying.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      distorted.add(
        'Weak support can distort load honesty by making normal work feel artificially expensive.',
      );
    }

    if (honest.isEmpty) {
      honest.add(
        'The clearest honest signal right now is whether the athlete can keep the week repeatable without needing rescue decisions every day.',
      );
    }
    if (distorted.isEmpty) {
      distorted.add(
        'The biggest distortion risk now is treating stable numbers as permission to add invisible extra strain.',
      );
    }

    return CoachLoadHonestyCheck(
      headline:
          'This check asks whether the visible load picture matches what the athlete is really paying for the week.',
      honestSignals: honest.take(4).toList(),
      distortionSignals: distorted.take(4).toList(),
    );
  }

  CoachTrustSummary buildTrustSummary({
    required CoachConnectedSnapshot snapshot,
    required CoachTransparencySnapshot transparency,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = transparency.confidenceScore;
    final builders = <String>[
      'Transparency score is ${transparency.confidenceScore}/100, so the coach is not pretending certainty where it does not have it.',
    ];
    final risks = <String>[];

    if (checkIn != null) {
      score += 6;
      builders.add(
        'A same-day check-in gives the user a stronger reason to trust that today is being coached from reality, not just from history.',
      );
    } else {
      score -= 6;
      risks.add(
        'Trust is reduced because same-day lived reality is still being inferred rather than confirmed.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate >= 0.6) {
      score += 6;
      builders.add(
        'Review coverage is strong enough that the coach can learn from real execution rather than generic assumptions.',
      );
    } else {
      score -= 6;
      risks.add(
        'Trust is weaker when the coach cannot clearly see how sessions are actually landing.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      builders.add(
        'A protective call can build trust when it shows the coach is willing to protect the athlete instead of blindly protecting the plan.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      risks.add(
        'Support behavior is still noisy enough that some recommendations may feel less trustworthy simply because the body is under-supported.',
      );
    }

    final clamped = score.clamp(20, 96).toInt();
    final headline = switch (clamped) {
      >= 82 => 'Coach trust is high.',
      >= 66 => 'Coach trust is solid.',
      >= 48 => 'Coach trust is conditional.',
      _ => 'Coach trust needs reinforcing.',
    };

    if (risks.isEmpty) {
      risks.add(
        'The main trust risk now is confusing ordinary training discomfort with bad coaching logic.',
      );
    }

    return CoachTrustSummary(
      headline: headline,
      trustScore: clamped,
      trustBuilders: builders.take(4).toList(),
      trustRisks: risks.take(4).toList(),
    );
  }

  CoachFailureModeRadar buildFailureModeRadar({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final failureModes = <String>[];
    final prevention = <String>[];

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      failureModes.add(
        'Support failure: the week may feel harder than it should because fueling and hydration are still too unreliable.',
      );
      prevention.add(
        'Make the first meal and first hydration block automatic on demanding days before solving anything more complex.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate < 0.6) {
      failureModes.add(
        'Feedback failure: the coach may keep making decent guesses instead of sharper calls because reviews are still thin.',
      );
      prevention.add(
        'Close one honest review on the next key session so the engine can learn from reality, not just completion.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      failureModes.add(
        'Timing failure: the athlete may wait too long to trim or swap, turning a manageable day into a rescue day.',
      );
      prevention.add(
        'Make the protective decision early, not after the session has already become expensive.',
      );
    }

    if ((checkIn?.hasPain ?? false) || snapshot.fatigueScore >= 72) {
      failureModes.add(
        'Durability failure: fatigue or pain could turn ordinary training decisions into compensation patterns quickly.',
      );
      prevention.add(
        'Bias toward cleaner mechanics and lower cost before trying to preserve normal volume or intensity.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      failureModes.add(
        'Freshness failure: late-phase urgency could trick the athlete into reassurance work that steals from race-day sharpness.',
      );
      prevention.add(
        'Treat calm, logistics, and trust in prior work as performance actions, not as passive waiting.',
      );
    }

    if (failureModes.isEmpty) {
      failureModes.add(
        'The main failure mode right now is simply introducing unnecessary complexity into a week that could succeed through boring precision.',
      );
      prevention.add(
        'Keep decisions few, early, and aligned with the primary focus of the phase.',
      );
    }

    return CoachFailureModeRadar(
      headline:
          'This radar highlights what is most likely to go wrong first if the week starts leaking value.',
      likelyFailureModes: failureModes.take(4).toList(),
      preventionMoves: prevention.take(4).toList(),
    );
  }

  CoachRaceExecutionConfidence buildRaceExecutionConfidence({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 46;
    final confidenceSignals = <String>[];
    final weakLinks = <String>[];

    if (snapshot.predictedRace != null || profile.targetDate != null) {
      score += 10;
      confidenceSignals.add(
        'There is a concrete event context, so execution confidence is being judged against something real rather than abstract fitness.',
      );
    } else {
      weakLinks.add(
        'Without a concrete event target, race execution confidence stays more generic than specific.',
      );
    }

    if (snapshot.goalPace != null || snapshot.predictedRaceTime != null) {
      score += 10;
      confidenceSignals.add(
        'Pacing or predicted outcome anchors are present, which helps execution confidence become more than just hope.',
      );
    } else {
      weakLinks.add(
        'Execution confidence is limited because pace and outcome anchors are still soft.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score += 10;
      confidenceSignals.add(
        'Recent execution quality suggests the athlete can carry instructions well, not just hold fitness.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score -= 8;
      weakLinks.add(
        'Mixed execution quality reduces confidence that race-day decisions will stay clean under pressure.',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      score += 8;
      confidenceSignals.add(
        'Support behavior is helping, which matters because race execution confidence includes fueling and calm, not just fitness.',
      );
    } else {
      weakLinks.add(
        'Support behavior is still too inconsistent to fully trust race execution under load.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      score += 10;
      confidenceSignals.add(
        'Phase timing is already moving toward expression rather than accumulation, which makes execution confidence more actionable.',
      );
    }

    if (checkIn != null && (checkIn.hasPain || checkIn.feelsIll)) {
      score -= 10;
      weakLinks.add(
        'Pain or illness signal reduces confidence because execution quality depends on body trust, not just tactical intent.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'Race execution confidence is strong.',
      >= 62 => 'Race execution confidence is building well.',
      >= 46 => 'Race execution confidence is mixed.',
      _ => 'Race execution confidence is limited.',
    };

    if (confidenceSignals.isEmpty) {
      confidenceSignals.add(
        'The best way to build execution confidence now is to keep one or two key sessions very clean rather than searching for more drama.',
      );
    }
    if (weakLinks.isEmpty) {
      weakLinks.add(
        'The main weak link now is losing calm and discipline because the event starts to feel emotionally louder than the process.',
      );
    }

    return CoachRaceExecutionConfidence(
      headline: headline,
      confidenceScore: clamped,
      confidenceSignals: confidenceSignals.take(4).toList(),
      weakLinks: weakLinks.take(4).toList(),
    );
  }

  CoachDecisionDigest buildDecisionDigest({
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachOperatingMode operatingMode,
    required CoachPriorityItem? topPriority,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final keyCalls = <String>[
      'Operating mode: ${operatingMode.modeLabel}.',
      'Today\'s main call: ${recommendation.headline}',
      if (topPriority != null) 'Top priority: ${topPriority.title}',
    ];

    final warnings = <String>[
      if (weekSummary != null && weekSummary.completionRate < 0.65)
        'This week is already showing completion fragility, so late overcorrections will likely cost more than they save.',
      if (coachWeek.phase == CoachPhase.taper ||
          coachWeek.phase == CoachPhase.race)
        'Late-phase weeks should be judged more by freshness and clarity than by how full they look.',
      if (recommendation.action != CoachRecommendationAction.execute)
        'The current daily call should be obeyed early, because delaying the adjustment is the fastest route to hidden cost.',
    ];

    if (warnings.isEmpty) {
      warnings.add(
        'No major warning dominates right now. The biggest job is to keep the week simple and well executed.',
      );
    }

    return CoachDecisionDigest(
      headline:
          'This digest compresses the coach workspace into the few decisions the athlete actually needs to remember.',
      keyCalls: keyCalls.take(4).toList(),
      keyWarnings: warnings.take(4).toList(),
    );
  }

  CoachResourceAllocation buildResourceAllocation({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final spendHere = <String>[
      'Spend energy on the ${coachWeek.phase.displayName.toLowerCase()} phase objective before spending it on optional extras.',
    ];
    final saveHere = <String>[
      'Save energy on non-essential moderate work that does not directly improve the primary adaptation target.',
    ];

    if (coachWeek.days.any((day) => day.workouts.any((w) => w.isKeySession))) {
      spendHere.add(
        'Spend attention and readiness around key-session days, because that is where the week creates most of its real return.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      spendHere.add(
        'Spend effort on support behaviors first, because under-supported work costs more than it returns.',
      );
    } else {
      saveHere.add(
        'Save decision energy by keeping fueling and hydration boringly automatic on demanding days.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      spendHere.add(
        'Spend discipline on following the protective coach call early rather than on defending the original plan.',
      );
      saveHere.add(
        'Save pride and negotiation for another day; today should not burn extra energy on proving continuity.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate < 0.6) {
      spendHere.add(
        'Spend two minutes after key sessions on review so the next decisions become cheaper and more accurate.',
      );
    }

    return CoachResourceAllocation(
      headline:
          'This section shows where the athlete should spend limited energy, attention, and recovery capacity this week.',
      spendHere: spendHere.take(4).toList(),
      saveHere: saveHere.take(4).toList(),
    );
  }

  CoachWeekVolatility buildWeekVolatility({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 48;
    final stabilizers = <String>[];
    final drivers = <String>[];

    final keyDays = coachWeek.days
        .where((day) => day.workouts.any((workout) => workout.isKeySession))
        .length;
    if (keyDays <= 2) {
      score -= 6;
      stabilizers.add(
        'The week has a manageable number of key demands, which makes it easier to keep outcomes stable.',
      );
    } else {
      score += 10;
      drivers.add(
        'Multiple key-session days increase volatility because one compromise can ripple into the next demand.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      score -= 8;
      stabilizers.add(
        'Recent consistency lowers volatility because the athlete is not paying restart costs every few days.',
      );
    } else {
      score += 10;
      drivers.add(
        'Fragile consistency makes the week more sensitive to small disruptions and emotional swings.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      score += 8;
      drivers.add(
        'A protective day signal raises volatility because the margin for casual decisions is already narrower.',
      );
    } else {
      stabilizers.add(
        'The current daily signal still supports normal execution, which helps the week stay calmer.',
      );
    }

    if ((checkIn?.hasPain ?? false) || (checkIn?.feelsIll ?? false)) {
      score += 12;
      drivers.add(
        'Pain or illness flags increase volatility because the week can change character very quickly from one day to the next.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      score -= 6;
      stabilizers.add(
        'Good execution quality reduces volatility because the athlete is not wasting stability on messy sessions.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score += 8;
      drivers.add(
        'Mixed execution increases volatility because it makes cost and adaptation less predictable.',
      );
    }

    final clamped = score.clamp(16, 94).toInt();
    final headline = switch (clamped) {
      >= 74 => 'Week volatility is high.',
      >= 54 => 'Week volatility is noticeable.',
      >= 36 => 'Week volatility is manageable.',
      _ => 'Week volatility is low.',
    };

    if (stabilizers.isEmpty) {
      stabilizers.add(
        'The best stabilizer now is keeping decisions early and boring instead of reactive and dramatic.',
      );
    }
    if (drivers.isEmpty) {
      drivers.add(
        'The main volatility risk now is adding unnecessary complexity into an otherwise stable week.',
      );
    }

    return CoachWeekVolatility(
      headline: headline,
      volatilityScore: clamped,
      stabilizers: stabilizers.take(4).toList(),
      volatilityDrivers: drivers.take(4).toList(),
    );
  }

  CoachTrainingIdentity buildTrainingIdentity({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final identitySignals = <String>[
      'Current training identity is shaped around ${profile.goal.displayName.toLowerCase()} with a ${coachWeek.phase.displayName.toLowerCase()} phase emphasis.',
    ];
    final identityRisks = <String>[];

    if (snapshot.consistencyDays >= 4) {
      identitySignals.add(
        'The athlete currently looks more like a consistent builder than a sporadic peak-chaser, which is the healthier identity for long-term progress.',
      );
    } else {
      identityRisks.add(
        'The athlete identity can still slip toward stop-start training if consistency does not stabilize.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      identitySignals.add(
        'Execution quality suggests the athlete is learning to train with discipline, not just enthusiasm.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      identityRisks.add(
        'Execution quality is still too mixed, so the identity risks drifting toward “busy but not precise.”',
      );
    }

    if (snapshot.nutritionScore >= 70 && snapshot.hydrationScore >= 70) {
      identitySignals.add(
        'Support behavior is reinforcing an identity of someone who treats recovery as part of training, not as an afterthought.',
      );
    } else {
      identityRisks.add(
        'Weak support habits still risk creating an identity of someone who trains hard but supports the work inconsistently.',
      );
    }

    if (identityRisks.isEmpty) {
      identityRisks.add(
        'The main identity risk now is letting good momentum become casualness instead of deeper discipline.',
      );
    }

    return CoachTrainingIdentity(
      headline:
          'This section reflects the kind of athlete the current decisions are actually building, not just the kind the plan claims to target.',
      identitySignals: identitySignals.take(4).toList(),
      identityRisks: identityRisks.take(4).toList(),
    );
  }

  CoachMinimumEffectiveWeek buildMinimumEffectiveWeek({
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final essentials = <String>[
      'Keep one true key session that still matches the phase objective instead of trying to save every hard detail of the original week.',
      'Keep one real recovery slot so the week still has somewhere to absorb stress instead of only accumulating it.',
    ];
    final optional = <String>[
      'Extra moderate work is optional if it starts competing with execution quality or support quality.',
      'Bonus volume is optional whenever it makes the next key session less likely to feel clean.',
    ];

    if (coachWeek.days.any(
      (day) => day.workouts.any((w) => w.title.toLowerCase().contains('long')),
    )) {
      essentials.add(
        'Keep one long anchor if possible, because it preserves durability and weekly structure better than scattered catch-up work.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      essentials.add(
        'Keep the protective adjustment itself. The minimum effective week is no longer the original one, but the one the body can still use.',
      );
    }

    if (weekSummary != null && weekSummary.completionRate < 0.65) {
      optional.add(
        'Anything that depends on perfect momentum is optional this week, because the real job is restoring a usable rhythm.',
      );
    }

    return CoachMinimumEffectiveWeek(
      headline:
          'This section defines the smallest version of the week that would still be worth calling productive.',
      essentialPieces: essentials.take(4).toList(),
      optionalPieces: optional.take(4).toList(),
    );
  }

  CoachReadinessDecayRisk buildReadinessDecayRisk({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 44;
    final preservation = <String>[];
    final decay = <String>[];

    if (snapshot.fatigueScore >= 72) {
      score += 14;
      decay.add(
        'High fatigue means readiness can decay quickly if the next 24-48 hours are treated casually.',
      );
    } else {
      preservation.add(
        'Fatigue is still manageable enough that disciplined support and restraint should preserve readiness well.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      score += 8;
      decay.add(
        'A protective daily call means the system is already warning that readiness is easier to lose than to rebuild right now.',
      );
    } else {
      preservation.add(
        'Today is still usable, which gives the athlete a chance to preserve readiness through clean execution rather than through drastic changes.',
      );
    }

    if ((checkIn?.sleepQuality ?? 3) <= 2) {
      score += 8;
      decay.add(
        'Poor sleep quality raises the chance that readiness decays between otherwise normal days.',
      );
    } else if (checkIn != null && checkIn.sleepQuality >= 4) {
      preservation.add(
        'Good sleep signal supports the idea that readiness can still be recovered and maintained between sessions.',
      );
    }

    if (coachWeek.days
            .where((day) => day.workouts.any((w) => w.isKeySession))
            .length >=
        3) {
      score += 8;
      decay.add(
        'A dense key-session week increases the chance that readiness leaks away between demands.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      preservation.add(
        'Good execution reduces unnecessary cost, which helps readiness survive deeper into the week.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      score += 6;
      decay.add(
        'Messy execution raises the hidden cost of the week, which speeds up readiness decay.',
      );
    }

    final clamped = score.clamp(14, 94).toInt();
    final headline = switch (clamped) {
      >= 72 => 'Readiness decay risk is high.',
      >= 52 => 'Readiness decay risk is meaningful.',
      >= 34 => 'Readiness decay risk is manageable.',
      _ => 'Readiness decay risk is low.',
    };

    if (preservation.isEmpty) {
      preservation.add(
        'The best preservation move now is making the easy and support parts of the week genuinely low cost.',
      );
    }
    if (decay.isEmpty) {
      decay.add(
        'The main decay driver now is adding unnecessary effort between sessions that already do the real work.',
      );
    }

    return CoachReadinessDecayRisk(
      headline: headline,
      riskScore: clamped,
      preservationMoves: preservation.take(4).toList(),
      decayDrivers: decay.take(4).toList(),
    );
  }

  CoachStrategicPatience buildStrategicPatience({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final patienceWins = <String>[
      'Patience protects the phase objective by letting the week do its real job instead of reacting emotionally to one session.',
    ];
    final impatienceCosts = <String>[
      'Impatience usually spends freshness and trust faster than it adds meaningful fitness.',
    ];

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      patienceWins.add(
        'Late-phase patience is a performance skill because calm and freshness matter more than reassurance work.',
      );
      impatienceCosts.add(
        'In late phases, impatience often shows up as unnecessary training that solves nothing and costs sharpness.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      patienceWins.add(
        'Following a protective call early is strategic patience in action: it saves the week before the damage gets expensive.',
      );
      impatienceCosts.add(
        'Trying to force the original plan back immediately is usually just impatience wearing the costume of discipline.',
      );
    }

    if (snapshot.consistencyDays >= 4) {
      patienceWins.add(
        'Recent consistency means the athlete already has something real compounding, so there is less need to chase dramatic proof.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore < 58) {
      impatienceCosts.add(
        'When execution quality is already mixed, impatience usually turns a messy week into a self-confirming bad one.',
      );
    }

    return CoachStrategicPatience(
      headline:
          'This section reminds the athlete when waiting, trimming, or staying boring is actually the stronger strategic move.',
      patienceWins: patienceWins.take(4).toList(),
      impatienceCosts: impatienceCosts.take(4).toList(),
    );
  }

  CoachReplanConfidence buildReplanConfidence({
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
    required CoachReplanWatch replanWatch,
    CoachDailyCheckIn? checkIn,
  }) {
    var score = 52;
    final signals = <String>[];
    final uncertainty = <String>[];

    if (replanWatch.replanRiskScore >= 55) {
      score += 10;
      signals.add(
        'The week is already sending enough instability signals that a replan would be solving a real problem, not inventing one.',
      );
    } else {
      uncertainty.add(
        'Replan urgency is not overwhelming, which means some instability may still be manageable through smaller adjustments.',
      );
    }

    if (checkIn != null) {
      score += 8;
      signals.add(
        'A same-day readiness signal makes any replan more trustworthy because it uses direct reality, not just load history.',
      );
    } else {
      score -= 6;
      uncertainty.add(
        'Replan confidence is lower without a same-day check-in because the engine is still inferring part of the problem.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate >= 0.6) {
      score += 8;
      signals.add(
        'Review coverage is strong enough that the coach has real execution evidence to justify structural changes.',
      );
    } else {
      uncertainty.add(
        'Thin review coverage means the coach may still be seeing symptoms of the week more clearly than the exact cause.',
      );
    }

    if ((checkIn?.hasPain ?? false) || (checkIn?.feelsIll ?? false)) {
      score += 10;
      signals.add(
        'Pain or illness flags strongly support a more confident replan because the context has genuinely changed.',
      );
    }

    if (recommendation.action == CoachRecommendationAction.execute) {
      uncertainty.add(
        'A same-day execute call creates some tension, because the broader week may need changes even if today is still usable.',
      );
    }

    final clamped = score.clamp(18, 94).toInt();
    final headline = switch (clamped) {
      >= 78 => 'Replan confidence is high.',
      >= 62 => 'Replan confidence is solid.',
      >= 46 => 'Replan confidence is conditional.',
      _ => 'Replan confidence is limited.',
    };

    if (signals.isEmpty) {
      signals.add(
        'The coach still has enough signal to make smaller corrective edits even if a full rebuild is not strongly justified.',
      );
    }
    if (uncertainty.isEmpty) {
      uncertainty.add(
        'The main remaining uncertainty is whether the problem is structural or simply a short-lived bad day.',
      );
    }

    return CoachReplanConfidence(
      headline: headline,
      confidenceScore: clamped,
      confidenceSignals: signals.take(4).toList(),
      uncertaintySignals: uncertainty.take(4).toList(),
    );
  }

  CoachPhaseFit buildPhaseFit({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final fit = <String>[
      'The week is being judged against the ${coachWeek.phase.displayName.toLowerCase()} phase job: ${_focusForPhase(coachWeek.phase).toLowerCase()}',
    ];
    final mismatch = <String>[];

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      if (snapshot.acuteLoad <= snapshot.chronicLoad + 8) {
        fit.add(
          'Load is not obviously overheating late in the block, which makes the phase look more coherent.',
        );
      } else {
        mismatch.add(
          'Late-phase freshness goals are being strained by an acute load picture that is still running hot.',
        );
      }
    }

    if (recommendation.action != CoachRecommendationAction.execute &&
        coachWeek.phase != CoachPhase.reset) {
      mismatch.add(
        'A protective daily signal suggests the week may be asking for more than this phase can currently absorb cleanly.',
      );
    } else {
      fit.add(
        'The current daily signal does not fundamentally contradict the phase objective, which helps the week stay coherent.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      fit.add(
        'Execution quality suggests the athlete is actually doing this phase the way it is intended to work.',
      );
    } else if (weekSummary != null && weekSummary.executionScore < 58) {
      mismatch.add(
        'Execution quality is too mixed, so the phase may look right on paper while functioning poorly in practice.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      mismatch.add(
        'Support quality may be too weak for the current phase demands, which makes phase fit more fragile than it appears.',
      );
    }

    if (mismatch.isEmpty) {
      mismatch.add(
        'No major phase mismatch is obvious right now; the main risk is introducing one through extra, off-purpose work.',
      );
    }

    return CoachPhaseFit(
      headline:
          'This check asks whether the current week is behaving like the phase it claims to represent.',
      fitSignals: fit.take(4).toList(),
      mismatchSignals: mismatch.take(4).toList(),
    );
  }

  CoachSupportBottleneck buildSupportBottleneck({
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    CoachDailyCheckIn? checkIn,
  }) {
    final bottlenecks = <String>[];
    final unlocks = <String>[];

    if (snapshot.nutritionScore < 70) {
      bottlenecks.add(
        'Nutrition support is still a primary bottleneck, so training quality may be limited by fuel availability before it is limited by fitness.',
      );
      unlocks.add(
        'Standardize the first meal around demanding days so the week stops paying unnecessary support cost.',
      );
    }

    if (snapshot.hydrationScore < 70) {
      bottlenecks.add(
        'Hydration is still a bottleneck, which can distort pacing, mood, and perceived readiness across the week.',
      );
      unlocks.add(
        'Make hydration automatic early in the day instead of trying to repair it after the session already feels off.',
      );
    }

    if ((checkIn?.sleepQuality ?? 3) <= 2) {
      bottlenecks.add(
        'Sleep quality is acting like a support bottleneck because it reduces how much of the plan can be trusted on feel.',
      );
      unlocks.add(
        'Treat sleep protection as a performance input for the next 24-48 hours, not just a wellness add-on.',
      );
    }

    if (weekSummary == null || weekSummary.reviewRate < 0.6) {
      bottlenecks.add(
        'Review coverage is a support bottleneck too, because the coach cannot improve quickly without enough execution feedback.',
      );
      unlocks.add(
        'A two-minute post-session review after key work will unlock better downstream decisions than another generic metric card.',
      );
    }

    if (bottlenecks.isEmpty) {
      bottlenecks.add(
        'No major support bottleneck is dominating right now; the bigger risk is becoming casual with the basics because they are currently working.',
      );
      unlocks.add(
        'Keep support boring and repeatable so the current training quality stays easy to trust.',
      );
    }

    return CoachSupportBottleneck(
      headline:
          'This section identifies which support layer is most likely to be limiting performance and absorbability right now.',
      bottlenecks: bottlenecks.take(4).toList(),
      unlocks: unlocks.take(4).toList(),
    );
  }

  CoachCostOfAggression buildCostOfAggression({
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
    required CoachWeekExecutionSummary? weekSummary,
  }) {
    final hiddenCosts = <String>[
      'Pushing past the current coach call usually spends freshness from tomorrow before it adds any meaningful fitness today.',
    ];
    final smarterAlternatives = <String>[
      'Use cleaner execution, not more load, as the first way to improve the week.',
    ];

    if (recommendation.action != CoachRecommendationAction.execute) {
      hiddenCosts.add(
        'Aggression is especially expensive on a protection day because it turns a manageable signal into a structural cleanup problem.',
      );
      smarterAlternatives.add(
        'A smaller, well-timed adjustment now is smarter than a full rescue later.',
      );
    }

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      hiddenCosts.add(
        'Late in the block, aggression often steals sharpness more than it adds fitness.',
      );
      smarterAlternatives.add(
        'Protect calm and freshness. Those are the highest-return late-phase assets.',
      );
    }

    if (snapshot.fatigueScore >= 72) {
      hiddenCosts.add(
        'When fatigue is already high, extra aggression raises cost faster than benefit.',
      );
    }

    if (weekSummary != null && weekSummary.executionScore >= 72) {
      smarterAlternatives.add(
        'The athlete already has enough signal to gain more from discipline than from harder effort.',
      );
    }

    return CoachCostOfAggression(
      headline:
          'This section shows why pushing harder is often more expensive than it first appears in the current week.',
      hiddenCosts: hiddenCosts.take(4).toList(),
      smarterAlternatives: smarterAlternatives.take(4).toList(),
    );
  }

  CoachConsistencyEconomics buildConsistencyEconomics({
    required CoachConnectedSnapshot snapshot,
    required CoachWeekExecutionSummary? weekSummary,
    required CoachTodayRecommendation recommendation,
  }) {
    final highReturn = <String>[
      'One more repeatable week usually has a better return than one oversized “proof” day.',
    ];
    final poorReturn = <String>[
      'Hero days have poor return when they make the next 2-3 days less executable.',
    ];

    if (snapshot.consistencyDays >= 4) {
      highReturn.add(
        'Recent consistency is already compounding, so preserving it has unusually high value right now.',
      );
    } else {
      highReturn.add(
        'The best economic move is restoring repeatability first, because every restart makes future work more expensive.',
      );
    }

    if (weekSummary != null && weekSummary.reviewRate < 0.6) {
      highReturn.add(
        'A short review after key sessions has high return because it makes future decisions cheaper and more accurate.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      poorReturn.add(
        'Trying to preserve the full original week has poor return when the coach is already signaling a cheaper path.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      poorReturn.add(
        'High-cost training has poor return when support quality is too weak to absorb it well.',
      );
    }

    return CoachConsistencyEconomics(
      headline:
          'This section frames the week like an investment problem: which moves compound and which ones only look impressive.',
      highReturnMoves: highReturn.take(4).toList(),
      poorReturnMoves: poorReturn.take(4).toList(),
    );
  }

  CoachGoalPressureAlignment buildGoalPressureAlignment({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot snapshot,
    required CoachTodayRecommendation recommendation,
  }) {
    final aligned = <String>[
      'Current phase and goal still point in the same direction: ${profile.goal.displayName} is being served by ${coachWeek.phase.displayName.toLowerCase()} work.',
    ];
    final misaligned = <String>[];

    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      aligned.add(
        'Goal pressure is useful right now when it sharpens restraint, logistics, and pacing clarity.',
      );
    }

    if (recommendation.action != CoachRecommendationAction.execute) {
      misaligned.add(
        'Goal pressure can become misaligned if it pushes the athlete to override a protection signal just because the goal feels emotionally close.',
      );
    }

    if (snapshot.predictedRace != null || snapshot.goalPace != null) {
      aligned.add(
        'The goal has enough specificity that pressure can be translated into concrete pacing and execution choices.',
      );
    } else {
      misaligned.add(
        'Goal pressure is less aligned when the target is emotionally important but still weakly calibrated in the data.',
      );
    }

    if (snapshot.nutritionScore < 70 || snapshot.hydrationScore < 70) {
      misaligned.add(
        'Goal pressure is partly misaligned if it keeps asking for performance while support behavior is still underpowered.',
      );
    }

    if (misaligned.isEmpty) {
      misaligned.add(
        'The main alignment risk now is letting urgency become louder than the phase objective.',
      );
    }

    return CoachGoalPressureAlignment(
      headline:
          'This section checks whether the pressure coming from the goal is improving decisions or quietly pulling them off course.',
      alignedPressures: aligned.take(4).toList(),
      misalignedPressures: misaligned.take(4).toList(),
    );
  }

  List<CoachUpgradeBucket> _buildProUpgradeBuckets(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
  ) {
    return [
      _bucketFromGrid(
        title: 'Athlete Intelligence',
        subtitle:
            'Turn onboarding into a true performance profile instead of a few generic settings.',
        left: [
          'Build a dynamic onboarding flow for',
          'Create adaptive profiling for',
          'Capture long-term preferences around',
          'Quantify real-world constraints tied to',
          'Score resilience and tolerance for',
          'Detect recurring friction around',
          'Personalize coach tone from',
          'Auto-classify opportunity windows for',
          'Map decision confidence around',
          'Keep a living athlete fingerprint for',
        ],
        right: [
          '${profile.goal.displayName.toLowerCase()} goals',
          '${profile.discipline.displayName.toLowerCase()} specificity',
          'weekly schedule reality',
          'travel and disruption patterns',
          'injury history and tissue sensitivity',
          'motivation and accountability style',
          'equipment and environment access',
          'family and work pressure',
          'sleep timing and chronotype',
          'preferred complexity of guidance',
        ],
      ),
      _bucketFromGrid(
        title: 'Assessment Engine',
        subtitle:
            'Upgrade the coach from static planning to evidence-based diagnosis and calibration.',
        left: [
          'Launch a guided baseline test for',
          'Add a field assessment workflow for',
          'Continuously calibrate zones using',
          'Measure asymmetry and durability in',
          'Track repeatability trends across',
          'Compute confidence intervals for',
          'Compare subjective and objective data on',
          'Identify hidden limiters within',
          'Audit readiness signal quality for',
          'Trigger retesting when drift appears in',
        ],
        right: [
          'threshold pace estimation',
          'critical power and FTP',
          'mobility and stability',
          'fatigue resistance',
          'warm-up efficiency',
          'cardiac drift and economy',
          'fuel tolerance under load',
          'sleep-response patterns',
          'race execution habits',
          'injury-risk markers',
        ],
      ),
      _bucketFromGrid(
        title: 'Adaptive Planning',
        subtitle:
            'Make the week change intelligently when life, fatigue, or data quality shifts.',
        left: [
          'Auto-replan the week when',
          'Protect key sessions by',
          'Rebalance load safely after',
          'Offer a compressed variant when',
          'Offer a conservative variant when',
          'Insert a recovery bridge if',
          'Swap modalities proactively for',
          'Recompute progression ceilings from',
          'Bias the block toward consistency during',
          'Lock in freshness before big sessions through',
        ],
        right: [
          'a workout is missed',
          'readiness drops sharply',
          'sleep debt accumulates',
          'stress spikes midweek',
          'travel removes training time',
          'weather breaks the original plan',
          'pain signals appear early',
          'nutrition support is low',
          'confidence drops after a bad session',
          'race week starts approaching',
        ],
      ),
      _bucketFromGrid(
        title: 'Workout Architecture',
        subtitle:
            'Every session should feel like it came from a real high-level coach.',
        left: [
          'Attach a precise objective to',
          'Generate a world-class warm-up for',
          'Explain the intended adaptation behind',
          'Create a fallback version of',
          'Add execution cues and constraints to',
          'Translate complexity into simple race-ready language for',
          'Add risk controls and stop rules to',
          'Provide indoor and outdoor equivalents for',
          'Pair skill work intelligently around',
          'Grade post-session execution quality on',
        ],
        right: [
          'easy aerobic sessions',
          'threshold sessions',
          'VO2 and interval work',
          'long runs and long rides',
          'strength sessions',
          'mobility and prehab',
          'race-pace work',
          'taper sessions',
          'double-day structures',
          'return-to-training sessions',
        ],
      ),
      _bucketFromGrid(
        title: 'Readiness And Recovery',
        subtitle:
            'Recovery should influence decisions, not live as a disconnected score.',
        left: [
          'Run a morning decision protocol using',
          'Detect recovery debt from',
          'Recommend a recovery action after',
          'Escalate caution when repeated patterns show',
          'Adapt neuromuscular stress based on',
          'Shift the day from quality to recovery when',
          'Teach the athlete what to notice in',
          'Visualize restoration trends across',
          'Create return-to-normal rules after',
          'Use coach language that normalizes recovery after',
        ],
        right: [
          'sleep quality signals',
          'HRV and resting heart rate',
          'subjective soreness and mood',
          'stacked high-strain days',
          'travel and jet lag',
          'illness symptoms',
          'stress-heavy work weeks',
          'menstrual-cycle context',
          'post-race fatigue',
          'strength-induced soreness',
        ],
      ),
      _bucketFromGrid(
        title: 'Fueling Intelligence',
        subtitle:
            'Make the coach think like performance nutrition is part of the training plan.',
        left: [
          'Prescribe session fueling for',
          'Flag underfueling risk before',
          'Build hydration strategy around',
          'Schedule carb emphasis leading into',
          'Create race-fuel rehearsal during',
          'Adjust energy targets after',
          'Detect compliance gaps in',
          'Educate with simple nutrition coaching for',
          'Suggest practical food swaps around',
          'Correlate performance outcomes with',
        ],
        right: [
          'long endurance work',
          'high-intensity sessions',
          'back-to-back training days',
          'race week',
          'taper week',
          'double-session days',
          'heat exposure',
          'early morning training',
          'travel and hotel weeks',
          'body-composition sensitive phases',
        ],
      ),
      _bucketFromGrid(
        title: 'Race Intelligence',
        subtitle:
            'Expand from generic training plans into full race strategy and execution support.',
        left: [
          'Build a pacing plan for',
          'Estimate realistic outcome bands for',
          'Adapt strategy based on conditions in',
          'Rehearse competition logistics before',
          'Create confidence scripts for',
          'Warn against common mistakes in',
          'Map split-by-split discipline for',
          'Choose aggressive versus conservative execution in',
          'Review post-race lessons from',
          'Carry forward tactical improvements after',
        ],
        right: [
          '${profile.goal.displayName} racing',
          'short course efforts',
          'long endurance events',
          'hillier race profiles',
          'hot and humid events',
          'cold and windy events',
          'A-race taper execution',
          'B-race compromise weeks',
          'multi-race weekends',
          'comeback races after inconsistent training',
        ],
      ),
      _bucketFromGrid(
        title: 'Coach UX And Trust',
        subtitle:
            'Make every recommendation understandable, believable, and easy to act on.',
        left: [
          'Explain the reasoning behind',
          'Show which data informed',
          'Expose uncertainty around',
          'Summarize changes clearly after',
          'Offer simple and expert views of',
          'Improve emotional tone when',
          'Celebrate disciplined execution of',
          'Reduce guilt and shame after',
          'Build trust through transparency around',
          'Present decision history for',
        ],
        right: [
          'weekly planning decisions',
          'session-level adjustments',
          'auto-replans',
          'fatigue management choices',
          'nutrition-driven changes',
          'race predictions',
          'injury-prevention guardrails',
          'missed workout handling',
          'data-poor recommendations',
          'long-term block strategy',
        ],
      ),
      _bucketFromGrid(
        title: 'Analytics And Learning',
        subtitle:
            'The system should learn from the athlete and audit its own decisions over time.',
        left: [
          'Track outcome quality after',
          'Learn preferred responses to',
          'Audit forecast accuracy for',
          'Measure coach usefulness across',
          'Learn which interventions improve',
          'Detect repeat failure patterns in',
          'Separate noise from signal within',
          'Benchmark long-term progress against',
          'Surface hidden wins from',
          'Turn historical patterns into better decisions for',
        ],
        right: [
          'load progression choices',
          'readiness-based modifications',
          'taper decisions',
          'fueling recommendations',
          'recovery interventions',
          'confidence rebuilding weeks',
          'injury-sensitive periods',
          'travel-heavy months',
          'race execution',
          'return-to-form blocks',
        ],
      ),
      _bucketFromGrid(
        title: 'Pro Ecosystem',
        subtitle:
            'Prepare the app for hybrid AI plus human coaching, teams, and premium services.',
        left: [
          'Create a handoff layer for',
          'Enable collaboration workflows around',
          'Generate export-ready reports for',
          'Support premium specialist review of',
          'Package repeatable best practices for',
          'Create safer escalation paths in',
          'Allow white-label operating systems for',
          'Add team and squad coordination for',
          'Build role-based visibility into',
          'Turn the coach into a performance hub for',
        ],
        right: [
          'human coach oversight',
          'physio and rehab coordination',
          'nutrition specialist input',
          'parent or partner accountability',
          'club programming',
          'sub-elite training groups',
          'travel camps',
          'season planning',
          'injury return cases',
          'high-value premium users',
        ],
      ),
    ];
  }

  CoachUpgradeBucket _bucketFromGrid({
    required String title,
    required String subtitle,
    required List<String> left,
    required List<String> right,
  }) {
    final upgrades = <String>[];
    for (final lead in left) {
      for (final target in right) {
        upgrades.add('$lead $target.');
      }
    }
    return CoachUpgradeBucket(
      title: title,
      subtitle: subtitle,
      upgrades: upgrades,
    );
  }

  CoachRecommendationAction _resolveRecommendationAction({
    required int effectiveReadiness,
    required int effectiveFatigue,
    required bool hasHighStrain,
    required bool hasPain,
    required bool feelsIll,
  }) {
    if (feelsIll) return CoachRecommendationAction.recover;
    if (hasPain && hasHighStrain) return CoachRecommendationAction.swap;
    if (effectiveReadiness <= 35 || effectiveFatigue >= 85) {
      return CoachRecommendationAction.recover;
    }
    if (hasPain || effectiveReadiness <= 50 || effectiveFatigue >= 72) {
      return hasHighStrain
          ? CoachRecommendationAction.swap
          : CoachRecommendationAction.reduce;
    }
    if (effectiveReadiness >= 68 && effectiveFatigue <= 65) {
      return CoachRecommendationAction.execute;
    }
    return CoachRecommendationAction.reduce;
  }

  String _recommendationHeadline(
    CoachRecommendationAction action, {
    required bool hasKeySession,
    required CoachDayPlan dayPlan,
    required int? daysToTarget,
  }) {
    if (daysToTarget == 0) {
      return 'Race day is here. Stay calm and execute.';
    }
    if (daysToTarget == 1) {
      return 'Keep today light so tomorrow feels sharp.';
    }
    switch (action) {
      case CoachRecommendationAction.execute:
        return dayPlan.title == 'Race day'
            ? 'Race day is here. Stay calm and execute.'
            : hasKeySession
            ? 'Today is good for the key work.'
            : 'Today can stay on plan.';
      case CoachRecommendationAction.reduce:
        return 'Train today, but keep it smaller.';
      case CoachRecommendationAction.swap:
        return 'Change the session to protect the week.';
      case CoachRecommendationAction.recover:
        return 'Recovery will help you most today.';
    }
  }

  String _recommendationSummary({
    required CoachRecommendationAction action,
    required CoachDayPlan dayPlan,
    required CoachDailyCheckIn? checkIn,
    required int effectiveReadiness,
    required int effectiveFatigue,
    required int? daysToTarget,
  }) {
    final workoutLabel = dayPlan.workouts.isEmpty
        ? 'an easier day'
        : dayPlan.workouts.first.title;
    if (daysToTarget == 0) {
      return 'The job today is not to chase fitness. Warm up with patience, settle into controlled effort early, and let the race unfold instead of forcing it in the first minutes.';
    }
    if (daysToTarget == 1) {
      return 'Tomorrow is the target, so today only has one job: keep the body awake while protecting freshness. Leave the session feeling sharper, not emptier.';
    }
    switch (action) {
      case CoachRecommendationAction.execute:
        return checkIn == null
            ? 'Your recent training still supports $workoutLabel today. Keep it controlled and let the good work come to you.'
            : 'Your check-in still supports $workoutLabel today. Stay patient early and the session should land well.';
      case CoachRecommendationAction.reduce:
        return 'You are good enough to train, but not to squeeze full value from the original dose. Keep $workoutLabel, just make it shorter and cleaner.';
      case CoachRecommendationAction.swap:
        return 'The original session is too expensive for today. A lower-risk aerobic version gives you a much better chance of keeping the rest of the week useful.';
      case CoachRecommendationAction.recover:
        return 'The current signals say you will move forward faster by recovering today than by forcing $workoutLabel.';
    }
  }

  List<String> _recommendationAdjustments({
    required CoachRecommendationAction action,
    required CoachDayPlan dayPlan,
    required bool hasPain,
    required bool feelsIll,
    required int? daysToTarget,
  }) {
    final primaryWorkout = dayPlan.workouts.firstOrNull;
    if (daysToTarget == 0) {
      return [
        if (primaryWorkout != null)
          'Follow the race script: ${primaryWorkout.title}.',
        'Keep the warm-up progressive. Start easy, open range gradually, and finish feeling ready instead of rushed.',
        'The first minutes of the race should feel controlled enough that you still have tactical choices later.',
      ];
    }
    if (daysToTarget == 1) {
      return [
        if (primaryWorkout != null)
          'Keep ${primaryWorkout.title} short and smooth.',
        'Do not test fitness today. Touch rhythm, then get out.',
        'Have race kit, breakfast, and travel logistics decided before the evening.',
      ];
    }
    switch (action) {
      case CoachRecommendationAction.execute:
        return [
          if (primaryWorkout != null)
            'Run the main session exactly as prescribed: ${primaryWorkout.title}.',
          'Keep the warm-up patient so the quality arrives on time, not in the first minutes.',
          'Do not turn the cool-down into bonus work just because the day feels good.',
        ];
      case CoachRecommendationAction.reduce:
        return [
          if (primaryWorkout != null)
            'Keep ${primaryWorkout.title}, but cut total duration or volume by 15-20%.',
          'Keep the main objective and skip any extra strides, add-ons, or ego reps.',
          'If the first third already feels heavy, downgrade again instead of bargaining with the plan.',
        ];
      case CoachRecommendationAction.swap:
        return [
          hasPain
              ? 'Replace impact work with 45-60 min easy bike, elliptical, or brisk walking.'
              : 'Replace the original session with 40-60 min low-intensity aerobic work.',
          'Keep cadence smooth and effort conversational from start to finish.',
          'Preserve rhythm today so the next key day still has a chance to be useful.',
        ];
      case CoachRecommendationAction.recover:
        return [
          feelsIll
              ? 'Take full rest and treat recovery as the main session.'
              : 'Take full rest or limit the day to 20-30 min easy walking and mobility.',
          'Double down on hydration, food quality, and an earlier bedtime tonight.',
          'Only return to normal load when the basic markers feel calmer, not when guilt kicks in.',
        ];
    }
  }

  List<String> _recommendationSignals({
    required CoachConnectedSnapshot snapshot,
    required CoachDailyCheckIn? checkIn,
  }) {
    final signals = <String>[
      'Baseline readiness ${snapshot.readinessScore}/100.',
      'Baseline fatigue ${snapshot.fatigueScore}/100.',
    ];
    if (checkIn == null) {
      signals.add('No daily check-in logged yet.');
      return signals;
    }
    signals.add('Sleep ${checkIn.sleepQuality}/5.');
    signals.add('Soreness ${checkIn.soreness}/5.');
    signals.add('Stress ${checkIn.stress}/5.');
    signals.add('Motivation ${checkIn.motivation}/5.');
    if (checkIn.hasPain) signals.add('Pain flag raised.');
    if (checkIn.feelsIll) signals.add('Illness flag raised.');
    if (checkIn.note != null && checkIn.note!.trim().isNotEmpty) {
      signals.add('Athlete note: ${checkIn.note!.trim()}');
    }
    return signals;
  }

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _ymd(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.toIso8601String().split('T').first;
  }

  String _confidenceLabel(int score) {
    if (score >= 82) return 'High confidence';
    if (score >= 66) return 'Good confidence';
    if (score >= 48) return 'Moderate confidence';
    return 'Low confidence';
  }

  String _priorityTitleForAction(CoachRecommendationAction action) {
    switch (action) {
      case CoachRecommendationAction.execute:
        return 'Hit the main session with control';
      case CoachRecommendationAction.reduce:
        return 'Preserve quality, cut cost';
      case CoachRecommendationAction.swap:
        return 'Protect the block with a lower-risk stimulus';
      case CoachRecommendationAction.recover:
        return 'Make recovery the primary session';
    }
  }

  String _priorityBodyForAction(
    CoachRecommendationAction action,
    CoachTodayRecommendation recommendation,
  ) {
    switch (action) {
      case CoachRecommendationAction.execute:
        return 'The green light is earned, not free. The highest-value move is to execute cleanly without turning confidence into extra junk load.';
      case CoachRecommendationAction.reduce:
        return 'Today is about staying in rhythm while refusing unnecessary cost. A smaller clean session beats a full session that leaks into tomorrow.';
      case CoachRecommendationAction.swap:
        return 'The best decision is to keep the routine alive while lowering mechanical and metabolic risk enough that the week can still recover.';
      case CoachRecommendationAction.recover:
        return 'The next best adaptation is coming from rest, food, fluids, and a calmer nervous system, not from squeezing training density out of a bad signal.';
    }
  }

  String _focusForPhase(CoachPhase phase) {
    switch (phase) {
      case CoachPhase.reset:
        return 'Use this phase to rebuild rhythm, trust, and tissue tolerance before chasing sharper work.';
      case CoachPhase.base:
        return 'The base phase should make easy volume more automatic and less emotionally expensive.';
      case CoachPhase.build:
        return 'Build phase should increase specificity without letting every week feel like proof-of-fitness.';
      case CoachPhase.peak:
        return 'Peak phase should sharpen execution and late-session control more than raw training quantity.';
      case CoachPhase.taper:
        return 'Taper phase should remove dead fatigue while keeping confidence and rhythm alive.';
      case CoachPhase.race:
        return 'Race phase should prioritize restraint, logistics, and confidence over one extra hard day.';
      case CoachPhase.transition:
        return 'Transition phase should absorb the season and turn lessons into the next cycle, not force momentum for its own sake.';
    }
  }

  String _phaseBriefing(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
    CoachWeek coachWeek,
    CoachWeekExecutionSummary? weekSummary,
  ) {
    final executionText = weekSummary == null
        ? 'Execution feedback is still thin.'
        : 'Execution score is ${weekSummary.executionScore}/100.';
    return '${coachWeek.phase.displayName} phase for ${profile.goal.displayName}. ${coachWeek.theme} ${snapshot.summary} $executionText';
  }

  String _phaseLesson(CoachPhase phase) {
    switch (phase) {
      case CoachPhase.reset:
        return 'Reset phase is about rebuilding trust with the routine. The best sessions feel almost too simple, because the goal is to make the next weeks possible again.';
      case CoachPhase.base:
        return 'Base phase works when easy volume becomes repeatable and psychologically cheap. You are building a platform, not auditioning fitness every few days.';
      case CoachPhase.build:
        return 'Build phase raises specificity, but it still depends on restraint. The point is not to prove fitness in training, it is to arrive at race-specific work without cumulative chaos.';
      case CoachPhase.peak:
        return 'Peak phase sharpens what already exists. More work is not the point; clearer race rhythm, better pacing, and better freshness management are.';
      case CoachPhase.taper:
        return 'Taper is not doing nothing. It is removing dead fatigue while preserving confidence, routine, and the feeling that your body still knows what to do.';
      case CoachPhase.race:
        return 'Race phase rewards simplicity. Calm logistics, predictable fueling, and disciplined starts outperform last-minute cleverness.';
      case CoachPhase.transition:
        return 'Transition is where sustainable athletes keep improving. The work here is absorbing lessons honestly instead of forcing momentum out of fatigue.';
    }
  }

  bool _isRaceGoal(CoachGoal goal) {
    switch (goal) {
      case CoachGoal.specialist400m:
      case CoachGoal.specialist800m:
      case CoachGoal.specialist1500m:
      case CoachGoal.specialist3000m:
      case CoachGoal.first5k:
      case CoachGoal.faster5k:
      case CoachGoal.faster10k:
      case CoachGoal.halfMarathon:
      case CoachGoal.marathon:
      case CoachGoal.ultra:
      case CoachGoal.granFondo:
      case CoachGoal.climbingBlock:
      case CoachGoal.duathlon:
        return true;
      case CoachGoal.consistency:
      case CoachGoal.bikeBase:
      case CoachGoal.returnToSport:
        return false;
    }
  }

  bool _isTrackGoal(CoachGoal goal) {
    return goal == CoachGoal.specialist400m ||
        goal == CoachGoal.specialist800m ||
        goal == CoachGoal.specialist1500m ||
        goal == CoachGoal.specialist3000m;
  }

  List<String> _raceSplitCues(
    CoachGoal goal,
    CoachPhase phase,
    String? goalPace,
  ) {
    final paceText = goalPace ?? 'goal effort';
    switch (goal) {
      case CoachGoal.specialist400m:
        return [
          'Opening: accelerate assertively, then settle into tall mechanics before the back straight gets ragged.',
          'Middle: stay relaxed through the shoulders and keep cadence crisp instead of forcing length.',
          'Finish: the final 120 m is about posture, arms, and courage without panic.',
        ];
      case CoachGoal.specialist800m:
        return [
          'Opening: commit to race position early, but keep the first 200 m under emotional control.',
          'Middle: lock into rhythm on the back straight and protect posture instead of pressing too soon.',
          'Finish: with 250 m to go, race the line with quick arms and compact mechanics.',
        ];
      case CoachGoal.specialist1500m:
        return [
          'Opening: get position with calm feet and quiet shoulders instead of spending emotion in the first 300 m.',
          'Middle: settle into relaxed race rhythm and keep the stride under you while the pack stretches.',
          'Finish: the bell lap is for commitment, but only after you still have posture to spend.',
        ];
      case CoachGoal.specialist3000m:
        return [
          'Opening: make the early laps feel boringly organized.',
          'Middle: protect rhythm, cadence, and composure while others drift out of economy.',
          'Finish: squeeze over the last kilometer gradually so the kick arrives from rhythm, not panic.',
        ];
      case CoachGoal.marathon:
      case CoachGoal.ultra:
        return [
          'Opening: run calmer than the crowd and settle under $paceText before you try to race anyone.',
          'Middle: lock into fueling rhythm and let discipline, not emotion, hold the pace together.',
          'Final third: only squeeze once posture and rhythm still look controlled.',
        ];
      case CoachGoal.halfMarathon:
      case CoachGoal.faster10k:
        return [
          'Opening: first 10-15 minutes should feel almost frustratingly controlled.',
          'Middle: hold $paceText by staying mechanically smooth rather than constantly checking the watch.',
          'Finish: if breathing stays organized, let the effort rise gradually instead of surging randomly.',
        ];
      case CoachGoal.first5k:
      case CoachGoal.faster5k:
        return [
          'Opening: get clear space, then settle before the adrenaline turns the first minute into a mistake.',
          'Middle: race the rhythm and keep the stride compact, fast, and under you.',
          'Finish: the last segment is where you spend courage, not the first.',
        ];
      case CoachGoal.granFondo:
      case CoachGoal.climbingBlock:
      case CoachGoal.bikeBase:
        return [
          'Opening: ride capped and aerodynamic until the field calms down.',
          'Middle: use climbs and headwinds to stay disciplined, not heroic.',
          'Finish: only spend hard efforts where they change outcome, not where they just feel dramatic.',
        ];
      case CoachGoal.duathlon:
        return [
          'Run 1: keep cadence quick and intensity under control so the bike starts clean.',
          'Bike: protect the legs from ego spikes and fuel before you feel behind.',
          'Run 2: first minutes off the bike are about posture and patience, then compete late.',
        ];
      case CoachGoal.consistency:
      case CoachGoal.returnToSport:
        return [
          'The win condition is clean execution and leaving the event healthy enough to train well next week.',
          'Pace by control, not comparison.',
          'Finish with confidence, not damage.',
        ];
    }
  }

  List<String> _raceChecklist(CoachGoal goal, CoachPhase phase) {
    final checklist = <String>[
      'Rehearse breakfast and pre-start hydration before race day.',
      'Set the watch screen to fewer fields so execution stays simple under stress.',
      'Warm up long enough to feel ready, but not so long that the race starts tired.',
    ];
    if (_isTrackGoal(goal)) {
      checklist.add(
        'Spike up only after the body already feels hot, elastic, and mentally settled.',
      );
      checklist.add(
        'Keep the final drills and strides snappy but short. Track races reward sharpness, not extra volume.',
      );
    }
    if (phase == CoachPhase.taper || phase == CoachPhase.race) {
      checklist.add(
        'Protect emotional calm in race week. Extra walking, poor sleep, and anxious “testing” count too.',
      );
    }
    if (goal == CoachGoal.marathon || goal == CoachGoal.ultra) {
      checklist.add(
        'Treat fueling schedule as non-negotiable from the start of the event, not only once fatigue appears.',
      );
    }
    return checklist;
  }

  Future<WeeklyPlan> exportCoachWeek({
    required CoachAthleteProfile profile,
    required CoachWeek coachWeek,
    bool allowOverwriteExisting = true,
    WeeklyPlan? preloadedExistingWeek,
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final existingWeek =
        preloadedExistingWeek ?? await getWeekPlan(coachWeek.startDate);
    if (epoch != _cacheEpoch) {
      return WeeklyPlan(
        id: 'aborted_${coachWeek.startDate.millisecondsSinceEpoch}',
        name: 'Coach Week',
        weekStartDate: coachWeek.startDate,
        workouts: const <PlannedWorkout>[],
        totalPlannedDistance: 0,
        totalPlannedDuration: Duration.zero,
      );
    }
    if (existingWeek != null &&
        !_isCoachManagedPlan(existingWeek) &&
        !allowOverwriteExisting) {
      return existingWeek;
    }

    final workouts = <PlannedWorkout>[];
    final existingByKey = {
      for (final workout in existingWeek?.workouts ?? const <PlannedWorkout>[])
        _coachWorkoutKey(
          day: workout.day,
          title: workout.title,
          type: workout.type,
        ): workout,
    };

    for (final day in coachWeek.days) {
      final weekDay = WeekDay.values[day.date.weekday - 1];
      final daySlots = day.slots.isEmpty
          ? day.workouts
                .map(
                  (workout) => CoachWorkoutSlot(
                    partOfDay: CoachDayPart.afternoon,
                    workout: workout,
                  ),
                )
                .toList()
          : day.slots;
      for (final slot in daySlots) {
        final workout = slot.workout;
        final titledWorkout =
            '${slot.partOfDay.displayName} • ${workout.title}';
        final intervalPreset = IntervalWorkoutPreset.fromCoachWorkout(workout);
        final estimatedPaceSeconds =
            (workout.distanceKm != null &&
                workout.distanceKm! > 0 &&
                workout.duration.inSeconds > 0)
            ? (workout.duration.inSeconds / workout.distanceKm!)
                  .clamp(150.0, 600.0)
                  .toDouble()
            : null;
        final paceSec = estimatedPaceSeconds?.round() ?? 240;
        final List<IntervalSegment>? structuredIntervals;
        if (intervalPreset == null) {
          structuredIntervals = null;
        } else if (intervalPreset.segments != null &&
            intervalPreset.segments!.isNotEmpty) {
          structuredIntervals = intervalPreset.segments!
              .map(
                (s) => IntervalSegment(
                  distance: s.distance,
                  paceSeconds: s.paceSeconds > 0 ? s.paceSeconds : paceSec,
                  restSeconds: s.restSeconds > 0
                      ? s.restSeconds
                      : intervalPreset.recoveryDuration.inSeconds,
                ),
              )
              .toList(growable: false);
        } else if (intervalPreset.isDistanceBased) {
          structuredIntervals = List<IntervalSegment>.generate(
            intervalPreset.repetitions,
            (_) => IntervalSegment(
              distance: intervalPreset.workDistanceMeters! / 1000.0,
              paceSeconds: paceSec,
              restSeconds: intervalPreset.recoveryDuration.inSeconds,
            ),
            growable: false,
          );
        } else if (intervalPreset.workDuration != null &&
            intervalPreset.workDuration!.inSeconds > 0) {
          final estimatedKm = intervalPreset.workDuration!.inSeconds / paceSec;
          structuredIntervals = List<IntervalSegment>.generate(
            intervalPreset.repetitions,
            (_) => IntervalSegment(
              distance: estimatedKm,
              paceSeconds: paceSec,
              restSeconds: intervalPreset.recoveryDuration.inSeconds,
            ),
            growable: false,
          );
        } else {
          structuredIntervals = null;
        }
        final generated = PlannedWorkout(
          id: 'coach_${coachWeek.startDate.millisecondsSinceEpoch}_${workout.id}',
          day: weekDay,
          type: workout.type,
          title: titledWorkout,
          plannedDistance: workout.distanceKm,
          plannedDuration: workout.duration,
          hrZone: _hrZoneForIntensity(workout.intensityLabel),
          paceZone: _paceZoneForIntensity(workout.intensityLabel),
          targetPaceSeconds: estimatedPaceSeconds,
          intervals: structuredIntervals,
          description:
              'Window: ${slot.partOfDay.displayName}\n\n${workout.objective}\n\n${workout.structure}\n\nCue: ${workout.executionCue}\nFuel: ${workout.fueling}\nFallback: ${workout.fallback}',
        );
        final existing =
            existingByKey[_coachWorkoutKey(
              day: weekDay,
              title: titledWorkout,
              type: workout.type,
            )];
        workouts.add(
          existing == null
              ? generated
              : generated.copyWith(
                  id: existing.id,
                  isCompleted: existing.isCompleted,
                  actualSessionId: existing.actualSessionId,
                  review: existing.review,
                ),
        );
      }
    }

    final totalDistance = workouts.fold<double>(
      0,
      (sum, workout) => sum + (workout.plannedDistance ?? 0),
    );
    final totalDuration = workouts.fold<Duration>(
      Duration.zero,
      (sum, workout) => sum + (workout.plannedDuration ?? Duration.zero),
    );

    final weeklyPlan = WeeklyPlan(
      id: existingWeek != null && _isCoachManagedPlan(existingWeek)
          ? existingWeek.id
          : 'coach_${coachWeek.startDate.millisecondsSinceEpoch}',
      name: '${profile.goal.displayName} Coach Week',
      weekStartDate: coachWeek.startDate,
      workouts: workouts,
      totalPlannedDistance: totalDistance,
      totalPlannedDuration: totalDuration,
    );
    await saveWeeklyPlan(weeklyPlan, expectedEpoch: epoch);
    return weeklyPlan;
  }

  static Future<WeeklyPlan?>? _inFlightAutoRefresh;

  Future<WeeklyPlan?> autoRefreshCurrentCoachWeek({
    String reason = 'Coach auto-refresh',
  }) {
    final existing = _inFlightAutoRefresh;
    if (existing != null) return existing;
    final epoch = _cacheEpoch;
    late final Future<WeeklyPlan?> future;
    future = _runAutoRefreshCurrentCoachWeek(reason: reason, epoch: epoch)
        .whenComplete(() {
          if (_cacheEpoch == epoch && identical(_inFlightAutoRefresh, future)) {
            _inFlightAutoRefresh = null;
          }
        });
    _inFlightAutoRefresh = future;
    return future;
  }

  Future<WeeklyPlan?> _runAutoRefreshCurrentCoachWeek({
    required String reason,
    required int epoch,
  }) async {
    final currentWeekStart = DateTime.now().subtract(
      Duration(days: DateTime.now().weekday - 1),
    );
    final existingWeek = await getWeekPlan(currentWeekStart);
    if (_cacheEpoch != epoch) return null;
    await markCoachDataChanged(
      reason,
      scheduleBackup: false,
      expectedEpoch: epoch,
    );
    if (_cacheEpoch != epoch) return null;
    if (existingWeek != null && !_isCoachManagedPlan(existingWeek)) {
      return existingWeek;
    }

    final dataResults = await Future.wait<dynamic>([
      getCoachProfile(),
      TrainingService().getAllTrainingSessions(),
    ]);
    if (_cacheEpoch != epoch) return null;
    final profile = dataResults[0] as CoachAthleteProfile;
    final recentSessions = dataResults[1] as List<TrainingSession>;
    final recentCutoff = DateTime.now().subtract(const Duration(days: 42));
    final filteredSessions = recentSessions
        .where((session) => session.dateTime.isAfter(recentCutoff))
        .toList();
    final snapshot = await buildConnectedSnapshot(filteredSessions);
    if (_cacheEpoch != epoch) return null;
    final coachPlan = await compute(_buildCoachPlanIsolate, (
      profile: profile,
      recentSessions: filteredSessions,
      weeklyPlans: const <WeeklyPlan>[],
      snapshot: snapshot,
      weekStart: currentWeekStart,
    ));
    if (_cacheEpoch != epoch) return null;
    return exportCoachWeek(
      profile: coachPlan.profile,
      coachWeek: coachPlan.weeks.first,
      allowOverwriteExisting: true,
      preloadedExistingWeek: existingWeek,
      expectedEpoch: epoch,
    );
  }

  bool _isCoachManagedPlan(WeeklyPlan plan) {
    return plan.id.startsWith('coach_') ||
        plan.name.toLowerCase().contains('coach week');
  }

  String _coachWorkoutKey({
    required WeekDay day,
    required String title,
    required TrainingType type,
  }) {
    return '${day.index}|${type.index}|${title.toLowerCase()}';
  }

  double _inferRunningBaseline(
    CoachAthleteProfile profile,
    List<TrainingSession> recentSessions,
    CoachConnectedSnapshot snapshot,
  ) {
    if (snapshot.recentRunKm > 0) {
      return math.max(12, snapshot.recentRunKm / 2);
    }
    final runningDistance = recentSessions
        .where((session) => session.activityType.isRunningLike)
        .fold<double>(0, (sum, session) => sum + session.distance);
    if (runningDistance <= 0) return profile.currentWeeklyRunKm;
    return math.max(12, runningDistance / 2);
  }

  double _inferCyclingBaseline(
    CoachAthleteProfile profile,
    List<TrainingSession> recentSessions,
    CoachConnectedSnapshot snapshot,
  ) {
    if (snapshot.recentRideHours > 0) {
      return math.max(1.0, snapshot.recentRideHours / 2);
    }
    final rideMinutes = recentSessions
        .where((session) => session.activityType.isCyclingLike)
        .fold<int>(0, (sum, session) => sum + session.duration.inMinutes);
    if (rideMinutes <= 0) return profile.currentWeeklyRideHours;
    return math.max(1.0, rideMinutes / 120);
  }

  CoachPhase _determinePhase(CoachAthleteProfile profile, DateTime weekStart) {
    final activeEvent = _activeTargetEvent(profile, weekStart);
    final targetDate = activeEvent?.date;
    if (profile.goal == CoachGoal.returnToSport) return CoachPhase.reset;
    if (targetDate == null) return CoachPhase.base;

    final daysToRace = targetDate.difference(weekStart).inDays;
    if (_isMajorRace(activeEvent!)) {
      if (daysToRace <= 3) return CoachPhase.race;
      if (daysToRace <= 14 + activeEvent.travelDaysBefore) {
        return CoachPhase.taper;
      }
      if (daysToRace <= 35) return CoachPhase.peak;
      if (daysToRace <= 84) return CoachPhase.build;
      return CoachPhase.base;
    }
    if (activeEvent.tier == CoachEventTier.b) {
      if (daysToRace <= 2) return CoachPhase.race;
      if (daysToRace <= 7) return CoachPhase.peak;
      if (daysToRace <= 28) return CoachPhase.build;
      return CoachPhase.base;
    }
    if (daysToRace <= 1) return CoachPhase.race;
    if (daysToRace <= 5) return CoachPhase.build;
    return CoachPhase.base;
  }

  CoachWeek _buildWeek({
    required CoachAthleteProfile profile,
    required double baselineRunKm,
    required double baselineRideHours,
    required DateTime weekStart,
    required int weekOffset,
    required CoachConnectedSnapshot snapshot,
    required _CoachAthleteLearning learning,
    required _CoachWeekReality reality,
  }) {
    final phase = _determinePhase(profile, weekStart);
    final isDeload = weekOffset == 2;
    final runTarget = _weekRunTarget(
      profile: profile,
      baselineRunKm: baselineRunKm,
      phase: phase,
      weekOffset: weekOffset,
      isDeload: isDeload,
      snapshot: snapshot,
    );
    final rideTarget = _weekRideTarget(
      profile: profile,
      baselineRideHours: baselineRideHours,
      phase: phase,
      weekOffset: weekOffset,
      isDeload: isDeload,
      snapshot: snapshot,
    );
    final intensityDistribution = _distributionFor(profile.intensityModel);
    final days = _buildWeekDays(
      profile: profile,
      weekStart: weekStart,
      phase: phase,
      runTarget: runTarget,
      rideTarget: rideTarget,
      intensityDistribution: intensityDistribution,
      learning: learning,
      reality: reality,
      snapshot: snapshot,
    );

    return CoachWeek(
      startDate: weekStart,
      phase: phase,
      theme: _themeFor(profile, phase, isDeload),
      runningKmTarget: runTarget,
      cyclingHoursTarget: rideTarget,
      strengthSessionsTarget: profile.strengthDaysPerWeek,
      intensityDistribution: intensityDistribution,
      adaptationTargets: _adaptationTargets(profile, phase),
      days: days,
    );
  }

  double _weekRunTarget({
    required CoachAthleteProfile profile,
    required double baselineRunKm,
    required CoachPhase phase,
    required int weekOffset,
    required bool isDeload,
    required CoachConnectedSnapshot snapshot,
  }) {
    if (!_supportsRunning(profile)) {
      return 0;
    }
    double multiplier = switch (phase) {
      CoachPhase.reset => 0.65,
      CoachPhase.base => 1.0 + (weekOffset * 0.05),
      CoachPhase.build => 1.08 + (weekOffset * 0.04),
      CoachPhase.peak => 1.02,
      CoachPhase.taper => 0.78,
      CoachPhase.race => 0.45,
      CoachPhase.transition => 0.6,
    };
    if (isDeload) multiplier *= 0.78;
    if (profile.injurySensitive) multiplier *= 0.92;
    if (snapshot.fatigueScore >= 70) multiplier *= 0.85;
    if (snapshot.readinessScore >= 82 && !isDeload) multiplier *= 1.04;

    // === USER CONTEXT DYNAMIC ADAPTATIONS ===
    final ctx = snapshot.userContext;

    // 104. Work stress score
    if (ctx.workStressScore > 7) {
      multiplier *= (1.0 - (ctx.workStressScore - 7) * 0.04);
    }
    // 116. Work peak periods
    if (ctx.workPeakPeriods.isNotEmpty) {
      multiplier *= 0.85;
    }
    // 127. Volume tolerance
    multiplier *= (0.8 + (ctx.volumeTolerance / 10.0) * 0.4);

    // 131-136. Injury history reduction for active injuries
    final hasActiveRunInjury =
        ctx.injuryAnkle == 'active' ||
        ctx.injuryKnee == 'active' ||
        ctx.injuryHamstring == 'active' ||
        ctx.injuryAchilles == 'active' ||
        ctx.injuryBack == 'active' ||
        ctx.injuryHip == 'active';
    if (hasActiveRunInjury) {
      multiplier *= 0.72; // deep 28% reduction for active running injuries
    }

    // 176. Bad sleep days
    if (ctx.badSleepDaysPerWeek >= 4) {
      multiplier *= 0.88;
    } else if (ctx.badSleepDaysPerWeek >= 2) {
      multiplier *= 0.95;
    }

    return double.parse((baselineRunKm * multiplier).toStringAsFixed(1));
  }

  double _weekRideTarget({
    required CoachAthleteProfile profile,
    required double baselineRideHours,
    required CoachPhase phase,
    required int weekOffset,
    required bool isDeload,
    required CoachConnectedSnapshot snapshot,
  }) {
    if (!_supportsCycling(profile)) {
      return 0;
    }
    double multiplier = switch (phase) {
      CoachPhase.reset => 0.7,
      CoachPhase.base => 1.0 + (weekOffset * 0.06),
      CoachPhase.build => 1.1 + (weekOffset * 0.04),
      CoachPhase.peak => 1.0,
      CoachPhase.taper => 0.75,
      CoachPhase.race => 0.45,
      CoachPhase.transition => 0.65,
    };
    if (isDeload) multiplier *= 0.8;
    if (snapshot.fatigueScore >= 70) multiplier *= 0.86;
    if (snapshot.readinessScore >= 82 && !isDeload) multiplier *= 1.05;

    // === USER CONTEXT DYNAMIC ADAPTATIONS ===
    final ctx = snapshot.userContext;

    // 104. Work stress score
    if (ctx.workStressScore > 7) {
      multiplier *= (1.0 - (ctx.workStressScore - 7) * 0.03);
    }
    // 116. Work peak periods
    if (ctx.workPeakPeriods.isNotEmpty) {
      multiplier *= 0.88;
    }
    // 127. Volume tolerance
    multiplier *= (0.85 + (ctx.volumeTolerance / 10.0) * 0.3);

    // 131-136. Injury history reduction for active injuries
    final hasActiveRideInjury =
        ctx.injuryBack == 'active' ||
        ctx.injuryHip == 'active' ||
        ctx.injuryKnee == 'active';
    if (hasActiveRideInjury) {
      multiplier *= 0.82;
    }

    // 176. Bad sleep days
    if (ctx.badSleepDaysPerWeek >= 4) {
      multiplier *= 0.90;
    }

    return double.parse((baselineRideHours * multiplier).toStringAsFixed(1));
  }

  CoachIntensityDistribution _distributionFor(
    CoachIntensityModel intensityModel,
  ) {
    switch (intensityModel) {
      case CoachIntensityModel.conservative:
        return const CoachIntensityDistribution(low: 88, moderate: 8, high: 4);
      case CoachIntensityModel.polarized:
        return const CoachIntensityDistribution(low: 82, moderate: 8, high: 10);
      case CoachIntensityModel.pyramidal:
        return const CoachIntensityDistribution(low: 75, moderate: 17, high: 8);
      case CoachIntensityModel.thresholdFocused:
        return const CoachIntensityDistribution(
          low: 68,
          moderate: 22,
          high: 10,
        );
    }
  }

  List<CoachDayPlan> _buildWeekDays({
    required CoachAthleteProfile profile,
    required DateTime weekStart,
    required CoachPhase phase,
    required double runTarget,
    required double rideTarget,
    required CoachIntensityDistribution intensityDistribution,
    required _CoachAthleteLearning learning,
    required _CoachWeekReality reality,
    required CoachConnectedSnapshot snapshot,
  }) {
    final days = <CoachDayPlan>[];
    final runShare = _runDistanceShares(profile);
    final rideShare = _rideDurationShares(profile);
    var runIndex = 0;
    var rideIndex = 0;
    var strengthAssigned = 0;
    final totalWeeklySlots = _totalWeeklySlots(profile);
    final doubleDayCount = _doubleDayCount(profile);
    final activeEvent = _activeTargetEvent(profile, weekStart);
    final raceDate = _raceDateForWeek(profile, weekStart);
    final travelStartDate =
        activeEvent == null || activeEvent.travelDaysBefore <= 0
        ? null
        : DateTime(
            activeEvent.date.year,
            activeEvent.date.month,
            activeEvent.date.day,
          ).subtract(Duration(days: activeEvent.travelDaysBefore));
    final primaryDay = _resolvePrimaryDay(
      profile,
      weekStart,
      raceDate,
      totalWeeklySlots: totalWeeklySlots,
    );
    final secondaryDay = _resolveSecondaryDay(
      profile,
      weekStart,
      raceDate,
      primaryDay,
      totalWeeklySlots: totalWeeklySlots,
    );
    final longDay = _resolveLongDay(
      profile,
      weekStart,
      raceDate,
      totalWeeklySlots: totalWeeklySlots,
    );

    for (var i = 0; i < 7; i++) {
      final date = weekStart.add(Duration(days: i));
      final day = WeekDay.values[i];
      final slots = <CoachWorkoutSlot>[];
      final checkpoints = <String>[];
      CoachStrain strain = CoachStrain.low;
      String title = 'Aerobic support';
      String subtitle = 'Hold the plan together with clean execution.';
      final availability = _availabilityFor(profile, day);
      final parts = availability.parts;
      final slotCountToday = parts.length;
      final daysToRace = raceDate?.difference(date).inDays;
      final daysToTravel = travelStartDate?.difference(date).inDays;
      final daysAfterRace = raceDate == null
          ? null
          : date.difference(raceDate).inDays;
      late final String dayRole;

      if (parts.isEmpty) {
        days.add(
          CoachDayPlan(
            date: date,
            title: 'No training windows',
            subtitle:
                'Coach is leaving this day open based on the schedule you set.',
            strain: CoachStrain.off,
            workouts: const [],
            slots: const [],
            checkpoints: const [
              'If the day opens up, keep it to gentle mobility or a walk.',
              'Protein, hydration, and bedtime still move the next session forward.',
            ],
          ),
        );
        continue;
      }

      if (raceDate != null && _sameDay(date, raceDate)) {
        dayRole = 'race';
        final workout = _raceDayWorkout(profile, learning: learning);
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll(_raceDayCheckpoints(profile));
        strain = activeEvent == null || _isMajorRace(activeEvent)
            ? CoachStrain.peak
            : CoachStrain.high;
        title = 'Race day';
        subtitle =
            'Everything bends toward clean warm-up, calm pacing, and disciplined execution today.';
      } else if (daysToRace == 1 &&
          (activeEvent == null || !_isMinorRace(activeEvent))) {
        dayRole = 'preRacePrimer';
        final workout = _preRacePrimerWorkout(profile, learning: learning);
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Finish wanting more, not proving fitness.',
          'Set kit, breakfast, and logistics before the evening gets noisy.',
        ]);
        strain = CoachStrain.low;
        title = 'Pre-race primer';
        subtitle =
            'Keep the body awake while protecting freshness for tomorrow.';
      } else if (daysToRace == 2 &&
          (activeEvent == null || _isMajorRace(activeEvent))) {
        dayRole = 'preRaceProtection';
        final workout = _preRaceSupportWorkout(
          profile,
          sharpen: false,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Stay relaxed and short. Nothing today should steal from race rhythm.',
          'Hydrate early so tomorrow stays simple.',
        ]);
        strain = CoachStrain.low;
        title = 'Freshness protection';
        subtitle = 'Light support only so the race week keeps opening up.';
      } else if (daysToRace == 3 &&
          (activeEvent == null || _isMajorRace(activeEvent))) {
        dayRole = 'preRaceSharpen';
        final workout = _preRaceSupportWorkout(
          profile,
          sharpen: true,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Touch rhythm, not fatigue.',
          'If the body feels heavy, cut volume before you cut control.',
        ]);
        strain = CoachStrain.moderate;
        title = 'Sharpening touch';
        subtitle =
            'Just enough quality to stay switched on without spending the race.';
      } else if (daysToTravel == 0 && activeEvent != null) {
        dayRole = 'travel';
        final workout = _preRaceSupportWorkout(
          profile,
          sharpen: false,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Travel day counts as load. Keep movement light and logistics simple.',
          'Hydrate earlier than usual and avoid turning the day into extra steps plus hidden fatigue.',
        ]);
        strain = CoachStrain.low;
        title = 'Travel protection day';
        subtitle =
            'The coach is treating travel as real cost and protecting freshness before the event window opens fully.';
      } else if (daysAfterRace != null &&
          daysAfterRace >= 1 &&
          daysAfterRace <= 2) {
        dayRole = 'postRaceRecovery';
        final workout = _postRaceRecoveryWorkout(profile);
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Let soreness and nervous-system cost dictate the day.',
          'Recovery habits matter more than extra minutes.',
        ]);
        strain = CoachStrain.low;
        title = 'Post-race absorb';
        subtitle =
            'Use the day to come back to yourself before building again.';
      } else if (day == primaryDay) {
        dayRole = 'primary';
        final workout = _qualityWorkout(
          profile: profile,
          phase: phase,
          runDistanceKm: runTarget * runShare[runIndex % runShare.length],
          rideHours: rideTarget * rideShare[rideIndex % rideShare.length],
          primary: true,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll(_qualityCheckpoints(workout));
        strain = CoachStrain.high;
        title = 'Primary quality session';
        subtitle =
            'Highest signal workout of the week, placed into your best available window.';
        runIndex++;
        rideIndex++;
      } else if (day == secondaryDay) {
        dayRole = 'secondary';
        final workout = _qualityWorkout(
          profile: profile,
          phase: phase,
          runDistanceKm:
              runTarget * runShare[math.min(runIndex, runShare.length - 1)],
          rideHours:
              rideTarget * rideShare[math.min(rideIndex, rideShare.length - 1)],
          primary: false,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll(_qualityCheckpoints(workout));
        strain = CoachStrain.moderate;
        title = 'Secondary stimulus';
        subtitle = 'Build range without burning the whole week.';
        runIndex++;
        rideIndex++;
      } else if (day == longDay) {
        dayRole = 'long';
        final workout = _longWorkout(
          profile: profile,
          phase: phase,
          runTarget: runTarget,
          rideTarget: rideTarget,
          learning: learning,
        );
        slots.add(_slot(parts.first, workout));
        checkpoints.addAll([
          'Start controlled for the first third.',
          'Practice fueling exactly as you plan to race.',
        ]);
        strain = CoachStrain.peak;
        title = 'Long endurance anchor';
        subtitle =
            'Durability, fueling, and control under steady load in the main session window.';
      } else {
        dayRole = 'support';
        final aerobic = _supportWorkout(
          profile: profile,
          phase: phase,
          date: date,
          runTarget: runTarget,
          rideTarget: rideTarget,
          runIndex: runIndex,
          rideIndex: rideIndex,
          learning: learning,
          previousWorkout: days.lastOrNull?.slots.firstOrNull?.workout,
          previousDayRole: days.lastOrNull == null
              ? null
              : _dayRoleForPlan(days.last),
        );
        slots.add(_slot(parts.first, aerobic));
        checkpoints.addAll([
          'Keep ego out of the aerobic days.',
          'If heart rate drifts, shorten instead of forcing the target.',
        ]);
        if (aerobic.sport == 'Run') runIndex++;
        if (aerobic.sport == 'Bike') rideIndex++;
      }

      for (var slotIndex = 1; slotIndex < parts.length; slotIndex++) {
        final part = parts[slotIndex];
        if (_shouldAssignStrengthToSlot(
              profile: profile,
              totalWeeklySlots: totalWeeklySlots,
              doubleDayCount: doubleDayCount,
              slotCountToday: slotCountToday,
              dayRole: dayRole,
              daysToRace: daysToRace,
              daysAfterRace: daysAfterRace,
            ) &&
            strengthAssigned < profile.strengthDaysPerWeek &&
            day != longDay &&
            (daysToRace == null || daysToRace > 2) &&
            (daysAfterRace == null || daysAfterRace > 1)) {
          slots.add(_slot(part, _strengthWorkout(profile, learning: learning)));
          strengthAssigned++;
          continue;
        }
        slots.add(
          _slot(
            part,
            _secondarySlotWorkout(
              profile: profile,
              phase: phase,
              date: date,
              part: part,
              learning: learning,
              primaryWorkout: slots.first.workout,
              dayRole: dayRole,
              slotIndex: slotIndex,
              totalWeeklySlots: totalWeeklySlots,
              slotCountToday: slotCountToday,
            ),
          ),
        );
      }

      // === DYNAMIC ADAPTATIONS FROM USER CONTEXT (101-200) ===
      final uContext = snapshot.userContext;

      // 1. Chronotype & Training Time Alert
      if (uContext.chronotype == 'evening' &&
          (dayRole == 'race' || dayRole == 'primary')) {
        checkpoints.add(
          '🦉 Chronotype Alert: You are a night owl, but event/session rhythm may be earlier. Gradually adjust your light exposure and sleep window.',
        );
      } else if (uContext.chronotype == 'morning' && dayRole == 'long') {
        checkpoints.add(
          '☀️ Early Bird Sync: Schedule this long endurance session early to capitalize on your peak circadian alertness.',
        );
      }

      // 2. Injury Prehab Cues (131-136)
      if (uContext.injuryKnee == 'active') {
        checkpoints.add(
          '⚠️ Active Knee Guard: Perform 5-10 min of quad sets and glute activation before starting.',
        );
      } else if (uContext.injuryKnee == 'past') {
        checkpoints.add(
          '🛡️ Knee Prehab: Incorporate single-leg balance and hamstring bridges post-session.',
        );
      }

      if (uContext.injuryAchilles == 'active') {
        checkpoints.add(
          '⚠️ Active Achilles Guard: Avoid sudden speed changes. Perform eccentric heel drops and soleus stretches.',
        );
      } else if (uContext.injuryAchilles == 'past') {
        checkpoints.add(
          '🛡️ Achilles Prehab: Focus on ankle dorsiflexion mobility and calf raise endurance.',
        );
      }

      if (uContext.injuryBack == 'active') {
        checkpoints.add(
          '⚠️ Active Low-Back Guard: Keep core holds active. Focus on hip flexor flexibility to relieve lumbar stress.',
        );
      } else if (uContext.injuryBack == 'past') {
        checkpoints.add(
          '🛡️ Low-Back Prehab: Run on softer surfaces (trail/grass) where possible to lower compression.',
        );
      }

      if (uContext.injuryAnkle == 'active' || uContext.injuryAnkle == 'past') {
        checkpoints.add(
          '🛡️ Ankle Stability: Add proprioception exercises (e.g. single-leg balance) during your warm-up.',
        );
      }
      if (uContext.injuryHamstring == 'active' ||
          uContext.injuryHamstring == 'past') {
        checkpoints.add(
          '🛡️ Hamstring Shield: Ensure a thorough progressive warm-up; avoid cold sprint efforts.',
        );
      }
      if (uContext.injuryHip == 'active' || uContext.injuryHip == 'past') {
        checkpoints.add(
          '🛡️ Hip Alignment: Add glute activation drills and active mobility before the session.',
        );
      }

      // 3. Altitude Adjustments (122-123)
      if (uContext.raceAltitude > uContext.residenceAltitude + 500) {
        final difference = uContext.raceAltitude - uContext.residenceAltitude;
        checkpoints.add(
          '🏔️ Altitude Transition (${difference}m gap): Pacing targets will feel harder. Adjust target pace by 3-5% slower per 500m of net elevation increase.',
        );
      }

      // 4. GI & Caffeine (177-178)
      if (uContext.caffeineSensitivity == 'high' &&
          (dayRole == 'race' || dayRole == 'primary')) {
        checkpoints.add(
          '☕ Caffeine Caution: Highly sensitive. Restrict pre-workout caffeine doses and test alternative fuels early.',
        );
      }
      if (uContext.giSensitivity == 'high') {
        checkpoints.add(
          '🍼 GI Sensitivity: Finish pre-session meals at least 2.5 to 3 hours before starting to avoid gut distress.',
        );
      }

      // 5. Nutrition Context (186-187)
      if (uContext.veganDiet || uContext.vegetarianDiet) {
        checkpoints.add(
          '🌱 Plant-Based Recovery: Focus on leucine-rich plant proteins (soy, pea, hemp) within 45 mins of finishing.',
        );
      }

      // 6. Coaching Tone & Level Cues (195-197)
      String toneSuffix = '';
      if (uContext.coachingTone == 'elite') {
        toneSuffix =
            ' | Focus on technical efficiency and strict pacing discipline. Every margin counts.';
      } else if (uContext.coachingTone == 'supportive') {
        toneSuffix =
            ' | You are making great progress. Listen to your body and celebrate the consistency!';
      } else if (uContext.coachingTone == 'calm') {
        toneSuffix =
            ' | Breathe deeply, stay relaxed, and keep stress levels low throughout the session.';
      } else if (uContext.coachingTone == 'minimalist') {
        toneSuffix = ' | Execute cleanly. No fluff.';
      }

      if (toneSuffix.isNotEmpty && checkpoints.isNotEmpty) {
        checkpoints[0] = checkpoints[0] + toneSuffix;
      }

      // 7. Instruction Length Adaptation (196)
      if (uContext.instructionLength == 'short' && checkpoints.length > 2) {
        final trimmed = checkpoints.take(2).toList();
        checkpoints.clear();
        checkpoints.addAll(trimmed);
      }

      final workouts = slots.map((slot) => slot.workout).toList();

      days.add(
        CoachDayPlan(
          date: date,
          title: title,
          subtitle: _daySubtitleFromSlots(baseSubtitle: subtitle, slots: slots),
          strain: strain,
          workouts: workouts,
          slots: slots,
          checkpoints: checkpoints,
        ),
      );
    }

    return _applyWeekRealityAdjustments(
      days: days,
      profile: profile,
      phase: phase,
      runTarget: runTarget,
      rideTarget: rideTarget,
      learning: learning,
      reality: reality,
    );
  }

  CoachDayAvailability _availabilityFor(
    CoachAthleteProfile profile,
    WeekDay day,
  ) {
    return profile.weeklyAvailability.firstWhere(
      (entry) => entry.day == day,
      orElse: () => CoachDayAvailability(
        day: day,
        parts: day == profile.restDay
            ? const []
            : const [CoachDayPart.afternoon],
      ),
    );
  }

  bool _supportsRunning(CoachAthleteProfile profile) {
    if (profile.discipline == CoachDiscipline.cycling) return false;
    if (profile.runningDaysPerWeek <= 0) return false;
    return profile.currentWeeklyRunKm > 0;
  }

  bool _supportsCycling(CoachAthleteProfile profile) {
    if (profile.discipline == CoachDiscipline.running) return false;
    if (profile.cyclingDaysPerWeek <= 0) return false;
    return profile.currentWeeklyRideHours > 0;
  }

  DateTime? _raceDateForWeek(CoachAthleteProfile profile, DateTime weekStart) {
    final targetDate = _activeTargetEvent(profile, weekStart)?.date;
    if (targetDate == null) return null;
    final normalized = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
    );
    final weekEnd = weekStart.add(const Duration(days: 6));
    if (normalized.isBefore(weekStart) || normalized.isAfter(weekEnd)) {
      return null;
    }
    return normalized;
  }

  WeekDay _resolveLongDay(
    CoachAthleteProfile profile,
    DateTime weekStart,
    DateTime? raceDate, {
    required int totalWeeklySlots,
  }) {
    final candidates = <WeekDay>[
      WeekDay.saturday,
      WeekDay.sunday,
      WeekDay.friday,
      WeekDay.thursday,
      WeekDay.wednesday,
      WeekDay.tuesday,
      WeekDay.monday,
    ];
    var bestDay = WeekDay.saturday;
    var bestScore = -999;
    for (final day in candidates) {
      if (_availabilityFor(profile, day).parts.isEmpty) continue;
      final date = weekStart.add(Duration(days: day.index));
      if (raceDate != null && _sameDay(date, raceDate)) continue;
      if (raceDate != null && raceDate.difference(date).inDays <= 2) continue;
      final parts = _availabilityFor(profile, day).parts;
      var score = 0;
      score += day == WeekDay.saturday || day == WeekDay.sunday ? 6 : 0;
      score += parts.contains(CoachDayPart.morning) ? 4 : 0;
      score += parts.length > 1 ? 2 : 0;
      score += totalWeeklySlots >= 8 && parts.length > 1 ? 2 : 0;
      if (score > bestScore) {
        bestScore = score;
        bestDay = day;
      }
    }
    if (bestScore > -999) return bestDay;
    return candidates.firstWhere(
      (day) => _availabilityFor(profile, day).parts.isNotEmpty,
      orElse: () => WeekDay.saturday,
    );
  }

  WeekDay _resolvePrimaryDay(
    CoachAthleteProfile profile,
    DateTime weekStart,
    DateTime? raceDate, {
    required int totalWeeklySlots,
  }) {
    final candidates = <WeekDay>[
      WeekDay.tuesday,
      WeekDay.wednesday,
      WeekDay.thursday,
      WeekDay.monday,
      WeekDay.friday,
      WeekDay.saturday,
      WeekDay.sunday,
    ];
    var bestDay = WeekDay.tuesday;
    var bestScore = -999;
    for (final day in candidates) {
      if (_availabilityFor(profile, day).parts.isEmpty) continue;
      final date = weekStart.add(Duration(days: day.index));
      if (raceDate != null && raceDate.difference(date).inDays <= 3) continue;
      final parts = _availabilityFor(profile, day).parts;
      var score = 0;
      score += (day == WeekDay.tuesday || day == WeekDay.wednesday) ? 5 : 0;
      score += parts.length > 1 ? 4 : 0;
      score += parts.contains(CoachDayPart.morning) ? 2 : 0;
      score += totalWeeklySlots <= 5 && parts.length == 1 ? 2 : 0;
      if (score > bestScore) {
        bestScore = score;
        bestDay = day;
      }
    }
    return bestDay;
  }

  WeekDay _resolveSecondaryDay(
    CoachAthleteProfile profile,
    DateTime weekStart,
    DateTime? raceDate,
    WeekDay primaryDay, {
    required int totalWeeklySlots,
  }) {
    final candidates = <WeekDay>[
      WeekDay.thursday,
      WeekDay.friday,
      WeekDay.wednesday,
      WeekDay.monday,
      WeekDay.saturday,
      WeekDay.sunday,
      WeekDay.tuesday,
    ];
    var bestDay = primaryDay;
    var bestScore = -999;
    for (final day in candidates) {
      if (day == primaryDay) continue;
      if (_availabilityFor(profile, day).parts.isEmpty) continue;
      final date = weekStart.add(Duration(days: day.index));
      if (raceDate != null && raceDate.difference(date).inDays <= 2) continue;
      final parts = _availabilityFor(profile, day).parts;
      final dayGap = (day.index - primaryDay.index).abs();
      var score = 0;
      score += (day == WeekDay.thursday || day == WeekDay.friday) ? 5 : 0;
      score += parts.length > 1 ? 3 : 0;
      score += totalWeeklySlots >= 8 && parts.length > 1 ? 2 : 0;
      score += dayGap >= 2 ? 3 : -4;
      if (score > bestScore) {
        bestScore = score;
        bestDay = day;
      }
    }
    return bestDay;
  }

  CoachWorkoutSlot _slot(CoachDayPart partOfDay, CoachWorkout workout) {
    return CoachWorkoutSlot(partOfDay: partOfDay, workout: workout);
  }

  CoachWorkout _secondarySlotWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required DateTime date,
    required CoachDayPart part,
    required _CoachAthleteLearning learning,
    required CoachWorkout primaryWorkout,
    required String dayRole,
    required int slotIndex,
    required int totalWeeklySlots,
    required int slotCountToday,
  }) {
    final doubleDayBias = _doubleDayBias(
      profile: profile,
      learning: learning,
      dayRole: dayRole,
      totalWeeklySlots: totalWeeklySlots,
    );
    if (dayRole == 'long') {
      return CoachWorkout(
        id: 'long_day_support_${date.weekday}_${part.index}',
        title: 'Post-long absorption reset',
        sport: 'Recovery',
        type: TrainingType.recovery,
        duration: Duration(minutes: totalWeeklySlots >= 8 ? 25 : 18),
        intensityLabel: 'Absorb only',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Turn the long session into actual adaptation by lowering leftover cost the same day.',
        structure:
            'Gentle walk, breathing reset, light mobility, and a quick fueling check instead of more training stress.',
        executionCue:
            'This slot should make the main session land better, not look bigger on paper.',
        fueling:
            'Protein, carbs, fluids, and sodium come before any extra movement today.',
        fallback:
            'Skip movement entirely if eating, drinking, and resting is the smarter recovery choice.',
      );
    }

    if (dayRole == 'primary' &&
        totalWeeklySlots >= 8 &&
        profile.discipline == CoachDiscipline.hybrid &&
        primaryWorkout.sport == 'Bike') {
      return CoachWorkout(
        id: 'brick_support_${date.weekday}_${part.index}',
        title: 'Off-bike transition run',
        sport: 'Run',
        type: TrainingType.crossTraining,
        duration: const Duration(minutes: 20),
        distanceKm: 3.0,
        intensityLabel: 'Easy transition',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Teach the legs to settle quickly after bike work without turning the day into a second hard session.',
        structure:
            'Very short relaxed run off the bike, quick cadence, no forcing pace, stop while mechanics still look springy.',
        executionCue:
            'The goal is smoothness after the bike, not proving you can run hard on tired legs.',
        fueling:
            'Fuel the bike well enough that the transition run teaches economy instead of depletion.',
        fallback:
            'Swap for 10-15 min walk plus mobility if the bike already cost enough.',
      );
    }

    if (dayRole == 'primary' && totalWeeklySlots >= 7 && slotIndex == 1) {
      return CoachWorkout(
        id: 'key_day_flush_${date.weekday}_${part.index}',
        title: doubleDayBias >= 0.62
            ? 'Recovery flush session'
            : 'Mobility flush session',
        sport: primaryWorkout.sport == 'Run' ? 'Bike' : 'Run',
        type: TrainingType.recovery,
        duration: Duration(minutes: doubleDayBias >= 0.62 ? 20 : 16),
        intensityLabel: 'Very easy',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Reduce mechanical and metabolic leftovers from the main session without creating new cost.',
        structure: doubleDayBias >= 0.62
            ? 'Very easy flush only. Keep cadence light, breathing easy, and stop before it feels like training.'
            : 'Short mobility-first flush. Use easy movement only if the body feels better for it within the first minutes.',
        executionCue:
            'This session should feel like cleanup, not extra credit.',
        fueling:
            'Use it after eating and hydrating, not instead of eating and hydrating.',
        fallback:
            'Replace with mobility if the body wants stillness more than movement.',
      );
    }

    if (dayRole == 'support' && totalWeeklySlots >= 8 && slotCountToday >= 2) {
      return CoachWorkout(
        id: 'support_double_${date.weekday}_${part.index}',
        title: phase == CoachPhase.taper
            ? 'Short activation add-on'
            : doubleDayBias >= 0.62
            ? 'Easy double support'
            : 'Low-cost support reset',
        sport: primaryWorkout.sport,
        type: TrainingType.recovery,
        duration: Duration(minutes: doubleDayBias >= 0.62 ? 18 : 14),
        intensityLabel: 'Very easy',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Use the extra slot to build rhythm and frequency, not hidden intensity.',
        structure: doubleDayBias >= 0.62
            ? 'Short very easy movement with relaxed form and immediate stop if the body feels duller, not better.'
            : 'Short reset only. Keep it so small that tomorrow never has to notice it happened.',
        executionCue:
            'A useful double leaves almost no footprint by the next day.',
        fueling:
            'Keep meals normal and avoid making this slot another fueling problem to solve.',
        fallback: 'Turn it into mobility if schedule or freshness says no.',
      );
    }

    if (part == CoachDayPart.evening) {
      return CoachWorkout(
        id: 'mobility_support_${date.weekday}_${part.index}',
        title: 'Mobility and reset block',
        sport: 'Recovery',
        type: TrainingType.recovery,
        duration: const Duration(minutes: 20),
        intensityLabel: 'Low stress / Reset',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Use the second window to absorb the main work instead of chasing extra fatigue.',
        structure:
            '10 min tissue prep, 8 min mobility flow, 2 min breathing downshift.',
        executionCue:
            learning.runningEasyPaceSeconds != null ||
                learning.cyclingFtp != null
            ? 'This is not another workout. Finish feeling looser and calmer than when you started.'
            : 'Finish feeling looser and calmer than when you started.',
        fueling:
            'Normal meal timing is enough. Prioritize protein and fluids around the main workout.',
        fallback: 'If the day is packed, walk 10-15 minutes and move on.',
      );
    }
    return CoachWorkout(
      id: 'technique_support_${date.weekday}_${part.index}',
      title: phase == CoachPhase.taper
          ? 'Activation support session'
          : doubleDayBias >= 0.62
          ? 'Technique support session'
          : 'Light rhythm support',
      sport:
          (!_supportsRunning(profile) && _supportsCycling(profile)) ||
              profile.discipline == CoachDiscipline.cycling
          ? 'Bike'
          : 'Run',
      type: TrainingType.crossTraining,
      duration: Duration(minutes: doubleDayBias >= 0.62 ? 25 : 18),
      intensityLabel: 'Low stress / Form',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Add a short, absorbable session that improves rhythm, drills, and movement quality.',
      structure:
          ((!_supportsRunning(profile) && _supportsCycling(profile)) ||
              profile.discipline == CoachDiscipline.cycling)
          ? (doubleDayBias >= 0.62
                ? 'Easy spin with 6 x 20 sec high cadence and smooth pedaling between.'
                : 'Very easy spin with 4 short cadence touches, then stop while it still feels light.')
          : (doubleDayBias >= 0.62
                ? 'Easy jog or brisk warm-up, drills, 6 strides, and short cool-down.'
                : 'Short easy jog, 3-4 relaxed strides, and stop before the slot starts feeling like another workout.'),
      executionCue:
          'This slot should sharpen you, not cost you the next important day.',
      fueling:
          'Keep it simple. Hydrate and avoid turning this into an accidental hard session.',
      fallback: 'Swap for mobility if legs feel flat or schedule tightens up.',
    );
  }

  bool _shouldAssignStrengthToSlot({
    required CoachAthleteProfile profile,
    required int totalWeeklySlots,
    required int doubleDayCount,
    required int slotCountToday,
    required String dayRole,
    required int? daysToRace,
    required int? daysAfterRace,
  }) {
    if (profile.strengthDaysPerWeek <= 0) return false;
    if (daysToRace != null && daysToRace <= 2) return false;
    if (daysAfterRace != null && daysAfterRace <= 1) return false;
    if (dayRole == 'race' ||
        dayRole == 'preRacePrimer' ||
        dayRole == 'preRaceProtection' ||
        dayRole == 'preRaceSharpen' ||
        dayRole == 'postRaceRecovery' ||
        dayRole == 'long') {
      return false;
    }
    if (totalWeeklySlots <= 5 && slotCountToday == 1) return false;
    if (doubleDayCount == 0) {
      return dayRole == 'support' || dayRole == 'secondary';
    }
    return slotCountToday >= 2;
  }

  int _totalWeeklySlots(CoachAthleteProfile profile) {
    return profile.weeklyAvailability.fold<int>(
      0,
      (sum, day) => sum + day.parts.length,
    );
  }

  int _doubleDayCount(CoachAthleteProfile profile) {
    return profile.weeklyAvailability
        .where((day) => day.parts.length >= 2)
        .length;
  }

  String _daySubtitleFromSlots({
    required String baseSubtitle,
    required List<CoachWorkoutSlot> slots,
  }) {
    if (slots.isEmpty) return baseSubtitle;
    final windows = slots
        .map((slot) => slot.partOfDay.displayName.toLowerCase())
        .join(' + ');
    return '$baseSubtitle Planned windows: $windows.';
  }

  CoachWorkout _raceDayWorkout(
    CoachAthleteProfile profile, {
    required _CoachAthleteLearning learning,
  }) {
    if (profile.discipline == CoachDiscipline.cycling) {
      return CoachWorkout(
        id: 'race_bike',
        title: profile.targetEventName ?? 'Race execution ride',
        sport: 'Bike',
        type: TrainingType.race,
        duration: const Duration(minutes: 120),
        intensityLabel: 'Race effort',
        strain: CoachStrain.peak,
        isKeySession: true,
        objective:
            'Arrive composed, ride the opening under control, and spend energy only where the course actually rewards it.',
        structure: _detailedWorkoutStructure(
          warmUp: _cyclingWarmUpDetails(
            profile: profile,
            learning: learning,
            keySession: true,
            raceWeek: true,
          ),
          mainSet:
              'Open the race controlled for 10-15 min, settle under your real rhythm, and only commit once breathing and pacing are under you.',
          coolDown:
              'After the finish, keep moving easily for several minutes if logistics allow, then start recovery fueling quickly.',
          notes:
              'Use the course selectively. Spend energy where the race pays you back, not just where adrenaline asks for it.',
        ),
        executionCue:
            'The first push should feel like discipline, not adrenaline. Save the real race for when the field starts leaking.',
        fueling:
            'Eat breakfast early, sip fluids steadily, and take carbs before the gun. Start race fueling before the course starts costing you.',
        fallback:
            'If the body feels unexpectedly flat in warm-up, keep the pacing plan conservative for the opening section instead of trying to force sensation.',
      );
    }

    return CoachWorkout(
      id: 'race_run',
      title: profile.targetEventName ?? 'Race day run',
      sport: 'Run',
      type: TrainingType.race,
      duration: Duration(
        minutes: switch (profile.goal) {
          CoachGoal.specialist400m => 60,
          CoachGoal.specialist800m => 70,
          CoachGoal.specialist1500m => 75,
          CoachGoal.specialist3000m => 80,
          _ => 90,
        },
      ),
      intensityLabel: 'Race effort',
      strain: CoachStrain.peak,
      isKeySession: true,
      objective:
          'Reach the line calm, warm up with purpose, and race the middle and late parts of the event better than the opening.',
      structure: _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          raceWeek: true,
        ),
        mainSet: switch (profile.goal) {
          CoachGoal.specialist400m =>
            '15-20 min easy jog, dynamic mobility, A-skips, B-skips, straight-leg bounds, 2 x 20 m pogo hops, 2 x 20 m ankling, 3 x 60 m build-ups, 1 x 120 m at controlled race rhythm, full recovery, then race. In the race, attack the first 60 m with intent, float tall through the middle, and fight for posture over the final 120 m.',
          CoachGoal.specialist800m =>
            '15-20 min easy jog, dynamic mobility, A-skips, dribbles, 2 x 20 m pogo hops, 2 x 60 m build-ups, 2 x 120 m at 800 m rhythm with full recovery, then race. In the race, get to position early, settle through 200-500 m, then commit with quick arms and compact mechanics over the final 250 m.',
          CoachGoal.specialist1500m =>
            '15-20 min easy jog, dynamic mobility, A-skips, dribbles, 2 x 60 m build-ups, 2 x 150 m at 1500 m rhythm with full recovery, then race. In the race, stay smooth through the opening laps, protect position economically, and commit hard once the bell lap starts.',
          CoachGoal.specialist3000m =>
            '15-20 min easy jog, dynamic mobility, drills, 3 x 60 m build-ups, 1-2 x 200 m at 3000 m rhythm with full recovery, then race. In the race, keep the first half rhythmical and calm, then squeeze gradually from the second half onward.',
          _ =>
            'Open the race controlled, lock into rhythm early, and only squeeze once breathing and form stay stable.',
        },
        coolDown:
            'Jog or walk easy after the finish if possible, then shift quickly into hydration and carbs.',
        notes: switch (profile.goal) {
          CoachGoal.specialist400m =>
            'Track warm-up is part of the race. Stop once you feel hot, elastic, and dangerous, not once you feel tired.',
          CoachGoal.specialist800m =>
            'The warm-up should leave you switched on but still emotionally calm enough to race the second lap with discipline.',
          CoachGoal.specialist1500m =>
            'Middle-distance warm-up should leave you hot, elastic, and mentally settled enough to wait for the race to actually unfold.',
          CoachGoal.specialist3000m =>
            'You should arrive at the line warm and light without feeling like you already burned a lap in the call room.',
          _ =>
            'The race should feel patient before it feels brave. The first kilometer is where restraint protects the whole day.',
        },
      ),
      executionCue: switch (profile.goal) {
        CoachGoal.specialist400m =>
          'Build heat gradually, keep the final strides crisp, and take that snap to the line. The race wins on posture and rhythm, not on looking wild early.',
        CoachGoal.specialist800m =>
          'Warm up fully enough that lap one feels organized. The real mistake is spending too much emotion in the opening 200.',
        CoachGoal.specialist1500m =>
          'Warm up until race rhythm feels familiar. Spend patience in the first half so the decisive move still has posture behind it.',
        CoachGoal.specialist3000m =>
          'Treat the first half of the race like setup, not verdict. The best 3000 m races tighten gradually.',
        _ =>
          'Warm up until you feel ready, not until you feel tired. The first kilometer should look like control, not panic.',
      },
      fueling: switch (profile.goal) {
        CoachGoal.specialist400m =>
          'Keep meals simple, hydrate steadily, and use light pre-race carbs. Do not arrive with a heavy stomach for a short track race.',
        CoachGoal.specialist800m =>
          'Eat normally, top up carbs lightly, and hydrate early. Short middle-distance races still punish poor pre-race routine.',
        CoachGoal.specialist1500m =>
          'Keep meals familiar, hydrate early, and arrive light enough that the warm-up feels sharp instead of heavy.',
        CoachGoal.specialist3000m =>
          'Use normal race-day carbs and hydration. You still need a stable pre-race routine even for a shorter track race.',
        _ =>
          'Use the breakfast and pre-start carbs you already rehearsed. Hydrate early enough that the final minutes before the start stay simple.',
      },
      fallback: switch (profile.goal) {
        CoachGoal.specialist400m =>
          'If warm-up feels stale, cut the last fast rep, keep the body hot, and race tall rather than trying to invent more sharpness.',
        CoachGoal.specialist800m =>
          'If warm-up feels heavy, shorten the final rhythm rep and trust posture and cadence more than sensation in the opening lap.',
        CoachGoal.specialist1500m =>
          'If the warm-up feels flat, cut the final fast rep and race the early laps with more calm than ego.',
        CoachGoal.specialist3000m =>
          'If the body feels stale, simplify the warm-up and race the opening half by restraint rather than forcing sensation.',
        _ =>
          'If the warm-up feels off, shorten the strides, stay calmer through the opening, and race by control first.',
      },
    );
  }

  List<String> _raceDayCheckpoints(CoachAthleteProfile profile) {
    if (profile.discipline == CoachDiscipline.cycling) {
      return [
        'Finish the warm-up feeling primed, not half-raced before the start.',
        'The opening section should protect pacing and fueling discipline.',
      ];
    }
    return [
      'Jog easy first, then layer drills and strides until the body feels switched on.',
      profile.goal == CoachGoal.specialist400m
          ? 'Finish the warm-up feeling hot and elastic. The race should start sharp, not sleepy.'
          : profile.goal == CoachGoal.specialist800m
          ? 'The first lap should feel organized enough that posture and decisions stay good on lap two.'
          : profile.goal == CoachGoal.specialist1500m
          ? 'The opening laps should feel composed enough that the final move still finds good mechanics.'
          : profile.goal == CoachGoal.specialist3000m
          ? 'You should still be making calm pacing decisions halfway through the race.'
          : 'The opening minutes should feel controlled enough that you can still make good decisions later.',
    ];
  }

  CoachWorkout _preRacePrimerWorkout(
    CoachAthleteProfile profile, {
    required _CoachAthleteLearning learning,
  }) {
    if (profile.discipline == CoachDiscipline.cycling) {
      return CoachWorkout(
        id: 'pre_race_primer_bike',
        title: 'Pre-race opener spin',
        sport: 'Bike',
        type: TrainingType.crossTraining,
        duration: const Duration(minutes: 35),
        intensityLabel: 'Light opener',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Wake the legs up without taking anything away from race freshness.',
        structure: _detailedWorkoutStructure(
          warmUp: _cyclingWarmUpDetails(
            profile: profile,
            learning: learning,
            keySession: false,
            raceWeek: true,
          ),
          mainSet: learning.cyclingEasyZoneShare >= 0.58
              ? '3 x 90 sec at race cadence and 3 x 8 sec openers with plenty of easy riding between.'
              : '2 x 75 sec at race cadence and 2-3 short openers, then stop while the legs still feel fresh.',
          coolDown:
              '5-10 min easy spin. Finish before the session starts feeling like work.',
          notes:
              'Primer day is about nervous-system wake-up and confidence, not fitness gain.',
        ),
        executionCue: learning.cyclingEasyZoneShare >= 0.58
            ? 'End feeling snappy, not worked.'
            : 'Keep the opener lighter than you think. The goal is wake-up, not reassurance through effort.',
        fueling: 'Eat normally, hydrate steadily, and do not experiment.',
        fallback:
            'Cut it to 20 min easy if travel or nerves already cost enough energy.',
      );
    }
    return CoachWorkout(
      id: 'pre_race_primer_run',
      title: 'Pre-race shakeout',
      sport: 'Run',
      type: TrainingType.easyRun,
      duration: Duration(
        minutes: switch (profile.goal) {
          CoachGoal.specialist400m => 22,
          CoachGoal.specialist800m => 24,
          CoachGoal.specialist1500m => 25,
          CoachGoal.specialist3000m => 26,
          _ => 25,
        },
      ),
      intensityLabel: 'Light opener',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Keep the legs awake and the nervous system calm before race day.',
      structure: _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          raceWeek: true,
        ),
        mainSet: switch (profile.goal) {
          CoachGoal.specialist400m =>
            '2 x 20 m ankling, 2 x 20 m pogo hops, then 3 x 60 m smooth build-ups with full walk-back recovery.',
          CoachGoal.specialist800m =>
            '2 x 20 m dribbles, 2 x 60 m build-ups, then 1-2 x 100 m at calm 800 m rhythm with full reset.',
          CoachGoal.specialist1500m =>
            '2 x 60 m build-ups, then 2 x 120 m at smooth 1500 m rhythm with full easy walk-back recovery.',
          CoachGoal.specialist3000m =>
            '2 x 60 m build-ups, then 1-2 x 150 m at smooth 3000 m rhythm with full reset.',
          _ =>
            learning.runningEasyZoneShare >= 0.56
                ? '4 x 15 sec relaxed strides with full walk-back recovery.'
                : '3-4 short relaxed strides with full reset between each one.',
        },
        coolDown:
            '5 min easy jog or walk. Stop as soon as the body feels awake.',
        notes: _isTrackGoal(profile.goal)
            ? 'For track race week, stop before the primer turns into a session. The win is snap, not reassurance.'
            : 'You should finish this wanting more, not wondering if you did enough.',
      ),
      executionCue: _isTrackGoal(profile.goal)
          ? 'The moment the body feels hot and quick, shut it down. Primer day should create confidence, not cost.'
          : learning.runningEasyZoneShare >= 0.56
          ? 'The session is over as soon as the body feels alive.'
          : 'If it takes too much work to feel ready, stop early and save that energy for tomorrow.',
      fueling:
          'Normal eating and hydration are enough. Keep the rest of the day simple.',
      fallback:
          'Skip the strides if the body already feels naturally responsive.',
    );
  }

  CoachWorkout _preRaceSupportWorkout(
    CoachAthleteProfile profile, {
    required bool sharpen,
    required _CoachAthleteLearning learning,
  }) {
    if (profile.discipline == CoachDiscipline.cycling) {
      return CoachWorkout(
        id: sharpen ? 'pre_race_sharpen_bike' : 'pre_race_easy_bike',
        title: sharpen ? 'Race-cadence touch ride' : 'Easy freshness ride',
        sport: 'Bike',
        type: TrainingType.crossTraining,
        duration: Duration(minutes: sharpen ? 50 : 40),
        intensityLabel: sharpen ? 'Controlled sharpen' : 'Very easy',
        strain: sharpen ? CoachStrain.moderate : CoachStrain.low,
        isKeySession: false,
        objective: sharpen
            ? 'Touch race rhythm without carrying race fatigue.'
            : 'Keep circulation and confidence high while freshness rises.',
        structure: _detailedWorkoutStructure(
          warmUp: _cyclingWarmUpDetails(
            profile: profile,
            learning: learning,
            keySession: sharpen,
            raceWeek: true,
          ),
          mainSet: sharpen
              ? (learning.stimulusResponse.bikeTempo >= 0.58
                    ? '2-3 x 4 min at controlled race feel with full easy recovery.'
                    : '2 x 3 min at calm race cadence, then easy spin while freshness stays untouched.')
              : 'Mostly easy spin, relaxed cadence, no chasing power.',
          coolDown: '8-10 min easy spin back to calm breathing.',
          notes:
              'Nothing in race week should create a freshness bill that race day has to pay.',
        ),
        executionCue:
            'If it starts to feel like training, back off immediately.',
        fueling:
            'Stay consistent with meals and fluids. Do not underfuel a taper day.',
        fallback: 'Cut volume first, never add intensity to “feel ready”.',
      );
    }
    return CoachWorkout(
      id: sharpen ? 'pre_race_sharpen_run' : 'pre_race_easy_run',
      title: sharpen
          ? (_isTrackGoal(profile.goal)
                ? 'Track race-rhythm touch'
                : 'Controlled race-rhythm touch')
          : 'Easy freshness run',
      sport: 'Run',
      type: sharpen ? TrainingType.tempoRun : TrainingType.easyRun,
      duration: Duration(
        minutes: switch ((profile.goal, sharpen)) {
          (CoachGoal.specialist400m, true) => 32,
          (CoachGoal.specialist800m, true) => 35,
          (CoachGoal.specialist1500m, true) => 36,
          (CoachGoal.specialist3000m, true) => 38,
          (CoachGoal.specialist400m, false) => 24,
          (CoachGoal.specialist800m, false) => 26,
          (CoachGoal.specialist1500m, false) => 28,
          (CoachGoal.specialist3000m, false) => 30,
          _ => sharpen ? 40 : 30,
        },
      ),
      intensityLabel: sharpen ? 'Controlled sharpen' : 'Very easy',
      strain: sharpen ? CoachStrain.moderate : CoachStrain.low,
      isKeySession: false,
      objective: sharpen
          ? 'Remind the body of rhythm without taking any sting into race week.'
          : 'Stay loose, light, and mentally calm.',
      structure: _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: sharpen,
          raceWeek: true,
        ),
        mainSet: sharpen
            ? switch (profile.goal) {
                CoachGoal.specialist400m =>
                  '2 x 120 m at controlled race rhythm with full walk-back, then 2 x 60 m crisp build-ups. Stop while pop is still rising.',
                CoachGoal.specialist800m =>
                  '2 x 150 m at 800 m rhythm with full recovery, then 2 x 60 m fast relaxed strides.',
                CoachGoal.specialist1500m =>
                  '2 x 200 m at controlled 1500 m rhythm with full easy jog, then 2 x 80 m relaxed strides.',
                CoachGoal.specialist3000m =>
                  '2 x 3 min at calm 3000 m rhythm with 2 min easy jog, then 2 x 80 m strides.',
                _ =>
                  learning.stimulusResponse.threshold >= 0.58
                      ? '2-3 x 3 min at race feel with full easy jog.'
                      : '2 x 2-3 min at controlled race feel with generous easy jog, then stop while still wanting more.',
              }
            : _isTrackGoal(profile.goal)
            ? 'Relaxed easy jog with 4 short strides only if the legs feel flat.'
            : 'Relaxed easy run with optional 4 short strides only if the legs feel flat.',
        coolDown:
            '8-10 min easy jog until breathing and stride are calm again.',
        notes: _isTrackGoal(profile.goal)
            ? 'Track sharpening is there to remind the nervous system of race rhythm, not to create fatigue.'
            : 'Race-week sharpening should make tomorrow feel clearer, not heavier.',
      ),
      executionCue: _isTrackGoal(profile.goal)
          ? 'Everything should look quick, tall, and under control. End before the session starts asking for grit.'
          : 'This is a confidence touch, not a fitness test.',
      fueling:
          'Eat and hydrate like support work matters, because it does in race week.',
      fallback:
          'Shorten the session if the body feels heavy instead of trying to fix it with intensity.',
    );
  }

  CoachWorkout _postRaceRecoveryWorkout(CoachAthleteProfile profile) {
    return CoachWorkout(
      id: profile.discipline == CoachDiscipline.cycling
          ? 'post_race_recovery_bike'
          : 'post_race_recovery_run',
      title: 'Post-race recovery session',
      sport: profile.discipline == CoachDiscipline.cycling ? 'Bike' : 'Run',
      type: TrainingType.recovery,
      duration: const Duration(minutes: 30),
      intensityLabel: 'Recovery only',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Restore circulation, reduce stiffness, and help the body absorb the race instead of extending it.',
      structure: profile.discipline == CoachDiscipline.cycling
          ? 'Very easy spin or walk, all by feel, stop while the body still wants a little more.'
          : 'Very easy jog or walk, fully conversational, no pace goals and no pressure to complete the full time.',
      executionCue:
          'Recovery is the target. If it does not feel restorative, stop early.',
      fueling:
          'Protein, carbs, fluids, and sodium matter more than perfect training data today.',
      fallback:
          'Full rest is better than forcing movement that does not feel restorative.',
    );
  }

  List<double> _runDistanceShares(CoachAthleteProfile profile) {
    switch (profile.level) {
      case CoachLevel.beginner:
        return [0.14, 0.18, 0.22, 0.32];
      case CoachLevel.developing:
        return [0.12, 0.16, 0.18, 0.26, 0.28];
      case CoachLevel.advanced:
        return [0.1, 0.14, 0.16, 0.2, 0.18, 0.22];
      case CoachLevel.elite:
        return [0.08, 0.12, 0.14, 0.16, 0.18, 0.12, 0.2];
    }
  }

  List<double> _rideDurationShares(CoachAthleteProfile profile) {
    switch (profile.level) {
      case CoachLevel.beginner:
        return [0.18, 0.32, 0.5];
      case CoachLevel.developing:
        return [0.16, 0.24, 0.24, 0.36];
      case CoachLevel.advanced:
        return [0.12, 0.18, 0.2, 0.2, 0.3];
      case CoachLevel.elite:
        return [0.1, 0.16, 0.16, 0.18, 0.18, 0.22];
    }
  }

  CoachWorkout _qualityWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double runDistanceKm,
    required double rideHours,
    required bool primary,
    required _CoachAthleteLearning learning,
  }) {
    final runningEnabled = _supportsRunning(profile);
    final cyclingEnabled = _supportsCycling(profile);
    if (!runningEnabled && !cyclingEnabled) {
      return CoachWorkout(
        id: primary ? 'quality_reset_primary' : 'quality_reset_secondary',
        title: 'Controlled aerobic reset',
        sport: 'Recovery',
        type: TrainingType.recovery,
        duration: const Duration(minutes: 35),
        intensityLabel: 'Low stress',
        strain: CoachStrain.low,
        isKeySession: primary,
        objective:
            'Keep training rhythm alive while the plan is currently built without run or bike volume.',
        structure:
            'Easy walk, mobility, or low-impact cardio with a few short pickups only if the body feels better for them.',
        executionCue: 'Leave the session feeling better than when you started.',
        fueling: 'Normal meal timing is enough.',
        fallback: 'Full rest is fine if recovery is clearly the better call.',
      );
    }
    if (!runningEnabled && cyclingEnabled) {
      return _buildCyclingQualityWorkout(
        profile: profile,
        phase: phase,
        rideHours: rideHours,
        primary: primary,
        learning: learning,
      );
    }

    if (profile.discipline == CoachDiscipline.cycling ||
        (profile.discipline == CoachDiscipline.hybrid &&
            cyclingEnabled &&
            (!primary || !runningEnabled))) {
      return _buildCyclingQualityWorkout(
        profile: profile,
        phase: phase,
        rideHours: rideHours,
        primary: primary,
        learning: learning,
      );
    }

    return _buildRunningQualityWorkout(
      profile: profile,
      phase: phase,
      runDistanceKm: runDistanceKm,
      primary: primary,
      learning: learning,
    );
  }

  CoachWorkout _longWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double runTarget,
    required double rideTarget,
    required _CoachAthleteLearning learning,
  }) {
    final runningEnabled = _supportsRunning(profile);
    final cyclingEnabled = _supportsCycling(profile);
    if (!runningEnabled && !cyclingEnabled) {
      return CoachWorkout(
        id: 'long_reset',
        title: 'Long recovery block',
        sport: 'Recovery',
        type: TrainingType.recovery,
        duration: const Duration(minutes: 45),
        intensityLabel: 'Low stress',
        strain: CoachStrain.low,
        isKeySession: true,
        objective:
            'Create a low-cost endurance placeholder without forcing unsupported sport volume.',
        structure:
            'Walk, mobility, and easy general movement. Keep it continuous and restorative.',
        executionCue: 'Steady and restorative beats ambitious today.',
        fueling: 'Hydrate and eat normally.',
        fallback: 'Split it into two short walks if the day is crowded.',
      );
    }
    if (!runningEnabled && cyclingEnabled) {
      return _buildCyclingLongWorkout(
        profile: profile,
        phase: phase,
        rideTarget: rideTarget,
        learning: learning,
      );
    }

    if (profile.discipline == CoachDiscipline.cycling) {
      return _buildCyclingLongWorkout(
        profile: profile,
        phase: phase,
        rideTarget: rideTarget,
        learning: learning,
      );
    }

    if (profile.discipline == CoachDiscipline.hybrid &&
        runningEnabled &&
        cyclingEnabled &&
        phase != CoachPhase.taper &&
        phase != CoachPhase.race) {
      return CoachWorkout(
        id: 'brick_long',
        title: 'Endurance brick',
        sport: 'Bike + Run',
        type: TrainingType.crossTraining,
        duration: Duration(minutes: math.max(105, (rideTarget * 55).round())),
        distanceKm: double.parse(
          math.max(8, runTarget * 0.22).toStringAsFixed(1),
        ),
        intensityLabel: 'Z2 with controlled finish',
        strain: CoachStrain.peak,
        isKeySession: true,
        objective: 'Blend bike durability with efficient transition running.',
        structure:
            'Bike 75-120 min easy-steady, transition quickly, then 15-30 min relaxed run off the bike.',
        executionCue:
            'The run should feel springy and controlled, never a survival shuffle.',
        fueling:
            'Fuel the ride properly so the transition run teaches economy, not depletion.',
        fallback:
            'Do the bike and run as separate sessions if logistics or fatigue are messy.',
      );
    }

    return _buildRunningLongWorkout(
      profile: profile,
      phase: phase,
      runTarget: runTarget,
      learning: learning,
    );
  }

  CoachWorkout _supportWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required DateTime date,
    required double runTarget,
    required double rideTarget,
    required int runIndex,
    required int rideIndex,
    required _CoachAthleteLearning learning,
    required CoachWorkout? previousWorkout,
    required String? previousDayRole,
  }) {
    final runningEnabled = _supportsRunning(profile);
    final cyclingEnabled = _supportsCycling(profile);
    if (!runningEnabled && !cyclingEnabled) {
      return CoachWorkout(
        id: 'support_reset_${date.weekday}',
        title: 'Recovery support block',
        sport: 'Recovery',
        type: TrainingType.recovery,
        duration: const Duration(minutes: 30),
        intensityLabel: 'Very easy',
        strain: CoachStrain.low,
        isKeySession: false,
        objective:
            'Keep the routine alive without forcing unsupported run or bike work.',
        structure: 'Easy walk, mobility flow, and light tissue work by feel.',
        executionCue:
            'Choose the version that lowers stress instead of adding it.',
        fueling: 'Normal meal timing is enough.',
        fallback:
            'If the day is full, shorten it rather than skipping recovery completely.',
      );
    }
    if (!runningEnabled && cyclingEnabled) {
      return _buildCyclingSupportWorkout(
        profile: profile,
        date: date,
        rideTarget: rideTarget,
        learning: learning,
        previousWorkout: previousWorkout,
        previousDayRole: previousDayRole,
      );
    }
    final chooseBike =
        cyclingEnabled &&
        profile.discipline != CoachDiscipline.running &&
        ((previousWorkout?.sport == 'Run' &&
                previousDayRole != 'long' &&
                previousDayRole != 'race') ||
            (date.weekday == DateTime.wednesday) ||
            runIndex > rideIndex);
    if (chooseBike) {
      return _buildCyclingSupportWorkout(
        profile: profile,
        date: date,
        rideTarget: rideTarget,
        learning: learning,
        previousWorkout: previousWorkout,
        previousDayRole: previousDayRole,
      );
    }

    return _buildRunningSupportWorkout(
      profile: profile,
      phase: phase,
      date: date,
      runTarget: runTarget,
      learning: learning,
      previousWorkout: previousWorkout,
      previousDayRole: previousDayRole,
    );
  }

  CoachWorkout _buildRunningQualityWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double runDistanceKm,
    required bool primary,
    required _CoachAthleteLearning learning,
  }) {
    final distance = math.max(6, runDistanceKm);
    final repModifier = _levelRepModifier(profile.level);
    final thresholdFocused = profile.focusAreas.contains(
      CoachFocusArea.threshold,
    );
    final vo2Focused = profile.focusAreas.contains(CoachFocusArea.vo2max);
    final hillFocused = profile.focusAreas.contains(CoachFocusArea.hills);
    final raceSpecific = profile.focusAreas.contains(
      CoachFocusArea.raceSpecific,
    );
    final needsMoreControl =
        learning.runningHighZoneShare >= 0.22 ||
        learning.runningEasyZoneShare < 0.52;
    final speedResponsive = learning.stimulusResponse.speed >= 0.58;
    final thresholdResponsive = learning.stimulusResponse.threshold >= 0.58;
    final hillResponsive = learning.stimulusResponse.hills >= 0.58;
    final bias = _runningQualityBias(
      profile: profile,
      primary: primary,
      learning: learning,
      needsMoreControl: needsMoreControl,
    );
    final title = switch ((profile.goal, primary)) {
      (CoachGoal.specialist400m, true) =>
        bias == _RunningQualityBias.hills
            ? '400 m power and hill rhythm'
            : '400 m speed endurance set',
      (CoachGoal.specialist800m, true) =>
        bias == _RunningQualityBias.speed
            ? '800 m speed support session'
            : '800 m race-rhythm session',
      (CoachGoal.specialist1500m, true) =>
        bias == _RunningQualityBias.speed
            ? '1500 m speed and rhythm set'
            : '1500 m aerobic power set',
      (CoachGoal.specialist3000m, true) =>
        bias == _RunningQualityBias.speed
            ? '3000 m speed support session'
            : '3000 m aerobic power set',
      (CoachGoal.first5k, true) => '5k rhythm intervals',
      (CoachGoal.faster5k, true) =>
        bias == _RunningQualityBias.threshold
            ? '5k controlled threshold blend'
            : 'VO2 pace session',
      (CoachGoal.faster10k, true) =>
        bias == _RunningQualityBias.speed
            ? '10k speed support session'
            : '10k threshold blend',
      (CoachGoal.halfMarathon, true) =>
        bias == _RunningQualityBias.durability
            ? 'Half-marathon durability block'
            : 'Half-marathon threshold block',
      (CoachGoal.marathon, true) =>
        bias == _RunningQualityBias.threshold
            ? 'Marathon threshold support'
            : 'Marathon pace progression',
      (CoachGoal.ultra, true) =>
        bias == _RunningQualityBias.hills
            ? 'Climbing durability session'
            : 'Steady endurance quality run',
      (CoachGoal.returnToSport, true) => 'Controlled return session',
      (_, true) => 'Threshold cruise intervals',
      (CoachGoal.specialist400m, false) => '400 m mechanics support',
      (CoachGoal.specialist800m, false) => '800 m economy support',
      (CoachGoal.specialist1500m, false) => '1500 m economy support',
      (CoachGoal.specialist3000m, false) => '3000 m rhythm support',
      (CoachGoal.first5k, false) => 'Stride and hill support',
      (CoachGoal.faster5k, false) =>
        bias == _RunningQualityBias.threshold
            ? 'Controlled rhythm support'
            : 'Speed support reps',
      (CoachGoal.faster10k, false) =>
        bias == _RunningQualityBias.speed
            ? 'Speed economy support'
            : 'Hill strength support',
      (CoachGoal.halfMarathon, false) => 'Economy support run',
      (CoachGoal.marathon, false) => 'Marathon support pickups',
      (CoachGoal.ultra, false) => 'Climb and form support',
      (_, false) => 'Hill speed support',
    };
    final structure = switch ((profile.goal, primary, phase)) {
      (CoachGoal.specialist400m, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          hillSession: bias == _RunningQualityBias.hills,
        ),
        mainSet: bias == _RunningQualityBias.hills
            ? '${6 + repModifier} x 12 sec steep hill sprint with full walk-back, then 4 x 150 m fast relaxed on the flat with full recovery.'
            : '${4 + repModifier} x 200 m at controlled 400 m rhythm with 3-4 min walk/jog recovery, then 3 x 120 m smooth fast relaxed.',
        coolDown:
            '10-12 min easy jog and light mobility once breathing settles.',
        notes:
            'The speed should stay elastic and clean. The second the session turns to grind, it stops being 400 m work.',
      ),
      (CoachGoal.specialist800m, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: bias == _RunningQualityBias.speed
            ? '${5 + repModifier} x 300 m at fast but controlled 800 m support pace with 2.5-3 min walk/jog recovery, then 4 x 80 m relaxed strides.'
            : '${4 + repModifier} x 400 m at 800 m rhythm with 2.5 min walk/jog recovery, then 2 x 200 m quick but relaxed.',
        coolDown: '10-12 min easy jog until the legs feel organized again.',
        notes:
            'This session wins on race rhythm and posture. Fast is good only if it stays repeatable.',
      ),
      (CoachGoal.specialist1500m, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: bias == _RunningQualityBias.speed
            ? '${4 + repModifier} x 500 m at controlled 1500 m feel with 2.5 min jog/walk recovery, then 4 x 120 m fast relaxed.'
            : '${5 + repModifier} x 3 min at 1500-3k rhythm with 2 min float jog, then 4 x 80 m strides.',
        coolDown: '10-12 min easy jog until the body feels settled again.',
        notes:
            'This is about rhythm, aerobic power, and mechanics staying clean when the pace bites.',
      ),
      (CoachGoal.specialist3000m, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: bias == _RunningQualityBias.speed
            ? '6 x 400 m at 3k rhythm with 75 sec jog, then 4 x 100 m relaxed strides.'
            : '4 x 5 min around 3k-5k pressure with 2 min float jog.',
        coolDown: '10-15 min easy jog and calm breathing before finishing.',
        notes:
            'The session should feel controlled enough that the final rep still looks like race practice, not rescue work.',
      ),
      (CoachGoal.first5k, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet:
            '${7 + repModifier} x 2 min controlled hard / 90 sec easy jog. Stay smooth enough that rep one and rep seven look similar.',
        coolDown: '10-15 min very easy jog until breathing settles.',
        notes: 'Use the session to find rhythm first, not to force top speed.',
      ),
      (CoachGoal.faster5k, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: needsMoreControl
            ? '4 x 5 min around strong 10k feel / 2 min float. Keep the float truly easy so the quality stays controlled.'
            : ((vo2Focused && speedResponsive) ||
                  bias == _RunningQualityBias.speed)
            ? '${5 + repModifier} x 3 min at 3k-5k feel / 3 min easy, then 4 x 30 sec quick but relaxed.'
            : '4 x 5 min around 5k-10k pressure with 2 min float, then 4 relaxed strides.',
        coolDown: '10-15 min easy jog, fully conversational by the end.',
        notes:
            'Fast running should still look tidy. If form gets noisy, back off one step.',
      ),
      (CoachGoal.faster10k, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet:
            (thresholdFocused ||
                thresholdResponsive ||
                bias == _RunningQualityBias.threshold)
            ? '3 x ${10 + repModifier} min around 10k effort with 3 min float jog.'
            : '5 x 6 min strong aerobic / 2 min float, staying below the point where form starts bargaining.',
        coolDown: '12-15 min easy jog and reset breathing before finishing.',
        notes:
            'This should feel controlled from the first rep, not rescued in the last one.',
      ),
      (CoachGoal.halfMarathon, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: bias == _RunningQualityBias.durability
            ? '2 x 20 min steady at half-marathon control with 4 min float.'
            : raceSpecific
            ? '3 x 12 min at controlled half-marathon to threshold blend with 3 min float.'
            : '4 x 8 min controlled threshold with 2 min float.',
        coolDown: '10-15 min easy jog until stride feels calm again.',
        notes:
            'The goal is repeatable rhythm. You should finish feeling organized, not emptied.',
      ),
      (CoachGoal.marathon, true, CoachPhase.peak) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          progressionSession: true,
        ),
        mainSet: bias == _RunningQualityBias.threshold
            ? '3 x ${10 + repModifier} min at marathon-to-threshold blend with 3 min easy jog.'
            : '2-3 x ${15 + repModifier} min at controlled marathon effort with 5 min easy between.',
        coolDown: '10-15 min easy jog and a short walk if needed.',
        notes:
            'Peak-phase work should sharpen confidence, not leave residue that costs the next two days.',
      ),
      (CoachGoal.marathon, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          progressionSession: true,
        ),
        mainSet: bias == _RunningQualityBias.threshold
            ? '3 x 12 min controlled threshold with 3 min float.'
            : '2 x 20 min steady at controlled marathon-to-threshold blend.',
        coolDown: '10-15 min easy jog until posture and breathing are quiet.',
        notes:
            'Keep early reps patient enough that the final block still looks like marathon practice, not survival.',
      ),
      (CoachGoal.ultra, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          hillSession: true,
        ),
        mainSet:
            (hillFocused || hillResponsive || bias == _RunningQualityBias.hills)
            ? '4 x 10 min steady uphill or rolling terrain with easy reset on the recovery.'
            : '3 x 12 min steady uphill or rolling terrain with easy reset.',
        coolDown: '10-15 min easy running or hiking back to calm effort.',
        notes:
            'Stay mechanically calm on descents. Ultra quality is durability practice, not drama.',
      ),
      (CoachGoal.returnToSport, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet:
            '3 x 5 min steady with 2 min easy. Stop immediately if mechanics stop feeling quiet.',
        coolDown: '8-10 min easy jog or walk.',
        notes:
            'This session succeeds by staying calm enough that you could repeat it soon.',
      ),
      (_, true, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: (thresholdFocused || thresholdResponsive)
            ? '4 x 8 min at controlled threshold with 2 min float.'
            : '3 x 10 min steady strong with 3 min easy jog.',
        coolDown: '10-15 min easy jog to fully settle.',
        notes:
            'Hold the line on control. The right pace is the one you can repeat cleanly.',
      ),
      (CoachGoal.specialist400m, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          hillSession: true,
        ),
        mainSet:
            '2 x 20 m ankling, 2 x 20 m dribbles, 4 x 60 m build-ups, then 4 x 80 m fast relaxed with full walk-back.',
        coolDown: '8-10 min easy jog.',
        notes:
            'Support work should sharpen stiffness and mechanics without creating lactate fatigue.',
      ),
      (CoachGoal.specialist800m, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '6 x 150 m smooth 800 m rhythm / full easy walk-jog recovery, then 4 x 60 m relaxed strides.',
        coolDown: '8-10 min easy jog.',
        notes:
            'Keep the rhythm organized enough that tomorrow still feels like a training day, not recovery from hero work.',
      ),
      (CoachGoal.specialist1500m, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '6 x 200 m at relaxed 1500 m rhythm with full easy jog recovery, then 4 x 60 m strides.',
        coolDown: '8-10 min easy jog.',
        notes:
            'Economy support should make race rhythm feel familiar without draining tomorrow.',
      ),
      (CoachGoal.specialist3000m, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '8 x 150 m smooth but quick / full easy jog recovery, then easy running home.',
        coolDown: '8-10 min easy jog.',
        notes:
            'This is a rhythm reminder and mechanics day, not a second threshold session.',
      ),
      (CoachGoal.first5k, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          hillSession: true,
        ),
        mainSet:
            '8 x 20 sec hill strides / walk back, then 4 x 20 sec flat relaxed strides.',
        coolDown: '8-10 min easy jog.',
        notes: 'Every rep should feel quick and elastic, never strained.',
      ),
      (CoachGoal.faster5k, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet: needsMoreControl
            ? '6 x 60 sec smooth but quick / 90 sec easy, then 4 relaxed strides.'
            : ((vo2Focused && speedResponsive) ||
                  bias == _RunningQualityBias.speed)
            ? '${9 + repModifier} x 45 sec fast / 75 sec easy.'
            : '6 x 60 sec fast relaxed / 90 sec easy, then finish with strides.',
        coolDown: '8-12 min easy jog.',
        notes:
            'Short support work should sharpen mechanics without creating heavy legs tomorrow.',
      ),
      (CoachGoal.faster10k, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          hillSession: true,
        ),
        mainSet:
            '8 x 60 sec uphill / jog down, then 6 x 20 sec strides on the flat.',
        coolDown: '8-10 min easy jog.',
        notes: 'Stay tall on the hills and avoid sprinting the final reps.',
      ),
      (CoachGoal.halfMarathon, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '6 x 2 min at half-marathon rhythm with full easy jog between.',
        coolDown: '10 min easy jog.',
        notes:
            'This is a rhythm reminder, not a hidden second threshold session.',
      ),
      (CoachGoal.marathon, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '8 x 60 sec strong but controlled pickups with relaxed easy running between.',
        coolDown: '10 min easy jog.',
        notes:
            'Keep the pickups smooth enough that marathon mechanics stay quiet.',
      ),
      (CoachGoal.ultra, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          hillSession: true,
        ),
        mainSet:
            'Short hill surges and careful downhill control on terrain that lets you move well.',
        coolDown: '10 min easy jog or hike back down.',
        notes:
            'Treat this as coordination and economy work, not as extra load.',
      ),
      (_, false, _) => _detailedWorkoutStructure(
        warmUp: _runningWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          hillSession: true,
        ),
        mainSet: '10 x 45 sec uphill / jog down, then 6 x 20 sec strides.',
        coolDown: '8-10 min easy jog.',
        notes: 'Support speed should leave the legs feeling awake, not spent.',
      ),
    };
    final objective = switch ((profile.goal, primary)) {
      (CoachGoal.specialist400m, true) =>
        'Raise speed endurance, power, and mechanical calm at 400 m rhythm.',
      (CoachGoal.specialist800m, true) =>
        'Blend race rhythm, controlled lactate tolerance, and pace judgment for the 800 m.',
      (CoachGoal.specialist1500m, true) =>
        'Raise race rhythm, aerobic power, and pace judgment for 1500 m racing.',
      (CoachGoal.specialist3000m, true) =>
        'Raise aerobic power, rhythm durability, and economy close to 3000 m demand.',
      (CoachGoal.marathon, true) =>
        'Raise sustainable race rhythm and teach patience under long controlled work.',
      (CoachGoal.halfMarathon, true) =>
        'Improve threshold durability so race pace feels more available for longer.',
      (CoachGoal.faster5k, true) =>
        'Lift top-end aerobic power and improve repeatability near 5k effort.',
      (CoachGoal.ultra, true) =>
        'Build durable climbing and steady output without turning the session into a burn match.',
      (_, true) =>
        'Raise the pace you can hold under control without accumulating unsustainable fatigue.',
      (CoachGoal.marathon, false) =>
        'Support marathon economy and rhythm without stealing from the bigger work.',
      (CoachGoal.halfMarathon, false) =>
        'Sharpen mechanics and pace familiarity at low metabolic cost.',
      (CoachGoal.specialist400m, false) =>
        'Sharpen mechanics, elastic contacts, and speed reserve without accumulating fatigue.',
      (CoachGoal.specialist800m, false) =>
        'Support race rhythm and economy without stealing quality from the next key day.',
      (CoachGoal.specialist1500m, false) =>
        'Keep mechanics and race rhythm available at low cost.',
      (CoachGoal.specialist3000m, false) =>
        'Support rhythm and economy without turning the day into hidden threshold work.',
      (_, false) =>
        'Build mechanics, stiffness, and speed reserve without huge metabolic cost.',
    };

    return CoachWorkout(
      id: primary ? 'run_quality_primary' : 'run_quality_secondary',
      title: title,
      sport: 'Run',
      type: primary ? TrainingType.tempoRun : TrainingType.intervals,
      duration: Duration(
        minutes: _scaledSessionMinutes(
          profile.level,
          base: primary ? 68 : 52,
          phase: phase,
        ),
      ),
      distanceKm: double.parse(distance.toStringAsFixed(1)),
      intensityLabel: switch ((profile.goal, primary)) {
        (CoachGoal.specialist400m, true) => 'Track speed / Power endurance',
        (CoachGoal.specialist800m, true) => 'Track rhythm / Speed endurance',
        (CoachGoal.specialist1500m, true) => 'Track rhythm / Aerobic power',
        (CoachGoal.specialist3000m, true) => '3k rhythm / Aerobic power',
        (CoachGoal.specialist400m, false) => 'Fast relaxed / Mechanics',
        (CoachGoal.specialist800m, false) => 'Rhythm / Economy',
        (CoachGoal.specialist1500m, false) => 'Rhythm / Economy',
        (CoachGoal.specialist3000m, false) => 'Economy / Support rhythm',
        _ => primary ? 'Z3 / Threshold' : 'Z4-Z5 / Support speed',
      },
      strain: primary ? CoachStrain.high : CoachStrain.moderate,
      isKeySession: true,
      objective: objective,
      structure: _appendRunningLearningCue(
        structure,
        primary
            ? _combineRunTarget(learning: learning, threshold: true)
            : _combineRunTarget(learning: learning, fast: true),
      ),
      executionCue: _isTrackGoal(profile.goal)
          ? (profile.goal == CoachGoal.specialist400m
                ? 'Fast reps should look springy, tall, and compact. If you start forcing length or gritting through contacts, shut it down one rep earlier.'
                : 'The right 800 m rep feels composed first and fast second. Keep the cadence quick and the shoulders quiet.')
          : needsMoreControl
          ? 'Your history says the bigger win is control. Keep the reps smooth enough that the last one still looks disciplined.'
          : bias == _RunningQualityBias.hills
          ? 'Stay controlled on the climbs and let technique, not force, decide the quality of the session.'
          : 'Lock onto rhythm, not hero pace. Finish feeling like one more rep was possible.',
      fueling:
          'If done early, take a carb snack first. Hydrate before and after.',
      fallback:
          'Swap for 40 min easy with 6 strides if legs are flat or soreness exceeds normal.',
    );
  }

  CoachWorkout _buildCyclingQualityWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double rideHours,
    required bool primary,
    required _CoachAthleteLearning learning,
  }) {
    final repModifier = _levelRepModifier(profile.level);
    final thresholdFocused = profile.focusAreas.contains(
      CoachFocusArea.threshold,
    );
    final hillFocused = profile.focusAreas.contains(CoachFocusArea.hills);
    final needsMoreControl =
        learning.cyclingHighZoneShare >= 0.25 ||
        learning.cyclingEasyZoneShare < 0.5;
    final tempoResponsive = learning.stimulusResponse.bikeTempo >= 0.58;
    final climbResponsive = learning.stimulusResponse.bikeClimb >= 0.58;
    final bias = _cyclingQualityBias(
      profile: profile,
      primary: primary,
      learning: learning,
      needsMoreControl: needsMoreControl,
    );
    final durationMinutes = math.max(
      55,
      (rideHours * 60 * (primary ? 0.7 : 0.5)).round(),
    );
    final title = switch ((profile.goal, primary)) {
      (CoachGoal.bikeBase, true) => 'Sweet spot durability ride',
      (CoachGoal.granFondo, true) =>
        bias == _CyclingQualityBias.climb
            ? 'Gran fondo climbing build'
            : 'Gran fondo tempo build',
      (CoachGoal.climbingBlock, true) =>
        bias == _CyclingQualityBias.tempo
            ? 'Climbing tempo build'
            : 'Climbing repeat session',
      (CoachGoal.duathlon, true) => 'Bike threshold for run legs',
      (_, true) => 'Threshold ladder ride',
      (CoachGoal.granFondo, false) => 'Cadence and surge support ride',
      (CoachGoal.climbingBlock, false) => 'Low-cadence torque support',
      (_, false) => 'VO2 repeat ride',
    };
    final structure = switch ((profile.goal, primary, phase)) {
      (CoachGoal.bikeBase, true, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet:
            '3 x ${14 + repModifier} min sweet spot with 5 min easy between. Hold power smooth enough that cadence stays stable.',
        coolDown: '10 min easy spin until breathing and legs settle.',
        notes: 'This is durability work, not a hidden race effort.',
      ),
      (CoachGoal.granFondo, true, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          climbingSession: bias == _CyclingQualityBias.climb,
        ),
        mainSet: bias == _CyclingQualityBias.climb
            ? '4 x ${8 + repModifier} min seated climb repeats / 4 min easy spin.'
            : '2 x ${18 + repModifier} min tempo-climbing effort with 6 min easy between.',
        coolDown: '10-15 min easy spin, keeping cadence relaxed.',
        notes:
            'Ride the climbs under control first. Gran fondo fitness is built by repeatability, not by proving peak power.',
      ),
      (CoachGoal.climbingBlock, true, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
          climbingSession: true,
        ),
        mainSet: bias == _CyclingQualityBias.tempo
            ? '2 x ${16 + repModifier} min climbing tempo with 6 min easy between.'
            : '${5 + repModifier} x 5 min seated climbing strength / 4 min easy spin.',
        coolDown: '10-15 min easy spin back to calm breathing.',
        notes: 'Keep torque smooth and avoid grinding the final reps.',
      ),
      (CoachGoal.duathlon, true, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet: '3 x ${11 + repModifier} min threshold with 4 min easy spin.',
        coolDown: '10 min smooth spin down so the legs could still run.',
        notes:
            'The goal is bike quality that leaves the run legs usable, not trashed.',
      ),
      (_, true, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: true,
        ),
        mainSet:
            (thresholdFocused ||
                tempoResponsive ||
                bias == _CyclingQualityBias.tempo)
            ? '3 x 12 min steady strong with 4 min easy spin.'
            : '4 x 8 min strong aerobic with 3 min easy spin.',
        coolDown: '10 min easy spin until power and breathing calm down.',
        notes:
            'Every rep should start controlled enough that the final rep still looks smooth.',
      ),
      (CoachGoal.granFondo, false, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet:
            '8 x 45 sec controlled surges / 75 sec easy, then smooth steady spinning.',
        coolDown: '10 min very easy spin.',
        notes:
            'Short surges should rehearse terrain changes, not create lingering fatigue.',
      ),
      (CoachGoal.climbingBlock, false, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
          climbingSession: true,
        ),
        mainSet:
            (hillFocused ||
                climbResponsive ||
                bias == _CyclingQualityBias.climb)
            ? '${5 + repModifier} x 3 min low cadence torque work / 3 min easy, no grinding.'
            : '5 x 2 min seated climbing torque / 3 min easy spin.',
        coolDown: '10 min easy spin.',
        notes: 'Keep torso quiet and pressure smooth on every low-cadence rep.',
      ),
      (_, false, _) => _detailedWorkoutStructure(
        warmUp: _cyclingWarmUpDetails(
          profile: profile,
          learning: learning,
          keySession: false,
        ),
        mainSet: needsMoreControl
            ? '4 x 5 min strong but controlled / 3 min easy spin.'
            : '${5 + repModifier} x 3 min hard / 3 min easy spin.',
        coolDown: '15 min easy spin until the legs stop feeling loaded.',
        notes:
            'This is support power. Finish fresher than the watch will try to tempt you into.',
      ),
    };
    final intensity = primary
        ? 'Z3-Z4 / Specific power'
        : 'Z4-Z5 / Support power';

    return CoachWorkout(
      id: primary ? 'bike_quality_primary' : 'bike_quality_secondary',
      title: title,
      sport: 'Bike',
      type: TrainingType.intervals,
      duration: Duration(
        minutes: math.max(
          durationMinutes,
          _scaledSessionMinutes(
            profile.level,
            base: primary ? 72 : 54,
            phase: phase,
          ),
        ),
      ),
      intensityLabel: intensity,
      strain: primary ? CoachStrain.high : CoachStrain.moderate,
      isKeySession: true,
      objective: primary
          ? 'Lift sustainable power in the exact zone your goal event will keep asking for.'
          : 'Add specific power and cadence control without stealing too much freshness.',
      structure: _appendCyclingLearningCue(
        structure,
        _combineBikeTarget(learning: learning, threshold: true),
      ),
      executionCue: needsMoreControl
          ? 'Recent rides suggest you absorb work better when the first half stays conservative. Keep every rep under emotional control.'
          : bias == _CyclingQualityBias.climb
          ? 'On climbs, smooth torque and breathing control matter more than proving peak power.'
          : 'The first rep should feel almost too easy. Build only if control stays perfect.',
      fueling:
          'Take carbs before. For 75+ min, aim for 30-60 g carbs per hour.',
      fallback:
          'If fatigue is high, replace with 45-60 min aerobic spin plus 6 high-cadence surges.',
    );
  }

  CoachWorkout _buildRunningLongWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double runTarget,
    required _CoachAthleteLearning learning,
  }) {
    final durabilityFocused = profile.focusAreas.contains(
      CoachFocusArea.durability,
    );
    final bias = _runningLongBias(profile: profile, learning: learning);
    final distance = _isTrackGoal(profile.goal)
        ? math.max(6, math.min(12, runTarget * 0.22))
        : math.max(profile.longestRunKm, runTarget * 0.3);
    final title = switch (profile.goal) {
      CoachGoal.specialist400m => '400 m aerobic support run',
      CoachGoal.specialist800m =>
        bias == _RunningLongBias.progression
            ? '800 m progression support run'
            : '800 m aerobic support run',
      CoachGoal.specialist1500m =>
        bias == _RunningLongBias.progression
            ? '1500 m progression support run'
            : '1500 m aerobic support run',
      CoachGoal.specialist3000m =>
        bias == _RunningLongBias.progression
            ? '3000 m progression support run'
            : '3000 m aerobic support run',
      CoachGoal.marathon =>
        bias == _RunningLongBias.progression
            ? 'Marathon progression long run'
            : phase == CoachPhase.peak
            ? 'Marathon-specific long run'
            : 'Long marathon aerobic run',
      CoachGoal.halfMarathon =>
        bias == _RunningLongBias.progression
            ? 'Half-marathon progression long run'
            : 'Half-marathon long run',
      CoachGoal.ultra =>
        bias == _RunningLongBias.hills
            ? 'Ultra climbing durability run'
            : 'Ultra durability run',
      CoachGoal.first5k || CoachGoal.faster5k => 'Long aerobic support run',
      _ =>
        bias == _RunningLongBias.progression
            ? 'Progression long run'
            : phase == CoachPhase.peak
            ? 'Fast-finish long run'
            : 'Long aerobic run',
    };
    final structure = switch ((profile.goal, phase)) {
      (CoachGoal.specialist400m, _) =>
        'Keep the whole run conversational. Add 4-6 short relaxed strides only if the legs feel naturally elastic.',
      (CoachGoal.specialist800m, _) =>
        bias == _RunningLongBias.progression
            ? 'Stay easy early, then progress the final 10-15 min to smooth steady rhythm only if posture stays calm.'
            : 'Keep the whole run easy and relaxed, then finish with optional short strides if the legs feel good.',
      (CoachGoal.specialist1500m, _) =>
        bias == _RunningLongBias.progression
            ? 'Stay easy early, then build the final 12-18 min to smooth steady rhythm if the body still feels composed.'
            : 'Keep the whole run easy and relaxed with optional short strides only if the legs feel naturally snappy.',
      (CoachGoal.specialist3000m, _) =>
        bias == _RunningLongBias.progression
            ? 'Mostly easy running with the final 15-20 min progressing to steady 3k support rhythm if freshness is good.'
            : 'Keep the whole run easy and controlled, then finish with optional short strides if posture stays calm.',
      (CoachGoal.marathon, CoachPhase.peak) =>
        bias == _RunningLongBias.progression
            ? 'Run easy early, then finish the final 35-45 min at controlled marathon effort without straining posture.'
            : 'Run easy early, then finish the final 30-40 min at controlled marathon effort without straining posture.',
      (CoachGoal.marathon, _) =>
        bias == _RunningLongBias.progression
            ? 'Stay easy throughout, then build the final 25-35 min toward controlled marathon effort only if posture stays smooth.'
            : 'Stay easy throughout, then add a short controlled marathon-effort segment only if the legs still look smooth.',
      (CoachGoal.halfMarathon, _) =>
        bias == _RunningLongBias.progression
            ? 'Mostly easy running with the final ${durabilityFocused ? 30 : 25} min progressing to steady half-marathon rhythm if freshness is good.'
            : 'Mostly easy running with the final ${durabilityFocused ? 25 : 20} min at steady half-marathon rhythm if freshness is good.',
      (CoachGoal.ultra, _) =>
        bias == _RunningLongBias.hills
            ? 'Stay truly easy on rolling or climbing terrain, keep hiking transitions efficient, and let downhill control stay relaxed.'
            : 'Stay truly easy, preferably on rolling terrain. Keep hiking transitions efficient and fueling consistent.',
      (_, CoachPhase.peak) =>
        bias == _RunningLongBias.progression
            ? 'Run easy for 65-75% of the session, then progress gradually to controlled steady effort.'
            : 'Run easy for 70-80% of the session, then progress to controlled marathon/tempo effort.',
      _ =>
        bias == _RunningLongBias.steady
            ? 'Stay truly easy and smooth throughout. Finish with optional strides only if the legs feel naturally lively.'
            : 'Stay truly easy and smooth throughout. Finish with optional strides if legs are lively.',
    };

    return CoachWorkout(
      id: 'run_long',
      title: title,
      sport: 'Run',
      type: TrainingType.longRun,
      duration: Duration(
        minutes: math.max(
          _scaledSessionMinutes(
            profile.level,
            base: _isTrackGoal(profile.goal) ? 52 : 90,
            phase: phase,
          ),
          (distance * 5.7).round(),
        ),
      ),
      distanceKm: double.parse(distance.toStringAsFixed(1)),
      intensityLabel: _isTrackGoal(profile.goal)
          ? 'Z2 / Aerobic support'
          : phase == CoachPhase.peak
          ? 'Z2 -> Z3 finish'
          : 'Z2 / Easy',
      strain: _isTrackGoal(profile.goal)
          ? CoachStrain.moderate
          : CoachStrain.peak,
      isKeySession: true,
      objective: _isTrackGoal(profile.goal)
          ? 'Protect aerobic support and connective-tissue resilience without dulling race sharpness.'
          : 'Grow fatigue resistance, connective tissue tolerance, and fuel management.',
      structure: _appendRunningLearningCue(
        _detailedWorkoutStructure(
          warmUp:
              'Start with 10-15 min very easy running. Keep the first third patient enough that breathing never rises early.',
          mainSet: structure,
          coolDown:
              'Finish with 8-12 min very easy jog or walk until posture and breathing settle.',
          notes: _isTrackGoal(profile.goal)
              ? 'For 400 m and 800 m, this run is support work. Finish fresher than a classic distance long run would leave you.'
              : 'Practice fuel timing and restraint. The quality of the long run is decided by control in the first half.',
        ),
        _combineRunTarget(learning: learning),
      ),
      executionCue: _isTrackGoal(profile.goal)
          ? 'This day should preserve rhythm and aerobic support, not steal speed from the quality sessions.'
          : learning.runningEasyZoneShare < 0.5
          ? 'Your history says easy often drifts too quick. Let the first half feel almost frustratingly calm.'
          : bias == _RunningLongBias.hills
          ? 'Treat the terrain as skill practice, not as permission to surge. The best long day stays absorbable.'
          : bias == _RunningLongBias.progression
          ? 'Save the progression for the end. A long run that starts too ambitious stops being the session you actually need.'
          : 'The best long runs feel boring early and competent late.',
      fueling: _isTrackGoal(profile.goal)
          ? 'Normal fueling is enough. Hydrate well and avoid turning this support day into a depletion session.'
          : 'Start fueling before you feel behind. Practice race breakfast and in-session carbs.',
      fallback:
          'If heavy fatigue is present, trim 15-20% and keep the whole run easy.',
    );
  }

  CoachWorkout _buildCyclingLongWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double rideTarget,
    required _CoachAthleteLearning learning,
  }) {
    final raceSpecific = profile.focusAreas.contains(
      CoachFocusArea.raceSpecific,
    );
    final bias = _cyclingLongBias(profile: profile, learning: learning);
    final hours = math.max(2.0, rideTarget * 0.42);
    final title = switch (profile.goal) {
      CoachGoal.granFondo =>
        bias == _CyclingLongBias.climb
            ? 'Gran fondo climbing endurance ride'
            : 'Gran fondo endurance ride',
      CoachGoal.climbingBlock =>
        bias == _CyclingLongBias.tempo
            ? 'Long climbing tempo ride'
            : 'Long climbing endurance ride',
      CoachGoal.duathlon => 'Long duathlon support ride',
      _ => 'Long endurance ride',
    };
    final structure = switch (profile.goal) {
      CoachGoal.granFondo =>
        bias == _CyclingLongBias.climb
            ? 'Mostly steady endurance with repeated long climbs ridden patiently, then settle back to smooth endurance without chasing extra power.'
            : raceSpecific
            ? 'Mostly steady endurance with 2-3 long tempo climbs or race-like rolling blocks in the second half, finishing under control.'
            : 'Mostly steady endurance with 2-3 long tempo climbs or race-like rolling blocks in the second half.',
      CoachGoal.climbingBlock =>
        bias == _CyclingLongBias.tempo
            ? 'Steady ride with 2-3 long climbing tempo blocks under control, then easy spinning between climbs.'
            : 'Steady ride with sustained climbs ridden under control and technical descents kept relaxed.',
      CoachGoal.duathlon =>
        'Steady ride with 2 x 20 min threshold-like segments, then spin down so the legs could still run.',
      _ =>
        bias == _CyclingLongBias.steady
            ? 'Ride mostly steady throughout and keep the second half smooth rather than forceful.'
            : 'Ride mostly steady. Add 3 x 12 min tempo in the second half during build/peak phases.',
    };

    return CoachWorkout(
      id: 'bike_long',
      title: title,
      sport: 'Bike',
      type: TrainingType.longRun,
      duration: Duration(
        minutes: math.max(
          _scaledSessionMinutes(profile.level, base: 130, phase: phase),
          (hours * 60).round(),
        ),
      ),
      intensityLabel: 'Z2 / Endurance',
      strain: CoachStrain.peak,
      isKeySession: true,
      objective:
          'Build aerobic durability, fueling skill, and fatigue resistance.',
      structure: _appendCyclingLearningCue(
        _detailedWorkoutStructure(
          warmUp:
              'Start with 15-20 min easy spinning and build cadence gradually before the route or climb starts costing you.',
          mainSet: structure,
          coolDown:
              'Spin easy for 10-15 min and let power drift down before finishing.',
          notes:
              'Keep fueling on schedule from early in the ride. Long ride quality is pacing plus fueling, not just duration.',
        ),
        _combineBikeTarget(learning: learning),
      ),
      executionCue: learning.cyclingEasyZoneShare < 0.5
          ? 'Your ride history suggests endurance work drifts too high too easily. Keep the climbs patient and power smooth.'
          : bias == _CyclingLongBias.climb
          ? 'Use the climbs to practice restraint and repeatability. The long ride wins by staying smooth late, not dramatic early.'
          : 'Stay patient on climbs. Smooth power beats random surges every time.',
      fueling:
          '60-90 g carbs per hour, regular fluids, sodium if conditions are hot.',
      fallback:
          'If time-crunched, shorten by 25% but keep fueling and cadence discipline.',
    );
  }

  CoachWorkout _buildRunningSupportWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required DateTime date,
    required double runTarget,
    required _CoachAthleteLearning learning,
    required CoachWorkout? previousWorkout,
    required String? previousDayRole,
  }) {
    final recoveryFocused = profile.focusAreas.contains(
      CoachFocusArea.recovery,
    );
    final distance = math.max(5, runTarget * 0.16);
    final previousRunHeavy =
        previousWorkout?.sport == 'Run' &&
        (previousWorkout!.isKeySession ||
            previousWorkout.type == TrainingType.longRun ||
            previousWorkout.type == TrainingType.tempoRun ||
            previousWorkout.type == TrainingType.intervals);
    final consecutiveRunSupport =
        previousWorkout?.sport == 'Run' &&
        (previousWorkout!.type == TrainingType.easyRun ||
            previousWorkout.type == TrainingType.recovery);
    final supportBias = _runningSupportBias(
      profile: profile,
      learning: learning,
      previousDayRole: previousDayRole,
    );
    final variant = switch ((
      phase,
      recoveryFocused,
      previousRunHeavy,
      consecutiveRunSupport,
    )) {
      (CoachPhase.taper, _, _, _) => 'taper',
      (_, true, _, _) => 'recovery',
      (_, _, true, _) => 'flush',
      (_, _, _, true) => 'drills',
      _ => supportBias,
    };
    final title = switch (variant) {
      'taper' => 'Short rhythm run',
      'recovery' => 'Recovery support run',
      'flush' => 'Absorption support run',
      'drills' => 'Form and drill support run',
      'strides' => 'Easy stride support run',
      'soft' => 'Soft-surface aerobic run',
      'steady' => switch (profile.goal) {
        CoachGoal.specialist400m => '400 m support run',
        CoachGoal.specialist800m => '800 m support run',
        CoachGoal.specialist1500m => '1500 m support run',
        CoachGoal.specialist3000m => '3000 m support run',
        CoachGoal.marathon => 'Marathon support run',
        CoachGoal.halfMarathon => 'Half-marathon support run',
        CoachGoal.ultra => 'Durability support run',
        CoachGoal.first5k || CoachGoal.faster5k => 'Easy speed support run',
        _ => 'Easy aerobic run',
      },
      _ => switch (profile.goal) {
        CoachGoal.specialist400m => '400 m support run',
        CoachGoal.specialist800m => '800 m support run',
        CoachGoal.specialist1500m => '1500 m support run',
        CoachGoal.specialist3000m => '3000 m support run',
        CoachGoal.marathon => 'Marathon support run',
        CoachGoal.halfMarathon => 'Half-marathon support run',
        CoachGoal.ultra => 'Durability support run',
        CoachGoal.first5k || CoachGoal.faster5k => 'Easy speed support run',
        _ => 'Easy aerobic run',
      },
    };
    final structure = switch (variant) {
      'taper' => 'Easy running with 4-6 short strides to stay snappy.',
      'recovery' =>
        'Short relaxed run by feel. Stop while the body still feels lighter than when you started.',
      'flush' =>
        'Very easy continuous run with soft cadence and no pace agenda. The point is to clean up the previous day, not add another one.',
      'drills' =>
        'Easy jog or brisk start, drills, 4-6 relaxed strides, then short cool-down before the session becomes training again.',
      'strides' =>
        'Relaxed continuous run with 6 x 20 sec smooth strides and full return to easy rhythm between each one.',
      'soft' =>
        'Easy run on softer terrain if possible, staying patient on climbs and using the day to move well rather than move fast.',
      _ => switch ((profile.goal, phase)) {
        (CoachGoal.specialist400m, _) =>
          'Relaxed support run, then 4-6 x 10 sec strides or dribbles only if the legs need a little snap.',
        (CoachGoal.specialist800m, _) =>
          'Easy run finishing with 4-6 short rhythm strides if freshness is good.',
        (CoachGoal.specialist1500m, _) =>
          'Easy support run with 4-6 short strides so race rhythm stays familiar without carrying fatigue.',
        (CoachGoal.specialist3000m, _) =>
          'Relaxed support run finishing with 6-8 min smooth steady rhythm only if freshness is good.',
        (CoachGoal.marathon, _) =>
          'Relaxed continuous run with 6 x 20 sec strides if mechanics feel quiet.',
        (CoachGoal.halfMarathon, _) =>
          'Easy run finishing with 6-8 min at smooth steady rhythm if freshness is good.',
        (CoachGoal.ultra, _) =>
          'Relaxed run on soft terrain if possible, staying patient on climbs and descents.',
        _ =>
          'Relaxed continuous run. Nose-breathing effort early is a good sign.',
      },
    };

    return CoachWorkout(
      id: 'run_support_${date.weekday}',
      title: title,
      sport: 'Run',
      type: TrainingType.easyRun,
      duration: Duration(
        minutes: math.max(
          _scaledSessionMinutes(
            profile.level,
            base: _isTrackGoal(profile.goal)
                ? (recoveryFocused ? 24 : 32)
                : (recoveryFocused ? 28 : 36),
            phase: phase,
          ),
          (distance * 6).round(),
        ),
      ),
      distanceKm: double.parse(distance.toStringAsFixed(1)),
      intensityLabel: 'Z1-Z2 / Conversational',
      strain: CoachStrain.low,
      isKeySession: false,
      objective: switch (variant) {
        'flush' =>
          'Clear residual fatigue from the previous day while keeping the routine alive.',
        'drills' =>
          'Improve mechanics and rhythm without paying for another real workload.',
        _ => 'Accumulate durable volume and reinforce efficient mechanics.',
      },
      structure: _appendRunningLearningCue(
        _detailedWorkoutStructure(
          warmUp: '10-12 min easy jog or brisk start until stride quiets down.',
          mainSet: structure,
          coolDown:
              '5-10 min easy jog or walk. Stop before the session turns gray-zone.',
          notes:
              'Support work should leave you mechanically better, not just more tired.',
        ),
        _combineRunTarget(learning: learning),
      ),
      executionCue: _isTrackGoal(profile.goal)
          ? 'Support running should leave the body looser and quicker, never dulled. Stop before it feels like hidden training.'
          : learning.runningEasyZoneShare < 0.5
          ? 'The coach sees a tendency to let easy work creep up. Stay disciplined enough that breathing and posture stay calm.'
          : 'If your stride gets noisy, slow down. Economy beats forcing pace.',
      fueling:
          'Usually no special fuel needed. Hydrate and recover with protein after.',
      fallback:
          'Replace with a brisk walk or elliptical if impact feels too costly today.',
    );
  }

  CoachWorkout _buildCyclingSupportWorkout({
    required CoachAthleteProfile profile,
    required DateTime date,
    required double rideTarget,
    required _CoachAthleteLearning learning,
    required CoachWorkout? previousWorkout,
    required String? previousDayRole,
  }) {
    final recoveryFocused = profile.focusAreas.contains(
      CoachFocusArea.recovery,
    );
    final minutes = math.max(45, (rideTarget * 60 * 0.22).round());
    final previousBikeHeavy =
        previousWorkout?.sport == 'Bike' &&
        (previousWorkout!.isKeySession ||
            previousWorkout.type == TrainingType.longRun ||
            previousWorkout.type == TrainingType.intervals);
    final consecutiveBikeSupport =
        previousWorkout?.sport == 'Bike' &&
        (previousWorkout!.type == TrainingType.crossTraining ||
            previousWorkout.type == TrainingType.recovery);
    final supportBias = _cyclingSupportBias(
      profile: profile,
      learning: learning,
      previousDayRole: previousDayRole,
    );
    final variant = switch ((
      recoveryFocused,
      previousBikeHeavy,
      consecutiveBikeSupport,
      previousDayRole,
    )) {
      (true, _, _, _) => 'recovery',
      (_, true, _, _) => 'flush',
      (_, _, true, _) => 'cadence',
      (_, _, _, 'long') => 'flush',
      _ => supportBias,
    };
    final title = switch (variant) {
      'recovery' => 'Recovery support spin',
      'flush' => 'Absorption support spin',
      'cadence' => 'Cadence support spin',
      'tempoTouch' =>
        profile.goal == CoachGoal.granFondo
            ? 'Gran fondo support spin'
            : profile.goal == CoachGoal.duathlon
            ? 'Leg-preserving support ride'
            : 'Tempo-touch support spin',
      _ => switch (profile.goal) {
        CoachGoal.climbingBlock => 'Climbing support spin',
        CoachGoal.duathlon => 'Leg-preserving support ride',
        _ => 'Aerobic support spin',
      },
    };
    final structure = switch (variant) {
      'recovery' =>
        'Very smooth easy spin, light pressure, no chasing watts and no sneaky surges.',
      'flush' =>
        'Short easy spin with relaxed cadence and deliberately low pressure so the previous day lands better by tomorrow.',
      'cadence' =>
        'Continuous smooth spin with 6-8 short high-cadence touches, each one ending before breathing changes.',
      'tempoTouch' => switch (profile.goal) {
        CoachGoal.granFondo =>
          'Continuous smooth spin with a few short tempo rises to rehearse terrain changes without chasing fatigue.',
        CoachGoal.duathlon =>
          'Smooth aerobic spin keeping the legs moving without taking snap away from the run.',
        _ =>
          'Easy spin with 2-3 short steady tempo touches, all well below strain and fully under control.',
      },
      _ => switch (profile.goal) {
        CoachGoal.climbingBlock =>
          'Easy spin with 4-6 short low-cadence climbs or trainer torque touches, all well below strain.',
        CoachGoal.duathlon =>
          'Smooth aerobic spin keeping the legs moving without taking snap away from the run.',
        _ =>
          'Continuous smooth spin. Optional 6 x 20 sec high-cadence surges in the final third.',
      },
    };

    return CoachWorkout(
      id: 'bike_support_${date.weekday}',
      title: title,
      sport: 'Bike',
      type: TrainingType.crossTraining,
      duration: Duration(
        minutes: math.max(
          _scaledSessionMinutes(
            profile.level,
            base: recoveryFocused ? 35 : 46,
            phase: CoachPhase.base,
          ),
          minutes,
        ),
      ),
      intensityLabel: 'Z1-Z2 / Easy endurance',
      strain: CoachStrain.low,
      isKeySession: false,
      objective: switch (variant) {
        'flush' =>
          'Lower the cost of the previous day while keeping circulation and rhythm high.',
        'cadence' =>
          'Improve pedaling quality and loosen the legs without creating a new hard day.',
        _ => 'Add aerobic volume without musculoskeletal cost.',
      },
      structure: _appendCyclingLearningCue(
        _detailedWorkoutStructure(
          warmUp: '10-15 min easy spin and let cadence come up naturally.',
          mainSet: structure,
          coolDown:
              '5-10 min very easy spin, all under full conversational control.',
          notes:
              'The support ride should improve how tomorrow starts, not steal from it.',
        ),
        _combineBikeTarget(learning: learning),
      ),
      executionCue: learning.cyclingEasyZoneShare < 0.5
          ? 'Your recent rides drift upward too often, so treat this as true endurance work and cap the effort early.'
          : 'Relax the upper body and keep pressure light-to-moderate on the pedals.',
      fueling:
          'Water is enough for shorter spins; carbs only if stacked near other sessions.',
      fallback:
          'Swap for 30-40 min walk or mobility if overall fatigue is elevated.',
    );
  }

  WeeklyPlan? _weeklyPlanForStart(
    List<WeeklyPlan> weeklyPlans,
    DateTime weekStart,
  ) {
    for (final plan in weeklyPlans) {
      final normalized = DateTime(
        plan.weekStartDate.year,
        plan.weekStartDate.month,
        plan.weekStartDate.day,
      );
      if (_sameDay(normalized, weekStart)) return plan;
    }
    return null;
  }

  List<CoachWorkoutSlot> _slotsForDay(CoachDayPlan day) {
    if (day.slots.isNotEmpty) return day.slots;
    return day.workouts
        .map(
          (workout) => CoachWorkoutSlot(
            partOfDay: CoachDayPart.afternoon,
            workout: workout,
          ),
        )
        .toList();
  }

  DateTime _mondayOf(DateTime date) => DateTime(
    date.year,
    date.month,
    date.day,
  ).subtract(Duration(days: date.weekday - 1));

  _CoachWeekReality _buildWeekReality(WeeklyPlan? plan, DateTime weekStart) {
    if (plan == null || plan.workouts.isEmpty) {
      return const _CoachWeekReality();
    }

    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final weekEnd = weekStart.add(const Duration(days: 6));
    final relevant = plan.workouts.where((workout) {
      final date = weekStart.add(Duration(days: workout.day.index));
      return !date.isAfter(normalizedToday) && !date.isAfter(weekEnd);
    }).toList()..sort((a, b) => a.day.index.compareTo(b.day.index));

    if (relevant.isEmpty) {
      return const _CoachWeekReality();
    }

    final resolved = relevant.where((workout) {
      return workout.isCompleted || workout.review != null;
    }).toList();
    final anchorWorkout = resolved.isEmpty ? null : resolved.last;
    final anchorDate = anchorWorkout == null
        ? null
        : weekStart.add(Duration(days: anchorWorkout.day.index));
    final pastPlannedCount = relevant.length;
    final completedCount = relevant
        .where((workout) => workout.isCompleted)
        .length;
    final completionRate = pastPlannedCount == 0
        ? 1.0
        : completedCount / pastPlannedCount;
    final recentReview = anchorWorkout?.review;
    final reviewText = [
      recentReview?.whatDidntWork,
      recentReview?.lessonsLearned,
      recentReview?.whatWentWell,
    ].whereType<String>().join(' ').toLowerCase();
    final hardKeywords = [
      'pain',
      'tight',
      'heavy',
      'sore',
      'bonk',
      'bad',
      'flat',
      'ill',
      'skip',
      'struggle',
      'hard',
      'fatigue',
    ];
    final positiveKeywords = [
      'smooth',
      'good',
      'strong',
      'controlled',
      'easy',
      'sharp',
      'confident',
    ];
    final negativeSignal = hardKeywords.any(reviewText.contains);
    final positiveSignal = positiveKeywords.any(reviewText.contains);
    final effort = recentReview?.perceivedEffort ?? 0;
    final missedRecent = relevant.any(
      (workout) =>
          !workout.isCompleted &&
          workout.review == null &&
          weekStart
              .add(Duration(days: workout.day.index))
              .isBefore(normalizedToday),
    );
    final reviewIssue = _detectRealityIssue(
      reviewText: reviewText,
      review: recentReview,
      missedRecent: missedRecent,
    );

    return _CoachWeekReality(
      anchorDate: anchorDate,
      completionRateSoFar: completionRate,
      missedRecent: missedRecent,
      recentSessionHard: effort >= 8 || negativeSignal,
      recentSessionVeryHard: effort >= 9 || reviewText.contains('pain'),
      recentSessionSmooth:
          effort > 0 && effort <= 7 && positiveSignal && !negativeSignal,
      reviewIssue: reviewIssue,
    );
  }

  List<CoachDayPlan> _applyWeekRealityAdjustments({
    required List<CoachDayPlan> days,
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required double runTarget,
    required double rideTarget,
    required _CoachAthleteLearning learning,
    required _CoachWeekReality reality,
  }) {
    if (reality.anchorDate == null) return days;
    if (reality.recentSessionSmooth && reality.completionRateSoFar >= 0.75) {
      return days;
    }

    final adjustmentBudgetDays = _adjustmentBudgetDaysForReality(reality);
    if (adjustmentBudgetDays == 0) return days;

    return days.map((day) {
      if (!day.date.isAfter(reality.anchorDate!)) {
        return day;
      }

      final offset = day.date.difference(reality.anchorDate!).inDays;
      final role = _dayRoleForPlan(day);
      if (_shouldPreserveOriginalDay(
        day: day,
        role: role,
        offset: offset,
        adjustmentBudgetDays: adjustmentBudgetDays,
      )) {
        return day;
      }

      if (offset == 1 &&
          (reality.recentSessionVeryHard || reality.missedRecent)) {
        return _reentryDayPlan(
          original: day,
          profile: profile,
          phase: phase,
          date: day.date,
          learning: learning,
          issue: reality.reviewIssue,
        );
      }

      if (offset <= adjustmentBudgetDays &&
          (reality.recentSessionHard || reality.completionRateSoFar < 0.65)) {
        return _downshiftDayPlan(
          original: day,
          role: role,
          profile: profile,
          phase: phase,
          date: day.date,
          runTarget: runTarget,
          rideTarget: rideTarget,
          learning: learning,
          issue: reality.reviewIssue,
        );
      }

      return day;
    }).toList();
  }

  int _adjustmentBudgetDaysForReality(_CoachWeekReality reality) {
    switch (reality.reviewIssue) {
      case _CoachRealityIssue.pain:
      case _CoachRealityIssue.illness:
      case _CoachRealityIssue.missed:
        return 2;
      case _CoachRealityIssue.time:
        return 1;
      case _CoachRealityIssue.pacing:
      case _CoachRealityIssue.tooHard:
        return reality.recentSessionVeryHard ? 2 : 1;
      case _CoachRealityIssue.none:
        return reality.recentSessionVeryHard || reality.missedRecent
            ? 2
            : (reality.recentSessionHard || reality.completionRateSoFar < 0.65)
            ? 1
            : 0;
    }
  }

  bool _shouldPreserveOriginalDay({
    required CoachDayPlan day,
    required String role,
    required int offset,
    required int adjustmentBudgetDays,
  }) {
    if (offset > adjustmentBudgetDays) return true;
    if (role == 'race' ||
        role == 'preRacePrimer' ||
        role == 'preRaceProtection' ||
        role == 'preRaceSharpen' ||
        role == 'postRaceRecovery') {
      return true;
    }
    if (offset == adjustmentBudgetDays && role == 'support') return true;
    if (day.strain == CoachStrain.low && role != 'long') return true;
    return false;
  }

  CoachDayPlan _reentryDayPlan({
    required CoachDayPlan original,
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required DateTime date,
    required _CoachAthleteLearning learning,
    required _CoachRealityIssue issue,
  }) {
    final parts = original.slots.isEmpty
        ? [CoachDayPart.afternoon]
        : original.slots.map((slot) => slot.partOfDay).toList();
    final slots = <CoachWorkoutSlot>[
      _slot(
        parts.first,
        _buildReentryWorkout(profile: profile, date: date, issue: issue),
      ),
    ];
    for (var i = 1; i < parts.length; i++) {
      slots.add(
        _slot(parts[i], _buildLowCostResetSlot(date: date, part: parts[i])),
      );
    }
    return CoachDayPlan(
      date: original.date,
      title: issue == _CoachRealityIssue.time
          ? 'Re-entry and rhythm day'
          : 'Re-entry day',
      subtitle: switch (issue) {
        _CoachRealityIssue.time =>
          'The last session broke on schedule, not necessarily on fitness, so this day restores rhythm without trying to repay anything.',
        _CoachRealityIssue.pain =>
          'A pain-flavored review means this day exists to reduce mechanical risk before normal training resumes.',
        _CoachRealityIssue.illness =>
          'The last review hinted at illness or systemic stress, so today protects recovery before normal training resumes.',
        _CoachRealityIssue.missed =>
          'The last training gap is being handled with a clean re-entry instead of chasing missed work.',
        _ =>
          'The last logged session raised enough cost that this day now exists to restore rhythm before normal training resumes.',
      },
      strain: CoachStrain.low,
      workouts: slots.map((slot) => slot.workout).toList(),
      slots: slots,
      checkpoints: const [
        'Do not compensate for the previous day.',
        'Finish the day feeling more available, not more accomplished.',
      ],
    );
  }

  CoachDayPlan _downshiftDayPlan({
    required CoachDayPlan original,
    required String role,
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required DateTime date,
    required double runTarget,
    required double rideTarget,
    required _CoachAthleteLearning learning,
    required _CoachRealityIssue issue,
  }) {
    final parts = original.slots.isEmpty
        ? [CoachDayPart.afternoon]
        : original.slots.map((slot) => slot.partOfDay).toList();
    late final CoachWorkout primaryWorkout;
    late final String title;
    late final String subtitle;
    late final CoachStrain strain;

    switch (role) {
      case 'primary':
        if (issue == _CoachRealityIssue.time) {
          primaryWorkout = _supportWorkout(
            profile: profile,
            phase: phase,
            date: date,
            runTarget: runTarget * 0.8,
            rideTarget: rideTarget * 0.8,
            runIndex: 0,
            rideIndex: 0,
            learning: learning,
            previousWorkout: null,
            previousDayRole: 'timeRecovery',
          );
          title = 'Compressed quality support';
          subtitle =
              'The original key session stays nearby in spirit, but the dose is shortened so the week remains realistic after a time squeeze.';
          strain = CoachStrain.low;
        } else {
          primaryWorkout = _qualityWorkout(
            profile: profile,
            phase: phase,
            runDistanceKm: runTarget * 0.16,
            rideHours: rideTarget * 0.2,
            primary: false,
            learning: learning,
          );
          title = issue == _CoachRealityIssue.pacing
              ? 'Controlled pacing reset'
              : 'Controlled quality reset';
          subtitle = issue == _CoachRealityIssue.pacing
              ? 'The original key session stays in the week, but with cleaner control so pacing does not leak into the next days.'
              : 'The original big session has been softened so the week can stay intact instead of becoming a debt spiral.';
          strain = CoachStrain.moderate;
        }
        break;
      case 'secondary':
        primaryWorkout = _supportWorkout(
          profile: profile,
          phase: phase,
          date: date,
          runTarget: runTarget,
          rideTarget: rideTarget,
          runIndex: 0,
          rideIndex: 0,
          learning: learning,
          previousWorkout: null,
          previousDayRole: 'secondary',
        );
        title = issue == _CoachRealityIssue.time
            ? 'Keep rhythm, skip pressure'
            : 'Support instead of pressure';
        subtitle = issue == _CoachRealityIssue.time
            ? 'Because the problem was schedule cost, this day keeps rhythm without asking the week to prove anything extra.'
            : 'Coach has downgraded this day to clean support so the next meaningful session has a better chance to land.';
        strain = CoachStrain.low;
        break;
      case 'long':
        primaryWorkout = _buildTrimmedLongWorkout(
          profile: profile,
          phase: phase,
          original: original.workouts.firstOrNull,
          issue: issue,
        );
        title = issue == _CoachRealityIssue.time
            ? 'Shortened long anchor'
            : 'Trimmed long support';
        subtitle = issue == _CoachRealityIssue.time
            ? 'The long session stays as an anchor, but with a cleaner time cost so the week remains doable.'
            : 'The long session is still present, but only in the amount the current week can probably absorb.';
        strain = CoachStrain.moderate;
        break;
      default:
        primaryWorkout = _supportWorkout(
          profile: profile,
          phase: phase,
          date: date,
          runTarget: runTarget,
          rideTarget: rideTarget,
          runIndex: 0,
          rideIndex: 0,
          learning: learning,
          previousWorkout: null,
          previousDayRole: role,
        );
        title = original.title;
        subtitle = issue == _CoachRealityIssue.time
            ? 'This day stays in the week with lower logistical cost, not because the coach wants to rebuild the whole plan.'
            : 'This day stays in the week, but with a cleaner and cheaper version of the original idea.';
        strain = CoachStrain.low;
        break;
    }

    final slots = <CoachWorkoutSlot>[_slot(parts.first, primaryWorkout)];
    for (var i = 1; i < parts.length; i++) {
      slots.add(
        _slot(parts[i], _buildLowCostResetSlot(date: date, part: parts[i])),
      );
    }

    return CoachDayPlan(
      date: original.date,
      title: title,
      subtitle: subtitle,
      strain: strain,
      workouts: slots.map((slot) => slot.workout).toList(),
      slots: slots,
      checkpoints: const [
        'The goal is lower cost with preserved rhythm.',
        'If the body still feels stale, shorten again instead of bargaining upward.',
      ],
    );
  }

  CoachWorkout _buildReentryWorkout({
    required CoachAthleteProfile profile,
    required DateTime date,
    required _CoachRealityIssue issue,
  }) {
    final bikePreferred =
        issue == _CoachRealityIssue.pain ||
        issue == _CoachRealityIssue.illness ||
        (profile.discipline != CoachDiscipline.running &&
            _supportsCycling(profile));
    return CoachWorkout(
      id: 'reentry_${date.weekday}',
      title: switch (issue) {
        _CoachRealityIssue.time =>
          bikePreferred ? 'Short reset spin' : 'Short reset run',
        _CoachRealityIssue.pain =>
          bikePreferred ? 'Low-risk re-entry spin' : 'Protected re-entry run',
        _CoachRealityIssue.illness =>
          bikePreferred ? 'Recovery spin' : 'Recovery jog',
        _ => bikePreferred ? 'Re-entry spin' : 'Re-entry run',
      },
      sport: bikePreferred ? 'Bike' : 'Run',
      type: TrainingType.recovery,
      duration: Duration(
        minutes: switch (issue) {
          _CoachRealityIssue.time => bikePreferred ? 28 : 22,
          _CoachRealityIssue.pain => bikePreferred ? 30 : 24,
          _CoachRealityIssue.illness => bikePreferred ? 25 : 20,
          _ => bikePreferred ? 35 : 28,
        },
      ),
      distanceKm: bikePreferred
          ? null
          : switch (issue) {
              _CoachRealityIssue.time => 3.5,
              _CoachRealityIssue.pain => 4.0,
              _CoachRealityIssue.illness => 3.0,
              _ => 4.5,
            },
      intensityLabel: 'Recovery only',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Restore rhythm after a costly or compromised day without pretending fitness was lost overnight.',
      structure: switch (issue) {
        _CoachRealityIssue.time =>
          bikePreferred
              ? 'Short easy spin, smooth cadence, no chasing numbers, finish while motivation is still good.'
              : 'Short easy run by feel, no pace agenda, stop while the session still feels easy to repeat tomorrow.',
        _CoachRealityIssue.pain =>
          bikePreferred
              ? 'Very easy spin, smooth cadence, no chasing power, and stop at the first sign mechanics start compensating.'
              : 'Very easy run or run-walk by feel, soft early pace, and immediate stop if mechanics still look heavy.',
        _CoachRealityIssue.illness =>
          bikePreferred
              ? 'Very light spin only if the body feels systemically better. Keep breathing calm and stop early.'
              : 'Very easy jog or walk-jog only if the body feels better than yesterday. Stop before the effort becomes real.',
        _ =>
          bikePreferred
              ? 'Very easy spin, smooth cadence, no chasing power, stop while the legs feel better than at the start.'
              : 'Very easy run or run-walk by feel, soft early pace, and immediate stop if mechanics still look heavy.',
      },
      executionCue: issue == _CoachRealityIssue.time
          ? 'This session succeeds by making the week feel doable again, not by proving anything.'
          : 'This session succeeds by making tomorrow easier to trust, not by looking impressive.',
      fueling:
          'Eat and hydrate early so the session is supported instead of using stress as fuel.',
      fallback:
          'Swap for walking and mobility if even easy work feels too expensive today.',
    );
  }

  CoachWorkout _buildLowCostResetSlot({
    required DateTime date,
    required CoachDayPart part,
  }) {
    return CoachWorkout(
      id: 'reset_slot_${date.weekday}_${part.index}',
      title: 'Mobility and nervous-system reset',
      sport: 'Recovery',
      type: TrainingType.recovery,
      duration: const Duration(minutes: 18),
      intensityLabel: 'Low stress / Reset',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Make the extra slot reduce the cost of the week instead of adding to it.',
      structure:
          'Breathing reset, light mobility, and easy tissue work. Finish calmer than you started.',
      executionCue:
          'If this starts to feel like training, it is no longer serving its job.',
      fueling:
          'Normal meals and fluids are enough. Recovery habits matter more than training data here.',
      fallback: 'Skip the slot if rest is clearly more useful.',
    );
  }

  CoachWorkout _buildTrimmedLongWorkout({
    required CoachAthleteProfile profile,
    required CoachPhase phase,
    required CoachWorkout? original,
    required _CoachRealityIssue issue,
  }) {
    final originalDuration = original?.duration ?? const Duration(minutes: 90);
    final trimmedMinutes = math.max(
      issue == _CoachRealityIssue.time ? 55 : 50,
      (originalDuration.inMinutes *
              (issue == _CoachRealityIssue.time ? 0.8 : 0.7))
          .round(),
    );
    return CoachWorkout(
      id: 'trimmed_long_${phase.index}',
      title: original?.sport == 'Bike'
          ? 'Shortened endurance ride'
          : 'Shortened endurance run',
      sport:
          original?.sport ??
          (profile.discipline == CoachDiscipline.cycling ? 'Bike' : 'Run'),
      type: TrainingType.longRun,
      duration: Duration(minutes: trimmedMinutes),
      distanceKm: original?.distanceKm == null
          ? null
          : double.parse((original!.distanceKm! * 0.72).toStringAsFixed(1)),
      intensityLabel: 'Easy endurance',
      strain: CoachStrain.moderate,
      isKeySession: false,
      objective:
          'Keep the durability signal alive without paying the full cost of the original long session.',
      structure: issue == _CoachRealityIssue.time
          ? 'Keep the anchor, trim the tail, and finish with enough bandwidth that the rest of the week still works on a real schedule.'
          : 'Stay easy throughout, cut the tail off the session, and refuse any fast finish or extra volume.',
      executionCue:
          'The win is getting the endurance touch without needing two days to recover from it.',
      fueling:
          'Fuel it like endurance still matters, even if the session is now shorter.',
      fallback:
          'If the body still feels loaded, convert it to an easy support session instead.',
    );
  }

  String _dayRoleForPlan(CoachDayPlan day) {
    final title = day.title.toLowerCase();
    if (title.contains('race day')) return 'race';
    if (title.contains('pre-race primer')) return 'preRacePrimer';
    if (title.contains('freshness protection')) return 'preRaceProtection';
    if (title.contains('sharpening touch')) return 'preRaceSharpen';
    if (title.contains('post-race')) return 'postRaceRecovery';
    if (title.contains('primary quality')) return 'primary';
    if (title.contains('secondary stimulus')) return 'secondary';
    if (title.contains('long endurance anchor')) return 'long';
    return 'support';
  }

  _CoachRealityIssue _detectRealityIssue({
    required String reviewText,
    required WorkoutReview? review,
    required bool missedRecent,
  }) {
    if (missedRecent) return _CoachRealityIssue.missed;
    if (reviewText.contains('pain') ||
        reviewText.contains('tight') ||
        reviewText.contains('sore')) {
      return _CoachRealityIssue.pain;
    }
    if (reviewText.contains('ill') ||
        reviewText.contains('sick') ||
        reviewText.contains('fever')) {
      return _CoachRealityIssue.illness;
    }
    if (reviewText.contains('too hard') ||
        reviewText.contains('blew up') ||
        reviewText.contains('cooked') ||
        reviewText.contains('overcooked')) {
      return _CoachRealityIssue.tooHard;
    }
    if (reviewText.contains('pace') ||
        reviewText.contains('too fast') ||
        reviewText.contains('went out hard') ||
        reviewText.contains('started too hard')) {
      return _CoachRealityIssue.pacing;
    }
    if (reviewText.contains('time') ||
        reviewText.contains('busy') ||
        reviewText.contains('schedule') ||
        reviewText.contains('late') ||
        reviewText.contains('shorten')) {
      return _CoachRealityIssue.time;
    }
    final effort = review?.perceivedEffort ?? 0;
    if (effort >= 9) return _CoachRealityIssue.tooHard;
    return _CoachRealityIssue.none;
  }

  CoachWorkout _strengthWorkout(
    CoachAthleteProfile profile, {
    required _CoachAthleteLearning learning,
  }) {
    final sportLabel = profile.discipline == CoachDiscipline.cycling
        ? 'Support strength'
        : 'Runner strength';
    final strengthResponsive = learning.stimulusResponse.strength >= 0.56;
    final conservativeDose =
        learning.runningHighZoneShare >= 0.22 ||
        learning.cyclingHighZoneShare >= 0.25;
    final structure = switch (profile.goal) {
      CoachGoal.specialist400m =>
        strengthResponsive
            ? '2 rounds: split squat jump or fast split squat, hinge, calf raise, step-up, row, anti-rotation core, then 3 x 5 low pogo hops.'
            : '2 rounds: split squat, hinge, calf raise, step-up, row, anti-rotation core, then light pogo hops if the legs feel good.',
      CoachGoal.specialist800m =>
        strengthResponsive
            ? '2-3 rounds: split squat, hinge, calf raise, step-up, row, anti-rotation core, then 3 x 5 low pogo hops or snap-down jumps.'
            : '2 rounds: split squat, hinge, calf raise, step-up, row, anti-rotation core, finish with controlled elastic contacts only if fresh.',
      CoachGoal.marathon || CoachGoal.halfMarathon =>
        conservativeDose
            ? '2 rounds: split squat, hinge, calf raise, single-leg balance, row, anti-rotation core.'
            : '2-3 rounds: split squat, hinge, calf raise, single-leg balance, row, anti-rotation core.',
      CoachGoal.ultra =>
        conservativeDose
            ? '2 rounds: step-up, hinge, calf raise, lateral stability, hiking posture core, foot control.'
            : '2-3 rounds: step-up, hinge, calf raise, lateral stability, hiking posture core, foot control.',
      CoachGoal.climbingBlock || CoachGoal.granFondo =>
        strengthResponsive
            ? '3 rounds: squat or split squat, hinge, seated calf raise, row, trunk stiffness, hip control.'
            : '2 rounds: squat or split squat, hinge, seated calf raise, row, trunk stiffness, hip control.',
      CoachGoal.duathlon =>
        '2 rounds only: split squat, hinge, calf raise, row, anti-rotation core, finish still fresh enough to run.',
      _ =>
        conservativeDose
            ? '2 rounds: split squat, hinge, calf raise, row, anti-rotation core, foot/hip control.'
            : '2-3 rounds: split squat, hinge, calf raise, row, anti-rotation core, foot/hip control.',
    };
    return CoachWorkout(
      id: 'strength_support',
      title: sportLabel,
      sport: 'Strength',
      type: TrainingType.strength,
      duration: const Duration(minutes: 30),
      intensityLabel: 'Functional strength',
      strain: CoachStrain.low,
      isKeySession: false,
      objective:
          'Improve force transfer, stiffness, tissue tolerance, and posture.',
      structure: _detailedWorkoutStructure(
        warmUp: _strengthActivationDetails(
          profile: profile,
          learning: learning,
        ),
        mainSet: structure,
        coolDown:
            '5 min easy mobility for hips, calves, and trunk. Finish before the session leaves residual stiffness.',
        notes:
            'Quality beats exhaustion here. Strength only counts if it still lets the endurance work stay good.',
      ),
      executionCue: conservativeDose
          ? 'Leave 2 good reps in reserve. This strength dose should stay supportive enough that tomorrow feels normal.'
          : 'Leave 1-2 good reps in reserve. Strength should support quality, not crush it.',
      fueling: 'Normal meal timing is enough. Prioritize protein afterward.',
      fallback:
          'If sore, do 15-20 min mobility and stability instead of loading.',
    );
  }

  int _levelRepModifier(CoachLevel level) {
    switch (level) {
      case CoachLevel.beginner:
        return 0;
      case CoachLevel.developing:
        return 1;
      case CoachLevel.advanced:
        return 2;
      case CoachLevel.elite:
        return 3;
    }
  }

  int _scaledSessionMinutes(
    CoachLevel level, {
    required int base,
    required CoachPhase phase,
  }) {
    final levelOffset = switch (level) {
      CoachLevel.beginner => -6,
      CoachLevel.developing => 0,
      CoachLevel.advanced => 8,
      CoachLevel.elite => 14,
    };
    final phaseOffset = switch (phase) {
      CoachPhase.reset => -8,
      CoachPhase.base => 0,
      CoachPhase.build => 4,
      CoachPhase.peak => 6,
      CoachPhase.taper => -10,
      CoachPhase.race => -16,
      CoachPhase.transition => -12,
    };
    return math.max(20, base + levelOffset + phaseOffset);
  }

  _CoachAthleteLearning _buildAthleteLearning(
    List<TrainingSession> recentSessions,
    CoachConnectedSnapshot snapshot, {
    required List<WeeklyPlan> weeklyPlans,
  }) {
    final runningSessions = recentSessions
        .where((session) => session.activityType.isRunningLike)
        .toList();
    final cyclingSessions = recentSessions
        .where((session) => session.activityType.isCyclingLike)
        .toList();

    final runningEasyPaceSeconds = _medianPaceSeconds(
      runningSessions.where(_isEasyRunCandidate).toList(),
    );
    final runningFastPaceSeconds = _medianPaceSeconds(
      runningSessions.where(_isFastRunCandidate).toList(),
    );

    final response = _buildStimulusResponse(weeklyPlans);

    return _CoachAthleteLearning(
      runningEasyPaceSeconds: runningEasyPaceSeconds,
      runningThresholdPaceSeconds: snapshot.thresholdPaceSeconds,
      runningFastPaceSeconds: runningFastPaceSeconds,
      easyHrRange: snapshot.easyHrRange,
      thresholdHrRange: snapshot.thresholdHrRange,
      easyPaceRange: snapshot.easyPaceRange,
      thresholdPaceRange: snapshot.thresholdPaceRange,
      runningEasyPowerRange: snapshot.runningEasyPowerRange,
      runningThresholdPowerRange: snapshot.runningThresholdPowerRange,
      cyclingEndurancePowerRange: snapshot.cyclingEndurancePowerRange,
      cyclingThresholdPowerRange: snapshot.cyclingThresholdPowerRange,
      runningEasyZoneShare: _zoneShare(runningSessions, const {1, 2}),
      runningHighZoneShare: _zoneShare(runningSessions, const {4, 5}),
      cyclingEasyZoneShare: _zoneShare(cyclingSessions, const {1, 2}),
      cyclingHighZoneShare: _zoneShare(cyclingSessions, const {4, 5}),
      cyclingFtp: snapshot.cyclingFtp,
      stimulusResponse: response,
    );
  }

  _CoachStimulusResponse _buildStimulusResponse(List<WeeklyPlan> weeklyPlans) {
    final scores = <String, List<double>>{
      'threshold': [],
      'speed': [],
      'hills': [],
      'long': [],
      'strength': [],
      'bike_tempo': [],
      'bike_climb': [],
    };

    for (final plan in weeklyPlans) {
      for (final workout in plan.workouts) {
        if (!workout.isCompleted || workout.review == null) continue;
        final key = _stimulusKeyForWorkout(workout);
        if (key == null) continue;
        final response = _workoutResponseScore(workout);
        scores[key]!.add(response);
      }
    }

    double avg(String key) {
      final values = scores[key]!;
      if (values.isEmpty) return 0.5;
      final sum = values.reduce((a, b) => a + b);
      return (sum + 1.0) / (values.length + 2);
    }

    return _CoachStimulusResponse(
      threshold: avg('threshold'),
      speed: avg('speed'),
      hills: avg('hills'),
      long: avg('long'),
      strength: avg('strength'),
      bikeTempo: avg('bike_tempo'),
      bikeClimb: avg('bike_climb'),
    );
  }

  String? _stimulusKeyForWorkout(PlannedWorkout workout) {
    final title = workout.title.toLowerCase();
    if (workout.type == TrainingType.longRun) return 'long';
    if (workout.type == TrainingType.strength) return 'strength';
    if (title.contains('threshold') ||
        title.contains('tempo') ||
        title.contains('marathon') ||
        title.contains('half-marathon')) {
      return workout.title.toLowerCase().contains('bike')
          ? 'bike_tempo'
          : 'threshold';
    }
    if (title.contains('hill')) return 'hills';
    if (title.contains('climb')) return 'bike_climb';
    if (title.contains('vo2') ||
        title.contains('speed') ||
        title.contains('rhythm') ||
        title.contains('interval')) {
      return 'speed';
    }
    return null;
  }

  _RunningQualityBias _runningQualityBias({
    required CoachAthleteProfile profile,
    required bool primary,
    required _CoachAthleteLearning learning,
    required bool needsMoreControl,
  }) {
    if (needsMoreControl) return _RunningQualityBias.threshold;
    final threshold = learning.stimulusResponse.threshold;
    final speed = learning.stimulusResponse.speed;
    final hills = learning.stimulusResponse.hills;
    if (profile.goal == CoachGoal.ultra) {
      return hills >= threshold
          ? _RunningQualityBias.hills
          : _RunningQualityBias.durability;
    }
    if (profile.goal == CoachGoal.specialist400m) {
      return hills >= speed + 0.04
          ? _RunningQualityBias.hills
          : _RunningQualityBias.speed;
    }
    if (profile.goal == CoachGoal.specialist800m) {
      return speed >= threshold + 0.03
          ? _RunningQualityBias.speed
          : _RunningQualityBias.threshold;
    }
    if (profile.goal == CoachGoal.specialist1500m) {
      return speed >= threshold
          ? _RunningQualityBias.speed
          : _RunningQualityBias.threshold;
    }
    if (profile.goal == CoachGoal.specialist3000m) {
      return threshold >= speed
          ? _RunningQualityBias.threshold
          : _RunningQualityBias.speed;
    }
    if (profile.goal == CoachGoal.marathon) {
      return threshold >= speed
          ? _RunningQualityBias.marathonSpecific
          : _RunningQualityBias.threshold;
    }
    if (profile.goal == CoachGoal.halfMarathon) {
      return threshold >= 0.56
          ? _RunningQualityBias.threshold
          : _RunningQualityBias.durability;
    }
    if (profile.goal == CoachGoal.faster10k) {
      return speed > threshold + 0.05 && !primary
          ? _RunningQualityBias.speed
          : _RunningQualityBias.threshold;
    }
    if (profile.goal == CoachGoal.faster5k) {
      return speed >= 0.54
          ? _RunningQualityBias.speed
          : _RunningQualityBias.threshold;
    }
    if (profile.focusAreas.contains(CoachFocusArea.hills) &&
        hills >= threshold) {
      return _RunningQualityBias.hills;
    }
    return threshold >= speed
        ? _RunningQualityBias.threshold
        : _RunningQualityBias.speed;
  }

  _CyclingQualityBias _cyclingQualityBias({
    required CoachAthleteProfile profile,
    required bool primary,
    required _CoachAthleteLearning learning,
    required bool needsMoreControl,
  }) {
    if (needsMoreControl) return _CyclingQualityBias.tempo;
    final tempo = learning.stimulusResponse.bikeTempo;
    final climb = learning.stimulusResponse.bikeClimb;
    if (profile.goal == CoachGoal.climbingBlock) {
      return climb >= tempo || primary
          ? _CyclingQualityBias.climb
          : _CyclingQualityBias.tempo;
    }
    if (profile.goal == CoachGoal.granFondo) {
      return tempo >= climb
          ? _CyclingQualityBias.tempo
          : _CyclingQualityBias.climb;
    }
    if (profile.goal == CoachGoal.duathlon) {
      return _CyclingQualityBias.tempo;
    }
    return tempo >= climb
        ? _CyclingQualityBias.tempo
        : _CyclingQualityBias.climb;
  }

  _RunningLongBias _runningLongBias({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
  }) {
    final longResponse = learning.stimulusResponse.long;
    final hills = learning.stimulusResponse.hills;
    final threshold = learning.stimulusResponse.threshold;
    if (profile.goal == CoachGoal.ultra && hills >= longResponse) {
      return _RunningLongBias.hills;
    }
    if (_isTrackGoal(profile.goal)) {
      return threshold >= 0.56
          ? _RunningLongBias.progression
          : _RunningLongBias.steady;
    }
    if ((profile.goal == CoachGoal.marathon ||
            profile.goal == CoachGoal.halfMarathon) &&
        threshold >= 0.57 &&
        learning.runningEasyZoneShare >= 0.55) {
      return _RunningLongBias.progression;
    }
    return longResponse >= 0.5
        ? _RunningLongBias.steady
        : _RunningLongBias.progression;
  }

  _CyclingLongBias _cyclingLongBias({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
  }) {
    final climb = learning.stimulusResponse.bikeClimb;
    final tempo = learning.stimulusResponse.bikeTempo;
    if (profile.goal == CoachGoal.climbingBlock && climb >= tempo) {
      return _CyclingLongBias.climb;
    }
    if (profile.goal == CoachGoal.granFondo && tempo >= climb) {
      return _CyclingLongBias.tempo;
    }
    return learning.cyclingEasyZoneShare >= 0.58
        ? _CyclingLongBias.steady
        : (tempo >= climb ? _CyclingLongBias.tempo : _CyclingLongBias.climb);
  }

  String _runningSupportBias({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
    required String? previousDayRole,
  }) {
    if (profile.goal == CoachGoal.ultra ||
        learning.stimulusResponse.hills >= 0.58) {
      return 'soft';
    }
    if (profile.goal == CoachGoal.specialist400m) {
      return 'drills';
    }
    if (profile.goal == CoachGoal.specialist800m) {
      return learning.stimulusResponse.speed >= 0.56 ? 'strides' : 'steady';
    }
    if (profile.goal == CoachGoal.specialist1500m) {
      return 'strides';
    }
    if (profile.goal == CoachGoal.specialist3000m) {
      return 'steady';
    }
    if (profile.goal == CoachGoal.faster5k ||
        learning.stimulusResponse.speed >= 0.58) {
      return 'strides';
    }
    if (previousDayRole == 'secondary' &&
        learning.runningEasyZoneShare < 0.55) {
      return 'drills';
    }
    return 'steady';
  }

  String _cyclingSupportBias({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
    required String? previousDayRole,
  }) {
    if (profile.goal == CoachGoal.granFondo ||
        learning.stimulusResponse.bikeTempo >= 0.58) {
      return 'tempoTouch';
    }
    if (previousDayRole == 'secondary' ||
        learning.cyclingEasyZoneShare < 0.55) {
      return 'cadence';
    }
    return 'endurance';
  }

  double _doubleDayBias({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
    required String dayRole,
    required int totalWeeklySlots,
  }) {
    var score = 0.5;
    if (totalWeeklySlots >= 8) score += 0.08;
    if (profile.discipline == CoachDiscipline.hybrid) score += 0.06;
    if (dayRole == 'primary' || dayRole == 'support') score += 0.04;
    if (learning.stimulusResponse.long >= 0.56) score += 0.04;
    if (learning.runningEasyZoneShare < 0.52) score -= 0.08;
    if (learning.cyclingEasyZoneShare < 0.52) score -= 0.08;
    if (learning.runningHighZoneShare >= 0.22) score -= 0.06;
    if (learning.cyclingHighZoneShare >= 0.25) score -= 0.06;
    return score.clamp(0.2, 0.85);
  }

  String _runningWarmUpDetails({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
    required bool keySession,
    bool raceWeek = false,
    bool hillSession = false,
    bool progressionSession = false,
  }) {
    final includePlyo =
        keySession &&
        !profile.injurySensitive &&
        profile.goal != CoachGoal.returnToSport;
    final conservative =
        learning.runningEasyZoneShare < 0.54 ||
        learning.runningHighZoneShare >= 0.22 ||
        raceWeek;
    final pulse = keySession
        ? (raceWeek ? '10-15 min easy jog' : '12-20 min easy jog')
        : '8-12 min easy jog or brisk shuffle';
    final mobility = hillSession
        ? 'ankle circles, leg swings, walking lunges, calf raises, and hip-openers'
        : 'leg swings, ankle circles, walking lunges, and glute activation';
    final drills = hillSession
        ? 'A-skips, marching, high-knee skips, and 1-2 short hill buildups'
        : 'A-skips, B-skips, butt kicks, and 2-4 strides building toward session rhythm';
    final plyo = includePlyo
        ? conservative
              ? 'Use low-amplitude plyo only: 2 x 10 pogo hops and 2 x 3 snap-down jumps, sticking every landing quietly.'
              : 'Add low-amplitude plyo: 2 x 10 pogo hops, 2 x 4 line hops, and 2 x 3 squat jumps or bounds with quiet landings.'
        : 'Skip formal plyo if the body feels stale; use a few light ankle pops instead.';
    final primer = progressionSession
        ? 'Let the first stride-outs stay calm so the progression later in the workout is still available.'
        : 'Progress from general to specific and from slow to fast before the main set starts.';
    return '$pulse, then dynamic mobility: $mobility. Drills: $drills. $plyo $primer';
  }

  String _cyclingWarmUpDetails({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
    required bool keySession,
    bool raceWeek = false,
    bool climbingSession = false,
  }) {
    final conservative =
        learning.cyclingEasyZoneShare < 0.54 ||
        learning.cyclingHighZoneShare >= 0.25 ||
        raceWeek;
    final pulse = keySession
        ? (raceWeek ? '10-15 min easy spin' : '15-20 min easy spin')
        : '8-12 min easy spin';
    final activation =
        'Off-bike or at-home activation before the ride: 8 calf raises, 6-8 glute bridges, 20 sec split-squat hold each side, and 6 dead bugs each side';
    final onBike = climbingSession
        ? '3 cadence builds plus 2 short seated climb ramps'
        : '3 cadence builds and 1-2 short race-cadence ramps';
    final plyo = (!profile.injurySensitive && keySession && !raceWeek)
        ? 'If the body likes it, add 2 x 5 low pogo hops before clipping in, with quiet landings.'
        : 'Keep the prep dynamic and low cost; no heavy jumps needed.';
    final primer = conservative
        ? 'Keep the opener shorter than your ego wants so the main work still lands well.'
        : 'Build the nervous system up without arriving at the main set half-worked.';
    return '$pulse. $activation. On-bike prep: $onBike. $plyo $primer';
  }

  String _strengthActivationDetails({
    required CoachAthleteProfile profile,
    required _CoachAthleteLearning learning,
  }) {
    final conservative =
        learning.runningHighZoneShare >= 0.22 ||
        learning.cyclingHighZoneShare >= 0.25;
    final movementPrep =
        '5-8 min dynamic prep: ankle rocks, adductor rocks, thoracic rotations, and bodyweight hinges';
    final activation = profile.discipline == CoachDiscipline.cycling
        ? 'Activation: glute bridge x8, calf raise x10, split-squat iso 20 sec each side, band row x10'
        : 'Activation: glute bridge x8, calf raise x10, split-squat iso 20 sec each side, dead bug x6 each side';
    final plyo = (!profile.injurySensitive && !conservative)
        ? 'Power prep: 2 x 3 pogo hops or snap-down jumps before the first loaded set.'
        : 'Skip jump prep and keep the first set controlled if the week already feels costly.';
    return '$movementPrep. $activation. $plyo';
  }

  double _workoutResponseScore(PlannedWorkout workout) {
    final review = workout.review;
    if (review == null) return 0.5;
    var score = 0.5;
    final effort = review.perceivedEffort;
    if (effort != null) {
      if (effort <= 7) {
        score += 0.18;
      } else if (effort >= 9) {
        score -= 0.18;
      }
    }
    final positiveText =
        '${review.whatWentWell ?? ''} ${review.lessonsLearned ?? ''}'
            .toLowerCase();
    final negativeText = (review.whatDidntWork ?? '').toLowerCase();
    if (positiveText.contains('strong') ||
        positiveText.contains('smooth') ||
        positiveText.contains('good') ||
        positiveText.contains('controlled')) {
      score += 0.12;
    }
    if (negativeText.contains('too hard') ||
        negativeText.contains('blew up') ||
        negativeText.contains('heavy') ||
        negativeText.contains('skip') ||
        negativeText.contains('pain')) {
      score -= 0.18;
    }
    return score.clamp(0.1, 0.9);
  }

  bool _isEasyRunCandidate(TrainingSession session) {
    return session.averagePaceSecondsPerKm != null &&
        session.duration.inMinutes >= 25 &&
        session.paceZone <= 2;
  }

  bool _isFastRunCandidate(TrainingSession session) {
    return session.averagePaceSecondsPerKm != null &&
        session.duration.inMinutes >= 12 &&
        session.paceZone >= 4;
  }

  double? _medianPaceSeconds(List<TrainingSession> sessions) {
    final paces =
        sessions
            .map((session) => session.averagePaceSecondsPerKm)
            .whereType<double>()
            .where((pace) => pace > 0)
            .toList()
          ..sort();
    if (paces.isEmpty) return null;
    return paces[paces.length ~/ 2];
  }

  double _zoneShare(List<TrainingSession> sessions, Set<int> zones) {
    var inZoneSeconds = 0.0;
    var totalSeconds = 0.0;
    for (final session in sessions) {
      if (session.zoneBreakdown != null &&
          session.zoneBreakdown!.totalTime.inSeconds > 0) {
        totalSeconds += session.zoneBreakdown!.totalTime.inSeconds;
        for (final block in session.zoneBreakdown!.blocks) {
          if (zones.contains(block.zone)) {
            inZoneSeconds += block.duration.inSeconds;
          }
        }
      } else {
        totalSeconds += session.duration.inSeconds;
        if (zones.contains(session.paceZone)) {
          inZoneSeconds += session.duration.inSeconds;
        }
      }
    }
    if (totalSeconds <= 0) return 0;
    return inZoneSeconds / totalSeconds;
  }

  String _appendRunningLearningCue(String structure, String? paceWindow) {
    if (paceWindow == null) return structure;
    return '$structure Target roughly $paceWindow when the session calls for pace.';
  }

  String _appendCyclingLearningCue(String structure, String? powerWindow) {
    if (powerWindow == null) return structure;
    return '$structure Target roughly $powerWindow when the session calls for power.';
  }

  String _detailedWorkoutStructure({
    required String warmUp,
    required String mainSet,
    required String coolDown,
    String? notes,
  }) {
    final parts = <String>[
      'Warm-up: $warmUp',
      'Main set: $mainSet',
      'Cool-down: $coolDown',
    ];
    if (notes != null && notes.trim().isNotEmpty) {
      parts.add('Coach notes: $notes');
    }
    return parts.join(' ');
  }

  String? _hrRangeLabelForZone(List<HRZone> zones, int zoneNumber) {
    final zone = zones.where((item) => item.zone == zoneNumber).firstOrNull;
    if (zone == null) return null;
    return '${zone.minBpm}-${zone.maxBpm} bpm';
  }

  String? _powerRangeLabelForZone(List<PowerZone> zones, int zoneNumber) {
    final zone = zones.where((item) => item.zone == zoneNumber).firstOrNull;
    if (zone == null) return null;
    return '${zone.minWatts}-${zone.maxWatts} W';
  }

  String? _preferredPaceRangeForZone(
    List<PaceZone> zones,
    int zoneNumber, {
    bool favorFastSide = false,
  }) {
    final zone = zones.where((item) => item.zone == zoneNumber).firstOrNull;
    if (zone == null) return null;
    final slower = zone.minPace;
    final faster = zone.maxPace;
    final span = (slower - faster).abs();
    if (span <= 0) {
      return '${_formatPace(slower)}-${_formatPace(faster)}';
    }
    final displaySlower = favorFastSide ? slower - (span * 0.45) : slower;
    final displayFaster = favorFastSide ? faster + (span * 0.08) : faster;
    return '${_formatPace(displaySlower)}-${_formatPace(displayFaster)}';
  }

  String? _combineRunTarget({
    required _CoachAthleteLearning learning,
    bool threshold = false,
    bool fast = false,
  }) {
    final pace = threshold
        ? (learning.thresholdPaceRange ??
              _paceWindowLabel(
                learning.runningThresholdPaceSeconds,
                spreadSeconds: 8,
              ))
        : fast
        ? (_paceWindowLabel(
            learning.runningFastPaceSeconds ??
                learning.runningThresholdPaceSeconds,
            spreadSeconds: 12,
          ))
        : (learning.easyPaceRange ??
              _paceWindowLabel(
                learning.runningEasyPaceSeconds,
                spreadSeconds: 20,
              ));
    final hr = threshold ? learning.thresholdHrRange : learning.easyHrRange;
    return _joinTargetParts([pace, if (hr != null) 'HR $hr']);
  }

  String? _combineBikeTarget({
    required _CoachAthleteLearning learning,
    bool threshold = false,
  }) {
    final power = threshold
        ? (learning.cyclingThresholdPowerRange ??
              _powerRangeLabel(learning.cyclingFtp, 0.88, 0.96))
        : (learning.cyclingEndurancePowerRange ??
              _powerRangeLabel(learning.cyclingFtp, 0.62, 0.75));
    final hr = threshold ? learning.thresholdHrRange : learning.easyHrRange;
    return _joinTargetParts([power, if (hr != null) 'HR $hr']);
  }

  String? _joinTargetParts(List<String?> parts) {
    final values = parts
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toList();
    if (values.isEmpty) return null;
    return values.join(' · ');
  }

  String? _paceWindowLabel(
    double? centerSeconds, {
    required int spreadSeconds,
  }) {
    if (centerSeconds == null || centerSeconds <= 0) return null;
    final low = centerSeconds - spreadSeconds;
    final high = centerSeconds + spreadSeconds;
    return '${_formatPace(low)}-${_formatPace(high)}';
  }

  String? _powerRangeLabel(int? ftp, double lowFraction, double highFraction) {
    if (ftp == null || ftp <= 0) return null;
    final low = (ftp * lowFraction).round();
    final high = (ftp * highFraction).round();
    return '$low-$high W';
  }

  List<String> _qualityCheckpoints(CoachWorkout workout) {
    return [
      'Warm up until the body feels ready, not until the watch says so.',
      'Execution quality matters more than squeezing extra intensity.',
      'If form falls apart, stop the set before the plan starts lying.',
    ];
  }

  List<String> _adaptationTargets(
    CoachAthleteProfile profile,
    CoachPhase phase,
  ) {
    final targets = <String>[
      'Protect low-intensity volume so key sessions actually land.',
      'Progress only one major stressor at a time: duration, density, or pace.',
    ];
    if (profile.goal == CoachGoal.specialist400m) {
      targets.add(
        'Build race sharpness from elastic mechanics, speed reserve, and fresh nervous-system work rather than from extra fatigue.',
      );
    }
    if (profile.goal == CoachGoal.specialist800m) {
      targets.add(
        'Blend controlled aerobic support with race-rhythm work so lap-two posture holds when the race starts biting.',
      );
    }
    if (profile.goal == CoachGoal.specialist1500m) {
      targets.add(
        'Blend aerobic power with race-rhythm support so the decisive move lands on good mechanics.',
      );
    }
    if (profile.goal == CoachGoal.specialist3000m) {
      targets.add(
        'Raise rhythm durability and calm aerobic pressure so late-race pace still looks controlled.',
      );
    }
    if (phase == CoachPhase.base) {
      targets.add('Raise durable aerobic volume before chasing sharper speed.');
    }
    if (profile.discipline == CoachDiscipline.hybrid) {
      targets.add(
        'Use the bike to add aerobic load while preserving running legs.',
      );
    }
    if (profile.focusAreas.contains(CoachFocusArea.strength)) {
      targets.add(
        'Keep strength consistent year-round to support posture and force production.',
      );
    }
    return targets;
  }

  String _themeFor(
    CoachAthleteProfile profile,
    CoachPhase phase,
    bool isDeload,
  ) {
    if (isDeload) {
      return 'Absorb the block, consolidate gains, sharpen execution.';
    }
    if (profile.goal == CoachGoal.specialist400m) {
      return switch (phase) {
        CoachPhase.reset =>
          'Rebuild mechanics, elastic rhythm, and confidence before sharp work.',
        CoachPhase.base =>
          'Layer speed support, basic aerobic support, and crisp mechanics without dead legs.',
        CoachPhase.build =>
          'Sharpen race speed, stiffness, and controlled lactate tolerance.',
        CoachPhase.peak =>
          'Arrive sharp, elastic, and brave enough to hold posture under pressure.',
        CoachPhase.taper =>
          'Protect snap, rhythm, and emotional calm while dead fatigue falls away.',
        CoachPhase.race =>
          'Stay hot, composed, and ready to race the whole lap instead of the first straight.',
        CoachPhase.transition =>
          'Back off, restore tissues, and keep just enough rhythm to start clean again.',
      };
    }
    if (profile.goal == CoachGoal.specialist800m) {
      return switch (phase) {
        CoachPhase.reset =>
          'Rebuild rhythm, economy, and tissue tolerance before sharper middle-distance work.',
        CoachPhase.base =>
          'Layer aerobic support and relaxed speed so race rhythm has somewhere to sit.',
        CoachPhase.build =>
          'Raise 800 m specificity without making every week feel like a race.',
        CoachPhase.peak =>
          'Sharpen race rhythm, pace judgment, and late-race posture.',
        CoachPhase.taper =>
          'Preserve sharpness and confidence while letting residual fatigue drain.',
        CoachPhase.race =>
          'Stay calm, get to position early, and race the second lap with intent.',
        CoachPhase.transition =>
          'Let the body and nervous system come down before the next cycle.',
      };
    }
    if (profile.goal == CoachGoal.specialist1500m) {
      return switch (phase) {
        CoachPhase.reset =>
          'Rebuild rhythm and tissue tolerance before sharper middle-distance work.',
        CoachPhase.base => 'Layer aerobic support, economy, and relaxed speed.',
        CoachPhase.build =>
          'Raise 1500 m specificity without losing aerobic control.',
        CoachPhase.peak =>
          'Sharpen race rhythm, pace judgment, and finishing gears.',
        CoachPhase.taper =>
          'Keep pop and confidence while dead fatigue drains away.',
        CoachPhase.race =>
          'Arrive calm, sharp, and ready to race the final move from a good position.',
        CoachPhase.transition =>
          'Absorb the block and restore the nervous system before rebuilding.',
      };
    }
    if (profile.goal == CoachGoal.specialist3000m) {
      return switch (phase) {
        CoachPhase.reset =>
          'Rebuild routine, economy, and calm aerobic support before sharper 3k work.',
        CoachPhase.base =>
          'Layer aerobic power, rhythm, and repeatable mechanics.',
        CoachPhase.build =>
          'Push 3k-specific aerobic pressure while protecting easy-day quality.',
        CoachPhase.peak =>
          'Sharpen race rhythm and late-race control more than raw volume.',
        CoachPhase.taper =>
          'Protect freshness and rhythm so race pace feels available, not forced.',
        CoachPhase.race =>
          'Arrive settled enough to make the early laps boring and the late laps brave.',
        CoachPhase.transition =>
          'Step back, restore deeply, and carry lessons into the next cycle.',
      };
    }
    switch (phase) {
      case CoachPhase.reset:
        return 'Rebuild routine, tissue tolerance, and confidence without pressure.';
      case CoachPhase.base:
        return 'Layer repeatable aerobic work and clean mechanics.';
      case CoachPhase.build:
        return 'Push race-relevant strength while keeping easy days easy.';
      case CoachPhase.peak:
        return 'Convert fitness into specific performance and control under fatigue.';
      case CoachPhase.taper:
        return 'Protect freshness, keep rhythm, and remove dead fatigue.';
      case CoachPhase.race:
        return 'Arrive calm, primed, and fully ready to execute.';
      case CoachPhase.transition:
        return 'Step back, recover deeply, and plan the next cycle.';
    }
  }

  String _buildSubheadline(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
    CoachPhase phase,
    CoachWeek week,
  ) {
    final activeEvent = _activeTargetEvent(profile, week.startDate);
    final eventText = activeEvent == null
        ? profile.goal.displayName
        : '${activeEvent.name} on ${activeEvent.date.day}.${activeEvent.date.month}.';
    return '${phase.displayName} phase tuned for $eventText '
        'This week targets ${week.runningKmTarget.toStringAsFixed(0)} km run, '
        '${week.cyclingHoursTarget.toStringAsFixed(1)} h bike, and '
        '${week.strengthSessionsTarget} strength sessions. '
        'Readiness ${snapshot.readinessScore}/100, fatigue ${snapshot.fatigueScore}/100.';
  }

  String _phaseSummary(CoachPhase phase, CoachAthleteProfile profile) {
    switch (phase) {
      case CoachPhase.reset:
        return 'The plan is biasing consistency, tissue tolerance, and confidence before aggressive progression.';
      case CoachPhase.base:
        return 'Base mode prioritizes aerobic density, controlled mechanics, and sustainable progression.';
      case CoachPhase.build:
        return 'Build mode raises race-specific stress while keeping recovery guardrails visible every day.';
      case CoachPhase.peak:
        return 'Peak mode is about quality over novelty: sharper sessions, preserved freshness, precise execution.';
      case CoachPhase.taper:
        return 'Taper mode drops fatigue faster than fitness so race-day form can actually show up.';
      case CoachPhase.race:
        return 'Race mode protects calm, sharpness, and trust in the work already done.';
      case CoachPhase.transition:
        return 'Transition mode helps you exit the block healthy and ready for the next one.';
    }
  }

  List<CoachInsight> _buildInsights(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
    CoachWeek week,
  ) {
    return [
      CoachInsight(
        label: 'Phase',
        value: week.phase.displayName,
        detail: week.theme,
      ),
      CoachInsight(
        label: 'Intensity split',
        value:
            '${week.intensityDistribution.low}/${week.intensityDistribution.moderate}/${week.intensityDistribution.high}',
        detail: 'Low / moderate / high distribution for this block.',
      ),
      CoachInsight(
        label: 'Readiness',
        value: '${snapshot.readinessScore}/100',
        detail:
            'Computed from recent frequency, acute load, and current fatigue signal.',
      ),
      CoachInsight(
        label: 'Load state',
        value: '${snapshot.acuteLoad} / ${snapshot.chronicLoad}',
        detail:
            'Acute versus chronic load estimate used to control progression.',
      ),
      CoachInsight(
        label: 'Run threshold',
        value: snapshot.thresholdPaceSeconds != null
            ? _formatPace(snapshot.thresholdPaceSeconds!)
            : '--',
        detail: snapshot.thresholdPaceSeconds != null
            ? 'Detected from recent running + zone context.'
            : 'No strong threshold estimate yet.',
      ),
      CoachInsight(
        label: 'Bike FTP',
        value: snapshot.cyclingFtp != null ? '${snapshot.cyclingFtp} W' : '--',
        detail: snapshot.cyclingFtp != null
            ? 'Estimated from ride power history.'
            : 'Add rides with power to calibrate this.',
      ),
    ];
  }

  List<String> _buildGuardrails(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
    CoachWeek week,
  ) {
    final guardrails = <String>[
      'Never stack two failure-level quality days back to back.',
      'If sleep, soreness, or life stress spikes, downgrade intensity before you cut all movement.',
      'Keep low-intensity sessions truly low so the big sessions stay effective.',
      'Only progress weekly load when the prior week felt absorbable, not survivable.',
    ];
    if (profile.injurySensitive) {
      guardrails.add(
        'Injury-sensitive mode: cap aggressive progression and favor bike/elliptical substitutions early.',
      );
    }
    if (snapshot.fatigueScore >= 70) {
      guardrails.add(
        'Current fatigue is elevated. The engine is already reducing load; do not add bonus sessions this week.',
      );
    }
    if (profile.discipline == CoachDiscipline.hybrid) {
      guardrails.add(
        'Use the bike to grow aerobic capacity while protecting run-specific impact load.',
      );
    }
    if (week.phase == CoachPhase.taper || week.phase == CoachPhase.race) {
      guardrails.add(
        'Do not chase missed fitness in taper week. Freshness is the last adaptation now.',
      );
    }
    return guardrails;
  }

  List<CoachKnowledgeNote> _buildKnowledgeNotes(
    CoachAthleteProfile profile,
    CoachConnectedSnapshot snapshot,
  ) {
    return [
      CoachKnowledgeNote(
        title: 'What the coach is connected to',
        body:
            '${snapshot.summary} It is using ${snapshot.primarySource.toLowerCase()} plus your zone settings to estimate training stress, readiness, threshold, and safe progression.',
      ),
      CoachKnowledgeNote(
        title: 'Recovery and fueling signal',
        body:
            'Today the coach sees protein at ${snapshot.proteinTargetHitPercent.toStringAsFixed(0)}%, carbs at ${snapshot.carbTargetHitPercent.toStringAsFixed(0)}%, and hydration at ${snapshot.hydrationTargetHitPercent.toStringAsFixed(0)}% of target. Low fueling does not just hurt recovery, it changes how much quality your week can actually absorb.',
      ),
      if (snapshot.predictedRace != null &&
          snapshot.predictedRaceTime != null &&
          snapshot.goalPace != null)
        CoachKnowledgeNote(
          title: 'Current race projection',
          body:
              'Based on your records and current training signal, the coach estimates ${snapshot.predictedRace} in ${snapshot.predictedRaceTime} at roughly ${snapshot.goalPace}. Treat this as a living benchmark, not a promise; better freshness and cleaner execution can move it quickly.',
        ),
      const CoachKnowledgeNote(
        title: 'Why this plan is heavy on easy work',
        body:
            'The easiest mistake in endurance training is turning moderate days into hidden hard days. The plan protects low intensity because that is what lets threshold, hills, and race-specific work actually create adaptation instead of static fatigue.',
      ),
      CoachKnowledgeNote(
        title: profile.discipline == CoachDiscipline.hybrid
            ? 'How run + bike complement each other'
            : 'How cross-training is being used',
        body: profile.discipline == CoachDiscipline.hybrid
            ? 'The bike expands aerobic load with less impact, while running keeps neuromuscular specificity. Used well, the bike supports durable run fitness instead of competing with it.'
            : 'Cross-training is included to expand capacity, protect tissue load, and let you maintain consistency when impact cost would otherwise be too high.',
      ),
      const CoachKnowledgeNote(
        title: 'When to override the plan',
        body:
            'Override only when recovery markers are clearly off: poor sleep, unusual soreness, heavy mood drop, or rapidly rising effort on easy sessions. Swap, shorten, or move quality instead of forcing the session and losing the rest of the week.',
      ),
    ];
  }

  String _formatPace(double seconds) {
    final formatted = RunCyraFormatters.formatPaceSeconds(
      seconds,
      fallback: '0:00',
      respectUnitPreference: false,
    );
    return '$formatted/km';
  }

  _CoachRacePrediction? _buildRacePrediction({
    required List<TrainingSession> recentSessions,
    required List<DisciplineRecord> disciplineRecords,
    required double? thresholdPaceSeconds,
  }) {
    final recordCandidates = <_PerformanceMark>[];
    for (final record in disciplineRecords) {
      final distanceKm = _disciplineDistanceKm(record.discipline);
      final current = record.current;
      if (distanceKm == null || current == null) continue;
      final seconds = _parsePerformanceToSeconds(current.performance);
      if (seconds == null || seconds <= 0) continue;
      recordCandidates.add(
        _PerformanceMark(
          distanceKm: distanceKm,
          seconds: seconds,
          source: 'PR ${record.discipline}',
        ),
      );
    }

    for (final session in recentSessions) {
      if (!session.activityType.isRunningLike) continue;
      if (session.distance < 3 || session.duration.inMinutes < 12) continue;
      recordCandidates.add(
        _PerformanceMark(
          distanceKm: session.distance,
          seconds: session.duration.inSeconds.toDouble(),
          source: 'Recent run',
        ),
      );
    }

    if (recordCandidates.isEmpty && thresholdPaceSeconds == null) {
      return null;
    }

    final targetDistanceKm = _predictionTargetDistance(recordCandidates);
    final predictedSeconds = recordCandidates.isNotEmpty
        ? _riegelPredict(recordCandidates.first, targetDistanceKm)
        : (thresholdPaceSeconds! * targetDistanceKm * 1.06);
    final pace = predictedSeconds / targetDistanceKm;
    return _CoachRacePrediction(
      race: _labelForDistance(targetDistanceKm),
      predictedTime: _formatRaceTime(predictedSeconds),
      goalPace: _formatPace(pace),
    );
  }

  double _riegelPredict(_PerformanceMark mark, double targetDistanceKm) {
    return mark.seconds * math.pow(targetDistanceKm / mark.distanceKm, 1.06);
  }

  double _predictionTargetDistance(List<_PerformanceMark> marks) {
    final has400mLike = marks.any((mark) => mark.distanceKm <= 0.45);
    final has800mLike = marks.any(
      (mark) => mark.distanceKm > 0.45 && mark.distanceKm <= 0.9,
    );
    final has1500mLike = marks.any(
      (mark) => mark.distanceKm > 0.9 && mark.distanceKm <= 1.8,
    );
    final has3000mLike = marks.any(
      (mark) => mark.distanceKm > 1.8 && mark.distanceKm <= 3.5,
    );
    if (has400mLike) return 0.4;
    if (has800mLike) return 0.8;
    if (has1500mLike) return 1.5;
    if (has3000mLike) return 3.0;
    final hasHalfLike = marks.any((mark) => mark.distanceKm >= 15);
    final has10kLike = marks.any((mark) => mark.distanceKm >= 8);
    if (hasHalfLike) return 21.0975;
    if (has10kLike) return 10.0;
    return 5.0;
  }

  String _labelForDistance(double distanceKm) {
    if (distanceKm <= 0.45) return '400 m';
    if (distanceKm <= 0.9) return '800 m';
    if (distanceKm <= 1.8) return '1500 m';
    if (distanceKm <= 3.5) return '3000 m';
    if (distanceKm >= 21) return 'Half marathon';
    if (distanceKm >= 10) return '10K';
    return '5K';
  }

  double? _disciplineDistanceKm(String discipline) {
    final normalized = discipline.toLowerCase().replaceAll(' ', '');
    if (normalized == '400m') return 0.4;
    if (normalized == '800m') return 0.8;
    if (normalized == '5k' || normalized == '5000m') return 5.0;
    if (normalized == '10k' || normalized == '10000m') return 10.0;
    if (normalized == 'halfmarathon' || normalized == '21.1k') return 21.0975;
    if (normalized == 'marathon' || normalized == '42.2k') return 42.195;
    if (normalized == '1500m') return 1.5;
    if (normalized == '3000m') return 3.0;
    return null;
  }

  double? _parsePerformanceToSeconds(String performance) {
    final parts = performance.split(':');
    try {
      if (parts.length == 3) {
        return (double.parse(parts[0]) * 3600) +
            (double.parse(parts[1]) * 60) +
            double.parse(parts[2]);
      }
      if (parts.length == 2) {
        return (double.parse(parts[0]) * 60) + double.parse(parts[1]);
      }
      return double.tryParse(performance);
    } catch (_) {
      return null;
    }
  }

  String _formatRaceTime(double totalSeconds) {
    final rounded = totalSeconds.round();
    final hours = rounded ~/ 3600;
    final minutes = (rounded % 3600) ~/ 60;
    final seconds = rounded % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  int _hrZoneForIntensity(String intensityLabel) {
    final normalized = intensityLabel.toLowerCase();
    if (normalized.contains('z5')) return 5;
    if (normalized.contains('z4')) return 4;
    if (normalized.contains('z3')) return 3;
    if (normalized.contains('z2')) return 2;
    return 1;
  }

  int _paceZoneForIntensity(String intensityLabel) {
    final normalized = intensityLabel.toLowerCase();
    if (normalized.contains('vo2') || normalized.contains('z5')) return 5;
    if (normalized.contains('threshold') || normalized.contains('z4')) return 4;
    if (normalized.contains('tempo') || normalized.contains('z3')) return 3;
    if (normalized.contains('z2')) return 2;
    return 1;
  }
}

class _NutritionCoachSnapshot {
  final int nutritionScore;
  final int hydrationScore;
  final double proteinTargetHitPercent;
  final double carbTargetHitPercent;
  final double hydrationTargetHitPercent;

  const _NutritionCoachSnapshot({
    required this.nutritionScore,
    required this.hydrationScore,
    required this.proteinTargetHitPercent,
    required this.carbTargetHitPercent,
    required this.hydrationTargetHitPercent,
  });
}

class _PerformanceMark {
  final double distanceKm;
  final double seconds;
  final String source;

  const _PerformanceMark({
    required this.distanceKm,
    required this.seconds,
    required this.source,
  });
}

class _CoachRacePrediction {
  final String race;
  final String predictedTime;
  final String goalPace;

  const _CoachRacePrediction({
    required this.race,
    required this.predictedTime,
    required this.goalPace,
  });
}

class _CoachAthleteLearning {
  final double? runningEasyPaceSeconds;
  final double? runningThresholdPaceSeconds;
  final double? runningFastPaceSeconds;
  final String? easyHrRange;
  final String? thresholdHrRange;
  final String? easyPaceRange;
  final String? thresholdPaceRange;
  final String? runningEasyPowerRange;
  final String? runningThresholdPowerRange;
  final String? cyclingEndurancePowerRange;
  final String? cyclingThresholdPowerRange;
  final double runningEasyZoneShare;
  final double runningHighZoneShare;
  final double cyclingEasyZoneShare;
  final double cyclingHighZoneShare;
  final int? cyclingFtp;
  final _CoachStimulusResponse stimulusResponse;

  const _CoachAthleteLearning({
    required this.runningEasyPaceSeconds,
    required this.runningThresholdPaceSeconds,
    required this.runningFastPaceSeconds,
    required this.easyHrRange,
    required this.thresholdHrRange,
    required this.easyPaceRange,
    required this.thresholdPaceRange,
    required this.runningEasyPowerRange,
    required this.runningThresholdPowerRange,
    required this.cyclingEndurancePowerRange,
    required this.cyclingThresholdPowerRange,
    required this.runningEasyZoneShare,
    required this.runningHighZoneShare,
    required this.cyclingEasyZoneShare,
    required this.cyclingHighZoneShare,
    required this.cyclingFtp,
    required this.stimulusResponse,
  });
}

class _CoachWeekReality {
  final DateTime? anchorDate;
  final double completionRateSoFar;
  final bool missedRecent;
  final bool recentSessionHard;
  final bool recentSessionVeryHard;
  final bool recentSessionSmooth;
  final _CoachRealityIssue reviewIssue;

  const _CoachWeekReality({
    this.anchorDate,
    this.completionRateSoFar = 1,
    this.missedRecent = false,
    this.recentSessionHard = false,
    this.recentSessionVeryHard = false,
    this.recentSessionSmooth = false,
    this.reviewIssue = _CoachRealityIssue.none,
  });
}

enum _CoachRealityIssue { none, missed, pain, illness, time, pacing, tooHard }

enum _RunningQualityBias {
  threshold,
  speed,
  hills,
  durability,
  marathonSpecific,
}

enum _CyclingQualityBias { tempo, climb }

enum _RunningLongBias { steady, progression, hills }

enum _CyclingLongBias { steady, tempo, climb }

class _CoachStimulusResponse {
  final double threshold;
  final double speed;
  final double hills;
  final double long;
  final double strength;
  final double bikeTempo;
  final double bikeClimb;

  const _CoachStimulusResponse({
    required this.threshold,
    required this.speed,
    required this.hills,
    required this.long,
    required this.strength,
    required this.bikeTempo,
    required this.bikeClimb,
  });
}
