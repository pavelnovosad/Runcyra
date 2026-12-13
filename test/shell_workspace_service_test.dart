import 'package:athletics_app/models/event_hub_models.dart';
import 'package:athletics_app/models/nutrition_command_models.dart';
import 'package:athletics_app/models/shell_experience_models.dart';
import 'package:athletics_app/models/shell_workspace_models.dart';
import 'package:athletics_app/models/social_engagement_models.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/setup/shell_workspace_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShellWorkspaceService', () {
    test('prioritizes event pressure when athletics runway is live', () {
      final service = ShellWorkspaceService();

      final snapshot = service.build(
        shellExperience: _shellExperience(),
        nutrition: _nutrition(fuelScore: 82),
        social: _social(),
        athletics: _athletics(),
        wellness: _wellness(readiness: 83),
      );

      expect(snapshot.headline, contains('Athletics'));
      final athleticsLane = snapshot.lanes.firstWhere(
        (lane) => lane.title == 'Athletics',
      );
      final commandLane = snapshot.lanes.firstWhere(
        (lane) => lane.title == 'Command Deck',
      );
      expect(snapshot.bestNextMove.label, 'Check race runway');
      expect(snapshot.bestNextMove.type, ShellWorkspaceLaneType.athletics);
      expect(athleticsLane.badge, 'T-2 days');
      expect(athleticsLane.actionLabel, 'Open race runway');
      expect(athleticsLane.detail, contains('Race runway summary'));
      expect(commandLane.badge, 'Event priority');
      expect(commandLane.actionLabel, 'Open Command Deck');
    });

    test('prioritizes recovery when readiness is low', () {
      final service = ShellWorkspaceService();

      final snapshot = service.build(
        shellExperience: _shellExperience(),
        nutrition: _nutrition(fuelScore: 61),
        social: _social(),
        athletics: null,
        wellness: _wellness(readiness: 54),
      );

      expect(snapshot.headline, contains('Recovery'));
      final profileLane = snapshot.lanes.firstWhere(
        (lane) => lane.title == 'Profile',
      );
      final commandLane = snapshot.lanes.firstWhere(
        (lane) => lane.title == 'Command Deck',
      );
      expect(snapshot.bestNextMove.label, 'Open Recovery Center');
      expect(snapshot.bestNextMove.type, ShellWorkspaceLaneType.profile);
      expect(profileLane.badge, '54/100 readiness');
      expect(profileLane.actionLabel, 'Open recovery center');
      expect(commandLane.badge, 'Recovery priority');
      expect(commandLane.detail, contains('simplify and protect'));
    });
  });
}

ShellExperienceSnapshot _shellExperience() {
  return const ShellExperienceSnapshot(
    mode: ShellExperienceMode.full,
    primaryLabel: 'Today-first performance mode',
    workspaceTitle: 'Performance workspace',
    workspaceSummary:
        'Today, training, and one calmer workspace entry stay primary while nutrition, game, athletics, profile, and command systems stay grouped behind a single intentional layer.',
    commandDeckLabel: 'Command Deck',
    commandDeckSummary:
        'Open the full command stack from the workspace when you want the deeper operating system, not as a co-equal home tab.',
  );
}

NutritionCommandSnapshot _nutrition({required int fuelScore}) {
  return NutritionCommandSnapshot(
    fuelScore: fuelScore,
    fuelLabel: 'Fuel',
    fuelSummary: 'Fuel timing is still adjustable.',
    hydrationRunwayHours: 4,
    hydrationProgress: 0.5,
    proteinProgress: 0.4,
    carbProgress: 0.5,
    calorieProgress: 0.5,
    todayMealsCount: 2,
    todayHydrationMl: 1200,
    metrics: const <NutritionCommandMetric>[],
    timingWindows: const <NutritionTimingWindow>[
      NutritionTimingWindow(
        title: 'Post-session recovery',
        covered: false,
        summary: 'Protein plus carbs still open.',
        detail: 'Recovery window is still open.',
        accent: Color(0xFF10B981),
      ),
    ],
    complianceLanes: const <WeeklyComplianceLane>[],
  );
}

