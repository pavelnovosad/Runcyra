import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/athlete_identity_profile.dart';
import '../../models/challenge_hub_models.dart';
import '../../models/event_hub_models.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/social_engagement_models.dart';
import '../../models/today_brief_models.dart';
import '../../models/training_session.dart';
import '../../models/wellness_snapshot.dart';
import '../../models/cycle_command_models.dart';
import '../../models/user_profile.dart';
import '../../models/glucose_command_models.dart';
import '../activity/activity_storytelling_service.dart';
import 'race_day_conditions_service.dart';
import '../health/menstrual_cycle_service.dart';
import '../weather/weather_service.dart';

class TodayBriefService {
  const TodayBriefService()
    : _storytellingService = const ActivityStorytellingService(),
      _raceDayConditionsService = const RaceDayConditionsService();

  final ActivityStorytellingService _storytellingService;
  final RaceDayConditionsService _raceDayConditionsService;

  TodayBriefSnapshot build({
    required AthleteIdentityProfile identity,
    required List<TrainingSession> sessions,
    required NutritionCommandSnapshot nutrition,
    required HabitsDashboardSnapshot habits,
    required ChallengeHubSnapshot challenges,
    required GameModeAthlete gameAthlete,
    required SocialEngagementSnapshot social,
    required WellnessSnapshot wellness,
    required double proteinToday,
    required double proteinTarget,
    required double waterTodayLiters,
    required int followedAthletesCount,
    required int savedArticlesCount,
    EventHubSnapshot? athletics,
    RaceDayConditionsCue? resolvedConditions,
    CycleCommandSnapshot? cycle,
    UserProfile? profile,
    WeatherData? weather,
    GlucoseCommandSnapshot? glucose,
  }) {
    final now = DateTime.now();
    final todaySessions = sessions
        .where((session) => _isSameDay(session.dateTime, now))
        .toList();
    final futureRace =
        sessions
            .where((session) => session.isRace && session.dateTime.isAfter(now))
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final completedSessions =
        sessions.where((session) => !session.dateTime.isAfter(now)).toList()
          ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final race = futureRace.isNotEmpty ? futureRace.first : null;
    final latestCompleted = completedSessions.isNotEmpty
        ? completedSessions.first
        : null;
    final weekSessions = sessions
        .where(
          (session) =>
              !session.dateTime.isBefore(now.subtract(const Duration(days: 6))),
        )
        .toList();
    final weekDistance = weekSessions.fold<double>(
      0,
      (sum, session) => sum + session.distance,
    );
    final trainingProgress = math.min(
      1,
      todaySessions.isEmpty
          ? weekSessions.length / identity.cadenceSessionsPerWeek
          : 1,
    );
    final proteinProgress = proteinTarget <= 0
        ? 0.0
        : (proteinToday / proteinTarget).clamp(0, 1).toDouble();
    final hydrationProgress = nutrition.hydrationProgress.clamp(0, 1);
    final recoveryProgress = (wellness.readinessScore / 100).clamp(0, 1);

    // 🌸 Menstrual Cycle Hormone-Driven load adjustments
    String? hormonalAdvice;
    double loadMultiplier = 1.0;
    if (profile?.gender == AthleteGender.female && cycle != null) {
      loadMultiplier = MenstrualCycleService.instance.getLoadMultiplier(
        cycle.currentPhase,
        cycle.symptomLoad,
      );
      final phaseCz = MenstrualCycleService.instance.getPhaseNameCz(
        cycle.currentPhase,
      );
      final adviceCz = MenstrualCycleService.instance.getTrainingAdvice(
        cycle.currentPhase,
      );
      hormonalAdvice =
          '🌸 Hormonální adaptér: $phaseCz (Den ${cycle.dayOfCycle}). $adviceCz';
    }

    // 🌧️ Real-Time Weather & Wind pacing & hydration adjustments
    double pacingDelta = 0.0;
    int recommendedHydration = 500;
    String? weatherAdvice;
    if (weather != null) {
      pacingDelta = weather.calculatePacingDelta();
      recommendedHydration = weather.getRecommendedHydrationMlPerHour();

      final List<String> warnings = [];
      if (weather.temperature >= 26) {
        warnings.add('Horko (${weather.temperature.toStringAsFixed(1)}°C).');
      } else if (weather.temperature <= 4) {
        warnings.add('Mráz (${weather.temperature.toStringAsFixed(1)}°C).');
      }
      if (weather.windSpeed > 20) {
        warnings.add(
          'Silný vítr (${weather.windSpeed.toStringAsFixed(0)} km/h).',
        );
      }
      if (weather.aqi > 100) {
        warnings.add('Špatná kvalita vzduchu (AQI ${weather.aqi}).');
      }

      if (warnings.isNotEmpty) {
        weatherAdvice = '🌤️ Meteo upozornění: ${warnings.join(" ")}';
      }
    }

    final headline = race != null
        ? 'Today is about protecting the runway to ${race.trainingTag ?? race.activityType.displayName}.'
        : identity.isRaceDriven
        ? 'Today is a controlled step toward ${identity.seasonTarget.toLowerCase()}.'
        : 'Today is a repeatable win for the ${identity.athleteType.toLowerCase()} system.';

    // Dynamic summary incorporating weather & cycle indicators if applicable
    String summary =
        '${identity.dailyIdentityLine}. ${identity.recoveryBias}. ${identity.socialTrigger}';
    if (loadMultiplier < 1.0) {
      summary +=
          ' 🌸 Tréninkový limit upraven (${(loadMultiplier * 100).round()}%).';
    }
    if (pacingDelta > 0) {
      summary += ' ⏱️ Meteo delta +${pacingDelta.toStringAsFixed(0)}s/km.';
    }
    if (_hasMeasuredHypoglycemia(glucose)) {
      summary +=
          ' 🚨 Varování CGM: Kriticky nízká hladina glukózy (${glucose!.cgmLiveValue} mg/dL)!';
    }

    final winCondition = _resolveWinCondition(
      identity: identity,
      todaySessionsCount: todaySessions.length,
      fuelScore: nutrition.fuelScore,
      readinessScore: wellness.readinessScore,
    );

    // Dynamic details for priorities
    String trainingDetail = race != null
        ? 'Next race signal: ${_daysLabel(now, race.dateTime)}. Keep the session aligned with ${identity.seasonTarget.toLowerCase()}.'
        : todaySessions.isEmpty
        ? 'The key physical win is still open. One session closes the main loop.'
        : 'The physical signal is already logged. Convert it into progression, not extra noise.';

    if (pacingDelta > 0.0) {
      trainingDetail +=
          '\n\n⏱️ Meteo pacing delta: +${pacingDelta.toStringAsFixed(1)} s/km (doporučené zpomalení vůči zónám).';
    }
    if (loadMultiplier < 1.0) {
      trainingDetail +=
          '\n\n🌸 Hormonální adaptace: Zátěžový limit nastaven na ${(loadMultiplier * 100).round()}% kapacity.';
    }

    String fuelDetail =
        'Fuel score ${nutrition.fuelScore}/100 with ${waterTodayLiters.toStringAsFixed(1)}L logged. Close the next feeding window before the day drifts.';
    fuelDetail +=
        '\n\n💧 Doporučená hydratace při zátěži: $recommendedHydration ml/hod (upraveno dle aktuální teploty a vlhkosti).';

    String recoveryDetail =
        '${wellness.recoverySummary}. ${wellness.actionPlan.trainingContext}';
    if (hormonalAdvice != null) {
      recoveryDetail += '\n\n$hormonalAdvice';
    }
    if (weatherAdvice != null) {
      recoveryDetail += '\n\n$weatherAdvice';
    }

    final priorities = <TodayPriority>[
      TodayPriority(
        title: 'Training',
        value: todaySessions.isEmpty
            ? 'Not closed yet'
            : '${todaySessions.length} session done',
        detail: trainingDetail,
        progress: trainingProgress.toDouble(),
        accent: const Color(0xFF3B82F6),
        icon: Icons.directions_run_rounded,
        ctaLabel: todaySessions.isEmpty ? 'Open training' : 'Review session',
        route: TodayBriefRoute.training,
      ),
      TodayPriority(
        title: 'Fuel',
        value: '${proteinToday.round()}g / ${proteinTarget.round()}g',
        detail: fuelDetail,
        progress: math.max(proteinProgress, hydrationProgress).toDouble(),
        accent: const Color(0xFF10B981),
        icon: Icons.restaurant_rounded,
        ctaLabel: 'Open nutrition',
        route: TodayBriefRoute.nutrition,
      ),
      TodayPriority(
        title: 'Recovery',
        value: '${wellness.readinessScore}/100',
        detail: recoveryDetail,
        progress: recoveryProgress.toDouble(),
        accent: _readinessAccent(wellness.readinessScore),
        icon: Icons.favorite_rounded,
        ctaLabel: 'Open recovery',
        route: TodayBriefRoute.profile,
      ),
    ];

    final coachActions = _buildCoachActions(
      identity: identity,
      wellness: wellness,
      nutrition: nutrition,
      todaySessions: todaySessions,
      race: race,
      glucose: glucose,
    );
    final afterAction = _buildAfterActionReadout(
      latestCompleted: latestCompleted,
      now: now,
    );

    final raceCompanion = _buildRaceCompanion(
      identity: identity,
      race: race,
      nutrition: nutrition,
      wellness: wellness,
      todaySessions: todaySessions,
      resolvedConditions: resolvedConditions,
    );

    final seasonJourney = <SeasonJourneyMoment>[
      SeasonJourneyMoment(
        label: 'Season target',
        title: identity.seasonTarget,
        detail:
            '${identity.experienceLevel} athlete in a ${identity.weeklyCadence.toLowerCase()} rhythm.',
        accent: const Color(0xFF38BDF8),
      ),
      SeasonJourneyMoment(
        label: 'Current load',
        title:
            '${weekSessions.length} sessions | ${weekDistance.toStringAsFixed(weekDistance >= 100 ? 0 : 1)} km',
        detail:
            'This is the real work the season journey can currently absorb from the training side.',
        accent: const Color(0xFF22C55E),
      ),
      SeasonJourneyMoment(
        label: 'Recovery window',
        title: '${wellness.readinessTitle} ${wellness.readinessScore}/100',
        detail: wellness.weeklyReview.limitingFactor,
        accent: _readinessAccent(wellness.readinessScore),
      ),
      SeasonJourneyMoment(
        label: 'Game bridge',
        title: 'Week ${gameAthlete.seasonWeek} | ${gameAthlete.focusEvent}',
        detail:
            'Unity progression now matters more when it follows the real cadence, output, and freshness of the current week.',
        accent: const Color(0xFFF59E0B),
      ),
    ];

    final socialPulse = TodaySocialPulse(
      rivalHeadline: social.rival == null
          ? '${gameAthlete.focusEvent} rival pressure is not locked yet, but the weekly battle is already building.'
          : '${social.rival!.displayName} is live in ${social.rival!.focusEvent} with ${social.rival!.overallGap} OVR and ${social.rival!.xpGap} XP still separating the chase.',
      clubHeadline:
          '${social.club.clubName} club battle sits #${social.club.position} in ${social.club.seasonLabel} with ${social.club.score} points. ${social.weeklyBattle.targetLabel}.',
      athleticsHeadline: athletics == null
          ? 'Athletics memory is still quiet, so the daily ritual cannot yet lean on meet pressure.'
          : athletics.raceRunway != null
          ? '${athletics.raceRunway!.title} is active with ${athletics.raceRunway!.countdownLabel.toLowerCase()} and ${athletics.nextCheckLabel.toLowerCase()} as the next event check.'
          : '${athletics.featuredVenue} is the current event lane with ${athletics.liveResultCount} live result signal${athletics.liveResultCount == 1 ? '' : 's'} and ${athletics.nextCheckLabel.toLowerCase()} as the next return window.',
      sharePrompt:
          '${social.creatorExport.headline}: ${social.creatorExport.primaryMetric} for ${social.creatorExport.shareFormat}. ${social.creatorExport.summary}',
      returnReason:
          athletics != null &&
              (athletics.liveResultCount > 0 || athletics.raceRunwayCount > 0)
          ? 'Athletics now has real return pressure too: ${athletics.alertHeadline}'
          : followedAthletesCount > 0 || savedArticlesCount > 0
          ? 'Athletics already has memory here with $followedAthletesCount followed athletes and $savedArticlesCount saved stories, and the social loop now has a weekly battle to feed.'
          : '${social.sharedMission.title} is ready. Add athlete/news memory next so the social loop survives between workouts.',
    );

    return TodayBriefSnapshot(
      headline: headline,
      summary: summary,
      winCondition: winCondition,
      priorities: priorities,
      afterAction: afterAction,
      coachActions: coachActions,
      raceCompanion: raceCompanion,
      seasonJourney: seasonJourney,
      socialPulse: socialPulse,
      recoveryScore: wellness.readinessScore,
    );
  }

