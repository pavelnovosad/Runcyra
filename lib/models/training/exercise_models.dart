import 'package:flutter/material.dart';

/// Primary and secondary muscle groups for strength training.
enum MuscleGroup {
  chest,
  back,
  lats,
  traps,
  lowerBack,
  shoulders,
  frontDelts,
  sideDelts,
  rearDelts,
  biceps,
  triceps,
  forearms,
  quadriceps,
  hamstrings,
  glutes,
  calves,
  absCore;

  /// Localized Czech display name.
  String get czechName {
    switch (this) {
      case MuscleGroup.chest:
        return 'Prsa (Hrudník)';
      case MuscleGroup.back:
        return 'Záda (Celkově)';
      case MuscleGroup.lats:
        return 'Široký sval zádový (Laty)';
      case MuscleGroup.traps:
        return 'Trapézy';
      case MuscleGroup.lowerBack:
        return 'Bedra / Spodní záda';
      case MuscleGroup.shoulders:
        return 'Ramena (Deltové svaly)';
      case MuscleGroup.frontDelts:
        return 'Přední ramena';
      case MuscleGroup.sideDelts:
        return 'Střední ramena';
      case MuscleGroup.rearDelts:
        return 'Zadní ramena';
      case MuscleGroup.biceps:
        return 'Biceps';
      case MuscleGroup.triceps:
        return 'Triceps';
      case MuscleGroup.forearms:
        return 'Předloktí';
      case MuscleGroup.quadriceps:
        return 'Kvadricepsy (Přední stehna)';
      case MuscleGroup.hamstrings:
        return 'Hamstringy (Zadní stehna)';
      case MuscleGroup.glutes:
        return 'Hýždě (Gluteály)';
      case MuscleGroup.calves:
        return 'Lýtka';
      case MuscleGroup.absCore:
        return 'Břicho & Core';
    }
  }

  /// Short display label for chips and badges.
  String get shortLabel {
    switch (this) {
      case MuscleGroup.chest:
        return 'Prsa';
      case MuscleGroup.back:
      case MuscleGroup.lats:
        return 'Záda';
      case MuscleGroup.traps:
        return 'Trapéz';
      case MuscleGroup.lowerBack:
        return 'Bedra';
      case MuscleGroup.shoulders:
      case MuscleGroup.frontDelts:
      case MuscleGroup.sideDelts:
      case MuscleGroup.rearDelts:
        return 'Ramena';
      case MuscleGroup.biceps:
        return 'Biceps';
      case MuscleGroup.triceps:
        return 'Triceps';
      case MuscleGroup.forearms:
        return 'Předloktí';
      case MuscleGroup.quadriceps:
        return 'Kvadricepsy';
      case MuscleGroup.hamstrings:
        return 'Hamstringy';
      case MuscleGroup.glutes:
        return 'Hýždě';
      case MuscleGroup.calves:
        return 'Lýtka';
      case MuscleGroup.absCore:
        return 'Core';
    }
  }

  /// Neon accent color matching Runcyra's cyber-dark palette.
  Color get accentColor {
    switch (this) {
      case MuscleGroup.chest:
        return const Color(0xFFFF3E55); // Neon Red
      case MuscleGroup.back:
      case MuscleGroup.lats:
        return const Color(0xFF3778FF); // Cyber Blue
      case MuscleGroup.shoulders:
      case MuscleGroup.frontDelts:
      case MuscleGroup.sideDelts:
      case MuscleGroup.rearDelts:
        return const Color(0xFFFF8A00); // Neon Orange
      case MuscleGroup.biceps:
      case MuscleGroup.triceps:
      case MuscleGroup.forearms:
        return const Color(0xFFFF31E3); // Neon Magenta
      case MuscleGroup.quadriceps:
      case MuscleGroup.hamstrings:
      case MuscleGroup.glutes:
      case MuscleGroup.calves:
        return const Color(0xFF39E9FF); // Cyan
      case MuscleGroup.absCore:
      case MuscleGroup.lowerBack:
      case MuscleGroup.traps:
        return const Color(0xFF34D399); // Emerald Green
    }
  }
}

/// Represents a single working set of an exercise.
class WorkoutSet {
  final int setNumber;
  final int reps;
  final double weight;
  final String weightUnit; // 'kg' or 'lbs'
  final bool isWarmup;
  final bool isDropset;
  final bool isFailure;
  final bool isCompleted;
  final double? rpe; // 1-10
  final int? restSeconds;

  const WorkoutSet({
    required this.setNumber,
    required this.reps,
    required this.weight,
    this.weightUnit = 'kg',
    this.isWarmup = false,
    this.isDropset = false,
    this.isFailure = false,
    this.isCompleted = true,
    this.rpe,
    this.restSeconds,
  });

