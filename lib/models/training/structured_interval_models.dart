import 'dart:math' as math;
import '../../utils/formatters.dart';

/// Target intensity types for workout intervals.
enum StepTargetType {
  pace,
  heartRateZone,
  heartRateBpm,
  powerWatts,
  cadence,
  open;

  String get displayName {
    switch (this) {
      case StepTargetType.pace:
        return 'Cílové tempo';
      case StepTargetType.heartRateZone:
        return 'Tepová zóna';
      case StepTargetType.heartRateBpm:
        return 'Tepová frekvence (BPM)';
      case StepTargetType.powerWatts:
        return 'Výkon (Watty)';
      case StepTargetType.cadence:
        return 'Kadence (SPM)';
      case StepTargetType.open:
        return 'Bez limitu (Pocit)';
    }
  }
}

/// Target intensity parameters for a specific interval step.
class StepTarget {
  final StepTargetType type;
  final double? lowValue; // e.g. seconds per km for pace, or bpm, or watts
  final double? highValue;
  final String unit;

  const StepTarget({
    required this.type,
    this.lowValue,
    this.highValue,
    this.unit = '',
  });

  /// Factory for a target running pace (given in seconds per km).
  /// E.g. 3:55/km is 235 sec/km.
  factory StepTarget.pace({
    required int secondsPerKm,
    int toleranceSeconds = 5,
  }) {
    return StepTarget(
      type: StepTargetType.pace,
      lowValue: (secondsPerKm - toleranceSeconds).toDouble(),
      highValue: (secondsPerKm + toleranceSeconds).toDouble(),
      unit: 'min/km',
    );
  }

  /// Factory for a pace range (e.g. 3:50 to 4:05/km).
  factory StepTarget.paceRange({
    required int minSecondsPerKm,
    required int maxSecondsPerKm,
  }) {
    final low = math.min(minSecondsPerKm, maxSecondsPerKm).toDouble();
    final high = math.max(minSecondsPerKm, maxSecondsPerKm).toDouble();
    return StepTarget(
      type: StepTargetType.pace,
      lowValue: low,
      highValue: high,
      unit: 'min/km',
    );
  }

  /// Factory for heart rate target in BPM.
  factory StepTarget.heartRate({required int minBpm, required int maxBpm}) {
    return StepTarget(
      type: StepTargetType.heartRateBpm,
      lowValue: minBpm.toDouble(),
      highValue: maxBpm.toDouble(),
      unit: 'bpm',
    );
  }

  /// Open / perceived effort.
  factory StepTarget.open() {
    return const StepTarget(type: StepTargetType.open);
  }

  /// Approximate target pace in seconds per km (average of low and high, or whichever is set).
  int? get secondsPerKm {
    if (lowValue != null && highValue != null) {
      return ((lowValue! + highValue!) / 2).round();
    }
    return (lowValue ?? highValue)?.round();
  }

  /// Formatted target description for display.
  String get formattedDescription {
    switch (type) {
      case StepTargetType.pace:
        if (lowValue == null && highValue == null) return 'Pocitové tempo';
        final low = (lowValue ?? 240).round();
        final high = (highValue ?? 300).round();
        final fast = math.min(low, high);
        final slow = math.max(low, high);
        return '${_formatPace(fast)} - ${_formatPace(slow)} /km';
      case StepTargetType.heartRateZone:
        return 'Zóna ${(lowValue?.round() ?? 2)}';
      case StepTargetType.heartRateBpm:
        return '${lowValue?.round() ?? 130} - ${highValue?.round() ?? 160} bpm';
      case StepTargetType.powerWatts:
        return '${lowValue?.round() ?? 200} - ${highValue?.round() ?? 300} W';
      case StepTargetType.cadence:
        return '${lowValue?.round() ?? 170} - ${highValue?.round() ?? 185} spm';
      case StepTargetType.open:
        return 'Volné tempo';
    }
  }

  static String _formatPace(int secPerKm) {
    return RunCyraFormatters.formatPaceSeconds(
      secPerKm.toDouble(),
      fallback: '0:00',
      respectUnitPreference: false,
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'lowValue': lowValue,
    'highValue': highValue,
    'unit': unit,
  };

  factory StepTarget.fromJson(Map<String, dynamic> json) {
    return StepTarget(
      type: StepTargetType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => StepTargetType.open,
      ),
      lowValue: (json['lowValue'] as num?)?.toDouble(),
      highValue: (json['highValue'] as num?)?.toDouble(),
      unit: json['unit'] as String? ?? '',
    );
  }
}