  /// Whether a real sensor reported a hypoglycemic value.
  ///
  /// Telling an athlete their blood sugar is critically low is the one place
  /// this codebase must not guess, and `cgmLiveValue` is inferred from meals
  /// and training whenever no vendor integration is connected. Both warning
  /// paths go through here so they cannot drift apart — they already had,
  /// leaving the louder of the two firing on arithmetic.
  bool _hasMeasuredHypoglycemia(GlucoseCommandSnapshot? glucose) {
    final connection = glucose?.cgmConnection;
    if (connection == null || connection.isSimulated) return false;
    final value = glucose?.cgmLiveValue;
    return value != null && value < 70;
  }

  List<TodayCoachAction> _buildCoachActions({
    required AthleteIdentityProfile identity,
    required WellnessSnapshot wellness,
    required NutritionCommandSnapshot nutrition,
    required List<TrainingSession> todaySessions,
    required TrainingSession? race,
    GlucoseCommandSnapshot? glucose,
  }) {
    final actions = <TodayCoachAction>[];

    // 🚨 Glycogen Depletion Alert based on live Dexcom/Libre CGM stream (F.3)
    if (_hasMeasuredHypoglycemia(glucose)) {
      actions.add(
        TodayCoachAction(
          title: 'Glycogen Depletion Alert',
          detail:
              '⚠️ Tvůj CGM senzor detekoval pokles glykémie na ${glucose!.cgmLiveValue} mg/dL. Glykogenové zásoby jsou kriticky vyčerpány. Okamžitě doplň 40g rychlých sacharidů (gel, banán) pro záchranu tréninku a ochranu svalové hmoty.',
          label: 'Výživový velín',
          icon: Icons.warning_rounded,
          accent: const Color(0xFFEF4444),
          route: TodayBriefRoute.nutrition,
        ),
      );
    }

    if (wellness.readinessScore < 65) {
      actions.add(
        TodayCoachAction(
          title: 'Reduce intensity',
          detail:
              'Readiness is the current bottleneck. Lower the ask before the day becomes expensive.',
          label: 'Recovery center',
          icon: Icons.favorite_rounded,
          accent: const Color(0xFFEF4444),
          route: TodayBriefRoute.profile,
        ),
      );
    } else {
      actions.add(
        TodayCoachAction(
          title: 'Commit the session',
          detail: todaySessions.isEmpty
              ? 'The day still needs one real physical signal.'
              : 'The next move is to analyze and absorb the session you already logged.',
          label: 'Training lane',
          icon: Icons.fitness_center_rounded,
          accent: const Color(0xFF3B82F6),
          route: TodayBriefRoute.training,
        ),
      );
    }

    actions.add(
      TodayCoachAction(
        title: 'Tighten fuel timing',
        detail:
            'Fuel score ${nutrition.fuelScore}/100 means nutrition can still change the quality of the next hours.',
        label: 'Fuel layer',
        icon: Icons.restaurant_rounded,
        accent: const Color(0xFF10B981),
        route: TodayBriefRoute.nutrition,
      ),
    );

    actions.add(
      TodayCoachAction(
        title: race != null
            ? 'Protect race runway'
            : 'Convert into progression',
        detail: race != null
            ? 'The race companion should shape decisions until ${race.dateTime.toLocal()}.'
            : 'Open the game layer only after the real-world work has a meaningful signal to push forward.',
        label: race != null ? 'Race companion' : 'Game bridge',
        icon: race != null ? Icons.flag_rounded : Icons.emoji_events_rounded,
        accent: const Color(0xFFF59E0B),
        route: race != null ? TodayBriefRoute.training : TodayBriefRoute.game,
      ),
    );

    if (identity.socialMode == 'Team battle' ||
        identity.socialMode == 'Rival pressure') {
      actions.add(
        TodayCoachAction(
          title: 'Check the pressure',
          detail:
              'A social return loop only works when you can feel who or what you are chasing.',
          label: 'Athletics & rivals',
          icon: Icons.groups_rounded,
          accent: const Color(0xFF8B5CF6),
          route: TodayBriefRoute.athletics,
        ),
      );
    }

    return actions.take(4).toList(growable: false);
  }

