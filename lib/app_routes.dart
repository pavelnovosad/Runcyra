import 'package:flutter/material.dart';

import 'screens/game_mode/career_hub_screen.dart';
import 'screens/game_mode/equipment_shop_screen.dart';
import 'screens/game_mode/training_screen.dart';
import 'screens/game_mode/stats_screen.dart';
import 'screens/game_mode/calendar_screen.dart';
import 'screens/game_mode/rivals_screen.dart';
import 'screens/game_mode/sponsor_screen.dart';
import 'screens/game_mode/daily_challenges_screen.dart';
import 'screens/game_mode/achievements_screen.dart';
import 'screens/game_mode/meet_lobby_screen.dart';
import 'screens/wellness/gym_anatomy_atlas_screen.dart';
import 'screens/onboarding/apple_runner_onboarding_screen.dart';
import 'screens/training/training_plan_screen.dart';
import 'screens/training/chronic_load_screen.dart';
import 'screens/event_hub_screen.dart';

/// Named route table for all RunCyra game mode screens.
///
/// Register in [MaterialApp.onGenerateRoute]:
/// ```dart
/// MaterialApp(
///   onGenerateRoute: AppRoutes.generate,
/// )
/// ```
///
/// Route paths follow the `/game/<screen>` convention.
/// Arguments are passed as the appropriate data object **or** a raw
/// `Map<String, dynamic>` bridge payload — the generator handles both.
abstract class AppRoutes {
  // ── Route name constants ───────────────────────────────────────────────────
  static const String career = '/game/career';
  static const String shop = '/game/shop';
  static const String training = '/game/training';
  static const String stats = '/game/stats';
  static const String calendar = '/game/calendar';
  static const String rivals = '/game/rivals';
  static const String sponsor = '/game/sponsor';
  static const String dailyChallenges = '/game/challenges';
  static const String achievements = '/game/achievements';
  static const String meetLobby = '/game/meet';
  static const String gymAnatomy = '/training/anatomy';
  static const String trainingPlan = '/training/plan';
  static const String trainingLoad = '/training/load';
  static const String eventsHub = '/events/hub';
  static const String onboarding = '/onboarding';

  // ── Route generator ────────────────────────────────────────────────────────
  static Route<dynamic>? generate(RouteSettings settings) {
    final args = settings.arguments;
    final raw = args is Map<String, dynamic> ? args : const <String, dynamic>{};

    switch (settings.name) {
      // ── Career hub ─────────────────────────────────────────────────────────
      case career:
        return _slide(
          CareerHubScreen(
            athleteName: raw['athleteName'] as String? ?? 'Athlete',
          ),
          settings: settings,
        );

      // ── Equipment shop ─────────────────────────────────────────────────────
      // EquipmentShopScreen({initialCoins, initialPrestige, equippedIds})
      case shop:
        return _slide(
          EquipmentShopScreen(
            initialCoins: (raw['coins'] as num?)?.toInt() ?? 0,
            initialPrestige: (raw['prestige'] as num?)?.toInt() ?? 0,
            equippedIds: _parseSet(raw['equippedIds']),
          ),
          settings: settings,
        );

      // ── Training ───────────────────────────────────────────────────────────
      // TrainingScreen({energy, morale, coins, trainingLoad, injuryStatus})
      case training:
        return _slide(
          TrainingScreen(
            energy: (raw['energy'] as num?)?.toInt() ?? 100,
            morale: (raw['morale'] as num?)?.toInt() ?? 80,
            coins: (raw['coins'] as num?)?.toInt() ?? 0,
            trainingLoad: (raw['trainingLoad'] as num?)?.toInt() ?? 0,
            injuryStatus: raw['injuryStatus'] as String? ?? 'healthy',
          ),
          settings: settings,
        );

      // ── Athlete stats ──────────────────────────────────────────────────────
      // StatsScreen({required data}) — AthleteStatsData.fromBridge supports {}
      case stats:
        final data = args is AthleteStatsData
            ? args
            : AthleteStatsData.fromBridge(raw);
        return _slide(StatsScreen(data: data), settings: settings);

      // ── Season calendar ────────────────────────────────────────────────────
      // CalendarScreen({required data}) — CalendarData.fromBridge supports {}
      case calendar:
        final data = args is CalendarData ? args : CalendarData.fromBridge(raw);
        return _slide(CalendarScreen(data: data), settings: settings);

      // ── Rivals ─────────────────────────────────────────────────────────────
      // RivalsScreen({required player, required rivals})
      case rivals:
        if (args is ({PlayerRankData player, List<RivalRowData> rivals})) {
          return _slide(
            RivalsScreen(player: args.player, rivals: args.rivals),
            settings: settings,
          );
        }
        return _slide(
          RivalsScreen(player: _parsePlayer(raw), rivals: _parseRivals(raw)),
          settings: settings,
        );

      // ── Sponsor ────────────────────────────────────────────────────────────
      // SponsorScreen({required state})
      case sponsor:
        final state = args is SponsorState
            ? args
            : SponsorState(
                contractId: raw['currentContractId'] as String? ?? '',
                prestige: (raw['prestige'] as num?)?.toInt() ?? 0,
                fans: (raw['fans'] as num?)?.toInt() ?? 0,
                raceWins: (raw['seasonWins'] as num?)?.toInt() ?? 0,
              );
        return _slide(SponsorScreen(state: state), settings: settings);

      // ── Daily challenges ───────────────────────────────────────────────────
      // DailyChallengesScreen({required challenges})
      case dailyChallenges:
        final rawList = raw['challenges'] as List<dynamic>? ?? [];
        final challenges = rawList
            .map((e) => ChallengeData.fromMap(e as Map<String, dynamic>))
            .toList();
        return _slide(
          DailyChallengesScreen(challenges: challenges),
          settings: settings,
        );

      // ── Achievements ───────────────────────────────────────────────────────
      // AchievementsScreen({required data})
      case achievements:
        final data = args is AchievementsData
            ? args
            : (raw['achievements'] != null)
            ? AchievementsData.fromBridge(raw)
            : AchievementsData.fromGameState(
                wins: (raw['seasonWins'] as num?)?.toInt() ?? 0,
                fans: (raw['fans'] as num?)?.toInt() ?? 0,
                prestige: (raw['prestige'] as num?)?.toInt() ?? 0,
                hasPb: false,
              );
        return _slide(AchievementsScreen(data: data), settings: settings);

      // ── Meet lobby ─────────────────────────────────────────────────────────
      case meetLobby:
        final data = args is MeetLobbyData
            ? args
            : MeetLobbyData.fromBridge(raw);
        return _slide(MeetLobbyScreen(data: data), settings: settings);

      // ── Gym & Muscle Anatomy ───────────────────────────────────────────────
      case gymAnatomy:
        return _slide(const GymAnatomyAtlasScreen(), settings: settings);

      // ── Real-world Athlete Screens ─────────────────────────────────────────
      case trainingPlan:
        return _slide(const TrainingPlanScreen(), settings: settings);

      case trainingLoad:
        return _slide(const ChronicLoadScreen(), settings: settings);

      case eventsHub:
        return _slide(const EventHubScreen(), settings: settings);

      // ── Apple Onboarding ───────────────────────────────────────────────────
      case onboarding:
        return MaterialPageRoute<void>(
          builder: (ctx) => Title(
            title: _titleForRoute(onboarding),
            color: Theme.of(ctx).colorScheme.primary,
            child: Semantics(
              namesRoute: true,
              scopesRoute: true,
              label: _titleForRoute(onboarding),
              child: AppleRunnerOnboardingScreen(
                onFinish: () => Navigator.of(ctx).pop(),
              ),
            ),
          ),
          settings: settings,
        );

      default:
        return null; // Let the caller handle unknown routes
    }
  }