/// Interval step classification.
enum IntervalStepType {
  warmup,
  work,
  recovery,
  cooldown,
  rest;

  String get displayName {
    switch (this) {
      case IntervalStepType.warmup:
        return 'Rozklus / Rozcvička';
      case IntervalStepType.work:
        return 'Interval (Zátěž)';
      case IntervalStepType.recovery:
        return 'Meziklus (Aktivní odpočinek)';
      case IntervalStepType.cooldown:
        return 'Výklus / Zklidnění';
      case IntervalStepType.rest:
        return 'Pauza na místě';
    }
  }

  String get shortLabel {
    switch (this) {
      case IntervalStepType.warmup:
        return 'Rozklus';
      case IntervalStepType.work:
        return 'Zátěž';
      case IntervalStepType.recovery:
        return 'Meziklus';
      case IntervalStepType.cooldown:
        return 'Výklus';
      case IntervalStepType.rest:
        return 'Pauza';
    }
  }
}

/// A single step inside a structured workout (e.g. 1000m @ 3:55, or 90s jog).
class IntervalStep {
  final String id;
  final String name;
  final IntervalStepType stepType;
  final double? distanceMeters; // e.g. 1000.0
  final int? durationSeconds; // e.g. 90
  final StepTarget target;
  final String? notes;

  const IntervalStep({
    required this.id,
    required this.name,
    required this.stepType,
    this.distanceMeters,
    this.durationSeconds,
    this.target = const StepTarget(type: StepTargetType.open),
    this.notes,
  });

  /// Factory for warmup step (distance or time).
  factory IntervalStep.warmup({
    double? distanceMeters,
    int? durationSeconds,
    StepTarget? target,
    String name = 'Rozklus',
  }) {
    return IntervalStep(
      id: 'step_warmup_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      stepType: IntervalStepType.warmup,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      target: target ?? StepTarget.open(),
    );
  }

  /// Factory for cooldown step (distance or time).
  factory IntervalStep.cooldown({
    double? distanceMeters,
    int? durationSeconds,
    StepTarget? target,
    String name = 'Výklus',
  }) {
    return IntervalStep(
      id: 'step_cooldown_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      stepType: IntervalStepType.cooldown,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      target: target ?? StepTarget.open(),
    );
  }

  /// Factory for high-intensity work interval.
  factory IntervalStep.work({
    required String name,
    double? distanceMeters,
    int? durationSeconds,
    required StepTarget target,
  }) {
    return IntervalStep(
      id: 'step_work_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      stepType: IntervalStepType.work,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      target: target,
    );
  }

  /// Factory for recovery / rest step.
  factory IntervalStep.recovery({
    required String name,
    double? distanceMeters,
    int? durationSeconds,
    StepTarget? target,
    bool isStandingRest = false,
  }) {
    return IntervalStep(
      id: 'step_rec_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      stepType: isStandingRest
          ? IntervalStepType.rest
          : IntervalStepType.recovery,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      target: target ?? StepTarget.open(),
    );
  }

  /// Formatted duration or distance. E.g. "1 000 m" or "1:30 min".
  String get displayGoal {
    if (distanceMeters != null && distanceMeters! > 0) {
      if (distanceMeters! >= 1000) {
        final km = distanceMeters! / 1000.0;
        return '${km.toStringAsFixed(km % 1 == 0 ? 0 : 2)} km';
      }
      return '${distanceMeters!.round()} m';
    } else if (durationSeconds != null && durationSeconds! > 0) {
      final mins = durationSeconds! ~/ 60;
      final secs = durationSeconds! % 60;
      if (mins > 0 && secs > 0) {
        return '${mins}m ${secs}s';
      } else if (mins > 0) {
        return '$mins min';
      } else {
        return '$secs s';
      }
    }
    return 'Otevřený krok';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'stepType': stepType.name,
    'distanceMeters': distanceMeters,
    'durationSeconds': durationSeconds,
    'target': target.toJson(),
    if (notes != null) 'notes': notes,
  };

