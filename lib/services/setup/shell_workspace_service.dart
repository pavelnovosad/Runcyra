import 'package:flutter/material.dart';

import '../../models/event_hub_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/shell_experience_models.dart';
import '../../models/shell_workspace_models.dart';
import '../../models/social_engagement_models.dart';
import '../../models/wellness_snapshot.dart';

class ShellWorkspaceService {
  const ShellWorkspaceService();

  ShellWorkspaceSnapshot build({
    required ShellExperienceSnapshot shellExperience,
    required NutritionCommandSnapshot nutrition,
    required SocialEngagementSnapshot social,
    required WellnessSnapshot wellness,
    EventHubSnapshot? athletics,
  }) {
    final headline = _headline(
      nutrition: nutrition,
      social: social,
      athletics: athletics,
      wellness: wellness,
    );
    final summary = _summary(
      shellExperience: shellExperience,
      nutrition: nutrition,
      social: social,
      athletics: athletics,
      wellness: wellness,
    );
    final bestNextMove = _bestNextMove(
      shellExperience: shellExperience,
      nutrition: nutrition,
      social: social,
      athletics: athletics,
      wellness: wellness,
    );

    return ShellWorkspaceSnapshot(
      headline: headline,
      summary: summary,
      bestNextMove: bestNextMove,
      lanes: <ShellWorkspaceLaneSnapshot>[
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.nutrition,
          title: 'Nutrition',
          badge: '${nutrition.fuelScore}/100 fuel',
          detail: nutrition.timingWindows.any((window) => !window.covered)
              ? nutrition.timingWindows
                    .firstWhere((window) => !window.covered)
                    .summary
              : nutrition.fuelSummary,
          actionLabel: nutrition.fuelScore < 70
              ? 'Close fuel gap'
              : 'Open fuel lane',
          accent: const Color(0xFF10B981),
        ),
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.game,
          title: 'Game',
          badge: social.rival != null
              ? '${social.rival!.overallGap} OVR gap'
              : social.weeklyBattle.progressLabel,
          detail: social.rival?.summary ?? social.weeklyBattle.summary,
          actionLabel: social.rival != null
              ? 'Open rival chase'
              : 'Open weekly battle',
          accent: const Color(0xFFF59E0B),
        ),
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.athletics,
          title: 'Athletics',
          badge: athletics == null
              ? 'Quiet lane'
              : athletics.raceRunway != null
              ? athletics.raceRunway!.countdownLabel
              : athletics.nextCheckLabel,
          detail: athletics == null
              ? 'Event returns are still quiet, so athletics is acting more like a browse tab than a return lane.'
              : athletics.raceRunway?.summary ?? athletics.alertHeadline,
          actionLabel: athletics?.raceRunway != null
              ? 'Open race runway'
              : athletics != null && athletics.liveResultCount > 0
              ? 'Check meet lane'
              : 'Open athletics lane',
          accent: const Color(0xFF8B5CF6),
        ),
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.profile,
          title: 'Profile',
          badge: '${wellness.readinessScore}/100 readiness',
          detail:
              '${wellness.recoverySummary} ${wellness.actionPlan.trainingContext}',
          actionLabel: wellness.readinessScore < 65
              ? 'Open recovery center'
              : 'Open profile lane',
          accent: _readinessAccent(wellness.readinessScore),
        ),
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.commandDeck,
          title: shellExperience.commandDeckLabel,
          badge: _commandPriorityBadge(
            nutrition: nutrition,
            athletics: athletics,
            social: social,
            wellness: wellness,
          ),
          detail: _commandPriorityDetail(
            shellExperience: shellExperience,
            nutrition: nutrition,
            athletics: athletics,
            social: social,
            wellness: wellness,
          ),
          actionLabel: 'Open ${shellExperience.commandDeckLabel}',
          accent: const Color(0xFF38BDF8),
        ),
        ShellWorkspaceLaneSnapshot(
          type: ShellWorkspaceLaneType.feed,
          title: 'Activity Feed',
          badge: 'Social lane',
          detail:
              'Connect with your friends, check their athletic performance, and send Kudos!',
          actionLabel: 'Open social feed',
          accent: const Color(0xFFC084FC),
        ),
      ],
    );
  }

  String _headline({
    required NutritionCommandSnapshot nutrition,
    required SocialEngagementSnapshot social,
    required EventHubSnapshot? athletics,
    required WellnessSnapshot wellness,
  }) {
    if (wellness.readinessScore < 65) {
      return 'Recovery is the strongest secondary pull right now.';
    }
    if (athletics != null &&
        (athletics.raceRunway != null || athletics.liveResultCount > 0)) {
      return 'Athletics is carrying live return pressure outside Today.';
    }
    if (social.rival != null || social.club.gapToNext > 0) {
      return 'Rival and club pressure are still alive behind the daily ritual.';
    }
    if (nutrition.fuelScore < 70) {
      return 'Fuel support is still weak enough to deserve a deliberate lane.';
    }
    return 'The secondary workspace is stable and ready on demand.';
  }

  String _summary({
    required ShellExperienceSnapshot shellExperience,
    required NutritionCommandSnapshot nutrition,
    required SocialEngagementSnapshot social,
    required EventHubSnapshot? athletics,
    required WellnessSnapshot wellness,
  }) {
    final strongestLine = wellness.readinessScore < 65
        ? 'Profile and recovery should absorb attention before more ambition.'
        : athletics != null &&
              (athletics.raceRunway != null || athletics.liveResultCount > 0)
        ? 'Athletics now has a concrete reason to pull the user back in.'
        : social.rival != null
        ? 'The game layer has a visible rival instead of generic meta progression.'
        : nutrition.fuelScore < 70
        ? 'Nutrition can still change how the rest of the day performs.'
        : 'No secondary lane needs to compete with Today right now.';
    return '${shellExperience.workspaceSummary} $strongestLine';
  }

  ShellWorkspaceActionSnapshot _bestNextMove({
    required ShellExperienceSnapshot shellExperience,
    required NutritionCommandSnapshot nutrition,
    required SocialEngagementSnapshot social,
    required EventHubSnapshot? athletics,
    required WellnessSnapshot wellness,
  }) {
    if (wellness.readinessScore < 65) {
      return ShellWorkspaceActionSnapshot(
        type: ShellWorkspaceLaneType.profile,
        label: 'Open Recovery Center',
        detail:
            'Readiness is the clearest limiter, so the smartest secondary move is to simplify, protect, and adjust the next load.',
        accent: _readinessAccent(wellness.readinessScore),
      );
    }
    if (nutrition.fuelScore < 70) {
      return const ShellWorkspaceActionSnapshot(
        type: ShellWorkspaceLaneType.nutrition,
        label: 'Close the next fuel window',
        detail:
            'Fuel support is still fragile enough that the next meal or hydration decision can materially change the rest of the day.',
        accent: Color(0xFF10B981),
      );
    }
    if (athletics != null && athletics.raceRunway != null) {
      return const ShellWorkspaceActionSnapshot(
        type: ShellWorkspaceLaneType.athletics,
        label: 'Check race runway',
        detail:
            'A live race runway is active, so the strongest non-Today pull is event execution rather than passive browsing.',
        accent: Color(0xFF8B5CF6),
      );
    }
    if (athletics != null && athletics.liveResultCount > 0) {
      return const ShellWorkspaceActionSnapshot(
        type: ShellWorkspaceLaneType.athletics,
        label: 'Recheck live meet lane',
        detail:
            'Live result pressure exists right now, which makes athletics a real return loop instead of a background section.',
        accent: Color(0xFF8B5CF6),
      );
    }
    if (social.rival != null) {
      return const ShellWorkspaceActionSnapshot(
        type: ShellWorkspaceLaneType.game,
        label: 'Check rival pressure',
        detail:
            'A visible rival is the strongest game-side reason to open the meta layer and turn real training into a chase.',
        accent: Color(0xFFF59E0B),
      );
    }
    return ShellWorkspaceActionSnapshot(
      type: ShellWorkspaceLaneType.commandDeck,
      label: 'Open ${shellExperience.commandDeckLabel}',
      detail:
          'No secondary lane is urgent, so the command layer is the best place to inspect the full operating picture intentionally.',
      accent: const Color(0xFF38BDF8),
    );
  }

  String _commandPriorityBadge({
    required NutritionCommandSnapshot nutrition,
    required EventHubSnapshot? athletics,
    required SocialEngagementSnapshot social,
    required WellnessSnapshot wellness,
  }) {
    if (wellness.readinessScore < 65) {
      return 'Recovery priority';
    }
    if (nutrition.fuelScore < 70) {
      return 'Fuel priority';
    }
    if (athletics != null &&
        (athletics.raceRunway != null || athletics.liveResultCount > 0)) {
      return 'Event priority';
    }
    if (social.rival != null) {
      return 'Rival priority';
    }
    return 'Stable system';
  }

  String _commandPriorityDetail({
    required ShellExperienceSnapshot shellExperience,
    required NutritionCommandSnapshot nutrition,
    required EventHubSnapshot? athletics,
    required SocialEngagementSnapshot social,
    required WellnessSnapshot wellness,
  }) {
    if (wellness.readinessScore < 65) {
      return '${shellExperience.commandDeckSummary} Readiness is low enough that the deeper command layer should mainly simplify and protect, not add more options.';
    }
    if (nutrition.fuelScore < 70) {
      return '${shellExperience.commandDeckSummary} The clearest command lever is fuel timing because support is still fragile.';
    }
    if (athletics != null &&
        (athletics.raceRunway != null || athletics.liveResultCount > 0)) {
      return '${shellExperience.commandDeckSummary} The command layer should respect event pressure because a race runway or live meet signal is already active.';
    }
    if (social.rival != null) {
      return '${shellExperience.commandDeckSummary} Rival tension is live enough that the command layer can frame tomorrow around a visible chase.';
    }
    return shellExperience.commandDeckSummary;
  }

  Color _readinessAccent(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 65) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFFEF4444);
  }
}
