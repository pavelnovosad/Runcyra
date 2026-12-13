import 'package:athletics_app/models/athlete_identity_profile.dart';
import 'package:athletics_app/models/challenge.dart';
import 'package:athletics_app/models/challenge_hub_models.dart';
import 'package:athletics_app/models/event_hub_models.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/nutrition_command_models.dart';
import 'package:athletics_app/models/social_engagement_models.dart';
import 'package:athletics_app/models/today_brief_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/today/today_brief_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TodayBriefService', () {
    test('prioritizes recovery when readiness is low', () {
      final service = TodayBriefService();
      final snapshot = service.build(
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel')
            .copyWith(
              primaryGoal: 'Return after a break',
              athleteType: 'Comeback athlete',
              seasonTarget: 'Rebuild without setbacks',
            ),
        sessions: const <TrainingSession>[],
        nutrition: _nutrition(fuelScore: 58),
        habits: _habits(),
        challenges: _challenges(),
        gameAthlete: GameModeAthlete.defaultFor('Pavel'),
        social: _social(),
        wellness: _wellness(readiness: 52),
        proteinToday: 45,
        proteinTarget: 140,
        waterTodayLiters: 1.1,
        followedAthletesCount: 0,
        savedArticlesCount: 0,
        athletics: null,
      );

      expect(snapshot.winCondition, contains('more recovered'));
      expect(snapshot.coachActions.first.title, 'Reduce intensity');
      expect(snapshot.priorities.last.route, TodayBriefRoute.profile);
    });

    test('creates race-focused companion when a future race exists', () {
      final service = TodayBriefService();
      final snapshot = service.build(
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel')
            .copyWith(
              primaryGoal: 'Prepare for racing',
              seasonTarget: 'Peak for a target race',
              socialMode: 'Team battle',
            ),
        sessions: <TrainingSession>[
          TrainingSession(
            id: 'race-1',
            dateTime: DateTime.now().add(const Duration(days: 5)),
            distance: 10,
            duration: const Duration(minutes: 42),
            heartRateZone: 4,
            paceZone: 4,
            perceivedExertion: 8,
            isRace: true,
            trainingTag: 'City 10K',
          ),
        ],
        nutrition: _nutrition(fuelScore: 82),
        habits: _habits(),
        challenges: _challenges(),
        gameAthlete: GameModeAthlete.defaultFor('Pavel'),
        social: _social(),
        wellness: _wellness(readiness: 84),
        proteinToday: 120,
        proteinTarget: 140,
        waterTodayLiters: 2.4,
        followedAthletesCount: 2,
        savedArticlesCount: 1,
        athletics: _athletics(),
      );

      expect(snapshot.raceCompanion.title, 'City 10K');
      expect(snapshot.raceCompanion.countdownLabel, contains('T-'));
      expect(
        snapshot.raceCompanion.conditionsLine,
        contains('Likely conditions'),
      );
      expect(snapshot.raceCompanion.gearLine, contains('Kit cue'));
      expect(snapshot.socialPulse.clubHeadline, contains('club battle'));
      expect(
        snapshot.socialPulse.athleticsHeadline,
        contains('Diamond League'),
      );
      expect(snapshot.socialPulse.returnReason, contains('tracked meet lane'));
    });

    test('keeps race companion actionable even without a locked race', () {
      final service = TodayBriefService();
      final snapshot = service.build(
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel'),
        sessions: const <TrainingSession>[],
        nutrition: _nutrition(fuelScore: 74),
        habits: _habits(),
        challenges: _challenges(),
        gameAthlete: GameModeAthlete.defaultFor('Pavel'),
        social: _social(),
        wellness: _wellness(readiness: 78),
        proteinToday: 85,
        proteinTarget: 140,
        waterTodayLiters: 1.8,
        followedAthletesCount: 1,
        savedArticlesCount: 0,
        athletics: _athletics(),
      );

      expect(snapshot.raceCompanion.countdownLabel, 'No race locked yet');
      expect(
        snapshot.raceCompanion.conditionsLine,
        contains('there is no race-day weather'),
      );
      expect(snapshot.raceCompanion.gearLine, contains('pre-race setup'));
    });

    test('adds post-session storytelling when a recent race was logged', () {
      final service = TodayBriefService();
      final snapshot = service.build(
        identity: AthleteIdentityProfile.defaults(athleteName: 'Pavel')
            .copyWith(
              primaryGoal: 'Prepare for racing',
              seasonTarget: 'Peak for a target race',
              socialMode: 'Rival pressure',
            ),
        sessions: <TrainingSession>[
          TrainingSession(
            id: 'race-yesterday',
            dateTime: DateTime.now().subtract(const Duration(hours: 16)),
            distance: 5,
            duration: const Duration(minutes: 19, seconds: 55),
            movingTime: const Duration(minutes: 19, seconds: 55),
            heartRateZone: 4,
            paceZone: 4,
            perceivedExertion: 9,
            isRace: true,
            trainingTag: '5K rust-buster',
            notes: '5k race',
            distanceBySecond: _distanceSeriesFromKmSplits(const <int>[
              220,
              235,
              240,
              245,
              255,
            ]),
          ),
        ],
        nutrition: _nutrition(fuelScore: 82),
        habits: _habits(),
        challenges: _challenges(),
        gameAthlete: GameModeAthlete.defaultFor('Pavel'),
        social: _social(),
        wellness: _wellness(readiness: 84),
        proteinToday: 120,
        proteinTarget: 140,
        waterTodayLiters: 2.4,
        followedAthletesCount: 2,
        savedArticlesCount: 1,
        athletics: _athletics(),
      );

      expect(snapshot.afterAction, isNotNull);
      expect(snapshot.afterAction!.label, 'Race readout');
      expect(snapshot.afterAction!.headline, contains('pacing leaked'));
      expect(
        snapshot.afterAction!.tomorrowLine,
        contains('Tomorrow needs recovery'),
      );
      expect(snapshot.afterAction!.carryoverLabel, '5 km');
      expect(snapshot.afterAction!.route, TodayBriefRoute.training);
    });
  });
}