  /// Weight converted to kilograms.
  double get effectiveWeightKg =>
      weightUnit == 'lbs' ? weight * 0.453592 : weight;

  /// Total volume lifted in this set (weight * reps in kg).
  double get volumeKg => effectiveWeightKg * reps;

  /// Estimated 1-rep max using the Epley formula.
  double get estimated1RM {
    if (reps <= 0 || effectiveWeightKg <= 0) return 0.0;
    if (reps == 1) return effectiveWeightKg;
    return effectiveWeightKg * (1.0 + reps / 30.0);
  }

  WorkoutSet copyWith({
    int? setNumber,
    int? reps,
    double? weight,
    String? weightUnit,
    bool? isWarmup,
    bool? isDropset,
    bool? isFailure,
    bool? isCompleted,
    double? rpe,
    int? restSeconds,
  }) {
    return WorkoutSet(
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      weightUnit: weightUnit ?? this.weightUnit,
      isWarmup: isWarmup ?? this.isWarmup,
      isDropset: isDropset ?? this.isDropset,
      isFailure: isFailure ?? this.isFailure,
      isCompleted: isCompleted ?? this.isCompleted,
      rpe: rpe ?? this.rpe,
      restSeconds: restSeconds ?? this.restSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
    'setNumber': setNumber,
    'reps': reps,
    'weight': weight,
    'weightUnit': weightUnit,
    'isWarmup': isWarmup,
    'isDropset': isDropset,
    'isFailure': isFailure,
    'isCompleted': isCompleted,
    if (rpe != null) 'rpe': rpe,
    if (restSeconds != null) 'restSeconds': restSeconds,
  };

  factory WorkoutSet.fromJson(Map<String, dynamic> json) {
    return WorkoutSet(
      setNumber: json['setNumber'] as int? ?? 1,
      reps: json['reps'] as int? ?? 0,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      weightUnit: json['weightUnit'] as String? ?? 'kg',
      isWarmup: json['isWarmup'] as bool? ?? false,
      isDropset: json['isDropset'] as bool? ?? false,
      isFailure: json['isFailure'] as bool? ?? false,
      isCompleted: json['isCompleted'] as bool? ?? true,
      rpe: (json['rpe'] as num?)?.toDouble(),
      restSeconds: json['restSeconds'] as int?,
    );
  }
}

/// Represents an exercise performed within a gym workout.
class ExerciseItem {
  final String id;
  final String name;
  final String? czechName;
  final String? originalParsedName;
  final MuscleGroup primaryMuscle;
  final List<MuscleGroup> secondaryMuscles;
  final List<WorkoutSet> sets;
  final bool isBodyweight;
  final String? notes;
  final String? supersetGroupId;

  const ExerciseItem({
    required this.id,
    required this.name,
    this.czechName,
    this.originalParsedName,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.sets = const [],
    this.isBodyweight = false,
    this.notes,
    this.supersetGroupId,
  });

  /// Display name preferring Czech localization if available.
  String get displayName => czechName ?? name;

  /// Total volume lifted across all non-warmup sets (kg).
  double get totalVolumeKg {
    return sets.fold(0.0, (sum, set) => sum + set.volumeKg);
  }

  /// Total repetitions completed.
  int get totalReps {
    return sets.fold(0, (sum, set) => sum + set.reps);
  }

  /// Best/heaviest set recorded.
  WorkoutSet? get topSet {
    if (sets.isEmpty) return null;
    return sets.reduce(
      (curr, next) => curr.weight >= next.weight ? curr : next,
    );
  }

  /// Highest estimated 1RM across non-warmup sets.
  double get bestEstimated1RM {
    double best = 0.0;
    for (final s in sets) {
      if (s.isWarmup) continue;
      final e1rm = s.estimated1RM;
      if (e1rm > best) best = e1rm;
    }
    return best;
  }

  /// Short summary string, e.g. "4x8 @ 80 kg".
  String get summaryDescription {
    if (sets.isEmpty) return 'Bez sérií';
    final count = sets.length;
    final avgReps = (totalReps / count).round();
    final heaviest = topSet?.weight ?? 0.0;
    final weightStr = heaviest > 0
        ? '${heaviest.toStringAsFixed(heaviest % 1 == 0 ? 0 : 1)} kg'
        : 'vlastní váha';
    return '$count sérií x $avgReps rep ($weightStr)';
  }

