import 'user_context.dart';

enum TrainingType {
  rest,
  easyRun,
  tempoRun,
  intervals,
  longRun,
  recovery,
  race,
  strength,
  crossTraining,
}

enum WeekDay { monday, tuesday, wednesday, thursday, friday, saturday, sunday }

extension TrainingTypeExtension on TrainingType {
  String get displayName {
    switch (this) {
      case TrainingType.rest:
        return 'Rest';
      case TrainingType.easyRun:
        return 'Easy Run';
      case TrainingType.tempoRun:
        return 'Tempo Run';
      case TrainingType.intervals:
        return 'Intervals';
      case TrainingType.longRun:
        return 'Long Run';
      case TrainingType.recovery:
        return 'Recovery';
      case TrainingType.race:
        return 'Race';
      case TrainingType.strength:
        return 'Strength';
      case TrainingType.crossTraining:
        return 'Cross Training';
    }
  }

  String get icon {
    switch (this) {
      case TrainingType.rest:
        return '○';
      case TrainingType.easyRun:
        return '●';
      case TrainingType.tempoRun:
        return '◆';
      case TrainingType.intervals:
        return '⚡';
      case TrainingType.longRun:
        return '▲';
      case TrainingType.recovery:
        return '○';
      case TrainingType.race:
        return '★';
      case TrainingType.strength:
        return '♦';
      case TrainingType.crossTraining:
        return '◆';
    }
  }

  String get shortName {
    switch (this) {
      case TrainingType.rest:
        return 'REST';
      case TrainingType.easyRun:
        return 'EASY';
      case TrainingType.tempoRun:
        return 'TEMPO';
      case TrainingType.intervals:
        return 'INT';
      case TrainingType.longRun:
        return 'LONG';
      case TrainingType.recovery:
        return 'RCVY';
      case TrainingType.race:
        return 'RACE';
      case TrainingType.strength:
        return 'GYM';
      case TrainingType.crossTraining:
        return 'XT';
    }
  }
}

extension WeekDayExtension on WeekDay {
  String get shortName {
    switch (this) {
      case WeekDay.monday:
        return 'MON';
      case WeekDay.tuesday:
        return 'TUE';
      case WeekDay.wednesday:
        return 'WED';
      case WeekDay.thursday:
        return 'THU';
      case WeekDay.friday:
        return 'FRI';
      case WeekDay.saturday:
        return 'SAT';
      case WeekDay.sunday:
        return 'SUN';
    }
  }

  String get fullName {
    switch (this) {
      case WeekDay.monday:
        return 'Monday';
      case WeekDay.tuesday:
        return 'Tuesday';
      case WeekDay.wednesday:
        return 'Wednesday';
      case WeekDay.thursday:
        return 'Thursday';
      case WeekDay.friday:
        return 'Friday';
      case WeekDay.saturday:
        return 'Saturday';
      case WeekDay.sunday:
        return 'Sunday';
    }
  }
}

enum CoachDayPart { morning, midday, afternoon, evening }

extension CoachDayPartExtension on CoachDayPart {
  String get displayName {
    switch (this) {
      case CoachDayPart.morning:
        return 'Morning';
      case CoachDayPart.midday:
        return 'Midday';
      case CoachDayPart.afternoon:
        return 'Afternoon';
      case CoachDayPart.evening:
        return 'Evening';
    }
  }

  String get shortLabel {
    switch (this) {
      case CoachDayPart.morning:
        return 'AM';
      case CoachDayPart.midday:
        return 'Mid';
      case CoachDayPart.afternoon:
        return 'PM';
      case CoachDayPart.evening:
        return 'Eve';
    }
  }
}

class CoachDayAvailability {
  final WeekDay day;
  final List<CoachDayPart> parts;

  const CoachDayAvailability({required this.day, required this.parts});

  int get sessionCount => parts.length;

  CoachDayAvailability copyWith({WeekDay? day, List<CoachDayPart>? parts}) {
    return CoachDayAvailability(
      day: day ?? this.day,
      parts: parts ?? this.parts,
    );
  }

  Map<String, dynamic> toJson() => {
    'day': day.index,
    'parts': parts.map((part) => part.index).toList(),
  };

  factory CoachDayAvailability.fromJson(Map<String, dynamic> json) {
    return CoachDayAvailability(
      day: WeekDay.values[json['day'] as int? ?? 0],
      parts: (json['parts'] as List<dynamic>? ?? const [2])
          .map((value) => CoachDayPart.values[value as int])
          .toList(),
    );
  }
}

class IntervalSegment {
  final double distance; // in km
  final int paceSeconds; // seconds per km
  final int restSeconds;

  const IntervalSegment({
    required this.distance,
    required this.paceSeconds,
    this.restSeconds = 60,
  });

  String get paceMinSec {
    final mins = paceSeconds ~/ 60;
    final secs = paceSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  String get durationString {
    final distMinutes = (distance * paceSeconds / 60).round();
    final mins = distMinutes ~/ 60;
    final secs = distMinutes % 60;
    return '${mins}m ${secs}s';
  }

  Map<String, dynamic> toJson() => {
    'distance': distance,
    'paceSeconds': paceSeconds,
    'restSeconds': restSeconds,
  };

  factory IntervalSegment.fromJson(Map<String, dynamic> json) =>
      IntervalSegment(
        distance: (json['distance'] as num).toDouble(),
        paceSeconds: json['paceSeconds'] as int,
        restSeconds: json['restSeconds'] as int? ?? 60,
      );
}

class WorkoutReview {
  final double? actualDistance;
  final Duration? actualDuration;
  final int? avgHeartRate;
  final int? maxHeartRate;
  final String? whatWentWell;
  final String? whatDidntWork;
  final String? lessonsLearned;
  final int? perceivedEffort; // 1-10
  final DateTime? completedAt;

  WorkoutReview({
    this.actualDistance,
    this.actualDuration,
    this.avgHeartRate,
    this.maxHeartRate,
    this.whatWentWell,
    this.whatDidntWork,
    this.lessonsLearned,
    this.perceivedEffort,
    this.completedAt,
  });

  Map<String, dynamic> toJson() => {
    'actualDistance': actualDistance,
    'actualDuration': actualDuration?.inSeconds,
    'avgHeartRate': avgHeartRate,
    'maxHeartRate': maxHeartRate,
    'whatWentWell': whatWentWell,
    'whatDidntWork': whatDidntWork,
    'lessonsLearned': lessonsLearned,
    'perceivedEffort': perceivedEffort,
    'completedAt': completedAt?.toIso8601String(),
  };

  factory WorkoutReview.fromJson(Map<String, dynamic> json) => WorkoutReview(
    actualDistance: json['actualDistance'] != null
        ? (json['actualDistance'] as num).toDouble()
        : null,
    actualDuration: json['actualDuration'] != null
        ? Duration(seconds: json['actualDuration'] as int)
        : null,
    avgHeartRate: json['avgHeartRate'] as int?,
    maxHeartRate: json['maxHeartRate'] as int?,
    whatWentWell: json['whatWentWell'] as String?,
    whatDidntWork: json['whatDidntWork'] as String?,
    lessonsLearned: json['lessonsLearned'] as String?,
    perceivedEffort: json['perceivedEffort'] as int?,
    completedAt: json['completedAt'] != null
        ? DateTime.parse(json['completedAt'] as String)
        : null,
  );
}

class PlannedWorkout {
  final String id;
  final WeekDay day;
  final TrainingType type;
  final String title;
  final double? plannedDistance;
  final Duration? plannedDuration;
  final int? paceZone;
  final int? hrZone;
  final String? description;
  final bool isCompleted;
  final String? actualSessionId;
  final List<IntervalSegment>? intervals;
  final double? targetPaceSeconds; // seconds per km
  final WorkoutReview? review;

