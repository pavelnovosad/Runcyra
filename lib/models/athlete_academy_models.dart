enum AthleteAcademyLessonDomain {
  technique,
  pacing,
  taper,
  nutritionTiming,
  recovery,
  accountability,
}

class AthleteAcademyLesson {
  final String id;
  final String title;
  final AthleteAcademyLessonDomain domain;
  final String priorityLabel;
  final String summary;
  final String whyNow;
  final String drill;
  final String masteryCheck;
  final int minutes;
  final bool completed;
  final bool recommendedNow;

  const AthleteAcademyLesson({
    required this.id,
    required this.title,
    required this.domain,
    required this.priorityLabel,
    required this.summary,
    required this.whyNow,
    required this.drill,
    required this.masteryCheck,
    required this.minutes,
    required this.completed,
    required this.recommendedNow,
  });
}

class AthleteAcademySnapshot {
  final String academyName;
  final int academyScore;
  final String academyLabel;
  final String academySummary;
  final String phaseLabel;
  final String focusEventLabel;
  final String returnHook;
  final String nextMilestoneLabel;
  final double nextMilestoneProgress;
  final int completedLessons;
  final int totalLessons;
  final List<AthleteAcademyLesson> lessons;
  final List<String> supportSignals;

  const AthleteAcademySnapshot({
    required this.academyName,
    required this.academyScore,
    required this.academyLabel,
    required this.academySummary,
    required this.phaseLabel,
    required this.focusEventLabel,
    required this.returnHook,
    required this.nextMilestoneLabel,
    required this.nextMilestoneProgress,
    required this.completedLessons,
    required this.totalLessons,
    required this.lessons,
    required this.supportSignals,
  });

  AthleteAcademyLesson? get featuredLesson => lessons.firstWhere(
    (lesson) => lesson.recommendedNow,
    orElse: () => lessons.first,
  );
}
