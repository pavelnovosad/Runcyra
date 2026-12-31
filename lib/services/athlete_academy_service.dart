import 'dart:math' as math;

import '../models/athlete_academy_models.dart';
import '../models/athlete_identity_profile.dart';
import '../models/game_mode_athlete.dart';
import '../models/resource_vault_models.dart';
import '../models/training_plan.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import 'json_local_store.dart';
import 'resources/resource_vault_service.dart';
import 'aws/aws_backup_service.dart';
import 'training/training_plan_service.dart';

class AthleteAcademyService {
  AthleteAcademyService({
    TrainingPlanService? trainingPlanService,
    ResourceVaultService? resourceVaultService,
  }) : _trainingPlanService = trainingPlanService ?? TrainingPlanService(),
       _resourceVaultService = resourceVaultService ?? ResourceVaultService();

  static const String _progressKey = 'athlete_academy_progress_v1';
  static final JsonLocalStore<List<_AthleteAcademyProgressEntry>>
  _progressStore = JsonLocalStore<List<_AthleteAcademyProgressEntry>>(
    key: _progressKey,
    fromJson: (decoded) => decoded is List
        ? (decoded
              .map(
                (item) => _AthleteAcademyProgressEntry.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList(growable: true)
            ..sort((a, b) => b.completedAt.compareTo(a.completedAt)))
        : <_AthleteAcademyProgressEntry>[],
    toJson: (progress) =>
        progress.map((item) => item.toJson()).toList(growable: false),
    empty: () => <_AthleteAcademyProgressEntry>[],
    cacheInMemory: false,
  );
  static List<_AthleteAcademyProgressEntry>? _progressCache;
  static Set<String>? _completedLessonIdsCache;

  final TrainingPlanService _trainingPlanService;
  final ResourceVaultService _resourceVaultService;

  static void clearCache() {
    _progressCache = null;
    _completedLessonIdsCache = null;
    _progressStore.clearCache();
  }

  static void debugClearCache() => clearCache();

  Future<AthleteAcademySnapshot> build({
    required UserProfile profile,
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required List<TrainingSession> sessions,
    DateTime? referenceDate,
    CoachAthleteProfile? coachProfileOverride,
    CoachConnectedSnapshot? connectedSnapshotOverride,
    ResourceVaultSnapshot? resourceVaultSnapshotOverride,
  }) async {
    final now = referenceDate ?? DateTime.now();
    final normalizedNow = DateTime(now.year, now.month, now.day);
    final progress = await _loadProgress();
    final completedIds = <String>{
      ...progress.map((item) => item.lessonId),
      ...?_completedLessonIdsCache,
    };
    final recentCutoff = normalizedNow.subtract(const Duration(days: 42));
    final recentSessions = sessions
        .where((session) => !session.dateTime.isBefore(recentCutoff))
        .toList(growable: false);
    final coachProfile =
        coachProfileOverride ?? await _trainingPlanService.getCoachProfile();
    final connectedSnapshot =
        connectedSnapshotOverride ??
        await _trainingPlanService.buildConnectedSnapshot(recentSessions);
    final coachPlan = await _trainingPlanService.buildCoachPlanAsync(
      profile: coachProfile,
      recentSessions: recentSessions,
      snapshot: connectedSnapshot,
      weekStart: _weekStart(normalizedNow),
    );
    final coachWeek = _trainingPlanService.buildRollingCoachWeek(
      coachPlan: coachPlan,
      focusDate: normalizedNow,
    );
    final recommendation = _trainingPlanService.buildCoachTodayRecommendation(
      profile: coachPlan.profile,
      snapshot: connectedSnapshot,
      coachWeek: coachWeek,
      focusDate: normalizedNow,
    );
    final microLessons = _trainingPlanService.buildMicroLessons(
      profile: coachPlan.profile,
      snapshot: connectedSnapshot,
      coachWeek: coachWeek,
      recommendation: recommendation,
    );
    final resourceSnapshot =
        resourceVaultSnapshotOverride ??
        await _resourceVaultService.build(profile: profile);

    final lessons = _buildLessons(
      identity: identity,
      athlete: athlete,
      profile: coachPlan.profile,
      connectedSnapshot: connectedSnapshot,
      coachWeek: coachWeek,
      recommendation: recommendation,
      microLessons: microLessons,
      resourceSnapshot: resourceSnapshot,
      completedIds: completedIds,
      now: normalizedNow,
    );

    final completedLessons = lessons.where((lesson) => lesson.completed).length;
    final academyScore = _academyScore(
      connectedSnapshot: connectedSnapshot,
      completedLessons: completedLessons,
      totalLessons: lessons.length,
      athlete: athlete,
    );
    final academyLabel = academyScore >= 82
        ? 'Academy sharp'
        : academyScore >= 64
        ? 'Academy building'
        : 'Academy needs a cleaner loop';

    return AthleteAcademySnapshot(
      academyName: athlete.name,
      academyScore: academyScore,
      academyLabel: academyLabel,
      academySummary: _academySummary(
        profile: coachPlan.profile,
        recommendation: recommendation,
        connectedSnapshot: connectedSnapshot,
        completedLessons: completedLessons,
        totalLessons: lessons.length,
      ),
      phaseLabel: coachWeek.phase.displayName,
      focusEventLabel: athlete.focusEvent,
      returnHook: _returnHook(
        recommendation: recommendation,
        connectedSnapshot: connectedSnapshot,
        athlete: athlete,
      ),
      nextMilestoneLabel: _nextMilestoneLabel(completedLessons, lessons.length),
      nextMilestoneProgress: lessons.isEmpty
          ? 0
          : (completedLessons / lessons.length).clamp(0.0, 1.0),
      completedLessons: completedLessons,
      totalLessons: lessons.length,
      lessons: lessons,
      supportSignals: _supportSignals(
        connectedSnapshot: connectedSnapshot,
        resourceSnapshot: resourceSnapshot,
        coachWeek: coachWeek,
      ),
    );
  }

  Future<void> markLessonCompleted(String lessonId) async {
    final progress = List<_AthleteAcademyProgressEntry>.of(
      await _loadProgress(),
    );
    progress.removeWhere((item) => item.lessonId == lessonId);
    progress.insert(
      0,
      _AthleteAcademyProgressEntry(
        lessonId: lessonId,
        completedAt: DateTime.now(),
      ),
    );
    await _progressStore.save(progress);
    _progressCache = List<_AthleteAcademyProgressEntry>.from(
      progress,
      growable: false,
    );
    _completedLessonIdsCache = progress.map((item) => item.lessonId).toSet();
    AwsBackupService.instance.scheduleSync();
  }

  List<AthleteAcademyLesson> _buildLessons({
    required AthleteIdentityProfile identity,
    required GameModeAthlete athlete,
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot connectedSnapshot,
    required CoachWeek coachWeek,
    required CoachTodayRecommendation recommendation,
    required List<CoachMicroLesson> microLessons,
    required ResourceVaultSnapshot resourceSnapshot,
    required Set<String> completedIds,
    required DateTime now,
  }) {
    final lessons = <AthleteAcademyLesson>[
      _techniqueLesson(
        athlete: athlete,
        profile: profile,
        microLessons: microLessons,
        completed: completedIds.contains(
          'academy_technique_${athlete.focusEvent}',
        ),
      ),
      _pacingLesson(
        profile: profile,
        connectedSnapshot: connectedSnapshot,
        microLessons: microLessons,
        completed: completedIds.contains(
          'academy_pacing_${athlete.focusEvent}',
        ),
      ),
      _timingLesson(
        connectedSnapshot: connectedSnapshot,
        recommendation: recommendation,
        completed: completedIds.contains('academy_nutrition_timing'),
      ),
      _phaseLesson(
        athlete: athlete,
        coachWeek: coachWeek,
        profile: profile,
        recommendation: recommendation,
        completed: completedIds.contains(
          'academy_phase_${coachWeek.phase.name}',
        ),
        now: now,
      ),
    ];

    final lessonResources = resourceSnapshot.recommendations
        .where(
          (recommendation) =>
              recommendation.item.type == ResourceContentType.lesson,
        )
        .take(2)
        .map(
          (recommendation) => AthleteAcademyLesson(
            id: 'resource_${recommendation.item.id}',
            title: recommendation.item.title,
            domain: recommendation.item.collectionId == 'collection_community'
                ? AthleteAcademyLessonDomain.accountability
                : AthleteAcademyLessonDomain.recovery,
            priorityLabel: recommendation.priorityLabel,
            summary: recommendation.item.summary,
            whyNow: recommendation.reason,
            drill:
                'Open the lesson, extract one concrete behavior rule, and apply it in the next 24 hours instead of saving it for “later”.',
            masteryCheck:
                'Can you name the one behavior this lesson is trying to make repeatable without reopening it?',
            minutes: recommendation.item.minutes,
            completed: completedIds.contains(
              'resource_${recommendation.item.id}',
            ),
            recommendedNow: false,
          ),
        );

    lessons.addAll(lessonResources);

    final normalizedLessons = lessons
        .map(
          (lesson) => AthleteAcademyLesson(
            id: lesson.id,
            title: lesson.title,
            domain: lesson.domain,
            priorityLabel: lesson.priorityLabel,
            summary: lesson.summary,
            whyNow: lesson.whyNow,
            drill: lesson.drill,
            masteryCheck: lesson.masteryCheck,
            minutes: lesson.minutes,
            completed: completedIds.contains(lesson.id),
            recommendedNow: false,
          ),
        )
        .toList(growable: false);

    final recommendedId = _recommendedLessonId(
      athlete: athlete,
      coachWeek: coachWeek,
      connectedSnapshot: connectedSnapshot,
      recommendation: recommendation,
      lessons: normalizedLessons,
      profile: profile,
    );

    final sorted =
        normalizedLessons
            .map(
              (lesson) => AthleteAcademyLesson(
                id: lesson.id,
                title: lesson.title,
                domain: lesson.domain,
                priorityLabel: lesson.priorityLabel,
                summary: lesson.summary,
                whyNow: lesson.whyNow,
                drill: lesson.drill,
                masteryCheck: lesson.masteryCheck,
                minutes: lesson.minutes,
                completed: lesson.completed,
                recommendedNow: lesson.id == recommendedId,
              ),
            )
            .toList(growable: false)
          ..sort((a, b) {
            final aRank = a.recommendedNow
                ? 0
                : a.completed
                ? 3
                : 1;
            final bRank = b.recommendedNow
                ? 0
                : b.completed
                ? 3
                : 1;
            return aRank.compareTo(bRank);
          });

    return sorted;
  }

  AthleteAcademyLesson _techniqueLesson({
    required GameModeAthlete athlete,
    required CoachAthleteProfile profile,
    required List<CoachMicroLesson> microLessons,
    required bool completed,
  }) {
    final event = athlete.focusEvent;
    final cue = switch (true) {
      _ when event.contains('100') || event.contains('200') =>
        'Posture, front-side mechanics, and quiet first contacts decide whether speed is usable or just exciting.',
      _ when event.contains('400') || event.contains('800') =>
        'Efficient mechanics are what keep pace from leaking once the event starts hurting.',
      _
          when event.toLowerCase().contains('javelin') ||
              event.toLowerCase().contains('shot') ||
              event.toLowerCase().contains('discus') =>
        'Technical quality wins when positions stay repeatable before force is added.',
      _ =>
        'The right movement pattern should reduce cost before you try to add more power or bravery.',
    };
    final phaseHook = microLessons.first.body;
    return AthleteAcademyLesson(
      id: 'academy_technique_$event',
      title: '$event technique reset',
      domain: AthleteAcademyLessonDomain.technique,
      priorityLabel: 'Core skill',
      summary:
          'Short technical lesson for turning ${profile.discipline.displayName.toLowerCase()} work into cleaner movement, not just more effort.',
      whyNow: '$cue $phaseHook',
      drill:
          'Pick two movement cues only, rehearse them in the warm-up, then judge the session by execution quality before speed or volume.',
      masteryCheck:
          'Could you explain the two cues you want to feel before the main set starts?',
      minutes: 6,
      completed: completed,
      recommendedNow: false,
    );
  }

  AthleteAcademyLesson _pacingLesson({
    required CoachAthleteProfile profile,
    required CoachConnectedSnapshot connectedSnapshot,
    required List<CoachMicroLesson> microLessons,
    required bool completed,
  }) {
    final anchor =
        connectedSnapshot.goalPace ??
        connectedSnapshot.thresholdPaceRange ??
        'your target rhythm';
    final micro = microLessons.firstWhere(
      (lesson) =>
          lesson.title.toLowerCase().contains('controlled') ||
          lesson.title.toLowerCase().contains('lap'),
      orElse: () => microLessons.first,
    );
    return AthleteAcademyLesson(
      id: 'academy_pacing_${profile.goal.name}',
      title: 'Pacing under pressure',
      domain: AthleteAcademyLessonDomain.pacing,
      priorityLabel: 'Race transfer',
      summary:
          'A compact lesson for making calm starts and middle-race decisions feel trained, not improvised.',
      whyNow: 'Current anchor is $anchor. ${micro.body}',
      drill:
          'Before the next key run or race-specific set, write one opening rule and one midpoint check. Hold both before you chase the finish.',
      masteryCheck:
          'Do you know the exact signal that tells you the start is controlled instead of emotionally fast?',
      minutes: 7,
      completed: completed,
      recommendedNow: false,
    );
  }

  AthleteAcademyLesson _timingLesson({
    required CoachConnectedSnapshot connectedSnapshot,
    required CoachTodayRecommendation recommendation,
    required bool completed,
  }) {
    final supportState =
        connectedSnapshot.nutritionScore < 70 ||
            connectedSnapshot.hydrationScore < 70
        ? 'Support is lagging enough that timing will change how sessions feel immediately.'
        : 'Fuel support is decent, so the next gain comes from making timing automatic instead of approximate.';
    return AthleteAcademyLesson(
      id: 'academy_nutrition_timing',
      title: 'Nutrition timing that protects quality',
      domain: AthleteAcademyLessonDomain.nutritionTiming,
      priorityLabel: connectedSnapshot.nutritionScore < 70
          ? 'High leverage'
          : 'Support edge',
      summary:
          'Learn when carbs, protein, and fluids should become part of performance rather than a cleanup job afterward.',
      whyNow: '$supportState ${recommendation.summary}',
      drill:
          'For the next key session, decide the pre-session carb touch, post-session protein target, and hydration check before the day starts.',
      masteryCheck:
          'Could you say exactly what you will eat or drink before and after the next important session?',
      minutes: 5,
      completed: completed,
      recommendedNow: false,
    );
  }

  AthleteAcademyLesson _phaseLesson({
    required GameModeAthlete athlete,
    required CoachWeek coachWeek,
    required CoachAthleteProfile profile,
    required CoachTodayRecommendation recommendation,
    required bool completed,
    required DateTime now,
  }) {
    final isTaperLike =
        coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race;
    final title = isTaperLike
        ? 'Taper discipline without panic'
        : recommendation.action == CoachRecommendationAction.recover
        ? 'Recovery as a performance skill'
        : '${coachWeek.phase.displayName} phase operating lesson';
    final domain = isTaperLike
        ? AthleteAcademyLessonDomain.taper
        : AthleteAcademyLessonDomain.recovery;
    final body = isTaperLike
        ? 'Sharpness should come from less noise, not from proving fitness again. ${athlete.focusEvent} only benefits when freshness stays protected.'
        : 'The current week will reward restraint more than bravado if the signals are compromised. The academy grows faster when the week survives intact.';
    return AthleteAcademyLesson(
      id: 'academy_phase_${coachWeek.phase.name}',
      title: title,
      domain: domain,
      priorityLabel: isTaperLike ? 'Phase critical' : 'Execution guardrail',
      summary:
          'A short lesson for what this exact phase is trying to teach right now in ${profile.goal.displayName.toLowerCase()}.',
      whyNow: '$body ${recommendation.headline}',
      drill: isTaperLike
          ? 'Strip one unnecessary stressor from the next 72 hours and keep warm-up, logistics, and bedtime boringly consistent.'
          : 'Choose the smallest clean win for tomorrow and protect it before you try to rescue the whole week emotionally.',
      masteryCheck: isTaperLike
          ? 'Could you name the one behavior that would most easily ruin freshness this week?'
          : 'Do you know what tomorrow’s low-friction win is without opening the app again?',
      minutes: isTaperLike ? 4 : 6,
      completed: completed,
      recommendedNow: false,
    );
  }

  String _recommendedLessonId({
    required GameModeAthlete athlete,
    required CoachWeek coachWeek,
    required CoachConnectedSnapshot connectedSnapshot,
    required CoachTodayRecommendation recommendation,
    required List<AthleteAcademyLesson> lessons,
    required CoachAthleteProfile profile,
  }) {
    if (coachWeek.phase == CoachPhase.taper ||
        coachWeek.phase == CoachPhase.race) {
      return 'academy_phase_${coachWeek.phase.name}';
    }
    if (connectedSnapshot.nutritionScore < 70 ||
        connectedSnapshot.hydrationScore < 70) {
      return 'academy_nutrition_timing';
    }
    if (recommendation.action == CoachRecommendationAction.recover ||
        recommendation.action == CoachRecommendationAction.swap) {
      return 'academy_phase_${coachWeek.phase.name}';
    }
    if (athlete.focusEvent.isNotEmpty) {
      return 'academy_pacing_${profile.goal.name}';
    }
    return lessons.first.id;
  }

  int _academyScore({
    required CoachConnectedSnapshot connectedSnapshot,
    required int completedLessons,
    required int totalLessons,
    required GameModeAthlete athlete,
  }) {
    final completionScore = totalLessons == 0
        ? 0
        : ((completedLessons / totalLessons) * 100).round();
    return ((connectedSnapshot.readinessScore * 0.24) +
            (connectedSnapshot.nutritionScore * 0.18) +
            ((athlete.trainingSessions.clamp(0, 24) / 24) * 100 * 0.18) +
            (completionScore * 0.24) +
            (connectedSnapshot.consistencyDays.clamp(0, 7) / 7 * 100 * 0.16))
        .round()
        .clamp(0, 100);
  }

  String _academySummary({
    required CoachAthleteProfile profile,
    required CoachTodayRecommendation recommendation,
    required CoachConnectedSnapshot connectedSnapshot,
    required int completedLessons,
    required int totalLessons,
  }) {
    return '${profile.goal.displayName} academy should turn lessons into repeatable defaults. Right now readiness is ${connectedSnapshot.readinessScore}/100, support is ${connectedSnapshot.nutritionScore}/100, and $completedLessons of $totalLessons academy lessons are already marked as absorbed.';
  }

  String _returnHook({
    required CoachTodayRecommendation recommendation,
    required CoachConnectedSnapshot connectedSnapshot,
    required GameModeAthlete athlete,
  }) {
    if (recommendation.action == CoachRecommendationAction.recover) {
      return 'Come back after the next recovery touch and close the loop before the academy drifts into theory.';
    }
    if (connectedSnapshot.nutritionScore < 70) {
      return 'The next return should confirm whether support actually improved before the next ${athlete.focusEvent} quality block.';
    }
    return 'The next return should happen after the next meaningful session so the academy can absorb a real lesson, not just a dashboard browse.';
  }

  String _nextMilestoneLabel(int completedLessons, int totalLessons) {
    if (completedLessons >= totalLessons && totalLessons > 0) {
      return 'Academy lesson set cleared';
    }
    final nextTarget = math.min(
      totalLessons,
      math.max(1, completedLessons + 1),
    );
    return 'Reach $nextTarget / $totalLessons mastered lessons';
  }

  List<String> _supportSignals({
    required CoachConnectedSnapshot connectedSnapshot,
    required ResourceVaultSnapshot resourceSnapshot,
    required CoachWeek coachWeek,
  }) {
    return <String>[
      'Phase ${coachWeek.phase.displayName}',
      'Readiness ${connectedSnapshot.readinessScore}/100',
      'Nutrition ${connectedSnapshot.nutritionScore}/100',
      resourceSnapshot.recommendations.isEmpty
          ? 'No extra support lesson queued'
          : '${resourceSnapshot.recommendations.length} support resource${resourceSnapshot.recommendations.length == 1 ? '' : 's'} waiting',
    ];
  }

  DateTime _weekStart(DateTime date) {
    return date.subtract(Duration(days: date.weekday - 1));
  }

  Future<List<_AthleteAcademyProgressEntry>> _loadProgress() async {
    final cached = _progressCache;
    if (cached != null) {
      return List<_AthleteAcademyProgressEntry>.from(cached, growable: false);
    }
    final progress = await _progressStore.load();
    if (progress.isNotEmpty) {
      _progressCache = List<_AthleteAcademyProgressEntry>.from(
        progress,
        growable: false,
      );
      _completedLessonIdsCache = progress.map((item) => item.lessonId).toSet();
    }
    return progress;
  }
}

class _AthleteAcademyProgressEntry {
  final String lessonId;
  final DateTime completedAt;

  const _AthleteAcademyProgressEntry({
    required this.lessonId,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'lessonId': lessonId,
    'completedAt': completedAt.toIso8601String(),
  };

  factory _AthleteAcademyProgressEntry.fromJson(Map<String, dynamic> json) {
    return _AthleteAcademyProgressEntry(
      lessonId: json['lessonId'] as String? ?? '',
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
