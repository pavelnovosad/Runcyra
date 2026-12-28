import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/social/feed_models.dart';
import '../../models/training/exercise_models.dart';
import '../../models/training_session.dart';
import '../app_refresh_service.dart';
import '../social/feed_service.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';
import 'exercise_catalog.dart';
import 'training_service.dart';

const int _gymIsolateThresholdChars = 4096;

List<ScannedGymWorkout> _decodeGymHistoryIsolate(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .whereType<Map>()
      .map((m) => ScannedGymWorkout.fromJson(Map<String, dynamic>.from(m)))
      .toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
}

String _encodeGymHistoryIsolate(List<ScannedGymWorkout> workouts) =>
    jsonEncode(workouts.map((w) => w.toJson()).toList(growable: false));

List<GymRoutineTemplate> _decodeGymRoutinesIsolate(String raw) {
  final decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .whereType<Map>()
      .map((m) => GymRoutineTemplate.fromJson(Map<String, dynamic>.from(m)))
      .toList();
}

String _encodeGymRoutinesIsolate(List<GymRoutineTemplate> routines) =>
    jsonEncode(routines.map((r) => r.toJson()).toList(growable: false));

/// Pre-indexed previous sets and best e1RM per lowercased exercise name / Czech name.
@immutable
class GymExerciseHistoryIndex {
  final Map<String, List<WorkoutSet>> previousSetsByKey;
  final Map<String, double> best1RMByKey;

  const GymExerciseHistoryIndex({
    required this.previousSetsByKey,
    required this.best1RMByKey,
  });
}

/// Barbell plate breakdown result for one side of the barbell.
@immutable
class BarbellPlateBreakdown {
  final double targetWeightKg;
  final double barWeightKg;
  final double achievedWeightKg;
  final Map<double, int> platesPerSide;

  const BarbellPlateBreakdown({
    required this.targetWeightKg,
    required this.barWeightKg,
    required this.achievedWeightKg,
    required this.platesPerSide,
  });

  String get formattedSummary {
    if (platesPerSide.isEmpty) {
      return 'Pouze osa (${barWeightKg.toStringAsFixed(0)} kg)';
    }
    return platesPerSide.entries
        .map((e) {
          final w = e.key % 1 == 0
              ? e.key.toStringAsFixed(0)
              : e.key.toString();
          return '${e.value}× $w kg';
        })
        .join(' + ');
  }
}

/// One chronological progress data point for an exercise.
@immutable
class ExerciseProgressPoint {
  final DateTime date;
  final double maxWeightKg;
  final double bestEstimated1RM;
  final double totalVolumeKg;

  const ExerciseProgressPoint({
    required this.date,
    required this.maxWeightKg,
    required this.bestEstimated1RM,
    required this.totalVolumeKg,
  });
}

/// Summary returned after finishing and saving a live gym workout.
@immutable
class GymWorkoutCompletionResult {
  final ScannedGymWorkout workout;
  final List<String> newPersonalRecords;
  final MuscleFatigueSnapshot fatigueSnapshot;
  final TrainingSession savedSession;

  const GymWorkoutCompletionResult({
    required this.workout,
    required this.newPersonalRecords,
    required this.fatigueSnapshot,
    required this.savedSession,
  });
}

/// Hevy-grade strength workout service wired into RunCyra's TrainingService,
/// FeedService, and Cross-Modal Muscle Fatigue Engine.
class GymWorkoutService {
  GymWorkoutService._();
  static final GymWorkoutService instance = GymWorkoutService._();

  static const String _historyKey = 'runcyra_gym_workouts_v1';
  static const String _routinesKey = 'runcyra_gym_routines_v1';

