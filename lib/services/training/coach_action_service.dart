import '../../models/coach_action_models.dart';
import '../../models/training_plan.dart';
import 'training_plan_service.dart';

class CoachActionService {
  CoachActionService({TrainingPlanService? trainingPlanService})
    : _trainingPlanService = trainingPlanService ?? TrainingPlanService();

  final TrainingPlanService _trainingPlanService;

  Future<CoachActionResult?> adjustPlan() async {
    final epoch = TrainingPlanService.cacheEpoch;
    final target = await _resolveUpcomingWorkout();
    if (target == null || TrainingPlanService.cacheEpoch != epoch) return null;

    final workout = target.workout;
    final updated = workout.copyWith(
      plannedDistance: _scaledDistance(workout.plannedDistance, 0.82),
      plannedDuration: _scaledDuration(workout.plannedDuration, 0.82),
      paceZone: _softenZone(workout.paceZone),
      hrZone: _softenZone(workout.hrZone),
      description: _appendCoachNote(
        workout.description,
        'Coach adjustment: trimmed dose to keep the day productive without stealing tomorrow.',
      ),
      title: _retitled(workout.title, 'Adjusted'),
    );

    await _saveWorkout(
      target.plan,
      target.index,
      updated,
      'Coach adjusted plan',
      expectedEpoch: epoch,
    );
    return CoachActionResult(
      type: CoachActionType.adjustPlan,
      title: 'Plan adjusted',
      summary:
          '${workout.title} was shortened and cleaned up so the week keeps moving without forcing the original dose.',
      workoutTitle: updated.title,
      planId: target.plan.id,
    );
  }

  Future<CoachActionResult?> reduceIntensity() async {
    final epoch = TrainingPlanService.cacheEpoch;
    final target = await _resolveUpcomingWorkout();
    if (target == null || TrainingPlanService.cacheEpoch != epoch) return null;

    final workout = target.workout;
    final softenedType = _softenType(workout.type);
    final updated = workout.copyWith(
      type: softenedType,
      paceZone: _softenZone(workout.paceZone),
      hrZone: _softenZone(workout.hrZone),
      description: _appendCoachNote(
        workout.description,
        'Coach reduction: intensity was stepped down to preserve adaptation and keep recovery cost lower.',
      ),
      title: _retitled(
        workout.title,
        softenedType == workout.type ? 'Smoothed' : softenedType.displayName,
      ),
    );

    await _saveWorkout(
      target.plan,
      target.index,
      updated,
      'Coach reduced workout intensity',
      expectedEpoch: epoch,
    );
    return CoachActionResult(
      type: CoachActionType.reduceIntensity,
      title: 'Intensity reduced',
      summary:
          '${workout.title} was softened so the workout still fits the week without forcing a high-cost session.',
      workoutTitle: updated.title,
      planId: target.plan.id,
    );
  }