  TodayAfterActionReadout? _buildAfterActionReadout({
    required TrainingSession? latestCompleted,
    required DateTime now,
  }) {
    if (latestCompleted == null) {
      return null;
    }
    final age = now.difference(latestCompleted.dateTime);
    if (age > const Duration(days: 2)) {
      return null;
    }

    final summary = _storytellingService.build(latestCompleted);
    return TodayAfterActionReadout(
      label: summary.label,
      headline: summary.meaningHeadline,
      meaningLine: summary.meaningBody,
      tomorrowLine: '${summary.tomorrowHeadline} ${summary.tomorrowBody}',
      carryoverLabel: summary.carryoverLabel,
      recoveryLabel: summary.recoveryLabel,
      keySignals: summary.keySignals.take(3).toList(growable: false),
      primaryLabel: latestCompleted.isRace
          ? 'Review race signal'
          : 'Review session signal',
      route: TodayBriefRoute.training,
    );
  }

  TodayRaceCompanion _buildRaceCompanion({
    required AthleteIdentityProfile identity,
    required TrainingSession? race,
    required NutritionCommandSnapshot nutrition,
    required WellnessSnapshot wellness,
    required List<TrainingSession> todaySessions,
    RaceDayConditionsCue? resolvedConditions,
  }) {
    if (race == null) {
      return TodayRaceCompanion(
        title: 'Live race companion',
        countdownLabel: 'No race locked yet',
        summary:
            'The race layer should still prepare the next key effort, not wait until a calendar event exists.',
        conditionsLine:
            'Conditions cue: there is no race-day weather to read yet, so treat today as a rehearsal for controllable execution.',
        pacingLine:
            'Pacing cue: use today to rehearse the opening rhythm of your ${identity.focusEvent}.',
        fuelLine:
            'Fuel cue: protect the next feeding window while fuel score sits at ${nutrition.fuelScore}/100.',
        gearLine:
            'Kit cue: keep one simple pre-race setup alive now so the next event does not start from friction.',
        mentalCue:
            'Mental cue: win the first controlled action, not the fantasy version of the whole season.',
        checklist: <String>[
          todaySessions.isEmpty
              ? 'Lock one training signal'
              : 'Review today’s session',
          'Protect sleep and recovery runway',
          'Keep one shareable or rival-facing outcome alive',
        ],
        primaryLabel: 'Open training',
        route: TodayBriefRoute.training,
      );
    }

    final days = race.dateTime.difference(DateTime.now()).inDays;
    final conditions =
        resolvedConditions ??
        _raceDayConditionsService.build(identity: identity, race: race);
    return TodayRaceCompanion(
      title: race.trainingTag ?? 'Target race',
      countdownLabel: days <= 0
          ? 'Race day'
          : 'T-$days day${days == 1 ? '' : 's'}',
      summary:
          'The app should help with pacing, fuel, freshness, and execution instead of just showing the event on a calendar.',
      conditionsLine: conditions.conditionsLine,
      pacingLine:
          'Pacing cue: first third controlled, middle third patient, closing third committed for ${race.activityType.displayName.toLowerCase()}.',
      fuelLine:
          'Fuel cue: ${nutrition.fuelSummary} Recovery score is ${wellness.readinessScore}/100, so do not force extra volume.',
      gearLine: conditions.gearLine,
      mentalCue:
          'Mental cue: ${identity.athleteType} energy. Stay inside the race plan long enough to use the work you already banked.',
      checklist: <String>[
        'Check sleep and readiness tonight',
        'Protect hydration and carbs before race day',
        'Review kit, pacing, and warm-up cues',
      ],
      primaryLabel: 'Open race prep',
      route: TodayBriefRoute.training,
    );
  }

  String _resolveWinCondition({
    required AthleteIdentityProfile identity,
    required int todaySessionsCount,
    required int fuelScore,
    required int readinessScore,
  }) {
    if (readinessScore < 65) {
      return 'Win condition: finish the day more recovered than you started it.';
    }
    if (todaySessionsCount == 0) {
      return identity.isRaceDriven
          ? 'Win condition: complete the key session without stealing freshness from the next race signal.'
          : 'Win condition: log one meaningful session and keep enough energy to repeat tomorrow.';
    }
    if (fuelScore < 70) {
      return 'Win condition: back the work with cleaner fuel timing before the day ends.';
    }
    return 'Win condition: convert today’s signal into momentum for the rest of the week.';
  }

  static Color _readinessAccent(int score) {
    if (score >= 80) return const Color(0xFF22C55E);
    if (score >= 65) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  static String _daysLabel(DateTime now, DateTime then) {
    final days = then.difference(now).inDays;
    if (days <= 0) return 'today';
    if (days == 1) return 'tomorrow';
    return 'in $days days';
  }

  static bool _isSameDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }
}
