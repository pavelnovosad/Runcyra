import 'package:flutter/material.dart';

import '../../models/athlete_identity_profile.dart';
import '../../models/onboarding_dashboard_models.dart';

class OnboardingDashboardService {
  const OnboardingDashboardService();

  /// Fast estimated readiness/VO2max calculator for new signups.
  /// Delivers concrete personalized value under 2 minutes.
  Map<String, dynamic> calculateInstantOnboardingMetrics({
    required double restingHeartRate,
    required double maxHeartRate,
    required int averageWeeklyKm,
  }) {
    final double estimatedVo2Max = 15.3 * (maxHeartRate / restingHeartRate);
    final int readinessScore = restingHeartRate < 50
        ? 90
        : restingHeartRate < 60
        ? 80
        : restingHeartRate < 70
        ? 70
        : 60;

    return {
      'estimatedVo2Max': double.parse(
        estimatedVo2Max.clamp(25.0, 95.0).toStringAsFixed(1),
      ),
      'readinessScore': readinessScore,
      'recommendation': estimatedVo2Max > 50
          ? 'High aerobic capacity detected. Begin with specialized structured VO2max pacing lanes.'
          : 'Aerobic base building recommended. Begin with consistency-builder running zones.',
    };
  }

  OnboardingDashboardPreview build({required AthleteIdentityProfile identity}) {
    final modeTitle = _modeTitle(identity);
    final heroSummary = _heroSummary(identity);
    final dailyRitualLine = _dailyRitualLine(identity);
    final returnHookLine = _returnHookLine(identity);
    final firstWeekFocus = _firstWeekFocus(identity);
    final modules = <OnboardingDashboardModule>[
      OnboardingDashboardModule(
        title: 'Today brief',
        detail: _todayModuleDetail(identity),
        accent: const Color(0xFF38BDF8),
        icon: Icons.wb_sunny_rounded,
      ),
      OnboardingDashboardModule(
        title: _secondModuleTitle(identity),
        detail: _secondModuleDetail(identity),
        accent: _secondModuleAccent(identity),
        icon: _secondModuleIcon(identity),
      ),
      OnboardingDashboardModule(
        title: _socialModuleTitle(identity),
        detail: _socialModuleDetail(identity),
        accent: const Color(0xFF8B5CF6),
        icon: _socialModuleIcon(identity),
      ),
    ];

    return OnboardingDashboardPreview(
      modeTitle: modeTitle,
      heroSummary: heroSummary,
      dailyRitualLine: dailyRitualLine,
      returnHookLine: returnHookLine,
      firstWeekFocus: firstWeekFocus,
      modules: modules,
    );
  }

  String _modeTitle(AthleteIdentityProfile identity) {
    if (identity.primaryGoal == 'Return after a break' ||
        identity.primaryFocus == 'Recovery first' ||
        identity.athleteType == 'Comeback athlete') {
      return 'Recovery-protected dashboard';
    }
    if (identity.isRaceDriven) {
      return 'Race-runway dashboard';
    }
    if (identity.socialMode == 'Rival pressure') {
      return 'Rival-chase dashboard';
    }
    if (identity.socialMode == 'Team battle') {
      return 'Club-pressure dashboard';
    }
    return 'Consistency-builder dashboard';
  }

  String _heroSummary(AthleteIdentityProfile identity) {
    if (identity.primaryGoal == 'Return after a break') {
      return 'The home should lower friction, protect recovery, and make restraint feel like progress instead of weakness.';
    }
    if (identity.isRaceDriven) {
      return 'The home should keep the next race visible so daily decisions protect freshness, fueling, and execution quality.';
    }
    if (identity.primaryGoal == 'Chase performance') {
      return 'The home should turn good readiness into decisive work instead of letting strong days dissolve into noise.';
    }
    return 'The home should make consistency feel winnable today, not hide the win behind five equal sections and optional dashboards.';
  }

  String _dailyRitualLine(AthleteIdentityProfile identity) {
    if (identity.primaryFocus == 'Recovery first') {
      return 'Open -> check readiness -> protect one recovery win -> close one gentle training signal.';
    }
    if (identity.isRaceDriven) {
      return 'Open -> read the runway -> close the key session -> finish the fuel and recovery floor.';
    }
    if (identity.primaryFocus == 'Athletics') {
      return 'Open -> lock the key track signal -> preserve freshness -> carry it into the event lane.';
    }
    return 'Open -> win training, fuel, and recovery in that order -> ignore the rest until the core loop is closed.';
  }

  String _returnHookLine(AthleteIdentityProfile identity) {
    switch (identity.socialMode) {
      case 'Rival pressure':
        return 'Tomorrow’s pull comes from a live rival gap, not from generic motivation.';
      case 'Team battle':
        return 'Tomorrow’s pull comes from club position and weekly battle pressure.';
      case 'Shareable wins':
        return 'Tomorrow’s pull comes from visible proof: streak cards, PB cards, and session storytelling.';
      default:
        return 'Tomorrow’s pull comes from a clean private streak and a visible daily win condition.';
    }
  }