  factory IntervalStep.fromJson(Map<String, dynamic> json) {
    return IntervalStep(
      id:
          json['id'] as String? ??
          'step_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Krok',
      stepType: IntervalStepType.values.firstWhere(
        (t) => t.name == json['stepType'],
        orElse: () => IntervalStepType.work,
      ),
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      target: json['target'] != null
          ? StepTarget.fromJson(json['target'] as Map<String, dynamic>)
          : StepTarget.open(),
      notes: json['notes'] as String?,
    );
  }
}

/// A repeating set of interval steps (e.g. 6x (1000m work + 90s recovery)).
class RepeatBlock {
  final String id;
  final int repeatCount;
  final List<IntervalStep> steps;

  const RepeatBlock({
    required this.id,
    required this.repeatCount,
    required this.steps,
  });

  /// The active work interval inside this repeat group.
  IntervalStep? get workStep {
    return steps.firstWhere(
      (s) => s.stepType == IntervalStepType.work,
      orElse: () => steps.first,
    );
  }

  /// The rest or recovery step inside this repeat group.
  IntervalStep? get recoveryStep {
    return steps.firstWhere(
      (s) =>
          s.stepType == IntervalStepType.recovery ||
          s.stepType == IntervalStepType.rest,
      orElse: () => steps.length > 1 ? steps[1] : steps.first,
    );
  }

  /// Total distance accumulated across all repetitions.
  double get totalDistanceMeters {
    final singleLoopDistance = steps.fold(
      0.0,
      (sum, s) => sum + (s.distanceMeters ?? 0.0),
    );
    return singleLoopDistance * repeatCount;
  }

  /// Summary description (e.g. "6x (1000m @ 3:55 /km + 90s meziklus)").
  String get summary {
    final work = workStep;
    final rec = recoveryStep;
    final workDesc = work != null
        ? '${work.displayGoal} (${work.target.formattedDescription})'
        : '';
    final recDesc = rec != null ? 'p: ${rec.displayGoal}' : '';
    return '${repeatCount}x [$workDesc + $recDesc]';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'repeatCount': repeatCount,
    'steps': steps.map((s) => s.toJson()).toList(),
  };

