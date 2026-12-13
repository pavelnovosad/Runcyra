import 'package:flutter/material.dart';

class TodayPriority {
  const TodayPriority({
    required this.title,
    required this.value,
    required this.detail,
    required this.progress,
    required this.accent,
    required this.icon,
    required this.ctaLabel,
    required this.route,
  });

  final String title;
  final String value;
  final String detail;
  final double progress;
  final Color accent;
  final IconData icon;
  final String ctaLabel;
  final TodayBriefRoute route;
}

class TodayCoachAction {
  const TodayCoachAction({
    required this.title,
    required this.detail,
    required this.label,
    required this.icon,
    required this.accent,
    required this.route,
  });

  final String title;
  final String detail;
  final String label;
  final IconData icon;
  final Color accent;
  final TodayBriefRoute route;
}

class TodayRaceCompanion {
  const TodayRaceCompanion({
    required this.title,
    required this.countdownLabel,
    required this.summary,
    required this.conditionsLine,
    required this.pacingLine,
    required this.fuelLine,
    required this.gearLine,
    required this.mentalCue,
    required this.checklist,
    required this.primaryLabel,
    required this.route,
  });

  final String title;
  final String countdownLabel;
  final String summary;
  final String conditionsLine;
  final String pacingLine;
  final String fuelLine;
  final String gearLine;
  final String mentalCue;
  final List<String> checklist;
  final String primaryLabel;
  final TodayBriefRoute route;
}

class SeasonJourneyMoment {
  const SeasonJourneyMoment({
    required this.label,
    required this.title,
    required this.detail,
    required this.accent,
  });

  final String label;
  final String title;
  final String detail;
  final Color accent;
}

class TodaySocialPulse {
  const TodaySocialPulse({
    required this.rivalHeadline,
    required this.clubHeadline,
    required this.athleticsHeadline,
    required this.sharePrompt,
    required this.returnReason,
  });

  final String rivalHeadline;
  final String clubHeadline;
  final String athleticsHeadline;
  final String sharePrompt;
  final String returnReason;
}

class TodayAfterActionReadout {
  const TodayAfterActionReadout({
    required this.label,
    required this.headline,
    required this.meaningLine,
    required this.tomorrowLine,
    required this.carryoverLabel,
    required this.recoveryLabel,
    required this.keySignals,
    required this.primaryLabel,
    required this.route,
  });

  final String label;
  final String headline;
  final String meaningLine;
  final String tomorrowLine;
  final String carryoverLabel;
  final String recoveryLabel;
  final List<String> keySignals;
  final String primaryLabel;
  final TodayBriefRoute route;
}

class TodayBriefSnapshot {
  const TodayBriefSnapshot({
    required this.headline,
    required this.summary,
    required this.winCondition,
    required this.priorities,
    required this.afterAction,
    required this.coachActions,
    required this.raceCompanion,
    required this.seasonJourney,
    required this.socialPulse,
    required this.recoveryScore,
  });

  final String headline;
  final String summary;
  final String winCondition;
  final List<TodayPriority> priorities;
  final TodayAfterActionReadout? afterAction;
  final List<TodayCoachAction> coachActions;
  final TodayRaceCompanion raceCompanion;
  final List<SeasonJourneyMoment> seasonJourney;
  final TodaySocialPulse socialPulse;
  final int recoveryScore;
}

enum TodayBriefRoute { training, nutrition, profile, game, athletics }