  Future<CoachActionResult?> moveWorkout() async {
    final epoch = TrainingPlanService.cacheEpoch;
    final target = await _resolveUpcomingWorkout();
    if (target == null || TrainingPlanService.cacheEpoch != epoch) return null;

    final workout = target.workout;
    if (workout.day == WeekDay.sunday) {
      return _moveWorkoutToNextWeek(target, expectedEpoch: epoch);
    }

    final workouts = List<PlannedWorkout>.from(target.plan.workouts);
    WeekDay? openOrRestDay;
    for (
      var dayIndex = workout.day.index + 1;
      dayIndex < WeekDay.values.length;
      dayIndex++
    ) {
      final candidateDay = WeekDay.values[dayIndex];
      final onCandidateDay = workouts
          .where((w) => w.day == candidateDay)
          .toList();
      if (onCandidateDay.isEmpty ||
          onCandidateDay.every(
            (w) => w.type == TrainingType.rest && !w.isCompleted,
          )) {
        openOrRestDay = candidateDay;
        break;
      }
    }

    if (openOrRestDay != null) {
      final movedDay = openOrRestDay;
      for (var i = 0; i < workouts.length; i++) {
        final existing = workouts[i];
        if (existing.day == movedDay &&
            existing.type == TrainingType.rest &&
            !existing.isCompleted) {
          workouts[i] = existing.copyWith(day: workout.day);
        }
      }
      final updated = workout.copyWith(
        day: movedDay,
        description: _appendCoachNote(
          workout.description,
          'Coach move: session was shifted to a cleaner day to protect execution quality.',
        ),
        title: _retitled(workout.title, movedDay.fullName),
      );
      workouts[target.index] = updated;
      await _saveRebuiltPlan(
        target.plan,
        workouts,
        'Coach moved workout to ${movedDay.fullName}',
        expectedEpoch: epoch,
      );
      return CoachActionResult(
        type: CoachActionType.moveWorkout,
        title: 'Workout moved',
        summary:
            '${workout.title} was shifted to ${movedDay.fullName} so the plan follows cleaner execution instead of calendar stubbornness.',
        workoutTitle: updated.title,
        planId: target.plan.id,
      );
    }

    // All later days in the week already have non-rest workouts; swap with the
    // earliest unfinished workout on a later day, or roll to next Monday.
    int? swapIndex;
    for (
      var dayIndex = workout.day.index + 1;
      dayIndex < WeekDay.values.length;
      dayIndex++
    ) {
      final candidateDay = WeekDay.values[dayIndex];
      final idx = workouts.indexWhere(
        (w) => w.day == candidateDay && !w.isCompleted,
      );
      if (idx != -1) {
        swapIndex = idx;
        break;
      }
    }

    if (swapIndex == null) {
      return _moveWorkoutToNextWeek(target, expectedEpoch: epoch);
    }

    final swapTarget = workouts[swapIndex];
    final movedDay = swapTarget.day;
    final updated = workout.copyWith(
      day: movedDay,
      description: _appendCoachNote(
        workout.description,
        'Coach move: session was shifted to a cleaner day to protect execution quality.',
      ),
      title: _retitled(workout.title, movedDay.fullName),
    );
    workouts[target.index] = updated;
    workouts[swapIndex] = swapTarget.copyWith(day: workout.day);
    await _saveRebuiltPlan(
      target.plan,
      workouts,
      'Coach swapped ${workout.title} to ${movedDay.fullName}',
      expectedEpoch: epoch,
    );
    return CoachActionResult(
      type: CoachActionType.moveWorkout,
      title: 'Workout moved',
      summary:
          '${workout.title} was swapped to ${movedDay.fullName} with ${swapTarget.title} moved to ${workout.day.fullName} so the week stays balanced.',
      workoutTitle: updated.title,
      planId: target.plan.id,
    );
  }