  ExerciseItem copyWith({
    String? id,
    String? name,
    String? czechName,
    String? originalParsedName,
    MuscleGroup? primaryMuscle,
    List<MuscleGroup>? secondaryMuscles,
    List<WorkoutSet>? sets,
    bool? isBodyweight,
    String? notes,
    String? supersetGroupId,
    bool clearSupersetGroupId = false,
  }) {
    return ExerciseItem(
      id: id ?? this.id,
      name: name ?? this.name,
      czechName: czechName ?? this.czechName,
      originalParsedName: originalParsedName ?? this.originalParsedName,
      primaryMuscle: primaryMuscle ?? this.primaryMuscle,
      secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
      sets: sets ?? this.sets,
      isBodyweight: isBodyweight ?? this.isBodyweight,
      notes: notes ?? this.notes,
      supersetGroupId: clearSupersetGroupId
          ? null
          : (supersetGroupId ?? this.supersetGroupId),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'czechName': czechName,
    'originalParsedName': originalParsedName,
    'primaryMuscle': primaryMuscle.name,
    'secondaryMuscles': secondaryMuscles.map((m) => m.name).toList(),
    'sets': sets.map((s) => s.toJson()).toList(),
    'isBodyweight': isBodyweight,
    if (notes != null) 'notes': notes,
    if (supersetGroupId != null) 'supersetGroupId': supersetGroupId,
  };

  factory ExerciseItem.fromJson(Map<String, dynamic> json) {
    return ExerciseItem(
      id:
          json['id'] as String? ??
          'ex_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Cvik',
      czechName: json['czechName'] as String?,
      originalParsedName: json['originalParsedName'] as String?,
      primaryMuscle: MuscleGroup.values.firstWhere(
        (m) => m.name == json['primaryMuscle'],
        orElse: () => MuscleGroup.chest,
      ),
      secondaryMuscles: (json['secondaryMuscles'] as List<dynamic>? ?? const [])
          .map(
            (m) => MuscleGroup.values.firstWhere(
              (v) => v.name == m,
              orElse: () => MuscleGroup.absCore,
            ),
          )
          .toList(),
      sets: (json['sets'] as List<dynamic>? ?? const [])
          .map((s) => WorkoutSet.fromJson(s as Map<String, dynamic>))
          .toList(),
      isBodyweight: json['isBodyweight'] as bool? ?? false,
      notes: json['notes'] as String?,
      supersetGroupId: json['supersetGroupId'] as String?,
    );
  }
}

/// Fully parsed and reviewed strength/gym training session.
class ScannedGymWorkout {
  final String id;
  final String title;
  final DateTime timestamp;
  final List<ExerciseItem> exercises;
  final String rawOcrText;
  final String? notes;

  const ScannedGymWorkout({
    required this.id,
    required this.title,
    required this.timestamp,
    required this.exercises,
    this.rawOcrText = '',
    this.notes,
  });

  /// Total tonnage lifted in the session in kilograms.
  double get totalVolumeKg {
    return exercises.fold(0.0, (sum, ex) => sum + ex.totalVolumeKg);
  }

  /// Total number of working sets performed.
  int get totalSetsCount {
    return exercises.fold(0, (sum, ex) => sum + ex.sets.length);
  }

  /// Total repetitions completed across all exercises.
  int get totalRepsCount {
    return exercises.fold(0, (sum, ex) => sum + ex.totalReps);
  }

  /// Calculates the estimated muscle load distribution across all muscle groups (0..100%).
  /// Primary muscles get 1.0 weight per set, secondary muscles get 0.5 weight per set.
  Map<MuscleGroup, double> get muscleLoadDistribution {
    if (exercises.isEmpty) return const {};

    final scores = <MuscleGroup, double>{};
    double totalScore = 0.0;

    for (final ex in exercises) {
      final setCount = ex.sets.isNotEmpty ? ex.sets.length.toDouble() : 1.0;

      // Primary muscle gets full weight
      scores[ex.primaryMuscle] =
          (scores[ex.primaryMuscle] ?? 0.0) + (setCount * 1.0);
      totalScore += setCount * 1.0;

      // Secondary muscles get half weight
      for (final sec in ex.secondaryMuscles) {
        scores[sec] = (scores[sec] ?? 0.0) + (setCount * 0.5);
        totalScore += setCount * 0.5;
      }
    }

    if (totalScore == 0.0) return const {};

    // Normalize to percentages (0..100)
    final distribution = <MuscleGroup, double>{};
    scores.forEach((muscle, score) {
      distribution[muscle] = (score / totalScore) * 100.0;
    });

    return distribution;
  }