  static List<ScannedGymWorkout>? _cachedHistory;
  static String? _cachedHistoryRaw;
  static List<GymRoutineTemplate>? _cachedRoutines;
  static String? _cachedRoutinesRaw;
  static int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _cachedHistory = null;
    _cachedHistoryRaw = null;
    _cachedRoutines = null;
    _cachedRoutinesRaw = null;
  }

  /// Indexes previous sets and best e1RM for every exercise in a single O(H) pass.
  /// Assumes [history] is sorted newest-first (as returned by [getWorkoutHistory]).
  GymExerciseHistoryIndex buildExerciseHistoryIndex(
    List<ScannedGymWorkout> history,
  ) {
    final previousSetsByKey = <String, List<WorkoutSet>>{};
    final best1RMByKey = <String, double>{};

    for (final workout in history) {
      for (final ex in workout.exercises) {
        final nameKey = ex.name.trim().toLowerCase();
        final czechKey = (ex.czechName ?? '').trim().toLowerCase();

        if (nameKey.isNotEmpty) {
          previousSetsByKey.putIfAbsent(nameKey, () => ex.sets);
        }
        if (czechKey.isNotEmpty) {
          previousSetsByKey.putIfAbsent(czechKey, () => ex.sets);
        }

        double sessionBest1RM = 0.0;
        for (final s in ex.sets) {
          if (!s.isCompleted || s.isWarmup) continue;
          if (s.estimated1RM > sessionBest1RM) {
            sessionBest1RM = s.estimated1RM;
          }
        }
        if (sessionBest1RM > 0) {
          if (nameKey.isNotEmpty &&
              sessionBest1RM > (best1RMByKey[nameKey] ?? 0.0)) {
            best1RMByKey[nameKey] = sessionBest1RM;
          }
          if (czechKey.isNotEmpty &&
              sessionBest1RM > (best1RMByKey[czechKey] ?? 0.0)) {
            best1RMByKey[czechKey] = sessionBest1RM;
          }
        }
      }
    }

    return GymExerciseHistoryIndex(
      previousSetsByKey: previousSetsByKey,
      best1RMByKey: best1RMByKey,
    );
  }

  Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

  /// Returns all completed strength workouts sorted newest-first.
  Future<List<ScannedGymWorkout>> getWorkoutHistory() async {
    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final raw = await SecureStorageService.instance.getStringMigrated(
      _historyKey,
    );
    if (epoch != _cacheEpoch ||
        clearEpoch != SecureStorageService.instance.clearEpoch) {
      return [];
    }
    if (raw == null || raw.isEmpty) {
      _cachedHistory = const [];
      _cachedHistoryRaw = raw;
      return [];
    }
    if (_cachedHistory != null && _cachedHistoryRaw == raw) {
      return List<ScannedGymWorkout>.from(_cachedHistory!);
    }
    try {
      final parsed = raw.length >= _gymIsolateThresholdChars
          ? await compute(_decodeGymHistoryIsolate, raw)
          : _decodeGymHistoryIsolate(raw);
      if (epoch == _cacheEpoch &&
          clearEpoch == SecureStorageService.instance.clearEpoch) {
        _cachedHistory = List<ScannedGymWorkout>.unmodifiable(parsed);
        _cachedHistoryRaw = raw;
      }
      return List<ScannedGymWorkout>.from(parsed);
    } catch (e) {
      debugPrint('[GymWorkoutService] History parse error: $e');
      return [];
    }
  }

  Future<void> _saveHistory(
    List<ScannedGymWorkout> workouts, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    if (epoch != _cacheEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch ||
        clearEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final sorted = List<ScannedGymWorkout>.from(workouts)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final encoded = sorted.length >= 20
        ? await compute(_encodeGymHistoryIsolate, sorted)
        : _encodeGymHistoryIsolate(sorted);
    if (epoch != _cacheEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch ||
        clearEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    await SecureStorageService.instance.putAndPurgeLegacy(
      _historyKey,
      encoded,
      expectedEpoch: clearEpoch,
    );
    if (epoch == _cacheEpoch &&
        wipeEpoch == AwsBackupService.instance.wipeEpoch &&
        clearEpoch == SecureStorageService.instance.clearEpoch) {
      _cachedHistory = List<ScannedGymWorkout>.unmodifiable(sorted);
      _cachedHistoryRaw = encoded;
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    }
  }

  /// Returns saved gym routine templates or curated runner/hybrid defaults.
  Future<List<GymRoutineTemplate>> getRoutines() async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final prefs = await _prefs();
    final raw = prefs.getString(_routinesKey);
    if (raw != null && raw.isNotEmpty) {
      if (_cachedRoutines != null && _cachedRoutinesRaw == raw) {
        return List<GymRoutineTemplate>.from(_cachedRoutines!);
      }
      try {
        final parsed = raw.length >= _gymIsolateThresholdChars
            ? await compute(_decodeGymRoutinesIsolate, raw)
            : _decodeGymRoutinesIsolate(raw);
        if (parsed.isNotEmpty) {
          if (epoch == _cacheEpoch) {
            _cachedRoutines = List<GymRoutineTemplate>.unmodifiable(parsed);
            _cachedRoutinesRaw = raw;
          }
          return List<GymRoutineTemplate>.from(parsed);
        }
      } catch (e) {
        debugPrint('[GymWorkoutService] Routine parse error: $e');
      }
    }
    if (epoch != _cacheEpoch) return const <GymRoutineTemplate>[];
    final defaults = _buildDefaultRoutines();
    await _saveRoutines(
      defaults,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
    return defaults;
  }

  Future<void> saveRoutine(GymRoutineTemplate routine) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final routines = await getRoutines();
    if (epoch != _cacheEpoch) return;
    final idx = routines.indexWhere((r) => r.id == routine.id);
    if (idx >= 0) {
      routines[idx] = routine;
    } else {
      routines.insert(0, routine);
    }
    await _saveRoutines(
      routines,
      expectedEpoch: epoch,
      expectedWipeEpoch: wipeEpoch,
    );
  }

  Future<void> _saveRoutines(
    List<GymRoutineTemplate> routines, {
    int? expectedEpoch,
    int? expectedWipeEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (epoch != _cacheEpoch) return;
    final prefs = await _prefs();
    if (epoch != _cacheEpoch) return;
    final snapshot = List<GymRoutineTemplate>.from(routines, growable: false);
    final encoded = snapshot.length >= 20
        ? await compute(_encodeGymRoutinesIsolate, snapshot)
        : _encodeGymRoutinesIsolate(snapshot);
    if (epoch != _cacheEpoch) return;
    await prefs.setString(_routinesKey, encoded);
    if (epoch == _cacheEpoch) {
      _cachedRoutines = List<GymRoutineTemplate>.unmodifiable(routines);
      _cachedRoutinesRaw = encoded;
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    }
  }

  /// Returns the sets from the most recent completed session for [exerciseName]
  /// so the live logger can display Hevy-style "Previous Ghost" numbers.
  Future<List<WorkoutSet>> getPreviousSetsForExercise(
    String exerciseName, {
    List<ScannedGymWorkout>? historyOverride,
  }) async {
    final history = historyOverride ?? await getWorkoutHistory();
    final target = exerciseName.trim().toLowerCase();
    if (target.isEmpty) return const [];

    for (final workout in history) {
      for (final ex in workout.exercises) {
        final nameMatch = ex.name.trim().toLowerCase() == target;
        final czechMatch = (ex.czechName ?? '').trim().toLowerCase() == target;
        if (nameMatch || czechMatch) {
          return ex.sets;
        }
      }
    }
    return const [];
  }

  /// Computes personal record for [exerciseName] across workout history.
  Future<ExercisePersonalRecord?> getPersonalRecord(
    String exerciseName, {
    List<ScannedGymWorkout>? historyOverride,
  }) async {
    final history = historyOverride ?? await getWorkoutHistory();
    final target = exerciseName.trim().toLowerCase();
    if (target.isEmpty) return null;

    double maxWeight = 0.0;
    double best1RM = 0.0;
    double maxVol = 0.0;
    DateTime? achievedAt;

    for (final workout in history) {
      for (final ex in workout.exercises) {
        final matches =
            ex.name.trim().toLowerCase() == target ||
            (ex.czechName ?? '').trim().toLowerCase() == target;
        if (!matches) continue;

        final vol = ex.totalVolumeKg;
        if (vol > maxVol) maxVol = vol;

        for (final s in ex.sets) {
          if (!s.isCompleted || s.isWarmup) continue;
          if (s.effectiveWeightKg > maxWeight) {
            maxWeight = s.effectiveWeightKg;
            achievedAt = workout.timestamp;
          }
          if (s.estimated1RM > best1RM) {
            best1RM = s.estimated1RM;
            achievedAt = workout.timestamp;
          }
        }
      }
    }

    if (best1RM <= 0 && maxWeight <= 0) return null;
    return ExercisePersonalRecord(
      exerciseName: exerciseName,
      maxWeightKg: maxWeight,
      bestEstimated1RM: best1RM,
      maxSessionVolumeKg: maxVol,
      achievedAt: achievedAt ?? DateTime.now(),
    );
  }

  /// Returns chronological progress points for [exerciseName] sorted oldest-first
  /// for rendering e1RM & tonnage trend charts.
  Future<List<ExerciseProgressPoint>> getExerciseProgressHistory(
    String exerciseName,
  ) async {
    final history = await getWorkoutHistory();
    final target = exerciseName.trim().toLowerCase();
    if (target.isEmpty) return const [];

    final points = <ExerciseProgressPoint>[];
    for (final workout in history.reversed) {
      for (final ex in workout.exercises) {
        final matches =
            ex.name.trim().toLowerCase() == target ||
            (ex.czechName ?? '').trim().toLowerCase() == target;
        if (!matches) continue;

        final workingSets = ex.sets
            .where((s) => s.isCompleted && !s.isWarmup)
            .toList();
        if (workingSets.isEmpty) continue;

        final maxWeight = workingSets
            .map((s) => s.effectiveWeightKg)
            .fold<double>(0.0, math.max);
        points.add(
          ExerciseProgressPoint(
            date: workout.timestamp,
            maxWeightKg: maxWeight,
            bestEstimated1RM: ex.bestEstimated1RM,
            totalVolumeKg: ex.totalVolumeKg,
          ),
        );
      }
    }
    return points;
  }

  /// Saves a completed [workout] as a reusable [GymRoutineTemplate].
  Future<GymRoutineTemplate> saveWorkoutAsRoutine(
    ScannedGymWorkout workout, {
    String folder = 'Moje rutiny',
  }) async {
    final template = GymRoutineTemplate(
      id: 'routine_${DateTime.now().millisecondsSinceEpoch}',
      name: workout.title,
      folder: folder,
      description:
          '${workout.exercises.length} cviků • ${workout.totalVolumeKg.round()} kg naposledy',
      exercises: workout.exercises
          .map(
            (e) => e.copyWith(
              sets: e.sets.map((s) => s.copyWith(isCompleted: false)).toList(),
            ),
          )
          .toList(),
      lastPerformedAt: workout.timestamp,
    );
    await saveRoutine(template);
    return template;
  }

  /// Detects newly broken PRs in [workout] compared against [priorHistory].
  List<String> detectNewPRs(
    ScannedGymWorkout workout,
    List<ScannedGymWorkout> priorHistory,
  ) {
    final newPrs = <String>[];
    if (workout.exercises.isEmpty) return newPrs;

    // Single-pass index over prior history: O(H * E_prev * S) instead of
    // O(E * H * E_prev * S) with repeated string normalization.
    final priorBest1RMByKey = <String, double>{};
    final priorTopWeightByKey = <String, double>{};
    for (final prev in priorHistory) {
      for (final prevEx in prev.exercises) {
        final nameKey = prevEx.name.trim().toLowerCase();
        final czechKey = (prevEx.czechName ?? '').trim().toLowerCase();
        if (nameKey.isEmpty && czechKey.isEmpty) continue;

        double exBest1RM = 0.0;
        double exTopWeight = 0.0;
        for (final s in prevEx.sets) {
          if (s.isWarmup) continue;
          final w = s.effectiveWeightKg;
          if (w > exTopWeight) exTopWeight = w;
          if (s.isCompleted && s.reps > 0) {
            final est = s.estimated1RM;
            if (est > exBest1RM) exBest1RM = est;
          }
        }

        if (nameKey.isNotEmpty) {
          if (exBest1RM > (priorBest1RMByKey[nameKey] ?? 0.0)) {
            priorBest1RMByKey[nameKey] = exBest1RM;
          }
          if (exTopWeight > (priorTopWeightByKey[nameKey] ?? 0.0)) {
            priorTopWeightByKey[nameKey] = exTopWeight;
          }
        }
        if (czechKey.isNotEmpty) {
          if (exBest1RM > (priorBest1RMByKey[czechKey] ?? 0.0)) {
            priorBest1RMByKey[czechKey] = exBest1RM;
          }
          if (exTopWeight > (priorTopWeightByKey[czechKey] ?? 0.0)) {
            priorTopWeightByKey[czechKey] = exTopWeight;
          }
        }
      }
    }

    for (final ex in workout.exercises) {
      double currentBest1RM = 0.0;
      double currentTopWeight = 0.0;
      bool hasCompletedWorkingSet = false;
      for (final s in ex.sets) {
        if (!s.isCompleted || s.isWarmup || s.reps <= 0) continue;
        hasCompletedWorkingSet = true;
        final w = s.effectiveWeightKg;
        if (w > currentTopWeight) currentTopWeight = w;
        final est = s.estimated1RM;
        if (est > currentBest1RM) currentBest1RM = est;
      }
      if (!hasCompletedWorkingSet) continue;

      final target = ex.name.trim().toLowerCase();
      final targetCzech = (ex.czechName ?? '').trim().toLowerCase();

      final priorBest1RM = math.max(
        target.isNotEmpty ? (priorBest1RMByKey[target] ?? 0.0) : 0.0,
        targetCzech.isNotEmpty ? (priorBest1RMByKey[targetCzech] ?? 0.0) : 0.0,
      );
      final priorTopWeight = math.max(
        target.isNotEmpty ? (priorTopWeightByKey[target] ?? 0.0) : 0.0,
        targetCzech.isNotEmpty
            ? (priorTopWeightByKey[targetCzech] ?? 0.0)
            : 0.0,
      );

      if (priorBest1RM > 0 && currentBest1RM > priorBest1RM + 0.5) {
        newPrs.add(
          'Nové 1RM: ${ex.displayName} (${currentBest1RM.toStringAsFixed(1)} kg)',
        );
      } else if (priorTopWeight > 0 && currentTopWeight > priorTopWeight) {
        newPrs.add(
          'Nová váha: ${ex.displayName} (${currentTopWeight.toStringAsFixed(1)} kg)',
        );
      } else if (priorBest1RM == 0 &&
          priorTopWeight == 0 &&
          currentBest1RM > 0) {
        newPrs.add(
          'První rekord: ${ex.displayName} (1RM ${currentBest1RM.toStringAsFixed(1)} kg)',
        );
      }
    }

    return newPrs;
  }

  /// Calculates plates needed per side for [targetWeightKg].
  BarbellPlateBreakdown calculateBarbellPlates(
    double targetWeightKg, {
    double barWeightKg = 20.0,
    List<double> availablePlates = const [25, 20, 15, 10, 5, 2.5, 1.25],
  }) {
    if (targetWeightKg <= barWeightKg) {
      return BarbellPlateBreakdown(
        targetWeightKg: targetWeightKg,
        barWeightKg: barWeightKg,
        achievedWeightKg: barWeightKg,
        platesPerSide: const {},
      );
    }

    double remainingPerSide = (targetWeightKg - barWeightKg) / 2.0;
    final sortedPlates = List<double>.from(availablePlates)
      ..sort((a, b) => b.compareTo(a));
    final result = <double, int>{};

    for (final plate in sortedPlates) {
      if (plate <= 0) continue;
      final count = (remainingPerSide + 1e-6) ~/ plate;
      if (count > 0) {
        result[plate] = count;
        remainingPerSide -= count * plate;
      }
    }

    final sideLoad = result.entries.fold<double>(
      0.0,
      (sum, e) => sum + e.key * e.value,
    );

    return BarbellPlateBreakdown(
      targetWeightKg: targetWeightKg,
      barWeightKg: barWeightKg,
      achievedWeightKg: barWeightKg + sideLoad * 2.0,
      platesPerSide: result,
    );
  }

  /// Computes unified cross-modal muscle fatigue (0..1) from strength workouts
  /// and running sessions in the last 72h.
  Future<MuscleFatigueSnapshot> computeMuscleFatigue({
    DateTime? now,
    List<TrainingSession>? runningSessions,
    List<ScannedGymWorkout>? historyOverride,
  }) async {
    final reference = now ?? DateTime.now();
    late final List<ScannedGymWorkout> history;
    late final List<TrainingSession> sessions;
    if (runningSessions != null) {
      history = historyOverride ?? await getWorkoutHistory();
      sessions = runningSessions;
    } else if (historyOverride != null) {
      history = historyOverride;
      sessions = await TrainingService().getAllTrainingSessions().catchError(
        (_) => const <TrainingSession>[],
      );
    } else {
      final results = await Future.wait([
        getWorkoutHistory(),
        TrainingService().getAllTrainingSessions().catchError(
          (_) => const <TrainingSession>[],
        ),
      ]);
      history = results[0] as List<ScannedGymWorkout>;
      sessions = results[1] as List<TrainingSession>;
    }

    final rawFatigue = <MuscleGroup, double>{};
    bool hasStrengthLoad = false;
    bool hasRunningLoad = false;

    for (final workout in history) {
      final hoursAgo = reference.difference(workout.timestamp).inMinutes / 60.0;
      if (hoursAgo < 0 || hoursAgo > 72.0) continue;

      final decay = math.exp(-hoursAgo / 36.0);
      for (final ex in workout.exercises) {
        final workingSets = ex.sets
            .where((s) => s.isCompleted && !s.isWarmup)
            .length;
        if (workingSets == 0) continue;
        hasStrengthLoad = true;

        final rpeList = ex.sets
            .where((s) => s.rpe != null)
            .map((s) => s.rpe!)
            .toList();
        final avgRpe = rpeList.isEmpty
            ? 7.5
            : rpeList.reduce((a, b) => a + b) / rpeList.length;
        final intensityFactor = (avgRpe / 8.0).clamp(0.7, 1.35);

        // ~6 hard sets brings primary muscle close to 1.0 acute fatigue
        final primaryContribution =
            (workingSets / 6.0) * intensityFactor * decay;
        rawFatigue[ex.primaryMuscle] =
            (rawFatigue[ex.primaryMuscle] ?? 0.0) + primaryContribution;

        for (final sec in ex.secondaryMuscles) {
          rawFatigue[sec] =
              (rawFatigue[sec] ?? 0.0) + primaryContribution * 0.45;
        }
      }
    }

    // Fold recent running sessions (distance, elevation gain, intensity) into the same muscle map.
    for (final session in sessions) {
      if (!session.activityType.isRunningLike || session.distance <= 0.1) {
        continue;
      }
      final hoursAgo = reference.difference(session.dateTime).inMinutes / 60.0;
      if (hoursAgo < 0 || hoursAgo > 72.0) continue;

      hasRunningLoad = true;
      final decay = math.exp(-hoursAgo / 36.0);
      final baseLoad = (session.distance / 18.0).clamp(0.15, 1.25) * decay;

      void addMuscle(MuscleGroup group, double amount) {
        rawFatigue[group] = (rawFatigue[group] ?? 0.0) + amount;
      }

      addMuscle(MuscleGroup.quadriceps, baseLoad * 0.55);
      addMuscle(MuscleGroup.calves, baseLoad * 0.65);
      addMuscle(MuscleGroup.hamstrings, baseLoad * 0.45);
      addMuscle(MuscleGroup.glutes, baseLoad * 0.40);
      addMuscle(MuscleGroup.absCore, baseLoad * 0.25);

      final elev = session.elevationGain ?? 0.0;
      if (elev > 20.0) {
        final hillBoost = (elev / 350.0).clamp(0.0, 0.55) * decay;
        addMuscle(MuscleGroup.quadriceps, hillBoost * 0.65);
        addMuscle(MuscleGroup.calves, hillBoost * 0.70);
        addMuscle(MuscleGroup.glutes, hillBoost * 0.55);
      }

      final tag = (session.trainingTag ?? '').toLowerCase();
      final isHighIntensity =
          session.isRace ||
          session.heartRateZone >= 4 ||
          session.paceZone >= 4 ||
          session.perceivedExertion >= 7 ||
          tag.contains('interval') ||
          tag.contains('tempo') ||
          tag.contains('sprint') ||
          tag.contains('hill') ||
          tag.contains('kopc') ||
          tag.contains('race') ||
          tag.contains('zavod');

      if (isHighIntensity) {
        final intensityBoost = 0.28 * decay;
        addMuscle(MuscleGroup.hamstrings, intensityBoost * 0.85);
        addMuscle(MuscleGroup.calves, intensityBoost * 0.75);
        addMuscle(MuscleGroup.glutes, intensityBoost * 0.70);
      }
    }

    final normalized = <MuscleGroup, double>{};
    rawFatigue.forEach((muscle, value) {
      normalized[muscle] = value.clamp(0.0, 1.0);
    });

    final lowerGroups = [
      MuscleGroup.quadriceps,
      MuscleGroup.hamstrings,
      MuscleGroup.glutes,
      MuscleGroup.calves,
    ];
    final lowerValues = lowerGroups.map((m) => normalized[m] ?? 0.0).toList();
    final lowerAvg = lowerValues.reduce((a, b) => a + b) / lowerValues.length;
    final lowerPeak = lowerValues.reduce(math.max);
    final lowerIndex = ((lowerAvg * 0.6) + (lowerPeak * 0.4)).clamp(0.0, 1.0);

    final String sourceLabel;
    if (hasStrengthLoad && hasRunningLoad) {
      sourceLabel = 'z běhu i posilovny';
    } else if (hasRunningLoad) {
      sourceLabel = 'z nedávných běhů';
    } else {
      sourceLabel = 'po posilovně';
    }

    String advisory;
    if (lowerIndex >= 0.70) {
      advisory =
          'Vysoká únava nohou $sourceLabel (${(lowerIndex * 100).round()} %) — dnešní těžké intervaly raději vyměň za volný Z2 klus nebo regeneraci.';
    } else if (lowerIndex >= 0.55) {
      advisory =
          'Střední únava dolních končetin $sourceLabel (${(lowerIndex * 100).round()} %) — hlídej kadenci a prodluž rozklus.';
    } else if (normalized.isNotEmpty) {
      advisory =
          'Svalová připravenost dobrá — kombinovaná zátěž $sourceLabel nebrání kvalitnímu tréninku.';
    } else {
      advisory =
          'Nohy jsou čerstvé a připravené na plnou běžeckou i silovou zátěž.';
    }

    return MuscleFatigueSnapshot(
      fatigueByMuscle: normalized,
      lowerBodyFatigueIndex: lowerIndex,
      advisoryCzech: advisory,
      computedAt: reference,
    );
  }

  /// Persists a completed gym workout, updates routines, writes a [TrainingSession],
  /// publishes a contextual [FeedActivityEntry], and bumps [AppRefreshService].
  Future<GymWorkoutCompletionResult> finishAndSaveWorkout(
    ScannedGymWorkout workout, {
    required Duration duration,
    String? routineId,
    String? currentUserId,
    String? currentUserName,
    TrainingService? trainingServiceOverride,
  }) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final priorHistory = await getWorkoutHistory();
    final prs = detectNewPRs(workout, priorHistory);

    if (epoch == _cacheEpoch) {
      final updatedHistory = [workout, ...priorHistory];
      await _saveHistory(
        updatedHistory,
        expectedEpoch: epoch,
        expectedWipeEpoch: wipeEpoch,
      );

      if (routineId != null && epoch == _cacheEpoch) {
        final routines = await getRoutines();
        final idx = routines.indexWhere((r) => r.id == routineId);
        if (idx >= 0 && epoch == _cacheEpoch) {
          routines[idx] = routines[idx].copyWith(
            lastPerformedAt: workout.timestamp,
          );
          await _saveRoutines(
            routines,
            expectedEpoch: epoch,
            expectedWipeEpoch: wipeEpoch,
          );
        }
      }
    }

    final effectiveDuration = duration.inSeconds < 60
        ? const Duration(minutes: 30)
        : duration;

    final prSummary = prs.isNotEmpty ? ' • PR: ${prs.first}' : '';
    final sessionNotes =
        '${workout.title} | Tonáž: ${workout.totalVolumeKg.round()} kg | '
        '${workout.totalSetsCount} sérií / ${workout.totalRepsCount} opak.$prSummary';

    final session = TrainingSession(
      id: 'gym_${workout.id}',
      dateTime: workout.timestamp,
      distance: 0.0,
      duration: effectiveDuration,
      heartRateZone: 2,
      paceZone: 1,
      perceivedExertion: 7,
      activityType: ActivityType.strengthTraining,
      activityTypeLabel: 'Posilovna',
      trainingTag: 'strength',
      notes: sessionNotes,
    );

    final ts = trainingServiceOverride ?? TrainingService();
    await ts.saveTrainingSession(session);

    final highlightBadge = prs.isNotEmpty
        ? prs.first
        : '${workout.totalVolumeKg.round()} kg tonáž';

    await FeedService.instance.publishActivity(
      FeedActivityEntry(
        id: 'feed_${workout.id}',
        userId: currentUserId ?? 'local_athlete',
        userName: currentUserName ?? 'RunCyra Atlet',
        title: workout.title,
        activityType: 'strengthTraining',
        distanceKm: 0.0,
        duration: effectiveDuration,
        kudosCount: 0,
        comments: const [],
        likedByUsers: const [],
        timestamp: workout.timestamp,
        highlightBadge: highlightBadge,
        tonnageKg: workout.totalVolumeKg,
      ),
    );

    final fatigue = await computeMuscleFatigue(now: workout.timestamp);
    AppRefreshService.instance.bump(domains: const {RefreshDomain.training});

    return GymWorkoutCompletionResult(
      workout: workout,
      newPersonalRecords: prs,
      fatigueSnapshot: fatigue,
      savedSession: session,
    );
  }

  List<GymRoutineTemplate> _buildDefaultRoutines() {
    ExerciseItem fromCatalog(String id, List<WorkoutSet> sets) {
      final def =
          ExerciseCatalog.instance.findExercise(id) ??
          ExerciseCatalog.allExercises.first;
      return ExerciseItem(
        id: '${def.id}_tpl',
        name: def.englishName,
        czechName: def.czechName,
        primaryMuscle: def.primaryMuscle,
        secondaryMuscles: def.secondaryMuscles,
        isBodyweight: def.isBodyweight,
        sets: sets,
      );
    }

    return [
      GymRoutineTemplate(
        id: 'runner_strength_a',
        name: 'Běžecká síla A (Nohy & Šlachy)',
        folder: 'Běžecká síla',
        description: 'Stabilita kolen, odrazová síla a ochrana Achillovky.',
        exercises: [
          fromCatalog('squat', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 40,
              isWarmup: true,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 6,
              weight: 70,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 6,
              weight: 70,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 4,
              reps: 6,
              weight: 70,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('bulgarian_split_squat', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 24,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 8,
              weight: 24,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 8,
              weight: 24,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('calf_raises', const [
            WorkoutSet(
              setNumber: 1,
              reps: 15,
              weight: 30,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 15,
              weight: 30,
              rpe: 8.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 15,
              weight: 30,
              rpe: 9.0,
              isCompleted: false,
            ),
          ]),
          fromCatalog('plank', const [
            WorkoutSet(setNumber: 1, reps: 60, weight: 0, isCompleted: false),
            WorkoutSet(setNumber: 2, reps: 60, weight: 0, isCompleted: false),
          ]),
        ],
      ),
      GymRoutineTemplate(
        id: 'posterior_chain_power',
        name: 'Zadní řetězec & Výbušnost',
        folder: 'Běžecká síla',
        description: 'Hamstringy, hýždě a prevence svalových zranění.',
        exercises: [
          fromCatalog('romanian_deadlift', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 60,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 8,
              weight: 70,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 8,
              weight: 70,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('hip_thrust', const [
            WorkoutSet(
              setNumber: 1,
              reps: 10,
              weight: 80,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 10,
              weight: 80,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 10,
              weight: 80,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('lunges', const [
            WorkoutSet(
              setNumber: 1,
              reps: 12,
              weight: 20,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 12,
              weight: 20,
              rpe: 8.0,
              isCompleted: false,
            ),
          ]),
        ],
      ),
      GymRoutineTemplate(
        id: 'upper_posture_hybrid',
        name: 'Horní tělo & Běžecký postoj',
        folder: 'Hybridní trénink',
        description: 'Silný vršek bez zbytečného přetížení nohou před závodem.',
        exercises: [
          fromCatalog('pull_ups', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 0,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 8,
              weight: 0,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 8,
              weight: 0,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('bench_press', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 60,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 8,
              weight: 65,
              rpe: 8.0,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 3,
              reps: 8,
              weight: 65,
              rpe: 8.5,
              isCompleted: false,
            ),
          ]),
          fromCatalog('overhead_press', const [
            WorkoutSet(
              setNumber: 1,
              reps: 8,
              weight: 40,
              rpe: 7.5,
              isCompleted: false,
            ),
            WorkoutSet(
              setNumber: 2,
              reps: 8,
              weight: 40,
              rpe: 8.0,
              isCompleted: false,
            ),
          ]),
        ],
      ),
    ];
  }
}
