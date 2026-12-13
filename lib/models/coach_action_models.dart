enum CoachActionType { adjustPlan, reduceIntensity, moveWorkout }

class CoachActionResult {
  const CoachActionResult({
    required this.type,
    required this.title,
    required this.summary,
    required this.workoutTitle,
    required this.planId,
    this.applied = true,
  });

  final CoachActionType type;
  final String title;
  final String summary;
  final String workoutTitle;
  final String planId;
  final bool applied;
}