  List<String> _firstWeekFocus(AthleteIdentityProfile identity) {
    final focus = <String>[
      _firstWeekTrainingFocus(identity),
      _firstWeekFuelFocus(identity),
      _firstWeekReturnFocus(identity),
    ];
    return focus;
  }

  String _firstWeekTrainingFocus(AthleteIdentityProfile identity) {
    if (identity.primaryGoal == 'Return after a break') {
      return 'Keep the first week light enough that the second week still looks inviting.';
    }
    if (identity.isRaceDriven) {
      return 'Let every key session answer one race-day question instead of stacking random volume.';
    }
    return 'Protect a repeatable weekly rhythm before chasing bigger output.';
  }

  String _firstWeekFuelFocus(AthleteIdentityProfile identity) {
    if (identity.primaryFocus == 'Recovery first') {
      return 'Use hydration, protein, and sleep timing to rebuild readiness confidence quickly.';
    }
    if (identity.primaryGoal == 'Chase performance') {
      return 'Anchor one fueling window that makes high-quality sessions easier to execute cleanly.';
    }
    return 'Close one simple fuel habit so the app earns trust with a visible daily improvement.';
  }

  String _firstWeekReturnFocus(AthleteIdentityProfile identity) {
    switch (identity.socialMode) {
      case 'Rival pressure':
        return 'Set the dashboard to show who you are chasing before opening secondary sections.';
      case 'Team battle':
        return 'Use club standings as the social reason to come back, not passive browsing.';
      case 'Shareable wins':
        return 'Turn one good session into visible proof so momentum becomes public enough to stick.';
      default:
        return 'Make the first week feel quieter and clearer than the old cockpit-style start.';
    }
  }

  String _todayModuleDetail(AthleteIdentityProfile identity) {
    if (identity.isRaceDriven) {
      return 'Three priorities revolve around readiness, the key workout, and race-support fuel instead of equal-weight noise.';
    }
    if (identity.primaryGoal == 'Return after a break') {
      return 'Three priorities bias toward recovery confidence, controlled workload, and one safe win condition.';
    }
    return 'Three priorities keep training, fuel, and recovery visible before the rest of the stack competes for attention.';
  }

  String _secondModuleTitle(AthleteIdentityProfile identity) {
    if (identity.isRaceDriven) {
      return 'Race companion';
    }
    if (identity.primaryFocus == 'Recovery first') {
      return 'Recovery center';
    }
    if (identity.primaryFocus == 'Athletics') {
      return 'Season journey';
    }
    return 'Season journey';
  }

  String _secondModuleDetail(AthleteIdentityProfile identity) {
    if (identity.isRaceDriven) {
      return 'Countdown, pacing, carb timing, and checklist stay inside the daily ritual instead of splitting into a separate tool.';
    }
    if (identity.primaryFocus == 'Recovery first') {
      return 'Readiness, sleep, body signals, and next-day protection collapse into one simpler recovery decision lane.';
    }
    return 'Goals, current load, recovery windows, and the game bridge stay on one season line instead of scattered tabs.';
  }

  Color _secondModuleAccent(AthleteIdentityProfile identity) {
    if (identity.isRaceDriven) {
      return const Color(0xFFF59E0B);
    }
    if (identity.primaryFocus == 'Recovery first') {
      return const Color(0xFF10B981);
    }
    return const Color(0xFF22C55E);
  }

  IconData _secondModuleIcon(AthleteIdentityProfile identity) {
    if (identity.isRaceDriven) {
      return Icons.flag_rounded;
    }
    if (identity.primaryFocus == 'Recovery first') {
      return Icons.favorite_rounded;
    }
    return Icons.timeline_rounded;
  }

  String _socialModuleTitle(AthleteIdentityProfile identity) {
    switch (identity.socialMode) {
      case 'Rival pressure':
        return 'Rival pulse';
      case 'Team battle':
        return 'Club pulse';
      case 'Shareable wins':
        return 'Creator pulse';
      default:
        return 'Momentum pulse';
    }
  }

  String _socialModuleDetail(AthleteIdentityProfile identity) {
    switch (identity.socialMode) {
      case 'Rival pressure':
        return 'The home highlights who is ahead, what the gap is, and why today matters for the chase.';
      case 'Team battle':
        return 'The home highlights club standing, weekly battle progress, and shared pressure instead of solo stats only.';
      case 'Shareable wins':
        return 'The home highlights story-ready progress so one PB, long run, or streak can turn into instant output.';
      default:
        return 'The home still carries a return loop through streaks, challenge momentum, and one visible daily closure.';
    }
  }

  IconData _socialModuleIcon(AthleteIdentityProfile identity) {
    switch (identity.socialMode) {
      case 'Rival pressure':
        return Icons.emoji_events_rounded;
      case 'Team battle':
        return Icons.groups_rounded;
      case 'Shareable wins':
        return Icons.ios_share_rounded;
      default:
        return Icons.local_fire_department_rounded;
    }
  }
}