  // ── Private helpers ────────────────────────────────────────────────────────
  static PageRoute<T> _slide<T>(Widget page, {RouteSettings? settings}) =>
      _CinematicPageRoute<T>(
        page: page,
        settings: settings,
        title: _titleForRoute(settings?.name),
      );

  static String _titleForRoute(String? name) {
    switch (name) {
      case career:
        return 'Runcyra — Career Hub';
      case shop:
        return 'Runcyra — Equipment Shop';
      case training:
        return 'Runcyra — Training';
      case stats:
        return 'Runcyra — Stats';
      case calendar:
        return 'Runcyra — Calendar';
      case rivals:
        return 'Runcyra — Rivals';
      case sponsor:
        return 'Runcyra — Sponsors';
      case dailyChallenges:
        return 'Runcyra — Daily Challenges';
      case achievements:
        return 'Runcyra — Achievements';
      case meetLobby:
        return 'Runcyra — Meet Lobby';
      case gymAnatomy:
        return 'Runcyra — Gym & Anatomy';
      case trainingPlan:
        return 'Runcyra — Training Plan';
      case trainingLoad:
        return 'Runcyra — Training Load';
      case eventsHub:
        return 'Runcyra — Event Hub';
      case onboarding:
        return 'Runcyra — Onboarding';
      default:
        return 'Runcyra';
    }
  }

  static Set<String> _parseSet(dynamic v) {
    if (v is List) return v.map((e) => e.toString()).toSet();
    return const {};
  }

  static PlayerRankData _parsePlayer(Map<String, dynamic> p) => PlayerRankData(
    name: p['athleteName'] as String? ?? 'Athlete',
    tier: p['currentTier'] as String? ?? 'local',
    focusEvent: p['focusEvent'] as String? ?? '100m',
    nationalRank: (p['nationalRank'] as num?)?.toInt() ?? 999,
    worldRank: (p['worldRank'] as num?)?.toInt() ?? 9999,
    personalBest: (p['personalBest'] as num?)?.toDouble() ?? 0.0,
    wins: (p['seasonWins'] as num?)?.toInt() ?? 0,
  );

  static List<RivalRowData> _parseRivals(Map<String, dynamic> p) {
    final raw = p['rivals'] as List<dynamic>? ?? [];
    return raw.map((e) {
      final m = e as Map<String, dynamic>;
      return RivalRowData(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? 'Rival',
        nationalRank: (m['nationalRank'] as num?)?.toInt() ?? 999,
        personalBest: (m['pbSeconds'] as num?)?.toDouble() ?? 0.0,
        wins: (m['wins'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }
}

/// Cinematic page transition — smooth fade + subtle scale for premium feel.
class _CinematicPageRoute<T> extends PageRoute<T> {
  _CinematicPageRoute({
    required this.page,
    required this.title,
    super.settings,
  });

  final Widget page;
  final String title;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 350);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Title(
      title: title,
      color: Theme.of(context).colorScheme.primary,
      child: Semantics(
        namesRoute: true,
        scopesRoute: true,
        label: title,
        child: page,
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fadeIn = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final scaleIn = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );
    final fadeOut = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: Tween<double>(begin: 0.0, end: 1.0).animate(fadeIn),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1.0).animate(scaleIn),
        child: FadeTransition(
          opacity: Tween<double>(begin: 1.0, end: 0.85).animate(fadeOut),
          child: ScaleTransition(
            scale: Tween<double>(begin: 1.0, end: 1.03).animate(fadeOut),
            child: child,
          ),
        ),
      ),
    );
  }
}