NutritionCommandSnapshot _nutrition({required int fuelScore}) {
  return NutritionCommandSnapshot(
    fuelScore: fuelScore,
    fuelLabel: fuelScore >= 75 ? 'Ready' : 'Needs work',
    fuelSummary: 'Fuel timing is still adjustable.',
    hydrationRunwayHours: 3,
    hydrationProgress: 0.5,
    proteinProgress: 0.4,
    carbProgress: 0.5,
    calorieProgress: 0.5,
    todayMealsCount: 2,
    todayHydrationMl: 1200,
    metrics: const <NutritionCommandMetric>[
      NutritionCommandMetric(
        label: 'Hydration',
        value: '1.2',
        unit: 'L',
        status: 'Building',
        summary: 'Hydration is moving but not complete.',
        progress: 0.5,
        accent: Color(0xFF38BDF8),
      ),
      NutritionCommandMetric(
        label: 'Protein',
        value: '45',
        unit: 'g',
        status: 'Open',
        summary: 'Protein timing is still open.',
        progress: 0.4,
        accent: Color(0xFF22C55E),
      ),
    ],
    timingWindows: const <NutritionTimingWindow>[
      NutritionTimingWindow(
        title: 'Post-session',
        covered: false,
        summary: 'Protein plus carbs still open.',
        detail: 'Take recovery nutrition inside the next window.',
        accent: Color(0xFF10B981),
      ),
    ],
    complianceLanes: const <WeeklyComplianceLane>[],
  );
}

HabitsDashboardSnapshot _habits() {
  return const HabitsDashboardSnapshot(
    habits: <HabitDefinition>[],
    progress: <HabitProgress>[],
    completionRate: 0.67,
    activeStreaks: 3,
    bestStreak: 9,
    latestCheckIn: null,
  );
}

ChallengeHubSnapshot _challenges() {
  return const ChallengeHubSnapshot(
    totalUnlocked: 4,
    totalChallenges: 12,
    momentumScore: 71,
    momentumLabel: 'Building',
    unlockedDensity: 0.33,
    activeMissions: <ChallengeHubMission>[],
    lanes: <ChallengeHubLane>[],
    pinnedChallenges: <Challenge>[],
    nearUnlocks: <Challenge>[],
    forgeCards: <ChallengeForgeCard>[],
    squadBattles: <SquadBattleCard>[],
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
    communityProof: <CommunityProofItem>[
      CommunityProofItem(
        headline: 'Long run proof',
        detail: 'Visible progress',
        badge: 'Training proof',
      ),
    ],
    creatorExport: CreatorExportSnapshot(
      headline: 'Post-race story',
      primaryMetric: '10K race',
      secondaryMetric: 'Peak for a target race',
      shareFormat: 'IG Story',
      summary: 'Export a social-ready proof card.',
    ),
    clubRoster: <ClubMemberPulse>[
      ClubMemberPulse(
        name: 'Pavel',
        role: 'You',
        momentumLabel: 'Stable',
        contributionLabel: '+18 pts',
        isUser: true,
      ),
    ],
    teamChallenges: <TeamChallengePulse>[
      TeamChallengePulse(
        title: 'Tempo week',
        progress: 0.8,
        progressLabel: '4/5 sessions',
        rewardLabel: 'Club XP',
        summary: 'The squad is close to the weekly threshold.',
      ),
    ],
    communityFeed: <CommunityFeedEntry>[
      CommunityFeedEntry(
        headline: 'Visible progress',
        detail: 'The group is still active today.',
        contextLabel: 'Team pulse',
        highlighted: true,
      ),
    ],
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
    events: <EventHubEventCard>[
      EventHubEventCard(
        venue: 'Ostrava',
        latestDateLabel: '22 May',
        athleteId: 'athlete_1',
        headlineAthlete: 'Athlete',
        markLabel: '10.20',
        countryCode: 'CZE',
        reason: 'Reason',
        isTracked: true,
        isFollowed: true,
        resultsLabel: 'Watchlist-linked results',
        signalLabel: 'Live tracked lane',
        returnWindowLabel: 'Tonight',
        nextActionLine: 'Check again tonight.',
      ),
    ],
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

List<double> _distanceSeriesFromKmSplits(List<int> splitSeconds) {
  final series = <double>[0];
  var cumulativeKm = 0.0;

  for (final splitSecondsValue in splitSeconds) {
    for (var second = 1; second <= splitSecondsValue; second++) {
      series.add(cumulativeKm + (second / splitSecondsValue));
    }
    cumulativeKm += 1.0;
  }

  return series;
}