  Future<CoachActionResult> _moveWorkoutToNextWeek(
    _UpcomingWorkoutTarget target, {
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? TrainingPlanService.cacheEpoch;
    final workout = target.workout;
    final remaining = List<PlannedWorkout>.from(target.plan.workouts)
      ..removeAt(target.index);
    await _trainingPlanService.saveWeeklyPlan(
      _recalculatePlanTotals(target.plan, remaining),
      expectedEpoch: epoch,
    );

    final nextWeekStart = target.plan.weekStartDate.add(
      const Duration(days: 7),
    );
    WeeklyPlan? existingNextPlan;
    for (final candidate in target.plans) {
      if (_isSameCalendarDay(candidate.weekStartDate, nextWeekStart)) {
        existingNextPlan = candidate;
        break;
      }
    }
    final baseNextPlan =
        existingNextPlan ??
        WeeklyPlan(
          id: '${target.plan.id}_next',
          name: 'Next week',
          weekStartDate: nextWeekStart,
          workouts: const <PlannedWorkout>[],
          totalPlannedDistance: 0,
          totalPlannedDuration: Duration.zero,
        );

    final movedWorkout = workout.copyWith(
      day: WeekDay.monday,
      description: _appendCoachNote(
        workout.description,
        'Coach move: session was shifted to next Monday to protect execution quality.',
      ),
      title: _retitled(workout.title, WeekDay.monday.fullName),
    );
    final nextWorkouts = List<PlannedWorkout>.from(baseNextPlan.workouts)
      ..removeWhere(
        (w) =>
            w.day == WeekDay.monday &&
            w.type == TrainingType.rest &&
            !w.isCompleted,
      );
    nextWorkouts.insert(0, movedWorkout);

    final updatedNextPlan = _recalculatePlanTotals(baseNextPlan, nextWorkouts);
    await _trainingPlanService.saveWeeklyPlan(
      updatedNextPlan,
      expectedEpoch: epoch,
    );
    await _trainingPlanService.markCoachDataChanged(
      'Coach moved workout to next Monday',
      expectedEpoch: epoch,
    );
    return CoachActionResult(
      type: CoachActionType.moveWorkout,
      title: 'Workout moved',
      summary:
          '${workout.title} was shifted to next Monday so the plan follows cleaner execution instead of calendar stubbornness.',
      workoutTitle: movedWorkout.title,
      planId: updatedNextPlan.id,
    );
  }

  Future<_UpcomingWorkoutTarget?> _resolveUpcomingWorkout() async {
    final plans = await _trainingPlanService.getAllWeeklyPlans();
    if (plans.isEmpty) return null;

    final today = DateTime.now();
    final currentWeekStart = _startOfWeek(today);

    plans.sort((a, b) => a.weekStartDate.compareTo(b.weekStartDate));
    for (final plan in plans) {
      final workouts = plan.workouts;
      for (var index = 0; index < workouts.length; index++) {
        final workout = workouts[index];
        if (workout.isCompleted) continue;
        final workoutDate = plan.weekStartDate.add(
          Duration(days: workout.day.index),
        );
        if (workoutDate.isBefore(
          currentWeekStart.subtract(const Duration(days: 1)),
        )) {
          continue;
        }
        return _UpcomingWorkoutTarget(
          plans: plans,
          plan: plan,
          workout: workout,
          index: index,
        );
      }
    }
    return null;
  }

  Future<void> _saveWorkout(
    WeeklyPlan plan,
    int workoutIndex,
    PlannedWorkout updated,
    String reason, {
    int? expectedEpoch,
  }) async {
    final updatedWorkouts = List<PlannedWorkout>.from(plan.workouts);
    updatedWorkouts[workoutIndex] = updated;
    await _saveRebuiltPlan(
      plan,
      updatedWorkouts,
      reason,
      expectedEpoch: expectedEpoch,
    );
  }

  Future<void> _saveRebuiltPlan(
    WeeklyPlan plan,
    List<PlannedWorkout> workouts,
    String reason, {
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? TrainingPlanService.cacheEpoch;
    if (TrainingPlanService.cacheEpoch != epoch) return;
    await _trainingPlanService.saveWeeklyPlan(
      _recalculatePlanTotals(plan, workouts),
      expectedEpoch: epoch,
    );
    if (TrainingPlanService.cacheEpoch != epoch) return;
    await _trainingPlanService.markCoachDataChanged(
      reason,
      expectedEpoch: epoch,
    );
  }

  WeeklyPlan _recalculatePlanTotals(
    WeeklyPlan plan,
    List<PlannedWorkout> workouts,
  ) {
    return plan.copyWith(
      workouts: workouts,
      totalPlannedDistance: workouts.fold<double>(
        0,
        (sum, workout) => sum + (workout.plannedDistance ?? 0),
      ),
      totalPlannedDuration: workouts.fold<Duration>(
        Duration.zero,
        (sum, workout) => sum + (workout.plannedDuration ?? Duration.zero),
      ),
    );
  }

  bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  double? _scaledDistance(double? value, double factor) {
    if (value == null) return null;
    return double.parse((value * factor).toStringAsFixed(1));
  }

  Duration? _scaledDuration(Duration? value, double factor) {
    if (value == null) return null;
    return Duration(minutes: (value.inMinutes * factor).round());
  }

  int? _softenZone(int? zone) {
    if (zone == null) return null;
    return zone > 1 ? zone - 1 : zone;
  }

  TrainingType _softenType(TrainingType type) {
    switch (type) {
      case TrainingType.intervals:
        return TrainingType.tempoRun;
      case TrainingType.tempoRun:
        return TrainingType.easyRun;
      case TrainingType.longRun:
        return TrainingType.easyRun;
      case TrainingType.race:
        return TrainingType.tempoRun;
      case TrainingType.easyRun:
      case TrainingType.strength:
      case TrainingType.crossTraining:
        return TrainingType.recovery;
      case TrainingType.recovery:
      case TrainingType.rest:
        return type;
    }
  }

  String _appendCoachNote(String? existing, String note) {
    if (existing == null || existing.trim().isEmpty) {
      return note;
    }
    if (existing.contains(note)) {
      return existing;
    }
    return '$existing\n\n$note';
  }

  String _retitled(String title, String marker) {
    if (title.contains(marker)) {
      return title;
    }
    return '$title • $marker';
  }

  DateTime _startOfWeek(DateTime date) {
    return DateTime(date.year, date.month, date.day - (date.weekday - 1));
  }
}

class _UpcomingWorkoutTarget {
  const _UpcomingWorkoutTarget({
    required this.plans,
    required this.plan,
    required this.workout,
    required this.index,
  });

  final List<WeeklyPlan> plans;
  final WeeklyPlan plan;
  final PlannedWorkout workout;
  final int index;
}