  PlannedWorkout({
    required this.id,
    required this.day,
    required this.type,
    required this.title,
    this.plannedDistance,
    this.plannedDuration,
    this.paceZone,
    this.hrZone,
    this.description,
    this.isCompleted = false,
    this.actualSessionId,
    this.intervals,
    this.targetPaceSeconds,
    this.review,
  });

  String get formattedTargetPace {
    if (targetPaceSeconds == null) return '-';
    final mins = targetPaceSeconds! ~/ 60;
    final secs = (targetPaceSeconds! % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  PlannedWorkout copyWith({
    String? id,
    WeekDay? day,
    TrainingType? type,
    String? title,
    double? plannedDistance,
    Duration? plannedDuration,
    int? paceZone,
    int? hrZone,
    String? description,
    bool? isCompleted,
    String? actualSessionId,
    List<IntervalSegment>? intervals,
    double? targetPaceSeconds,
    WorkoutReview? review,
  }) {
    return PlannedWorkout(
      id: id ?? this.id,
      day: day ?? this.day,
      type: type ?? this.type,
      title: title ?? this.title,
      plannedDistance: plannedDistance ?? this.plannedDistance,
      plannedDuration: plannedDuration ?? this.plannedDuration,
      paceZone: paceZone ?? this.paceZone,
      hrZone: hrZone ?? this.hrZone,
      description: description ?? this.description,
      isCompleted: isCompleted ?? this.isCompleted,
      actualSessionId: actualSessionId ?? this.actualSessionId,
      intervals: intervals ?? this.intervals,
      targetPaceSeconds: targetPaceSeconds ?? this.targetPaceSeconds,
      review: review ?? this.review,
    );
  }

  factory PlannedWorkout.fromJson(Map<String, dynamic> json) {
    return PlannedWorkout(
      id: json['id'] as String,
      day: WeekDay.values[json['day'] as int],
      type: TrainingType.values[json['type'] as int],
      title: json['title'] as String,
      plannedDistance: json['plannedDistance'] != null
          ? (json['plannedDistance'] as num).toDouble()
          : null,
      plannedDuration: json['plannedDuration'] != null
          ? Duration(seconds: json['plannedDuration'] as int)
          : null,
      paceZone: json['paceZone'] as int?,
      hrZone: json['hrZone'] as int?,
      description: json['description'] as String?,
      isCompleted: json['isCompleted'] as bool? ?? false,
      actualSessionId: json['actualSessionId'] as String?,
      intervals: json['intervals'] != null
          ? WeeklyPlan._parseIntervalSegments(json['intervals'])
          : null,
      targetPaceSeconds: json['targetPaceSeconds'] != null
          ? (json['targetPaceSeconds'] as num).toDouble()
          : null,
      review: json['review'] != null
          ? WorkoutReview.fromJson(json['review'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'day': day.index,
      'type': type.index,
      'title': title,
      'plannedDistance': plannedDistance,
      'plannedDuration': plannedDuration?.inSeconds,
      'paceZone': paceZone,
      'hrZone': hrZone,
      'description': description,
      'isCompleted': isCompleted,
      'actualSessionId': actualSessionId,
      'intervals': intervals?.map((i) => i.toJson()).toList(),
      'targetPaceSeconds': targetPaceSeconds,
      'review': review?.toJson(),
    };
  }
}

class WeeklyPlan {
  final String id;
  final String name;
  final DateTime weekStartDate;
  final List<PlannedWorkout> workouts;
  final double totalPlannedDistance;
  final Duration totalPlannedDuration;

  WeeklyPlan({
    required this.id,
    required this.name,
    required this.weekStartDate,
    required this.workouts,
    required this.totalPlannedDistance,
    required this.totalPlannedDuration,
  });

  double get totalActualDistance {
    double total = 0;
    for (final w in workouts) {
      if (w.isCompleted && w.review?.actualDistance != null) {
        total += w.review!.actualDistance!;
      }
    }
    return total;
  }

  Duration get totalActualDuration {
    Duration total = Duration.zero;
    for (final w in workouts) {
      if (w.isCompleted && w.review?.actualDuration != null) {
        total += w.review!.actualDuration!;
      }
    }
    return total;
  }

  WeeklyPlan copyWith({
    String? id,
    String? name,
    DateTime? weekStartDate,
    List<PlannedWorkout>? workouts,
    double? totalPlannedDistance,
    Duration? totalPlannedDuration,
  }) {
    return WeeklyPlan(
      id: id ?? this.id,
      name: name ?? this.name,
      weekStartDate: weekStartDate ?? this.weekStartDate,
      workouts: workouts ?? this.workouts,
      totalPlannedDistance: totalPlannedDistance ?? this.totalPlannedDistance,
      totalPlannedDuration: totalPlannedDuration ?? this.totalPlannedDuration,
    );
  }

  factory WeeklyPlan.fromJson(Map<String, dynamic> json) {
    return WeeklyPlan(
      id: json['id'] as String,
      name: json['name'] as String,
      weekStartDate: DateTime.parse(json['weekStartDate'] as String),
      workouts: _parseWorkouts(json['workouts']),
      totalPlannedDistance: (json['totalPlannedDistance'] as num).toDouble(),
      totalPlannedDuration: Duration(
        seconds: json['totalPlannedDuration'] as int,
      ),
    );
  }

  static List<IntervalSegment> _parseIntervalSegments(dynamic value) {
    if (value is! List) return <IntervalSegment>[];
    return value
        .whereType<Map>()
        .map((i) => IntervalSegment.fromJson(Map<String, dynamic>.from(i)))
        .toList();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'weekStartDate': weekStartDate.toIso8601String(),
      'workouts': workouts.map((w) => w.toJson()).toList(),
      'totalPlannedDistance': totalPlannedDistance,
      'totalPlannedDuration': totalPlannedDuration.inSeconds,
    };
  }

  static List<PlannedWorkout> _parseWorkouts(dynamic value) {
    if (value is! List) return <PlannedWorkout>[];
    return value
        .whereType<Map>()
        .map((w) => PlannedWorkout.fromJson(Map<String, dynamic>.from(w)))
        .toList();
  }
}

enum CoachDiscipline { running, cycling, hybrid }

enum CoachLevel { beginner, developing, advanced, elite }

enum CoachGoal {
  consistency,
  specialist400m,
  specialist800m,
  specialist1500m,
  specialist3000m,
  first5k,
  faster5k,
  faster10k,
  halfMarathon,
  marathon,
  ultra,
  bikeBase,
  granFondo,
  climbingBlock,
  duathlon,
  returnToSport,
}

enum CoachFocusArea {
  aerobicBase,
  threshold,
  vo2max,
  durability,
  raceSpecific,
  hills,
  strength,
  recovery,
}

enum CoachIntensityModel {
  conservative,
  polarized,
  pyramidal,
  thresholdFocused,
}

enum CoachEventTier { a, b, c }

enum CoachEventVenue { indoor, outdoor, mixed }

enum CoachEventSurface { track, road, trail, grass, mixed }

enum CoachPhase { reset, base, build, peak, taper, race, transition }

enum CoachStrain { off, low, moderate, high, peak }

extension CoachDisciplineExtension on CoachDiscipline {
  String get displayName {
    switch (this) {
      case CoachDiscipline.running:
        return 'Running';
      case CoachDiscipline.cycling:
        return 'Cycling';
      case CoachDiscipline.hybrid:
        return 'Run + Bike';
    }
  }
}

extension CoachLevelExtension on CoachLevel {
  String get displayName {
    switch (this) {
      case CoachLevel.beginner:
        return 'Beginner';
      case CoachLevel.developing:
        return 'Developing';
      case CoachLevel.advanced:
        return 'Advanced';
      case CoachLevel.elite:
        return 'Elite';
    }
  }
}

extension CoachGoalExtension on CoachGoal {
  String get displayName {
    switch (this) {
      case CoachGoal.consistency:
        return 'Consistency';
      case CoachGoal.specialist400m:
        return '400 m';
      case CoachGoal.specialist800m:
        return '800 m';
      case CoachGoal.specialist1500m:
        return '1500 m';
      case CoachGoal.specialist3000m:
        return '3000 m';
      case CoachGoal.first5k:
        return 'First 5K';
      case CoachGoal.faster5k:
        return 'Faster 5K';
      case CoachGoal.faster10k:
        return 'Faster 10K';
      case CoachGoal.halfMarathon:
        return 'Half Marathon';
      case CoachGoal.marathon:
        return 'Marathon';
      case CoachGoal.ultra:
        return 'Ultra Distance';
      case CoachGoal.bikeBase:
        return 'Bike Base';
      case CoachGoal.granFondo:
        return 'Gran Fondo';
      case CoachGoal.climbingBlock:
        return 'Climbing Block';
      case CoachGoal.duathlon:
        return 'Duathlon';
      case CoachGoal.returnToSport:
        return 'Return To Sport';
    }
  }
}

extension CoachFocusAreaExtension on CoachFocusArea {
  String get displayName {
    switch (this) {
      case CoachFocusArea.aerobicBase:
        return 'Aerobic base';
      case CoachFocusArea.threshold:
        return 'Threshold';
      case CoachFocusArea.vo2max:
        return 'VO2max';
      case CoachFocusArea.durability:
        return 'Durability';
      case CoachFocusArea.raceSpecific:
        return 'Race specific';
      case CoachFocusArea.hills:
        return 'Hills';
      case CoachFocusArea.strength:
        return 'Strength';
      case CoachFocusArea.recovery:
        return 'Recovery';
    }
  }
}

extension CoachIntensityModelExtension on CoachIntensityModel {
  String get displayName {
    switch (this) {
      case CoachIntensityModel.conservative:
        return 'Conservative';
      case CoachIntensityModel.polarized:
        return 'Polarized';
      case CoachIntensityModel.pyramidal:
        return 'Pyramidal';
      case CoachIntensityModel.thresholdFocused:
        return 'Threshold focused';
    }
  }
}

extension CoachEventTierExtension on CoachEventTier {
  String get displayName {
    switch (this) {
      case CoachEventTier.a:
        return 'A race';
      case CoachEventTier.b:
        return 'B race';
      case CoachEventTier.c:
        return 'C race';
    }
  }
}

extension CoachEventVenueExtension on CoachEventVenue {
  String get displayName {
    switch (this) {
      case CoachEventVenue.indoor:
        return 'Indoor';
      case CoachEventVenue.outdoor:
        return 'Outdoor';
      case CoachEventVenue.mixed:
        return 'Mixed';
    }
  }
}

extension CoachEventSurfaceExtension on CoachEventSurface {
  String get displayName {
    switch (this) {
      case CoachEventSurface.track:
        return 'Track';
      case CoachEventSurface.road:
        return 'Road';
      case CoachEventSurface.trail:
        return 'Trail';
      case CoachEventSurface.grass:
        return 'Grass';
      case CoachEventSurface.mixed:
        return 'Mixed';
    }
  }
}

extension CoachPhaseExtension on CoachPhase {
  String get displayName {
    switch (this) {
      case CoachPhase.reset:
        return 'Reset';
      case CoachPhase.base:
        return 'Base';
      case CoachPhase.build:
        return 'Build';
      case CoachPhase.peak:
        return 'Peak';
      case CoachPhase.taper:
        return 'Taper';
      case CoachPhase.race:
        return 'Race';
      case CoachPhase.transition:
        return 'Transition';
    }
  }
}

extension CoachStrainExtension on CoachStrain {
  String get displayName {
    switch (this) {
      case CoachStrain.off:
        return 'Off';
      case CoachStrain.low:
        return 'Low';
      case CoachStrain.moderate:
        return 'Moderate';
      case CoachStrain.high:
        return 'High';
      case CoachStrain.peak:
        return 'Peak';
    }
  }
}

class CoachAthleteProfile {
  final String athleteName;
  final CoachDiscipline discipline;
  final CoachLevel level;
  final CoachGoal goal;
  final CoachIntensityModel intensityModel;
  final List<CoachFocusArea> focusAreas;
  final int runningDaysPerWeek;
  final int cyclingDaysPerWeek;
  final int strengthDaysPerWeek;
  final double currentWeeklyRunKm;
  final double currentWeeklyRideHours;
  final double longestRunKm;
  final double longestRideHours;
  final WeekDay workoutDayOne;
  final WeekDay workoutDayTwo;
  final WeekDay longSessionDay;
  final WeekDay restDay;
  final bool injurySensitive;
  final List<CoachDayAvailability> weeklyAvailability;
  final DateTime? targetDate;
  final String? targetEventName;
  final List<CoachTargetEvent> targetEvents;

  const CoachAthleteProfile({
    required this.athleteName,
    required this.discipline,
    required this.level,
    required this.goal,
    required this.intensityModel,
    required this.focusAreas,
    required this.runningDaysPerWeek,
    required this.cyclingDaysPerWeek,
    required this.strengthDaysPerWeek,
    required this.currentWeeklyRunKm,
    required this.currentWeeklyRideHours,
    required this.longestRunKm,
    required this.longestRideHours,
    required this.workoutDayOne,
    required this.workoutDayTwo,
    required this.longSessionDay,
    required this.restDay,
    required this.injurySensitive,
    required this.weeklyAvailability,
    this.targetDate,
    this.targetEventName,
    this.targetEvents = const [],
  });

  CoachAthleteProfile copyWith({
    String? athleteName,
    CoachDiscipline? discipline,
    CoachLevel? level,
    CoachGoal? goal,
    CoachIntensityModel? intensityModel,
    List<CoachFocusArea>? focusAreas,
    int? runningDaysPerWeek,
    int? cyclingDaysPerWeek,
    int? strengthDaysPerWeek,
    double? currentWeeklyRunKm,
    double? currentWeeklyRideHours,
    double? longestRunKm,
    double? longestRideHours,
    WeekDay? workoutDayOne,
    WeekDay? workoutDayTwo,
    WeekDay? longSessionDay,
    WeekDay? restDay,
    bool? injurySensitive,
    List<CoachDayAvailability>? weeklyAvailability,
    DateTime? targetDate,
    String? targetEventName,
    List<CoachTargetEvent>? targetEvents,
    bool clearTargetDate = false,
    bool clearTargetEventName = false,
  }) {
    return CoachAthleteProfile(
      athleteName: athleteName ?? this.athleteName,
      discipline: discipline ?? this.discipline,
      level: level ?? this.level,
      goal: goal ?? this.goal,
      intensityModel: intensityModel ?? this.intensityModel,
      focusAreas: focusAreas ?? this.focusAreas,
      runningDaysPerWeek: runningDaysPerWeek ?? this.runningDaysPerWeek,
      cyclingDaysPerWeek: cyclingDaysPerWeek ?? this.cyclingDaysPerWeek,
      strengthDaysPerWeek: strengthDaysPerWeek ?? this.strengthDaysPerWeek,
      currentWeeklyRunKm: currentWeeklyRunKm ?? this.currentWeeklyRunKm,
      currentWeeklyRideHours:
          currentWeeklyRideHours ?? this.currentWeeklyRideHours,
      longestRunKm: longestRunKm ?? this.longestRunKm,
      longestRideHours: longestRideHours ?? this.longestRideHours,
      workoutDayOne: workoutDayOne ?? this.workoutDayOne,
      workoutDayTwo: workoutDayTwo ?? this.workoutDayTwo,
      longSessionDay: longSessionDay ?? this.longSessionDay,
      restDay: restDay ?? this.restDay,
      injurySensitive: injurySensitive ?? this.injurySensitive,
      weeklyAvailability: weeklyAvailability ?? this.weeklyAvailability,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      targetEventName: clearTargetEventName
          ? null
          : (targetEventName ?? this.targetEventName),
      targetEvents: targetEvents ?? this.targetEvents,
    );
  }

  Map<String, dynamic> toJson() => {
    'athleteName': athleteName,
    'discipline': discipline.index,
    'level': level.index,
    'goal': goal.index,
    'intensityModel': intensityModel.index,
    'focusAreas': focusAreas.map((area) => area.index).toList(),
    'runningDaysPerWeek': runningDaysPerWeek,
    'cyclingDaysPerWeek': cyclingDaysPerWeek,
    'strengthDaysPerWeek': strengthDaysPerWeek,
    'currentWeeklyRunKm': currentWeeklyRunKm,
    'currentWeeklyRideHours': currentWeeklyRideHours,
    'longestRunKm': longestRunKm,
    'longestRideHours': longestRideHours,
    'workoutDayOne': workoutDayOne.index,
    'workoutDayTwo': workoutDayTwo.index,
    'longSessionDay': longSessionDay.index,
    'restDay': restDay.index,
    'injurySensitive': injurySensitive,
    'weeklyAvailability': weeklyAvailability
        .map((day) => day.toJson())
        .toList(),
    'targetDate': targetDate?.toIso8601String(),
    'targetEventName': targetEventName,
    'targetEvents': targetEvents.map((event) => event.toJson()).toList(),
  };

  factory CoachAthleteProfile.fromJson(Map<String, dynamic> json) {
    return CoachAthleteProfile(
      athleteName: json['athleteName'] as String? ?? 'Athlete',
      discipline: CoachDiscipline.values[json['discipline'] as int? ?? 0],
      level: CoachLevel.values[json['level'] as int? ?? 0],
      goal: CoachGoal.values[json['goal'] as int? ?? 0],
      intensityModel:
          CoachIntensityModel.values[json['intensityModel'] as int? ?? 1],
      focusAreas: (json['focusAreas'] as List<dynamic>? ?? const [0, 6])
          .map((value) => CoachFocusArea.values[value as int])
          .toList(),
      runningDaysPerWeek: json['runningDaysPerWeek'] as int? ?? 4,
      cyclingDaysPerWeek: json['cyclingDaysPerWeek'] as int? ?? 1,
      strengthDaysPerWeek: json['strengthDaysPerWeek'] as int? ?? 2,
      currentWeeklyRunKm:
          (json['currentWeeklyRunKm'] as num?)?.toDouble() ?? 35,
      currentWeeklyRideHours:
          (json['currentWeeklyRideHours'] as num?)?.toDouble() ?? 2.5,
      longestRunKm: (json['longestRunKm'] as num?)?.toDouble() ?? 14,
      longestRideHours: (json['longestRideHours'] as num?)?.toDouble() ?? 2.0,
      workoutDayOne: WeekDay.values[json['workoutDayOne'] as int? ?? 1],
      workoutDayTwo: WeekDay.values[json['workoutDayTwo'] as int? ?? 3],
      longSessionDay: WeekDay.values[json['longSessionDay'] as int? ?? 5],
      restDay: WeekDay.values[json['restDay'] as int? ?? 0],
      injurySensitive: json['injurySensitive'] as bool? ?? false,
      weeklyAvailability:
          (json['weeklyAvailability'] as List<dynamic>?)
              ?.map(
                (value) => CoachDayAvailability.fromJson(
                  value as Map<String, dynamic>,
                ),
              )
              .toList() ??
          const [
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
      targetEvents:
          (json['targetEvents'] as List<dynamic>?)
              ?.map(
                (value) =>
                    CoachTargetEvent.fromJson(value as Map<String, dynamic>),
              )
              .toList() ??
          (json['targetDate'] != null
              ? [
                  CoachTargetEvent(
                    name: json['targetEventName'] as String? ?? 'Target event',
                    date:
                        DateTime.tryParse(json['targetDate'] as String) ??
                        DateTime.now(),
                  ),
                ]
              : const []),
      targetDate: json['targetDate'] != null
          ? DateTime.tryParse(json['targetDate'] as String)
          : null,
      targetEventName: json['targetEventName'] as String?,
    );
  }
}

class CoachTargetEvent {
  final String name;
  final DateTime date;
  final bool isPriority;
  final CoachEventTier tier;
  final String? disciplineLabel;
  final String? notes;
  final CoachEventVenue venue;
  final CoachEventSurface surface;
  final int travelDaysBefore;

  const CoachTargetEvent({
    required this.name,
    required this.date,
    this.isPriority = true,
    this.tier = CoachEventTier.a,
    this.disciplineLabel,
    this.notes,
    this.venue = CoachEventVenue.outdoor,
    this.surface = CoachEventSurface.track,
    this.travelDaysBefore = 0,
  });

  CoachTargetEvent copyWith({
    String? name,
    DateTime? date,
    bool? isPriority,
    CoachEventTier? tier,
    String? disciplineLabel,
    String? notes,
    CoachEventVenue? venue,
    CoachEventSurface? surface,
    int? travelDaysBefore,
  }) {
    return CoachTargetEvent(
      name: name ?? this.name,
      date: date ?? this.date,
      isPriority: isPriority ?? this.isPriority,
      tier: tier ?? this.tier,
      disciplineLabel: disciplineLabel ?? this.disciplineLabel,
      notes: notes ?? this.notes,
      venue: venue ?? this.venue,
      surface: surface ?? this.surface,
      travelDaysBefore: travelDaysBefore ?? this.travelDaysBefore,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'date': date.toIso8601String(),
    'isPriority': isPriority,
    'tier': tier.index,
    'disciplineLabel': disciplineLabel,
    'notes': notes,
    'venue': venue.index,
    'surface': surface.index,
    'travelDaysBefore': travelDaysBefore,
  };

  factory CoachTargetEvent.fromJson(Map<String, dynamic> json) {
    return CoachTargetEvent(
      name: json['name'] as String? ?? 'Target event',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      isPriority: json['isPriority'] as bool? ?? true,
      tier:
          CoachEventTier.values[(json['tier'] as int?)?.clamp(
                0,
                CoachEventTier.values.length - 1,
              ) ??
              0],
      disciplineLabel: json['disciplineLabel'] as String?,
      notes: json['notes'] as String?,
      venue:
          CoachEventVenue.values[(json['venue'] as int?)?.clamp(
                0,
                CoachEventVenue.values.length - 1,
              ) ??
              CoachEventVenue.outdoor.index],
      surface:
          CoachEventSurface.values[(json['surface'] as int?)?.clamp(
                0,
                CoachEventSurface.values.length - 1,
              ) ??
              CoachEventSurface.track.index],
      travelDaysBefore: json['travelDaysBefore'] as int? ?? 0,
    );
  }
}

class CoachIntensityDistribution {
  final int low;
  final int moderate;
  final int high;

  const CoachIntensityDistribution({
    required this.low,
    required this.moderate,
    required this.high,
  });
}

class CoachInsight {
  final String label;
  final String value;
  final String detail;

  const CoachInsight({
    required this.label,
    required this.value,
    required this.detail,
  });
}

class CoachConnectedSnapshot {
  final String athleteName;
  final int recentSessions;
  final int consistencyDays;
  final int readinessScore;
  final int fatigueScore;
  final int acuteLoad;
  final int chronicLoad;
  final int maxHeartRate;
  final double recentRunKm;
  final double recentRideHours;
  final double? thresholdPaceSeconds;
  final int? runningCriticalPower;
  final int? cyclingFtp;
  final String? easyHrRange;
  final String? thresholdHrRange;
  final String? easyPaceRange;
  final String? thresholdPaceRange;
  final String? runningEasyPowerRange;
  final String? runningThresholdPowerRange;
  final String? cyclingEndurancePowerRange;
  final String? cyclingThresholdPowerRange;
  final bool hasPowerData;
  final bool hasHeartRateData;
  final bool hasSyncedData;
  final String primarySource;
  final CoachDiscipline detectedDiscipline;
  final int nutritionScore;
  final int hydrationScore;
  final double proteinTargetHitPercent;
  final double carbTargetHitPercent;
  final double hydrationTargetHitPercent;
  final String? predictedRace;
  final String? predictedRaceTime;
  final String? goalPace;
  final DateTime? lastDataChangeAt;
  final String? lastReplanReason;
  final String summary;
  final UserContext userContext;

  const CoachConnectedSnapshot({
    required this.athleteName,
    required this.recentSessions,
    required this.consistencyDays,
    required this.readinessScore,
    required this.fatigueScore,
    required this.acuteLoad,
    required this.chronicLoad,
    required this.maxHeartRate,
    required this.recentRunKm,
    required this.recentRideHours,
    required this.thresholdPaceSeconds,
    required this.runningCriticalPower,
    required this.cyclingFtp,
    required this.easyHrRange,
    required this.thresholdHrRange,
    required this.easyPaceRange,
    required this.thresholdPaceRange,
    required this.runningEasyPowerRange,
    required this.runningThresholdPowerRange,
    required this.cyclingEndurancePowerRange,
    required this.cyclingThresholdPowerRange,
    required this.hasPowerData,
    required this.hasHeartRateData,
    required this.hasSyncedData,
    required this.primarySource,
    required this.detectedDiscipline,
    required this.nutritionScore,
    required this.hydrationScore,
    required this.proteinTargetHitPercent,
    required this.carbTargetHitPercent,
    required this.hydrationTargetHitPercent,
    required this.predictedRace,
    required this.predictedRaceTime,
    required this.goalPace,
    required this.lastDataChangeAt,
    required this.lastReplanReason,
    required this.summary,
    required this.userContext,
  });

  CoachConnectedSnapshot copyWith({
    String? athleteName,
    int? recentSessions,
    int? consistencyDays,
    int? readinessScore,
    int? fatigueScore,
    int? acuteLoad,
    int? chronicLoad,
    int? maxHeartRate,
    double? recentRunKm,
    double? recentRideHours,
    double? thresholdPaceSeconds,
    int? runningCriticalPower,
    int? cyclingFtp,
    String? easyHrRange,
    String? thresholdHrRange,
    String? easyPaceRange,
    String? thresholdPaceRange,
    String? runningEasyPowerRange,
    String? runningThresholdPowerRange,
    String? cyclingEndurancePowerRange,
    String? cyclingThresholdPowerRange,
    bool? hasPowerData,
    bool? hasHeartRateData,
    bool? hasSyncedData,
    String? primarySource,
    CoachDiscipline? detectedDiscipline,
    int? nutritionScore,
    int? hydrationScore,
    double? proteinTargetHitPercent,
    double? carbTargetHitPercent,
    double? hydrationTargetHitPercent,
    String? predictedRace,
    String? predictedRaceTime,
    String? goalPace,
    DateTime? lastDataChangeAt,
    String? lastReplanReason,
    String? summary,
    UserContext? userContext,
  }) {
    return CoachConnectedSnapshot(
      athleteName: athleteName ?? this.athleteName,
      recentSessions: recentSessions ?? this.recentSessions,
      consistencyDays: consistencyDays ?? this.consistencyDays,
      readinessScore: readinessScore ?? this.readinessScore,
      fatigueScore: fatigueScore ?? this.fatigueScore,
      acuteLoad: acuteLoad ?? this.acuteLoad,
      chronicLoad: chronicLoad ?? this.chronicLoad,
      maxHeartRate: maxHeartRate ?? this.maxHeartRate,
      recentRunKm: recentRunKm ?? this.recentRunKm,
      recentRideHours: recentRideHours ?? this.recentRideHours,
      thresholdPaceSeconds: thresholdPaceSeconds ?? this.thresholdPaceSeconds,
      runningCriticalPower: runningCriticalPower ?? this.runningCriticalPower,
      cyclingFtp: cyclingFtp ?? this.cyclingFtp,
      easyHrRange: easyHrRange ?? this.easyHrRange,
      thresholdHrRange: thresholdHrRange ?? this.thresholdHrRange,
      easyPaceRange: easyPaceRange ?? this.easyPaceRange,
      thresholdPaceRange: thresholdPaceRange ?? this.thresholdPaceRange,
      runningEasyPowerRange:
          runningEasyPowerRange ?? this.runningEasyPowerRange,
      runningThresholdPowerRange:
          runningThresholdPowerRange ?? this.runningThresholdPowerRange,
      cyclingEndurancePowerRange:
          cyclingEndurancePowerRange ?? this.cyclingEndurancePowerRange,
      cyclingThresholdPowerRange:
          cyclingThresholdPowerRange ?? this.cyclingThresholdPowerRange,
      hasPowerData: hasPowerData ?? this.hasPowerData,
      hasHeartRateData: hasHeartRateData ?? this.hasHeartRateData,
      hasSyncedData: hasSyncedData ?? this.hasSyncedData,
      primarySource: primarySource ?? this.primarySource,
      detectedDiscipline: detectedDiscipline ?? this.detectedDiscipline,
      nutritionScore: nutritionScore ?? this.nutritionScore,
      hydrationScore: hydrationScore ?? this.hydrationScore,
      proteinTargetHitPercent:
          proteinTargetHitPercent ?? this.proteinTargetHitPercent,
      carbTargetHitPercent: carbTargetHitPercent ?? this.carbTargetHitPercent,
      hydrationTargetHitPercent:
          hydrationTargetHitPercent ?? this.hydrationTargetHitPercent,
      predictedRace: predictedRace ?? this.predictedRace,
      predictedRaceTime: predictedRaceTime ?? this.predictedRaceTime,
      goalPace: goalPace ?? this.goalPace,
      lastDataChangeAt: lastDataChangeAt ?? this.lastDataChangeAt,
      lastReplanReason: lastReplanReason ?? this.lastReplanReason,
      summary: summary ?? this.summary,
      userContext: userContext ?? this.userContext,
    );
  }
}

class CoachKnowledgeNote {
  final String title;
  final String body;

  const CoachKnowledgeNote({required this.title, required this.body});
}

enum CoachRecommendationAction { execute, reduce, swap, recover }

extension CoachRecommendationActionExtension on CoachRecommendationAction {
  String get displayName {
    switch (this) {
      case CoachRecommendationAction.execute:
        return 'Execute';
      case CoachRecommendationAction.reduce:
        return 'Reduce';
      case CoachRecommendationAction.swap:
        return 'Swap';
      case CoachRecommendationAction.recover:
        return 'Recover';
    }
  }
}

class CoachDailyCheckIn {
  final DateTime date;
  final int sleepQuality;
  final int soreness;
  final int stress;
  final int motivation;
  final bool hasPain;
  final bool feelsIll;
  final String? note;

  const CoachDailyCheckIn({
    required this.date,
    required this.sleepQuality,
    required this.soreness,
    required this.stress,
    required this.motivation,
    required this.hasPain,
    required this.feelsIll,
    this.note,
  });

  int get readinessAdjustment {
    var value = 0;
    value += (sleepQuality - 3) * 6;
    value -= (soreness - 3) * 5;
    value -= (stress - 3) * 5;
    value += (motivation - 3) * 4;
    if (hasPain) value -= 14;
    if (feelsIll) value -= 22;
    return value;
  }

  int get fatigueAdjustment {
    var value = 0;
    value -= (sleepQuality - 3) * 3;
    value += (soreness - 3) * 5;
    value += (stress - 3) * 4;
    value -= (motivation - 3) * 2;
    if (hasPain) value += 10;
    if (feelsIll) value += 18;
    return value;
  }

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'sleepQuality': sleepQuality,
    'soreness': soreness,
    'stress': stress,
    'motivation': motivation,
    'hasPain': hasPain,
    'feelsIll': feelsIll,
    'note': note,
  };

  factory CoachDailyCheckIn.fromJson(Map<String, dynamic> json) {
    return CoachDailyCheckIn(
      date: DateTime.parse(json['date'] as String),
      sleepQuality: json['sleepQuality'] as int? ?? 3,
      soreness: json['soreness'] as int? ?? 3,
      stress: json['stress'] as int? ?? 3,
      motivation: json['motivation'] as int? ?? 3,
      hasPain: json['hasPain'] as bool? ?? false,
      feelsIll: json['feelsIll'] as bool? ?? false,
      note: json['note'] as String?,
    );
  }
}

class CoachTodayRecommendation {
  final DateTime focusDate;
  final CoachRecommendationAction action;
  final int effectiveReadiness;
  final int effectiveFatigue;
  final String headline;
  final String summary;
  final List<String> adjustments;
  final List<String> athleteSignals;

  const CoachTodayRecommendation({
    required this.focusDate,
    required this.action,
    required this.effectiveReadiness,
    required this.effectiveFatigue,
    required this.headline,
    required this.summary,
    required this.adjustments,
    required this.athleteSignals,
  });
}

class CoachWeekExecutionSummary {
  final int completedCount;
  final int totalCount;
  final int reviewedCount;
  final int skippedCount;
  final int executionScore;
  final double completionRate;
  final double reviewRate;
  final double? averagePerceivedEffort;
  final Duration actualDuration;
  final Duration plannedDuration;
  final double actualDistance;
  final double plannedDistance;

  const CoachWeekExecutionSummary({
    required this.completedCount,
    required this.totalCount,
    required this.reviewedCount,
    required this.skippedCount,
    required this.executionScore,
    required this.completionRate,
    required this.reviewRate,
    required this.averagePerceivedEffort,
    required this.actualDuration,
    required this.plannedDuration,
    required this.actualDistance,
    required this.plannedDistance,
  });
}

class CoachRaceStrategy {
  final String eventLabel;
  final String? eventMeta;
  final String outcomeBand;
  final String pacingHeadline;
  final List<String> splitCues;
  final List<String> checklist;
  final List<String> seasonContext;

  const CoachRaceStrategy({
    required this.eventLabel,
    required this.eventMeta,
    required this.outcomeBand,
    required this.pacingHeadline,
    required this.splitCues,
    required this.checklist,
    required this.seasonContext,
  });
}

class CoachSeasonRoadmapItem {
  final String title;
  final String subtitle;
  final String phaseIntent;
  final String timing;

  const CoachSeasonRoadmapItem({
    required this.title,
    required this.subtitle,
    required this.phaseIntent,
    required this.timing,
  });
}

class CoachSeasonRoadmap {
  final String headline;
  final List<String> seasonPrinciples;
  final List<CoachSeasonRoadmapItem> items;

  const CoachSeasonRoadmap({
    required this.headline,
    required this.seasonPrinciples,
    required this.items,
  });
}

class CoachNutritionIntervention {
  final String headline;
  final String summary;
  final List<String> actions;

  const CoachNutritionIntervention({
    required this.headline,
    required this.summary,
    required this.actions,
  });
}

class CoachRecoveryProtocol {
  final String headline;
  final String summary;
  final List<String> actions;

  const CoachRecoveryProtocol({
    required this.headline,
    required this.summary,
    required this.actions,
  });
}

class CoachFallbackOption {
  final String title;
  final String description;

  const CoachFallbackOption({required this.title, required this.description});
}

class CoachTransparencySnapshot {
  final int confidenceScore;
  final String confidenceLabel;
  final List<String> dataInputs;
  final List<String> assumptions;
  final List<String> unknowns;
  final List<String> waysToImprove;

  const CoachTransparencySnapshot({
    required this.confidenceScore,
    required this.confidenceLabel,
    required this.dataInputs,
    required this.assumptions,
    required this.unknowns,
    required this.waysToImprove,
  });
}

class CoachRiskAlert {
  final String severity;
  final String title;
  final String body;

  const CoachRiskAlert({
    required this.severity,
    required this.title,
    required this.body,
  });
}

class CoachPriorityItem {
  final String label;
  final String title;
  final String body;

  const CoachPriorityItem({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachProgressSnapshot {
  final String phaseBrief;
  final List<String> biggestWins;
  final List<String> biggestGaps;
  final List<String> nextBlockFocus;

  const CoachProgressSnapshot({
    required this.phaseBrief,
    required this.biggestWins,
    required this.biggestGaps,
    required this.nextBlockFocus,
  });
}

class CoachExecutionRobustness {
  final List<String> keySessionProtections;
  final List<String> scheduleFrictionPoints;
  final List<String> consistencyRescuePlan;

  const CoachExecutionRobustness({
    required this.keySessionProtections,
    required this.scheduleFrictionPoints,
    required this.consistencyRescuePlan,
  });
}

class CoachHabitItem {
  final String label;
  final String title;
  final String body;

  const CoachHabitItem({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachMicroLesson {
  final String title;
  final String body;

  const CoachMicroLesson({required this.title, required this.body});
}

class CoachSuccessMarker {
  final String title;
  final String successDefinition;
  final String failureTrap;

  const CoachSuccessMarker({
    required this.title,
    required this.successDefinition,
    required this.failureTrap,
  });
}

class CoachDecisionWindow {
  final String label;
  final String focus;
  final String decisionRule;

  const CoachDecisionWindow({
    required this.label,
    required this.focus,
    required this.decisionRule,
  });
}

class CoachTomorrowPreview {
  final String title;
  final String body;
  final List<String> cues;

  const CoachTomorrowPreview({
    required this.title,
    required this.body,
    required this.cues,
  });
}

class CoachScenarioRule {
  final String scenario;
  final String response;

  const CoachScenarioRule({required this.scenario, required this.response});
}

class CoachTrendSnapshot {
  final String readinessTrend;
  final String loadBalance;
  final String consistencyTrend;
  final String summary;

  const CoachTrendSnapshot({
    required this.readinessTrend,
    required this.loadBalance,
    required this.consistencyTrend,
    required this.summary,
  });
}

class CoachDataAudit {
  final String qualityLabel;
  final int coverageScore;
  final List<String> reliableSignals;
  final List<String> precisionBlockers;

  const CoachDataAudit({
    required this.qualityLabel,
    required this.coverageScore,
    required this.reliableSignals,
    required this.precisionBlockers,
  });
}

class CoachLoggingPriority {
  final String label;
  final String title;
  final String body;

  const CoachLoggingPriority({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachReplanWatch {
  final String stabilityLabel;
  final int replanRiskScore;
  final List<String> holdSteadyReasons;
  final List<String> replanTriggers;

  const CoachReplanWatch({
    required this.stabilityLabel,
    required this.replanRiskScore,
    required this.holdSteadyReasons,
    required this.replanTriggers,
  });
}

class CoachAdaptationOpportunity {
  final String label;
  final String title;
  final String body;

  const CoachAdaptationOpportunity({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachPlanStability {
  final String headline;
  final String summary;
  final List<String> stabilizers;
  final List<String> fragilities;

  const CoachPlanStability({
    required this.headline,
    required this.summary,
    required this.stabilizers,
    required this.fragilities,
  });
}

class CoachWeeklyStrategyMemo {
  final String headline;
  final String summary;
  final List<String> mustWinMoments;
  final List<String> avoidableMistakes;

  const CoachWeeklyStrategyMemo({
    required this.headline,
    required this.summary,
    required this.mustWinMoments,
    required this.avoidableMistakes,
  });
}

class CoachPhaseGuardrail {
  final String title;
  final String body;

  const CoachPhaseGuardrail({required this.title, required this.body});
}

class CoachRaceReadinessSnapshot {
  final String readinessLabel;
  final int readinessScore;
  final String summary;
  final List<String> supportingSignals;
  final List<String> missingPieces;

  const CoachRaceReadinessSnapshot({
    required this.readinessLabel,
    required this.readinessScore,
    required this.summary,
    required this.supportingSignals,
    required this.missingPieces,
  });
}

class CoachFreshnessBudget {
  final String headline;
  final int reserveScore;
  final List<String> protectMoments;
  final List<String> leakRisks;

  const CoachFreshnessBudget({
    required this.headline,
    required this.reserveScore,
    required this.protectMoments,
    required this.leakRisks,
  });
}

class CoachKeySessionMapEntry {
  final String label;
  final String title;
  final String role;
  final String protectionRule;

  const CoachKeySessionMapEntry({
    required this.label,
    required this.title,
    required this.role,
    required this.protectionRule,
  });
}

class CoachLoadDistributionSnapshot {
  final String headline;
  final List<String> loadCalls;
  final List<String> rebalancingIdeas;

  const CoachLoadDistributionSnapshot({
    required this.headline,
    required this.loadCalls,
    required this.rebalancingIdeas,
  });
}

class CoachConfidencePulse {
  final String confidenceLabel;
  final int confidenceScore;
  final String summary;
  final List<String> confidenceBuilders;
  final List<String> confidenceDrains;

  const CoachConfidencePulse({
    required this.confidenceLabel,
    required this.confidenceScore,
    required this.summary,
    required this.confidenceBuilders,
    required this.confidenceDrains,
  });
}

class CoachRecoveryLadder {
  final String headline;
  final List<String> stepDownOptions;
  final List<String> returnToFlowRules;

  const CoachRecoveryLadder({
    required this.headline,
    required this.stepDownOptions,
    required this.returnToFlowRules,
  });
}

class CoachSupportPressureSnapshot {
  final String headline;
  final List<String> supportWins;
  final List<String> supportLeaks;

  const CoachSupportPressureSnapshot({
    required this.headline,
    required this.supportWins,
    required this.supportLeaks,
  });
}

class CoachFrictionMapItem {
  final String label;
  final String title;
  final String body;

  const CoachFrictionMapItem({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachConsistencyRescueSnapshot {
  final String headline;
  final List<String> rescuePriorities;
  final List<String> simplifiers;

  const CoachConsistencyRescueSnapshot({
    required this.headline,
    required this.rescuePriorities,
    required this.simplifiers,
  });
}

class CoachAutopilotCue {
  final String trigger;
  final String cue;

  const CoachAutopilotCue({required this.trigger, required this.cue});
}

class CoachBlockMomentumSnapshot {
  final String momentumLabel;
  final int momentumScore;
  final String summary;
  final List<String> tailwinds;
  final List<String> headwinds;

  const CoachBlockMomentumSnapshot({
    required this.momentumLabel,
    required this.momentumScore,
    required this.summary,
    required this.tailwinds,
    required this.headwinds,
  });
}

class CoachBenchmarkGap {
  final String label;
  final String title;
  final String body;

  const CoachBenchmarkGap({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachNextBestAction {
  final String label;
  final String title;
  final String body;

  const CoachNextBestAction({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachDecisionDebtSnapshot {
  final String headline;
  final List<String> debts;
  final List<String> paydownMoves;

  const CoachDecisionDebtSnapshot({
    required this.headline,
    required this.debts,
    required this.paydownMoves,
  });
}

class CoachSessionCostItem {
  final String label;
  final String title;
  final String body;

  const CoachSessionCostItem({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachTaperShield {
  final String headline;
  final List<String> protectors;
  final List<String> saboteurs;

  const CoachTaperShield({
    required this.headline,
    required this.protectors,
    required this.saboteurs,
  });
}

class CoachComplianceForecast {
  final String headline;
  final int forecastScore;
  final List<String> tailwinds;
  final List<String> risks;

  const CoachComplianceForecast({
    required this.headline,
    required this.forecastScore,
    required this.tailwinds,
    required this.risks,
  });
}

class CoachSignalBlindSpot {
  final String label;
  final String title;
  final String body;

  const CoachSignalBlindSpot({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachOperatingMode {
  final String modeLabel;
  final String summary;
  final List<String> priorities;
  final List<String> avoidances;

  const CoachOperatingMode({
    required this.modeLabel,
    required this.summary,
    required this.priorities,
    required this.avoidances,
  });
}

class CoachAdaptationScorecard {
  final String headline;
  final List<String> gains;
  final List<String> leaks;

  const CoachAdaptationScorecard({
    required this.headline,
    required this.gains,
    required this.leaks,
  });
}

class CoachMicroCycleVerdict {
  final String verdictLabel;
  final String summary;
  final List<String> verdictReasons;

  const CoachMicroCycleVerdict({
    required this.verdictLabel,
    required this.summary,
    required this.verdictReasons,
  });
}

class CoachStressBalanceSnapshot {
  final String headline;
  final int balanceScore;
  final List<String> supportiveFactors;
  final List<String> imbalanceSignals;

  const CoachStressBalanceSnapshot({
    required this.headline,
    required this.balanceScore,
    required this.supportiveFactors,
    required this.imbalanceSignals,
  });
}

class CoachFocusLadder {
  final String headline;
  final List<String> primaryFocus;
  final List<String> secondaryFocus;
  final List<String> deprioritize;

  const CoachFocusLadder({
    required this.headline,
    required this.primaryFocus,
    required this.secondaryFocus,
    required this.deprioritize,
  });
}

class CoachReadinessWindow {
  final String label;
  final String title;
  final String body;

  const CoachReadinessWindow({
    required this.label,
    required this.title,
    required this.body,
  });
}

class CoachBlockNarrative {
  final String headline;
  final String summary;
  final List<String> storylineBeats;

  const CoachBlockNarrative({
    required this.headline,
    required this.summary,
    required this.storylineBeats,
  });
}

class CoachStimulusCoverage {
  final String headline;
  final List<String> coveredStimuli;
  final List<String> missingStimuli;

  const CoachStimulusCoverage({
    required this.headline,
    required this.coveredStimuli,
    required this.missingStimuli,
  });
}

class CoachDurabilityWatch {
  final String headline;
  final int durabilityScore;
  final List<String> durableSignals;
  final List<String> fragilitySignals;

  const CoachDurabilityWatch({
    required this.headline,
    required this.durabilityScore,
    required this.durableSignals,
    required this.fragilitySignals,
  });
}

class CoachContradictionCheck {
  final String headline;
  final List<String> alignedCalls;
  final List<String> tensionPoints;

  const CoachContradictionCheck({
    required this.headline,
    required this.alignedCalls,
    required this.tensionPoints,
  });
}

class CoachRecoveryConfidence {
  final String headline;
  final int confidenceScore;
  final List<String> confidenceSignals;
  final List<String> blockers;

  const CoachRecoveryConfidence({
    required this.headline,
    required this.confidenceScore,
    required this.confidenceSignals,
    required this.blockers,
  });
}

class CoachExecutionSimplicity {
  final String headline;
  final List<String> simplifiers;
  final List<String> complexityLeaks;

  const CoachExecutionSimplicity({
    required this.headline,
    required this.simplifiers,
    required this.complexityLeaks,
  });
}

class CoachEventProximityPressure {
  final String headline;
  final int pressureScore;
  final List<String> helpfulPressures;
  final List<String> riskyPressures;

  const CoachEventProximityPressure({
    required this.headline,
    required this.pressureScore,
    required this.helpfulPressures,
    required this.riskyPressures,
  });
}

class CoachPhaseExitCriteria {
  final String headline;
  final List<String> readySignals;
  final List<String> holdBackSignals;

  const CoachPhaseExitCriteria({
    required this.headline,
    required this.readySignals,
    required this.holdBackSignals,
  });
}

class CoachLoadHonestyCheck {
  final String headline;
  final List<String> honestSignals;
  final List<String> distortionSignals;

  const CoachLoadHonestyCheck({
    required this.headline,
    required this.honestSignals,
    required this.distortionSignals,
  });
}

class CoachTrustSummary {
  final String headline;
  final int trustScore;
  final List<String> trustBuilders;
  final List<String> trustRisks;

  const CoachTrustSummary({
    required this.headline,
    required this.trustScore,
    required this.trustBuilders,
    required this.trustRisks,
  });
}

class CoachFailureModeRadar {
  final String headline;
  final List<String> likelyFailureModes;
  final List<String> preventionMoves;

  const CoachFailureModeRadar({
    required this.headline,
    required this.likelyFailureModes,
    required this.preventionMoves,
  });
}

class CoachRaceExecutionConfidence {
  final String headline;
  final int confidenceScore;
  final List<String> confidenceSignals;
  final List<String> weakLinks;

  const CoachRaceExecutionConfidence({
    required this.headline,
    required this.confidenceScore,
    required this.confidenceSignals,
    required this.weakLinks,
  });
}

class CoachDecisionDigest {
  final String headline;
  final List<String> keyCalls;
  final List<String> keyWarnings;

  const CoachDecisionDigest({
    required this.headline,
    required this.keyCalls,
    required this.keyWarnings,
  });
}

class CoachResourceAllocation {
  final String headline;
  final List<String> spendHere;
  final List<String> saveHere;

  const CoachResourceAllocation({
    required this.headline,
    required this.spendHere,
    required this.saveHere,
  });
}

class CoachWeekVolatility {
  final String headline;
  final int volatilityScore;
  final List<String> stabilizers;
  final List<String> volatilityDrivers;

  const CoachWeekVolatility({
    required this.headline,
    required this.volatilityScore,
    required this.stabilizers,
    required this.volatilityDrivers,
  });
}

class CoachTrainingIdentity {
  final String headline;
  final List<String> identitySignals;
  final List<String> identityRisks;

  const CoachTrainingIdentity({
    required this.headline,
    required this.identitySignals,
    required this.identityRisks,
  });
}

class CoachMinimumEffectiveWeek {
  final String headline;
  final List<String> essentialPieces;
  final List<String> optionalPieces;

  const CoachMinimumEffectiveWeek({
    required this.headline,
    required this.essentialPieces,
    required this.optionalPieces,
  });
}

class CoachReadinessDecayRisk {
  final String headline;
  final int riskScore;
  final List<String> preservationMoves;
  final List<String> decayDrivers;

  const CoachReadinessDecayRisk({
    required this.headline,
    required this.riskScore,
    required this.preservationMoves,
    required this.decayDrivers,
  });
}

class CoachStrategicPatience {
  final String headline;
  final List<String> patienceWins;
  final List<String> impatienceCosts;

  const CoachStrategicPatience({
    required this.headline,
    required this.patienceWins,
    required this.impatienceCosts,
  });
}

class CoachReplanConfidence {
  final String headline;
  final int confidenceScore;
  final List<String> confidenceSignals;
  final List<String> uncertaintySignals;

  const CoachReplanConfidence({
    required this.headline,
    required this.confidenceScore,
    required this.confidenceSignals,
    required this.uncertaintySignals,
  });
}

class CoachPhaseFit {
  final String headline;
  final List<String> fitSignals;
  final List<String> mismatchSignals;

  const CoachPhaseFit({
    required this.headline,
    required this.fitSignals,
    required this.mismatchSignals,
  });
}

class CoachSupportBottleneck {
  final String headline;
  final List<String> bottlenecks;
  final List<String> unlocks;

  const CoachSupportBottleneck({
    required this.headline,
    required this.bottlenecks,
    required this.unlocks,
  });
}

class CoachCostOfAggression {
  final String headline;
  final List<String> hiddenCosts;
  final List<String> smarterAlternatives;

  const CoachCostOfAggression({
    required this.headline,
    required this.hiddenCosts,
    required this.smarterAlternatives,
  });
}

class CoachConsistencyEconomics {
  final String headline;
  final List<String> highReturnMoves;
  final List<String> poorReturnMoves;

  const CoachConsistencyEconomics({
    required this.headline,
    required this.highReturnMoves,
    required this.poorReturnMoves,
  });
}

class CoachGoalPressureAlignment {
  final String headline;
  final List<String> alignedPressures;
  final List<String> misalignedPressures;

  const CoachGoalPressureAlignment({
    required this.headline,
    required this.alignedPressures,
    required this.misalignedPressures,
  });
}

class CoachUpgradeBucket {
  final String title;
  final String subtitle;
  final List<String> upgrades;

  const CoachUpgradeBucket({
    required this.title,
    required this.subtitle,
    required this.upgrades,
  });
}

class CoachWorkout {
  final String id;
  final String title;
  final String sport;
  final TrainingType type;
  final Duration duration;
  final double? distanceKm;
  final String intensityLabel;
  final CoachStrain strain;
  final bool isKeySession;
  final String objective;
  final String structure;
  final String executionCue;
  final String fueling;
  final String fallback;

  const CoachWorkout({
    required this.id,
    required this.title,
    required this.sport,
    required this.type,
    required this.duration,
    this.distanceKm,
    required this.intensityLabel,
    required this.strain,
    required this.isKeySession,
    required this.objective,
    required this.structure,
    required this.executionCue,
    required this.fueling,
    required this.fallback,
  });
}

class CoachWorkoutSlot {
  final CoachDayPart partOfDay;
  final CoachWorkout workout;

  const CoachWorkoutSlot({required this.partOfDay, required this.workout});
}

class CoachDayPlan {
  final DateTime date;
  final String title;
  final String subtitle;
  final CoachStrain strain;
  final List<CoachWorkout> workouts;
  final List<CoachWorkoutSlot> slots;
  final List<String> checkpoints;

  const CoachDayPlan({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.strain,
    required this.workouts,
    required this.slots,
    required this.checkpoints,
  });
}

class CoachWeek {
  final DateTime startDate;
  final CoachPhase phase;
  final String theme;
  final double runningKmTarget;
  final double cyclingHoursTarget;
  final int strengthSessionsTarget;
  final CoachIntensityDistribution intensityDistribution;
  final List<String> adaptationTargets;
  final List<CoachDayPlan> days;

  const CoachWeek({
    required this.startDate,
    required this.phase,
    required this.theme,
    required this.runningKmTarget,
    required this.cyclingHoursTarget,
    required this.strengthSessionsTarget,
    required this.intensityDistribution,
    required this.adaptationTargets,
    required this.days,
  });
}

class CoachPlanBlueprint {
  final DateTime generatedAt;
  final CoachAthleteProfile profile;
  final CoachConnectedSnapshot snapshot;
  final String headline;
  final String subheadline;
  final CoachPhase currentPhase;
  final String phaseSummary;
  final List<CoachInsight> insights;
  final List<String> guardrails;
  final List<CoachKnowledgeNote> knowledgeNotes;
  final List<CoachUpgradeBucket> proUpgradeBuckets;
  final List<CoachWeek> weeks;

  const CoachPlanBlueprint({
    required this.generatedAt,
    required this.profile,
    required this.snapshot,
    required this.headline,
    required this.subheadline,
    required this.currentPhase,
    required this.phaseSummary,
    required this.insights,
    required this.guardrails,
    required this.knowledgeNotes,
    required this.proUpgradeBuckets,
    required this.weeks,
  });
}