  factory RepeatBlock.fromJson(Map<String, dynamic> json) {
    return RepeatBlock(
      id:
          json['id'] as String? ??
          'repeat_${DateTime.now().microsecondsSinceEpoch}',
      repeatCount: json['repeatCount'] as int? ?? 1,
      steps: (json['steps'] as List<dynamic>? ?? const [])
          .map((s) => IntervalStep.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Complete structured interval workout containing warmup, repeat blocks / main steps, and cooldown.
class StructuredIntervalWorkout {
  final String id;
  final String name;
  final String description;
  final IntervalStep? warmup;
  final List<RepeatBlock> repeatBlocks;
  final List<IntervalStep> standaloneSteps;
  final IntervalStep? cooldown;
  final DateTime? scheduledDate;

  const StructuredIntervalWorkout({
    required this.id,
    required this.name,
    this.description = '',
    this.warmup,
    this.repeatBlocks = const [],
    this.standaloneSteps = const [],
    this.cooldown,
    this.scheduledDate,
  });

  /// Total estimated distance in meters across warmup, intervals, and cooldown.
  double get totalDistanceMeters {
    double distance = 0.0;
    if (warmup?.distanceMeters != null) distance += warmup!.distanceMeters!;
    for (final block in repeatBlocks) {
      distance += block.totalDistanceMeters;
    }
    for (final step in standaloneSteps) {
      distance += step.distanceMeters ?? 0.0;
    }
    if (cooldown?.distanceMeters != null) distance += cooldown!.distanceMeters!;
    return distance;
  }

  /// Total estimated distance in kilometers.
  double get totalDistanceKm => totalDistanceMeters / 1000.0;

  /// Flatten all steps sequentially (useful for watch devices that don't support nested loops).
  List<IntervalStep> get unrolledSteps {
    final list = <IntervalStep>[];
    if (warmup != null) list.add(warmup!);

    for (final block in repeatBlocks) {
      for (int i = 0; i < block.repeatCount; i++) {
        for (final step in block.steps) {
          list.add(step);
        }
      }
    }

    list.addAll(standaloneSteps);

    if (cooldown != null) list.add(cooldown!);
    return list;
  }

  /// Compact one-line summary for calendar view (e.g. "Rozklus 2km + 6x 1000m @ 3:55 + Výklus 2km").
  String get compactSummary {
    final parts = <String>[];
    if (warmup != null) {
      parts.add('Rozklus ${warmup!.displayGoal}');
    }
    for (final block in repeatBlocks) {
      parts.add(block.summary);
    }
    for (final step in standaloneSteps) {
      parts.add('${step.name} ${step.displayGoal}');
    }
    if (cooldown != null) {
      parts.add('Výklus ${cooldown!.displayGoal}');
    }
    return parts.join(' + ');
  }

  /// Generates Apple Watch WorkoutKit format (iOS 17+ / watchOS 10+).
  Map<String, dynamic> toAppleWorkoutKitPayload() {
    final blocks = <Map<String, dynamic>>[];

    if (warmup != null) {
      blocks.add({'purpose': 'warmUp', 'step': _mapStepToWorkoutKit(warmup!)});
    }

    for (final repeatBlock in repeatBlocks) {
      blocks.add({
        'purpose': 'work',
        'iterations': repeatBlock.repeatCount,
        'steps': repeatBlock.steps.map((s) => _mapStepToWorkoutKit(s)).toList(),
      });
    }

    for (final step in standaloneSteps) {
      blocks.add({'purpose': 'work', 'step': _mapStepToWorkoutKit(step)});
    }

    if (cooldown != null) {
      blocks.add({
        'purpose': 'coolDown',
        'step': _mapStepToWorkoutKit(cooldown!),
      });
    }

    return {
      'activityType': 'running',
      'location': 'outdoor',
      'displayName': name,
      'description': description.isNotEmpty ? description : compactSummary,
      'workoutBlocks': blocks,
      'metadata': {
        'source': 'Runcyra AI Engine',
        'generatedAt': DateTime.now().toIso8601String(),
        'totalDistanceMeters': totalDistanceMeters,
      },
    };
  }

  static Map<String, dynamic> _mapStepToWorkoutKit(IntervalStep step) {
    return {
      'name': step.name,
      'stepType': step.stepType.name,
      'goal': step.distanceMeters != null
          ? {'type': 'distance', 'value': step.distanceMeters, 'unit': 'meters'}
          : {
              'type': 'time',
              'value': step.durationSeconds ?? 300,
              'unit': 'seconds',
            },
      'alert':
          step.target.type == StepTargetType.pace &&
              step.target.lowValue != null
          ? {
              'type': 'pace',
              'minSecondsPerKm': step.target.lowValue,
              'maxSecondsPerKm': step.target.highValue ?? step.target.lowValue,
            }
          : step.target.type == StepTargetType.heartRateBpm &&
                step.target.lowValue != null
          ? {
              'type': 'heartRate',
              'minBpm': step.target.lowValue,
              'maxBpm': step.target.highValue,
            }
          : null,
    };
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    if (warmup != null) 'warmup': warmup!.toJson(),
    'repeatBlocks': repeatBlocks.map((b) => b.toJson()).toList(),
    'standaloneSteps': standaloneSteps.map((s) => s.toJson()).toList(),
    if (cooldown != null) 'cooldown': cooldown!.toJson(),
    if (scheduledDate != null)
      'scheduledDate': scheduledDate!.toIso8601String(),
    'totalDistanceMeters': totalDistanceMeters,
  };

  factory StructuredIntervalWorkout.fromJson(Map<String, dynamic> json) {
    return StructuredIntervalWorkout(
      id:
          json['id'] as String? ??
          'interval_${DateTime.now().microsecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Intervalový trénink',
      description: json['description'] as String? ?? '',
      warmup: json['warmup'] != null
          ? IntervalStep.fromJson(json['warmup'] as Map<String, dynamic>)
          : null,
      repeatBlocks: (json['repeatBlocks'] as List<dynamic>? ?? const [])
          .map((b) => RepeatBlock.fromJson(b as Map<String, dynamic>))
          .toList(),
      standaloneSteps: (json['standaloneSteps'] as List<dynamic>? ?? const [])
          .map((s) => IntervalStep.fromJson(s as Map<String, dynamic>))
          .toList(),
      cooldown: json['cooldown'] != null
          ? IntervalStep.fromJson(json['cooldown'] as Map<String, dynamic>)
          : null,
      scheduledDate: json['scheduledDate'] != null
          ? DateTime.parse(json['scheduledDate'] as String)
          : null,
    );
  }
}
