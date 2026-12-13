import '../training_plan.dart';
import 'exercise_models.dart';
import 'structured_interval_models.dart';

/// Athlete's target specialization for training plan interpretation.
enum PlanSpecialization {
  tenKmPace,
  halfMarathon,
  marathon,
  sprint400m,
  fiveKm,
  strengthBulk,
  generalFitness;

  String get displayName {
    switch (this) {
      case PlanSpecialization.tenKmPace:
        return '10 km tempo & závod';
      case PlanSpecialization.halfMarathon:
        return 'Půlmaraton (21.1 km)';
      case PlanSpecialization.marathon:
        return 'Maraton (42.2 km)';
      case PlanSpecialization.sprint400m:
        return 'Sprinty 400 m / Rychlost';
      case PlanSpecialization.fiveKm:
        return '5 km rychlost';
      case PlanSpecialization.strengthBulk:
        return 'Silový objem & Hypertrofie';
      case PlanSpecialization.generalFitness:
        return 'Kondice & Zdravý životní styl';
    }
  }

  String get shortTag {
    switch (this) {
      case PlanSpecialization.tenKmPace:
        return '10 KM';
      case PlanSpecialization.halfMarathon:
        return '21.1 KM';
      case PlanSpecialization.marathon:
        return '42.2 KM';
      case PlanSpecialization.sprint400m:
        return '400 M';
      case PlanSpecialization.fiveKm:
        return '5 KM';
      case PlanSpecialization.strengthBulk:
        return 'SÍLA';
      case PlanSpecialization.generalFitness:
        return 'KONDICE';
    }
  }

  /// Default baseline target pace for intervals when not explicitly written in coach plan (sec/km).
  int get defaultIntervalPaceSeconds {
    switch (this) {
      case PlanSpecialization.sprint400m:
        return 165; // ~2:45 min/km sprint pace
      case PlanSpecialization.fiveKm:
        return 220; // ~3:40 min/km
      case PlanSpecialization.tenKmPace:
        return 235; // ~3:55 min/km
      case PlanSpecialization.halfMarathon:
        return 250; // ~4:10 min/km
      case PlanSpecialization.marathon:
        return 270; // ~4:30 min/km
      case PlanSpecialization.strengthBulk:
      case PlanSpecialization.generalFitness:
        return 300; // ~5:00 min/km
    }
  }
}

/// A specific scheduled day inside a training plan.
class PlannedTrainingDay {
  final String id;
  final DateTime date;
  final String dayName; // Pondělí, Úterý...
  final TrainingType trainingType;
  final String title;
  final String description;
  final double? targetDistanceKm;
  final int? targetDurationMinutes;
  final StructuredIntervalWorkout? structuredWorkout;
  final List<ExerciseItem>? strengthExercises;
  final bool isCompleted;

  const PlannedTrainingDay({
    required this.id,
    required this.date,
    required this.dayName,
    required this.trainingType,
    required this.title,
    this.description = '',
    this.targetDistanceKm,
    this.targetDurationMinutes,
    this.structuredWorkout,
    this.strengthExercises,
    this.isCompleted = false,
  });

  bool get isRestDay =>
      trainingType == TrainingType.rest ||
      trainingType == TrainingType.recovery;

  bool get isStrengthDay => trainingType == TrainingType.strength;

  bool get isIntervalDay =>
      trainingType == TrainingType.intervals || structuredWorkout != null;

