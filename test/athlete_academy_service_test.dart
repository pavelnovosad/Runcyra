import 'package:athletics_app/models/athlete_academy_models.dart';
import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/resource_vault_models.dart';
import 'package:athletics_app/models/training_plan.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/athlete_academy_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AthleteAcademyService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      AthleteAcademyService.debugClearCache();
    });

    test('prioritizes nutrition timing when support is weak', () async {
      final service = AthleteAcademyService();

      final snapshot = await service.build(
        profile: UserProfile(name: 'Pavel', createdAt: DateTime(2026, 5, 22)),
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel'),
        athlete: GameModeAthlete.defaultFor(
          'Pavel',
        ).copyWith(focusEvent: '1500m', trainingSessions: 12),
        sessions: <TrainingSession>[
          _session(distance: 10, rpe: 7),
          _session(distance: 14, rpe: 8),
        ],
        referenceDate: DateTime(2026, 5, 22),
        connectedSnapshotOverride: _connectedSnapshot(
          readiness: 74,
          nutrition: 52,
          hydration: 60,
        ),
        resourceVaultSnapshotOverride: _resourceSnapshot(),
      );

      expect(snapshot.academyScore, greaterThan(0));
      expect(snapshot.featuredLesson, isNotNull);
      expect(
        snapshot.featuredLesson!.domain,
        AthleteAcademyLessonDomain.nutritionTiming,
      );
      expect(snapshot.featuredLesson!.title, contains('Nutrition timing'));
    });

    test('marks lesson mastered and reloads academy progress', () async {
      final service = AthleteAcademyService();
      final profile = UserProfile(
        name: 'Pavel',
        createdAt: DateTime(2026, 5, 22),
      );
      final identity = AthleteIdentityProfile.defaults(athleteName: 'Pavel');
      final athlete = GameModeAthlete.defaultFor(
        'Pavel',
      ).copyWith(focusEvent: '800m', trainingSessions: 10);

      final before = await service.build(
        profile: profile,
        identity: identity,
        athlete: athlete,
        sessions: <TrainingSession>[_session(distance: 8, rpe: 7)],
        referenceDate: DateTime(2026, 5, 22),
        connectedSnapshotOverride: _connectedSnapshot(
          readiness: 82,
          nutrition: 80,
          hydration: 78,
        ),
        resourceVaultSnapshotOverride: _resourceSnapshot(),
      );

      final lessonId = before.featuredLesson!.id;
      await service.markLessonCompleted(lessonId);

      final after = await service.build(
        profile: profile,
        identity: identity,
        athlete: athlete,
        sessions: <TrainingSession>[_session(distance: 8, rpe: 7)],
        referenceDate: DateTime(2026, 5, 22),
        connectedSnapshotOverride: _connectedSnapshot(
          readiness: 82,
          nutrition: 80,
          hydration: 78,
        ),
        resourceVaultSnapshotOverride: _resourceSnapshot(),
      );

      expect(
        after.lessons.firstWhere((lesson) => lesson.id == lessonId).completed,
        isTrue,
      );
    });
  });
}

TrainingSession _session({required double distance, required int rpe}) {
  return TrainingSession(
    id: 'session-$distance-$rpe',
    dateTime: DateTime(2026, 5, 20),
    distance: distance,
    duration: const Duration(minutes: 48),
    movingTime: const Duration(minutes: 46),
    heartRateZone: 3,
    paceZone: 3,
    perceivedExertion: rpe,
    activityType: ActivityType.running,
  );
}

CoachConnectedSnapshot _connectedSnapshot({
  required int readiness,
  required int nutrition,
  required int hydration,
}) {
  return CoachConnectedSnapshot(
    athleteName: 'Pavel',
    recentSessions: 6,
    consistencyDays: 4,
    readinessScore: readiness,
    fatigueScore: 44,
    acuteLoad: 52,
    chronicLoad: 48,
    maxHeartRate: 190,
    recentRunKm: 34,
    recentRideHours: 0,
    thresholdPaceSeconds: 240,
    runningCriticalPower: null,
    cyclingFtp: null,
    easyHrRange: '130-145 bpm',
    thresholdHrRange: '168-178 bpm',
    easyPaceRange: '5:15-5:40/km',
    thresholdPaceRange: '4:00-4:10/km',
    runningEasyPowerRange: null,
    runningThresholdPowerRange: null,
    cyclingEndurancePowerRange: null,
    cyclingThresholdPowerRange: null,
    hasPowerData: false,
    hasHeartRateData: true,
    hasSyncedData: false,
    primarySource: 'Local training history',
    detectedDiscipline: CoachDiscipline.running,
    nutritionScore: nutrition,
    hydrationScore: hydration,
    proteinTargetHitPercent: 62,
    carbTargetHitPercent: 58,
    hydrationTargetHitPercent: 61,
    predictedRace: '5k',
    predictedRaceTime: '21:20',
    goalPace: '4:16/km',
    lastDataChangeAt: DateTime(2026, 5, 22),
    lastReplanReason: 'Test',
    summary: 'Snapshot summary',
    userContext: UserProfile(
      name: 'Pavel',
      createdAt: DateTime(2026, 5, 22),
    ).context,
  );
}

ResourceVaultSnapshot _resourceSnapshot() {
  const item = ResourceVaultItem(
    id: 'friction_audit_lesson',
    title: 'Friction Audit Lesson',
    summary: 'Identify where follow-through is breaking down.',
    collectionId: 'collection_consistency',
    type: ResourceContentType.lesson,
    minutes: 7,
    energyTag: 'Clarity',
    accent: Color(0xFF10B981),
  );
  return const ResourceVaultSnapshot(
    vaultScore: 72,
    vaultLabel: 'Resource Engine Building',
    vaultSummary: 'Summary',
    metrics: <ResourceVaultMetric>[],
    recommendations: <ResourceRecommendationCard>[
      ResourceRecommendationCard(
        item: item,
        reason: 'A lesson is ready.',
        priorityLabel: 'Useful next',
      ),
    ],
    collections: <ResourceVaultCollection>[],
    recentProgress: <ResourceProgressEntry>[],
  );
}