SocialEngagementSnapshot _social() {
  return const SocialEngagementSnapshot(
    rival: SocialRivalSnapshot(
      displayName: 'Nova Blaze',
      focusEvent: '100m',
      rankLabel: '#12',
      overallGap: 4,
      xpGap: 120,
      tensionLabel: 'Catchable',
      summary: 'A nearby rival is creating return pressure.',
    ),
    club: ClubStandingSnapshot(
      clubName: 'Tempo Club',
      seasonLabel: 'Season 2026.5',
      position: 2,
      members: 22,
      score: 118,
      gapToNext: 12,
      summary: 'Club lane is active.',
    ),
    weeklyBattle: WeeklyBattleSnapshot(
      title: 'Weekly battle',
      progressLabel: '118 / 130',
      progress: 0.9,
      targetLabel: '12 pts to next tier',
      summary: 'The weekly battle is active.',
    ),
    sharedMission: SharedMissionSnapshot(
      title: 'Race runway mission',
      windowLabel: '7-day mission',
      membersJoined: 17,
      progressLabel: '3/4 key sessions',
      summary: 'A shared mission is active.',
    ),
    communityProof: <CommunityProofItem>[],
    creatorExport: CreatorExportSnapshot(
      headline: 'Post-race story',
      primaryMetric: '10K race',
      secondaryMetric: 'Peak for a target race',
      shareFormat: 'IG Story',
      summary: 'Export a social-ready proof card.',
    ),
    clubRoster: <ClubMemberPulse>[],
    teamChallenges: <TeamChallengePulse>[],
    communityFeed: <CommunityFeedEntry>[],
  );
}

EventHubSnapshot _athletics() {
  return const EventHubSnapshot(
    headline: 'Event Hub',
    summary: 'Meet summary',
    alertHeadline: '1 tracked meet lane is active.',
    trackedCount: 1,
    watchlistCarryCount: 1,
    featuredVenue: 'Ostrava',
    raceRunwayCount: 1,
    liveResultCount: 1,
    nextCheckLabel: 'T-2 days',
    events: <EventHubEventCard>[],
    raceRunway: EventHubRaceRunway(
      title: 'Diamond League',
      countdownLabel: 'T-2 days',
      surfaceLabel: '100m lane',
      summary: 'Race runway summary',
      fuelCue: 'Fuel cue',
      executionCue: 'Execution cue',
      checklist: <String>['One', 'Two'],
    ),
  );
}

WellnessSnapshot _wellness({required int readiness}) {
  return WellnessSnapshot(
    readinessTitle: readiness >= 75 ? 'Ready' : 'Fragile',
    readinessScore: readiness,
    recoverySummary: 'Recovery lane summary.',
    morningBrief: 'Morning brief.',
    refreshedAt: DateTime.now(),
    metrics: const <WellnessMetric>[],
    insights: const <WellnessInsight>[],
    highlights: const <WellnessHighlight>[],
    breakdown: const <WellnessScoreBreakdown>[],
    dailySummaries: const <WellnessDailySummary>[],
    actionPlan: const WellnessActionPlan(
      label: 'Protect',
      title: 'Protect the stack',
      body: 'Keep the day stable.',
      trainingContext: 'Bias toward manageable load.',
    ),
    confidence: const WellnessConfidence(
      score: 80,
      label: 'Strong',
      summary: 'Signals are stable.',
      missingSignals: <String>[],
    ),
    alerts: const <WellnessAlert>[],
    scoreDrivers: const <WellnessScoreDriver>[],
    weeklyReview: const WellnessWeeklyReview(
      averageReadiness: 72,
      bestDayLabel: 'Tue',
      bestDayScore: 81,
      worstDayLabel: 'Thu',
      worstDayScore: 56,
      limitingFactor: 'Sleep timing drift',
    ),
    sleepCoach: const WellnessSleepCoach(
      title: 'Sleep coach',
      body: 'Protect bedtime.',
      targetBedtime: '22:30',
      regularityGapMinutes: 25,
    ),
    sleepNeed: const WellnessSleepNeed(
      recommendedMinutes: 510,
      baselineMinutes: 480,
      strainAdjustmentMinutes: 15,
      debtAdjustmentMinutes: 15,
      label: 'Needs care',
      summary: 'Sleep slightly extended.',
    ),
    strainTarget: const WellnessStrainTarget(
      target: 55,
      minimum: 35,
      optimalLow: 45,
      optimalHigh: 65,
      cap: 80,
      label: 'Controlled',
      summary: 'Stay in the middle band.',
    ),
    isLive: false,
    recoveryDebt: 10.0,
  );
}