  PlannedTrainingDay copyWith({
    String? id,
    DateTime? date,
    String? dayName,
    TrainingType? trainingType,
    String? title,
    String? description,
    double? targetDistanceKm,
    int? targetDurationMinutes,
    StructuredIntervalWorkout? structuredWorkout,
    List<ExerciseItem>? strengthExercises,
    bool? isCompleted,
  }) {
    return PlannedTrainingDay(
      id: id ?? this.id,
      date: date ?? this.date,
      dayName: dayName ?? this.dayName,
      trainingType: trainingType ?? this.trainingType,
      title: title ?? this.title,
      description: description ?? this.description,
      targetDistanceKm: targetDistanceKm ?? this.targetDistanceKm,
      targetDurationMinutes:
          targetDurationMinutes ?? this.targetDurationMinutes,
      structuredWorkout: structuredWorkout ?? this.structuredWorkout,
      strengthExercises: strengthExercises ?? this.strengthExercises,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'dayName': dayName,
    'trainingType': trainingType.name,
    'title': title,
    'description': description,
    'targetDistanceKm': targetDistanceKm,
    'targetDurationMinutes': targetDurationMinutes,
    if (structuredWorkout != null)
      'structuredWorkout': structuredWorkout!.toJson(),
    if (strengthExercises != null)
      'strengthExercises': strengthExercises!.map((e) => e.toJson()).toList(),
    'isCompleted': isCompleted,
  };

  factory PlannedTrainingDay.fromJson(Map<String, dynamic> json) {
    return PlannedTrainingDay(
      id:
          json['id'] as String? ??
          'day_${DateTime.now().microsecondsSinceEpoch}',
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : DateTime.now(),
      dayName: json['dayName'] as String? ?? 'Pondělí',
      trainingType: TrainingType.values.firstWhere(
        (t) => t.name == json['trainingType'],
        orElse: () => TrainingType.easyRun,
      ),
      title: json['title'] as String? ?? 'Tréninkový den',
      description: json['description'] as String? ?? '',
      targetDistanceKm: (json['targetDistanceKm'] as num?)?.toDouble(),
      targetDurationMinutes: (json['targetDurationMinutes'] as num?)?.toInt(),
      structuredWorkout: json['structuredWorkout'] != null
          ? StructuredIntervalWorkout.fromJson(
              json['structuredWorkout'] as Map<String, dynamic>,
            )
          : null,
      strengthExercises: (json['strengthExercises'] as List<dynamic>?)
          ?.map((e) => ExerciseItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}

/// A complete scanned and parsed multi-day or multi-week training plan.
class ScannedTrainingPlan {
  final String id;
  final String title;
  final PlanSpecialization specialization;
  final DateTime startDate;
  final List<PlannedTrainingDay> days;
  final String rawOcrText;
  final String coachNotes;

  const ScannedTrainingPlan({
    required this.id,
    required this.title,
    required this.specialization,
    required this.startDate,
    required this.days,
    this.rawOcrText = '',
    this.coachNotes = '',
  });

  /// Total planned running distance across all days in kilometers.
  double get totalRunningKm {
    return days.fold(0.0, (sum, day) {
      if (day.structuredWorkout != null) {
        return sum + day.structuredWorkout!.totalDistanceKm;
      }
      return sum + (day.targetDistanceKm ?? 0.0);
    });
  }

  /// Number of running sessions.
  int get runningSessionsCount {
    return days.where((d) => !d.isRestDay && !d.isStrengthDay).length;
  }

  /// Number of strength sessions.
  int get strengthSessionsCount {
    return days.where((d) => d.isStrengthDay).length;
  }

  /// Number of rest / recovery days.
  int get restDaysCount {
    return days.where((d) => d.isRestDay).length;
  }

  /// Converts the scanned days into one or more [WeeklyPlan] entities grouped by calendar week.
  List<WeeklyPlan> toWeeklyPlans({DateTime? weekStartDate}) {
    if (days.isEmpty) {
      final monday = _mondayOf(weekStartDate ?? startDate);
      return [
        WeeklyPlan(
          id: 'scanned_${monday.millisecondsSinceEpoch}',
          name: title,
          weekStartDate: monday,
          workouts: const [],
          totalPlannedDistance: 0,
          totalPlannedDuration: Duration.zero,
        ),
      ];
    }

    // Group days by the Monday of their week
    final Map<DateTime, List<PlannedWorkout>> weeksMap = {};

    for (final day in days) {
      final monday = _mondayOf(day.date);
      final workout = _dayToPlannedWorkout(day);
      weeksMap.putIfAbsent(monday, () => []).add(workout);
    }

    final sortedWeekStarts = weeksMap.keys.toList()
      ..sort((a, b) => a.compareTo(b));
    final result = <WeeklyPlan>[];

    for (int i = 0; i < sortedWeekStarts.length; i++) {
      final monday = sortedWeekStarts[i];
      final workouts = weeksMap[monday]!;

      // Sort workouts by weekday
      workouts.sort((a, b) => a.day.index.compareTo(b.day.index));

      final totalDist = workouts.fold(
        0.0,
        (sum, w) => sum + (w.plannedDistance ?? 0.0),
      );
      final totalDur = workouts.fold(
        Duration.zero,
        (sum, w) => sum + (w.plannedDuration ?? Duration.zero),
      );

      final weekTitle = sortedWeekStarts.length > 1
          ? '$title - Týden ${i + 1}'
          : title;

      result.add(
        WeeklyPlan(
          id: 'scanned_${monday.millisecondsSinceEpoch}',
          name: weekTitle,
          weekStartDate: monday,
          workouts: workouts,
          totalPlannedDistance: totalDist,
          totalPlannedDuration: totalDur,
        ),
      );
    }

    return result;
  }

  /// Returns the primary (first) weekly plan.
  WeeklyPlan toPrimaryWeeklyPlan({DateTime? weekStartDate}) {
    final plans = toWeeklyPlans(weekStartDate: weekStartDate);
    return plans.first;
  }

  static DateTime _mondayOf(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - 1));
  }

  static PlannedWorkout _dayToPlannedWorkout(PlannedTrainingDay day) {
    // Weekday enum from day.date.weekday (1=Monday ... 7=Sunday)
    final weekdayEnum = WeekDay.values[(day.date.weekday - 1).clamp(0, 6)];

    double? dist = day.targetDistanceKm;
    if (dist == null && day.structuredWorkout != null) {
      dist = day.structuredWorkout!.totalDistanceKm;
    }

    Duration? dur;
    if (day.targetDurationMinutes != null) {
      dur = Duration(minutes: day.targetDurationMinutes!);
    } else if (dist != null && dist > 0) {
      dur = Duration(minutes: (dist * 5.5).round());
    }

    // Convert structured intervals to IntervalSegments
    List<IntervalSegment>? intervalSegments;
    double? targetPaceSeconds;

    if (day.structuredWorkout != null) {
      final workout = day.structuredWorkout!;
      intervalSegments = [];
      for (final block in workout.repeatBlocks) {
        final work = block.workStep;
        final rec = block.recoveryStep;
        if (work != null) {
          final distanceKm = (work.distanceMeters ?? 1000.0) / 1000.0;
          final pace = work.target.secondsPerKm ?? 240;
          final restSec =
              rec?.durationSeconds ?? ((rec?.distanceMeters ?? 200.0) ~/ 2);
          for (int r = 0; r < block.repeatCount; r++) {
            intervalSegments.add(
              IntervalSegment(
                distance: distanceKm,
                paceSeconds: pace,
                restSeconds: restSec > 0 ? restSec : 60,
              ),
            );
          }
          targetPaceSeconds ??= pace.toDouble();
        }
      }
    }

    return PlannedWorkout(
      id: day.id,
      day: weekdayEnum,
      type: day.trainingType,
      title: day.title,
      plannedDistance: dist,
      plannedDuration: dur,
      description: day.description,
      isCompleted: day.isCompleted,
      intervals: intervalSegments,
      targetPaceSeconds: targetPaceSeconds,
    );
  }

  ScannedTrainingPlan copyWith({
    String? id,
    String? title,
    PlanSpecialization? specialization,
    DateTime? startDate,
    List<PlannedTrainingDay>? days,
    String? rawOcrText,
    String? coachNotes,
  }) {
    return ScannedTrainingPlan(
      id: id ?? this.id,
      title: title ?? this.title,
      specialization: specialization ?? this.specialization,
      startDate: startDate ?? this.startDate,
      days: days ?? this.days,
      rawOcrText: rawOcrText ?? this.rawOcrText,
      coachNotes: coachNotes ?? this.coachNotes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'specialization': specialization.name,
    'startDate': startDate.toIso8601String(),
    'days': days.map((d) => d.toJson()).toList(),
    'rawOcrText': rawOcrText,
    'coachNotes': coachNotes,
    'totalRunningKm': totalRunningKm,
    'runningSessionsCount': runningSessionsCount,
    'strengthSessionsCount': strengthSessionsCount,
    'restDaysCount': restDaysCount,
  };

  factory ScannedTrainingPlan.fromJson(Map<String, dynamic> json) {
    return ScannedTrainingPlan(
      id:
          json['id'] as String? ??
          'plan_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Tréninkový plán',
      specialization: PlanSpecialization.values.firstWhere(
        (s) => s.name == json['specialization'],
        orElse: () => PlanSpecialization.tenKmPace,
      ),
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : DateTime.now(),
      days: (json['days'] as List<dynamic>? ?? const [])
          .map((d) => PlannedTrainingDay.fromJson(d as Map<String, dynamic>))
          .toList(),
      rawOcrText: json['rawOcrText'] as String? ?? '',
      coachNotes: json['coachNotes'] as String? ?? '',
    );
  }
}