  ScannedGymWorkout copyWith({
    String? id,
    String? title,
    DateTime? timestamp,
    List<ExerciseItem>? exercises,
    String? rawOcrText,
    String? notes,
  }) {
    return ScannedGymWorkout(
      id: id ?? this.id,
      title: title ?? this.title,
      timestamp: timestamp ?? this.timestamp,
      exercises: exercises ?? this.exercises,
      rawOcrText: rawOcrText ?? this.rawOcrText,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'timestamp': timestamp.toIso8601String(),
    'exercises': exercises.map((e) => e.toJson()).toList(),
    'rawOcrText': rawOcrText,
    'totalVolumeKg': totalVolumeKg,
    'totalSetsCount': totalSetsCount,
    'totalRepsCount': totalRepsCount,
    'muscleLoadDistribution': muscleLoadDistribution.map(
      (key, value) => MapEntry(key.name, value),
    ),
    if (notes != null) 'notes': notes,
  };

  factory ScannedGymWorkout.fromJson(Map<String, dynamic> json) {
    return ScannedGymWorkout(
      id:
          json['id'] as String? ??
          'gym_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Silový trénink',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
      exercises: (json['exercises'] as List<dynamic>? ?? const [])
          .map((e) => ExerciseItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      rawOcrText: json['rawOcrText'] as String? ?? '',
      notes: json['notes'] as String?,
    );
  }
}

/// Reusable Hevy-style routine template organized by folder.
class GymRoutineTemplate {
  final String id;
  final String name;
  final String folder;
  final String description;
  final List<ExerciseItem> exercises;
  final DateTime? lastPerformedAt;

  const GymRoutineTemplate({
    required this.id,
    required this.name,
    this.folder = 'Běžecká síla',
    this.description = '',
    this.exercises = const [],
    this.lastPerformedAt,
  });

  GymRoutineTemplate copyWith({
    String? id,
    String? name,
    String? folder,
    String? description,
    List<ExerciseItem>? exercises,
    DateTime? lastPerformedAt,
  }) {
    return GymRoutineTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      folder: folder ?? this.folder,
      description: description ?? this.description,
      exercises: exercises ?? this.exercises,
      lastPerformedAt: lastPerformedAt ?? this.lastPerformedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'folder': folder,
    'description': description,
    'exercises': exercises.map((e) => e.toJson()).toList(),
    if (lastPerformedAt != null)
      'lastPerformedAt': lastPerformedAt!.toIso8601String(),
  };

  factory GymRoutineTemplate.fromJson(Map<String, dynamic> json) {
    return GymRoutineTemplate(
      id:
          json['id'] as String? ??
          'routine_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Rutina',
      folder: json['folder'] as String? ?? 'Běžecká síla',
      description: json['description'] as String? ?? '',
      exercises: (json['exercises'] as List<dynamic>? ?? const [])
          .map((e) => ExerciseItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastPerformedAt: json['lastPerformedAt'] != null
          ? DateTime.tryParse(json['lastPerformedAt'] as String)
          : null,
    );
  }
}

/// Personal record summary for a single gym exercise.
class ExercisePersonalRecord {
  final String exerciseName;
  final double maxWeightKg;
  final double bestEstimated1RM;
  final double maxSessionVolumeKg;
  final DateTime achievedAt;

  const ExercisePersonalRecord({
    required this.exerciseName,
    required this.maxWeightKg,
    required this.bestEstimated1RM,
    required this.maxSessionVolumeKg,
    required this.achievedAt,
  });

  Map<String, dynamic> toJson() => {
    'exerciseName': exerciseName,
    'maxWeightKg': maxWeightKg,
    'bestEstimated1RM': bestEstimated1RM,
    'maxSessionVolumeKg': maxSessionVolumeKg,
    'achievedAt': achievedAt.toIso8601String(),
  };

  factory ExercisePersonalRecord.fromJson(Map<String, dynamic> json) {
    return ExercisePersonalRecord(
      exerciseName: json['exerciseName'] as String? ?? '',
      maxWeightKg: (json['maxWeightKg'] as num?)?.toDouble() ?? 0.0,
      bestEstimated1RM: (json['bestEstimated1RM'] as num?)?.toDouble() ?? 0.0,
      maxSessionVolumeKg:
          (json['maxSessionVolumeKg'] as num?)?.toDouble() ?? 0.0,
      achievedAt: json['achievedAt'] != null
          ? DateTime.parse(json['achievedAt'] as String)
          : DateTime.now(),
    );
  }
}

/// Cross-modal muscle fatigue snapshot computed from recent strength sessions.
class MuscleFatigueSnapshot {
  final Map<MuscleGroup, double> fatigueByMuscle;
  final double lowerBodyFatigueIndex;
  final String advisoryCzech;
  final DateTime computedAt;

  const MuscleFatigueSnapshot({
    required this.fatigueByMuscle,
    required this.lowerBodyFatigueIndex,
    required this.advisoryCzech,
    required this.computedAt,
  });

  bool get isLowerBodyHeavyFatigue => lowerBodyFatigueIndex >= 0.55;
}
