// ignore_for_file: unused_element, unused_import, use_build_context_synchronously

import '../services/crash_reporting_service.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/safe_url_launcher.dart';

import '../models/command_deck_models.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/effects/glow_effect.dart';
import '../widgets/three_d_progress_ring.dart';
import '../models/athlete_identity_profile.dart';
import '../models/challenge_hub_models.dart';
import '../models/game_mode_athlete.dart';
import '../models/nutrition_models.dart';
import '../models/shell_experience_models.dart';
import '../models/social_engagement_models.dart';
import '../models/top_list_entry.dart';
import '../models/today_brief_models.dart';
import '../models/training_session.dart';
import '../models/user_profile.dart';
import '../models/shareable_athlete_card_models.dart';
import '../services/athletics_service.dart';
import '../services/activity/activity_storytelling_service.dart';
import '../services/command_deck_service.dart';
import '../services/event_hub_service.dart';
import '../services/habits/habit_service.dart';
import '../services/haptic_service.dart';
import '../services/nutrition/nutrition_command_service.dart';
import '../services/nutrition/nutrition_service.dart';
import '../services/nutrition/glucose_command_service.dart';
import '../models/glucose_command_models.dart';
import '../models/game_leaderboard.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/setup/shell_experience_service.dart';
import '../services/training/training_service.dart';
import '../services/game_mode_service.dart';
import '../services/game_leaderboard_service.dart';
import '../services/challenges/challenge_hub_service.dart';
import '../services/news_service.dart';
import '../services/share/shareable_athlete_card_service.dart';
import '../services/social/social_engagement_service.dart';
import '../services/streak_meaning_service.dart';
import '../services/streak_service.dart';
import '../services/today/today_brief_service.dart';
import '../services/wellness/wellness_service.dart';
import '../services/wellness/wellness_functional_age_service.dart';
import '../services/training/vo2max_estimation_service.dart';
import 'athlete_spotlight_screen.dart';
import 'athletics_leaderboard_screen.dart';
import 'athletics_watchlist_screen.dart';
import 'event_hub_screen.dart';
import 'fantasy_athletics_screen.dart';
import 'game_mode/achievements_screen.dart';
import 'game_mode/calendar_screen.dart';
import 'game_mode/career_hub_screen.dart';
import 'game_mode/daily_challenges_screen.dart';
import 'game_mode/equipment_shop_screen.dart';
import 'game_mode/meet_lobby_screen.dart';
import 'game_mode/physio_rehab_screen.dart';
import 'game_mode/rhythm_runner_screen.dart';
import 'game_mode/sponsor_screen.dart';
import 'game_mode/stats_screen.dart';
import 'game_mode/talent_tree_screen.dart';
import 'game_mode/training_screen.dart';
import 'meet_radar_screen.dart';
import 'map/map_screen.dart';
import 'news/news_screen.dart';
import 'news/news_watchlist_screen.dart';
import 'nutrition/barcode_scanner_screen.dart';
import 'nutrition/custom_food_screen.dart';
import 'nutrition/glucose_command_center_screen.dart';
import 'nutrition/nutrition_category_selector_screen.dart';
import 'nutrition/nutrition_command_center_screen.dart';
import 'nutrition/nutrition_screen.dart';
import 'nutrition/recommendation_screen.dart';
import 'nutrition/recipe_builder_screen.dart';
import 'nutrition/recipe_hub_screen.dart';
import 'nutrition/nutrition_tips_screen.dart';
import 'post_session_story_screen.dart';
import 'race_companion_screen.dart';
import 'training/activity_recording_screen.dart';
import 'training/add_edit_training_session_screen.dart';
import 'training/training_calendar_screen.dart';
import 'training/training_plan_screen.dart';
import 'training/training_session_detail_screen.dart';
import 'training/zone_calibration_screen.dart';
import 'profile/challenge_control_center_screen.dart';
import 'profile/community_command_center_screen.dart';
import 'profile/client_plan_export_screen.dart';
import 'profile/coach_weekly_orchestration_screen.dart';
import 'profile/cycle_command_center_screen.dart';
import 'profile/day_planner_command_screen.dart';
import 'profile/device_signal_command_screen.dart';
import 'profile/adaptive_setup_command_screen.dart';
import 'profile/adaptive_alert_command_screen.dart';
import 'profile/adaptive_alert_routing_command_screen.dart';
import 'athlete_academy_screen.dart';
import 'profile/forecast_command_center_screen.dart';
import 'profile/health_records_vault_screen.dart';
import 'profile/habits_command_screen.dart';
import 'profile/performance_lab_screen.dart';
import 'profile/plan_acknowledgment_command_screen.dart';
import 'profile/protocol_command_center_screen.dart';
import 'profile/resource_vault_command_screen.dart';
import 'profile/review_inbox_command_screen.dart';
import 'profile/scenario_command_center_screen.dart';
import 'profile/sleep_command_center_screen.dart';
import 'profile/weekly_operating_system_screen.dart';
import 'profile/weekly_autopilot_command_screen.dart';
import 'profile_screen.dart';
import 'shareable_athlete_cards_screen.dart';
import 'social/feed_screen.dart';
import 'social_hub_screen.dart';
import 'streak_meaning_screen.dart';
import 'unity_world_screen.dart';
import 'widget_studio_screen.dart';
import 'season_journey_screen.dart';
import 'map/shoewise_route_planner_screen.dart';
import 'wellness/muscle_oxygen_simulator_screen.dart';
import 'wellness/stroop_test_screen.dart';
import 'wellness/hrv_breathing_screen.dart';
import 'wellness/circadian_optimizer_screen.dart';
import 'wellness/lactate_cortisol_screen.dart';
import 'game_mode/p2p_wager_duels_screen.dart';
import 'game_mode/ekg_guild_raid_screen.dart';
import 'wellness/cgm_glucose_screen.dart';
import 'training/ai_autopilot_screen.dart';
import 'wellness/vo2_max_estimator_screen.dart';
import 'game_mode/ai_shadow_duel_screen.dart';
import 'wellness/shoe_insole_telemetry_screen.dart';
import 'wellness/hydration_optimizer_screen.dart';
import 'game_mode/guild_fortress_screen.dart';
import 'wellness/cognitive_reflex_screen.dart';
import 'training/interactive_pacing_screen.dart';
import 'wellness/virtual_gear_analyzer_screen.dart';
import 'wellness/sensor_fusion_screen.dart';
import 'wellness/digital_wellness_screen.dart';
import 'wellness/metabolic_zones_screen.dart';
import 'wellness/hrv_trend_analysis_screen.dart';
import 'training/chronic_load_screen.dart';
import 'wellness/sweat_sodium_screen.dart';
import 'training/cardio_drift_screen.dart';
import 'wellness/altitude_acclimatization_screen.dart';
import 'training/race_predictor_screen.dart';
import 'wellness/hormone_load_planner_screen.dart';
import 'training/supercompensation_taper_screen.dart';
import 'social/activity_story_overlay_screen.dart';
import 'social/weekly_aura_share_screen.dart';
import 'profile/wellness_detail_screen.dart';
import 'wellness/gym_anatomy_atlas_screen.dart';
import '../widgets/app_cinematic_background.dart';
import 'wellness/scientific_labs_screen.dart';
import '../localization/app_strings.dart';
import '../widgets/app_mode_icon.dart';
import '../services/screen_registry.dart';
import 'command_deck/athlete_identity_hub.dart';
import 'command_deck/coach_decision_priorities.dart';
import 'command_deck/biofeedback_system_hub.dart';
import 'command_deck/unified_command_center_hub.dart';
import 'command_deck/priority_launches_hub.dart';
import '../widgets/command_deck_painters.dart';

class CommandDeckScreen extends StatefulWidget {
  const CommandDeckScreen({super.key});

  @override
  State<CommandDeckScreen> createState() => _CommandDeckScreenState();
}

class _CommandDeckScreenState extends State<CommandDeckScreen> {
  static const String _followedAthletesKey = 'athletics_followed_athletes_v1';
  static const String _trackedVenuesKey = 'athletics_tracked_venues_v1';
  static const String _fantasyPicksKey = 'athletics_fantasy_picks_v1';
  static const String _savedArticlesKey = 'news_saved_articles_v1';

  final CommandDeckService _service = CommandDeckService();
  final UserProfileService _profileService = UserProfileService();
  final AthleteIdentityService _identityService = AthleteIdentityService();
  final AthleticsService _athleticsService = AthleticsService();
  final ShellExperienceService _shellExperienceService =
      const ShellExperienceService();
  final TrainingService _trainingService = TrainingService();
  final GameModeService _gameModeService = GameModeService();
  final GameLeaderboardService _leaderboardService = GameLeaderboardService();
  final ChallengeHubService _challengeHubService = ChallengeHubService();
  final NewsService _newsService = NewsService();
  final ActivityStorytellingService _activityStorytellingService =
      const ActivityStorytellingService();
  final HabitService _habitService = HabitService();
  final NutritionCommandService _nutritionCommandService =
      NutritionCommandService();
  final GlucoseCommandService _glucoseCommandService = GlucoseCommandService();
  final StreakMeaningService _streakMeaningService =
      const StreakMeaningService();
  final TodayBriefService _todayBriefService = const TodayBriefService();
  final ShareableAthleteCardService _shareableAthleteCardService =
      const ShareableAthleteCardService();
  final SocialEngagementService _socialService =
      const SocialEngagementService();
  final StreakService _streakService = StreakService();
  final WellnessService _wellnessService = WellnessService.instance;
  final WellnessFunctionalAgeService _functionalAgeService =
      const WellnessFunctionalAgeService();
  final Vo2MaxEstimationService _vo2Service = Vo2MaxEstimationService();

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<String> _pinnedCardIds = [];
  Map<String, int> _frequentCardCounts = {};
  List<AppScreenItem> _allCards = [];
  List<String> _normalizedCardSearchIndex = const [];
  late Map<String, AppScreenItem> _cardMap;

  CommandDeckSnapshot _snapshot = CommandDeckSnapshot.fallback();
  UserProfile? _profile;
  AthleteIdentityProfile? _identity;
  GameModeAthlete? _gameAthlete;
  SocialEngagementSnapshot? _social;
  ChallengeHubSnapshot? _challenges;
  List<TrainingSession> _sessions = const <TrainingSession>[];
  ShellExperienceSnapshot _shellExperience = const ShellExperienceSnapshot(
    mode: ShellExperienceMode.full,
    primaryLabel: 'Today-first performance mode',
    workspaceTitle: 'Performance workspace',
    workspaceSummary:
        'Today, training, and one calmer workspace entry stay primary while nutrition, game, athletics, profile, and command systems stay grouped behind a single intentional layer.',
    commandDeckLabel: 'Command Deck',
    commandDeckSummary:
        'Open the full command stack from the workspace when you want the deeper operating system, not as a co-equal home tab.',
  );
  bool _isRefreshing = false;
  bool _showAdvancedStarterDeck = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _allCards = getAppScreens();
    _normalizedCardSearchIndex = _allCards
        .map(
          (card) => _normalizeDeckQuery(
            '${card.title} ${card.subtitle} ${card.searchTags.join(' ')}',
          ),
        )
        .toList(growable: false);
    _cardMap = {for (final card in _allCards) card.onTapName: card};
    _loadPreferences();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final pinned = prefs.getStringList('command_deck_pinned_v1') ?? [];

    final keys = prefs.getKeys();
    final Map<String, int> frequent = {};
    for (final key in keys) {
      if (key.startsWith('command_deck_freq_v1_')) {
        final cardId = key.substring('command_deck_freq_v1_'.length);
        frequent[cardId] = prefs.getInt(key) ?? 0;
      }
    }

    if (mounted) {
      setState(() {
        _pinnedCardIds = pinned;
        _frequentCardCounts = frequent;
      });
    }
  }

  Future<void> _togglePin(String cardId) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = List<String>.from(_pinnedCardIds);
    if (updated.contains(cardId)) {
      updated.remove(cardId);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unpinned screen'.tr(context))));
    } else {
      updated.add(cardId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pinned screen to top'.tr(context))),
      );
    }
    await prefs.setStringList('command_deck_pinned_v1', updated);
    setState(() {
      _pinnedCardIds = updated;
    });
  }

  Future<void> _recordTap(String cardId) async {
    final current = _frequentCardCounts[cardId] ?? 0;
    final next = current + 1;
    _frequentCardCounts[cardId] = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('command_deck_freq_v1_$cardId', next);
    } catch (e, st) {
      unawaited(
        CrashReportingService.instance.recordError(
          e,
          st,
          reason: 'command_deck_screen_error',
        ),
      );
    }
  }

  Widget _buildHubCardById(String cardId) {
    final card =
        _cardMap[cardId] ??
        AppScreenItem(
          title: 'Unknown Module',
          subtitle: 'Could not resolve screen builder.',
          icon: Icons.error_outline_rounded,
          accent: Colors.red,
          builder: (context, _) => const SizedBox.shrink(),
          onTapName: cardId,
        );
    return _buildHubCard(
      title: card.title.tr(context),
      subtitle: card.subtitle.tr(context),
      icon: card.icon,
      accent: card.accent,
      onTap: () {
        HapticService.selection();
        _recordTap(cardId);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => card.builder(context, _profile),
          ),
        );
      },
      onLongPress: () {
        HapticService.medium();
        _togglePin(cardId);
      },
      isPinned: _pinnedCardIds.contains(cardId),
    );
  }

  Future<void> _load({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _isRefreshing = true;
      _loadError = null;
    });

    try {
      debugPrint('[CommandDeck] Starting resilient parallel _load()...');
      UserProfile profile;
      try {
        profile =
            _profile ??
            await _profileService.getProfile().timeout(
              const Duration(seconds: 2),
            );
      } catch (_) {
        profile =
            _profile ?? UserProfile(name: 'Athlete', createdAt: DateTime.now());
      }

      final identityFuture = _identityService
          .load(fallbackName: profile.name)
          .timeout(const Duration(seconds: 3))
          .catchError(
            (_) =>
                _identity ??
                AthleteIdentityProfile.defaults(athleteName: profile.name),
          );

      final Future<GameModeAthlete?> athleteFuture = () async {
        try {
          return await _gameModeService
              .getAthlete(profileName: profile.name)
              .timeout(const Duration(seconds: 3));
        } catch (_) {
          return _gameAthlete;
        }
      }();

      final sessionsFuture = _trainingService
          .getAllTrainingSessions()
          .timeout(const Duration(seconds: 3))
          .catchError((_) => _sessions);

      final Future<ChallengeHubSnapshot?> challengesFuture = () async {
        try {
          return await _challengeHubService
              .build(profile: profile)
              .timeout(const Duration(seconds: 3));
        } catch (_) {
          return _challenges;
        }
      }();

      final streakFuture = _streakService
          .getCurrentStreak()
          .timeout(const Duration(seconds: 2))
          .catchError((_) => 0);

      final deckSnapshotFuture = _service
          .build(profile: profile, forceRefresh: forceRefresh)
          .timeout(const Duration(seconds: 3))
          .catchError((e) {
            debugPrint(
              '[CommandDeck] Build timeout/error: $e, using cached/fallback',
            );
            return _snapshot;
          });

      final results = await Future.wait([
        identityFuture,
        athleteFuture,
        sessionsFuture,
        challengesFuture,
        streakFuture,
        deckSnapshotFuture,
      ]);

      final identity = results[0] as AthleteIdentityProfile;
      final athlete = results[1] as GameModeAthlete?;
      final sessions = results[2] as List<TrainingSession>;
      final challenges = results[3] as ChallengeHubSnapshot?;
      final streakDays = results[4] as int;
      final loadedSnapshot = results[5] as CommandDeckSnapshot;

      final shellExperience = _shellExperienceService.build(identity: identity);

      SocialEngagementSnapshot? social = _social;
      if (athlete != null && challenges != null) {
        try {
          final leaderboard = await _leaderboardService
              .getSnapshot(profile: profile, athlete: athlete)
              .timeout(const Duration(seconds: 2));

          social = _socialService.build(
            identity: identity,
            profile: profile,
            athlete: athlete,
            leaderboard: leaderboard,
            sessions: sessions,
            challenges: challenges,
            streakDays: streakDays,
          );
        } catch (e) {
          debugPrint('[CommandDeck] Social build ignored: $e');
        }
      }

      if (!mounted) return;

      setState(() {
        _profile = profile;
        _identity = identity;
        _gameAthlete = athlete;
        _shellExperience = shellExperience;
        _snapshot = loadedSnapshot;
        _social = social;
        _challenges = challenges;
        _sessions = sessions;
        _isRefreshing = false;
        _loadError = null;
      });
      debugPrint('[CommandDeck] Data loaded successfully in parallel!');
    } catch (e, st) {
      debugPrint('[CommandDeck] Background sync warning: $e\n$st');
      if (!mounted) return;
      setState(() {
        _isRefreshing = false;
        _loadError = 'Používají se uložená diagnostická data (offline mód).';
      });
    }
  }

  Future<void> _loadLiteSnapshot() async {
    await _load();
  }

  String _normalizeDeckQuery(String input) {
    const diacritics = 'áéěíóúůýžščřďťňÁÉĚÍÓÚŮÝŽŠČŘĎŤŇ';
    const nonDiacritics = 'aeeiouuyzscrdtnAEEIOUUYZSCRDTN';
    var out = input;
    for (int i = 0; i < diacritics.length; i++) {
      out = out.replaceAll(diacritics[i], nonDiacritics[i]);
    }
    return out.toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot.deckScore);

    final trimmedQuery = _searchQuery.trim();
    final List<AppScreenItem> filteredCards;
    if (trimmedQuery.isEmpty) {
      filteredCards = _allCards;
    } else {
      final query = _normalizeDeckQuery(trimmedQuery);
      final index = _normalizedCardSearchIndex;
      filteredCards = [
        for (int i = 0; i < _allCards.length; i++)
          if (index[i].contains(query)) _allCards[i],
      ];
    }

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: Column(
          children: [
            if (_isRefreshing)
              const LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF30D158)),
              ),
            Expanded(
              child: RefreshIndicator(
                color: const Color(0xFF007AFF),
                backgroundColor: Colors.white,
                onRefresh: () => _load(forceRefresh: true),
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildTopBar(),
                            const SizedBox(height: 16),
                            _buildSearchBar(accent),
                            const SizedBox(height: 18),
                            if (_searchQuery.isNotEmpty) ...[
                              _buildSearchResults(filteredCards),
                            ] else ...[
                              _buildPinnedAndFrequentRails(accent),
                              if (_loadError != null) ...[
                                _buildLoadError(accent),
                                const SizedBox(height: 18),
                              ],
                              ...(_shellExperience.isStarterMode
                                  ? _buildStarterDeckContent(snapshot, accent)
                                  : <Widget>[
                                      _buildResponsiveHubs(snapshot, accent),
                                    ]),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResponsiveHubs(CommandDeckSnapshot snapshot, Color accent) {
    final identityHub = AthleteIdentityHub(snapshot: snapshot, accent: accent);
    final biofeedbackHub = BiofeedbackSystemHub(snapshot: snapshot);
    final priorityHub = PriorityLaunchesHub(
      snapshot: snapshot,
      onOpenCard: _openCard,
    );
    final coachPriorities = CoachDecisionPriorities(
      snapshot: snapshot,
      social: _social,
      identity: _identity,
      gameAthlete: _gameAthlete,
      profile: _profile,
      challenges: _challenges,
      onOpenCard: _openCard,
      onNavigate: _handleNavigateShortcut,
    );
    final unifiedHub = UnifiedCommandCenterHub(
      allCards: _allCards,
      pinnedCardIds: _pinnedCardIds,
      onCardTap: (cardId) {
        _recordTap(cardId);
        final card = _cardMap[cardId];
        if (card != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => card.builder(context, _profile),
            ),
          );
        }
      },
      onCardLongPress: _togglePin,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 960) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identityHub,
                    const SizedBox(height: 18),
                    biofeedbackHub,
                    const SizedBox(height: 18),
                    priorityHub,
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    coachPriorities,
                    const SizedBox(height: 18),
                    unifiedHub,
                  ],
                ),
              ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            identityHub,
            const SizedBox(height: 18),
            coachPriorities,
            const SizedBox(height: 18),
            biofeedbackHub,
            const SizedBox(height: 18),
            priorityHub,
            const SizedBox(height: 18),
            unifiedHub,
          ],
        );
      },
    );
  }

  Widget _buildSearchBar(Color accent) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Row(
        children: [
          const IconlyIcon(
            glyph: IconlyGlyph.search,
            style: IconlyStyle.light,
            color: Color(0xFF6E6E73),
            size: 17,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
              cursorColor: const Color(0xFF007AFF),
              decoration: InputDecoration(
                hintText:
                    'Hledat mezi ${_allCards.length}+ laboratorními moduly...',
                hintStyle: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.trim();
                });
              },
            ),
          ),
          if (_searchQuery.isNotEmpty) ...[
            Tooltip(
              message: 'Vymazat vyhledávání',
              child: CyraFocusableTap(
                onTap: () {
                  HapticService.selection();
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF2F2F7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF1C1C1E),
                    size: 13,
                  ),
                ),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
              ),
              child: const Text(
                '⌘K',
                style: TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPinnedAndFrequentRails(Color accent) {
    final pinnedItems = _allCards
        .where((c) => _pinnedCardIds.contains(c.onTapName))
        .toList();

    final frequentItems =
        _allCards
            .where((c) => (_frequentCardCounts[c.onTapName] ?? 0) > 0)
            .toList()
          ..sort(
            (a, b) => (_frequentCardCounts[b.onTapName] ?? 0).compareTo(
              _frequentCardCounts[a.onTapName] ?? 0,
            ),
          );

    final topFrequent = frequentItems.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pinnedItems.isNotEmpty) ...[
          _sectionHeader(
            'Připnuté zkratky',
            'Tvé oblíbené diagnostické moduly a rychlé nástroje.',
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 64,
            ),
            itemCount: pinnedItems.length,
            itemBuilder: (context, index) {
              final item = pinnedItems[index];
              return _buildHubCardById(item.onTapName);
            },
          ),
          const SizedBox(height: 18),
        ],
        if (topFrequent.isNotEmpty) ...[
          _sectionHeader(
            'Často používané',
            'Rychlý přístup k naposledy otevřeným modulům.',
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 64,
            ),
            itemCount: topFrequent.length,
            itemBuilder: (context, index) {
              final item = topFrequent[index];
              return _buildHubCardById(item.onTapName);
            },
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }

  Widget _buildSearchResults(List<AppScreenItem> items) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE5E5EA)),
                ),
                child: const Icon(
                  Icons.search_off_rounded,
                  size: 26,
                  color: Color(0xFF6E6E73),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Nenalezeny žádné odpovídající moduly.',
                style: TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Zkus upravit hledaný výraz nebo procházet kategorie níže.',
                style: TextStyle(color: Color(0xFF6E6E73), fontSize: 12),
              ),
              const SizedBox(height: 14),
              CyraFocusableTap(
                onTap: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE5E5EA)),
                  ),
                  child: const Text(
                    'Zrušit vyhledávání',
                    style: TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Výsledky vyhledávání',
          'Nalezeno ${items.length} odpovídajících modulů.',
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 320,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 64,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return _buildHubCardById(item.onTapName);
          },
        ),
      ],
    );
  }

  List<Widget> _buildStarterDeckContent(
    CommandDeckSnapshot snapshot,
    Color accent,
  ) {
    return <Widget>[
      _buildStarterDeckBanner(accent),
      const SizedBox(height: 18),
      AthleteIdentityHub(snapshot: snapshot, accent: accent),
      const SizedBox(height: 18),
      CoachDecisionPriorities(
        snapshot: snapshot,
        social: _social,
        identity: _identity,
        gameAthlete: _gameAthlete,
        profile: _profile,
        challenges: _challenges,
        onOpenCard: _openCard,
        onNavigate: _handleNavigateShortcut,
      ),
      const SizedBox(height: 18),
      PriorityLaunchesHub(snapshot: snapshot, onOpenCard: _openCard),
      const SizedBox(height: 18),
      UnifiedCommandCenterHub(
        allCards: _allCards,
        pinnedCardIds: _pinnedCardIds,
        onCardTap: (cardId) {
          _recordTap(cardId);
          final card = _cardMap[cardId];
          if (card != null) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => card.builder(context, _profile),
              ),
            );
          }
        },
        onCardLongPress: _togglePin,
      ),
      const SizedBox(height: 18),
      _buildStarterDeckToggle(accent),
      if (_showAdvancedStarterDeck) ...<Widget>[
        const SizedBox(height: 18),
        BiofeedbackSystemHub(snapshot: snapshot),
      ],
    ];
  }

  void _handleNavigateShortcut(String routeName) {
    switch (routeName) {
      case 'challenges':
        _openChallenges();
        break;
      case 'coachWeek':
        _openCoachWeek();
        break;
      case 'cookbook':
        _openCookbook();
        break;
      case 'addMeal':
        _openNutritionCategorySelector();
        break;
      case 'barcode':
        _openBarcodeScanner();
        break;
      case 'customFood':
        _openCustomFoodBuilder();
        break;
      case 'recipeBuilder':
        _openRecipeBuilder();
        break;
      case 'intakeCalculator':
        _openIntakeRecommendation();
        break;
      case 'nutritionTips':
        _openNutritionTips();
        break;
      case 'trainingPlan':
        _openTrainingPlan();
        break;
      case 'zoneCalibration':
        _openZoneCalibration();
        break;
      case 'liveRecord':
        _openActivityRecorder();
        break;
      case 'manualSession':
        _openManualSessionEntry();
        break;
      case 'trainingCalendar':
        _openTrainingCalendar();
        break;
      case 'planExport':
        _openClientPlanExport();
        break;
      case 'healthVault':
        _openHealthRecords();
        break;
      case 'wellnessDetail':
        _openWellnessDetail();
        break;
      case 'academy':
        _openAthleteAcademy();
        break;
      case 'athleticsBoard':
        _openAthleticsBoard();
        break;
      case 'watchlist':
        _openAthleticsWatchlist();
        break;
      case 'meetRadar':
        _openMeetRadar();
        break;
      case 'eventHub':
        _openEventHub();
        break;
      case 'fantasy':
        _openFantasyAthletics();
        break;
      case 'postSessionStory':
        _openPostSessionStory();
        break;
      case 'streakMeaning':
        _openStreakMeaning();
        break;
      case 'creatorMode':
        _openWidgetStudio();
        break;
      case 'shareCards':
        _openShareableCards();
        break;
      case 'career':
        _openCareerHub();
        break;
      case 'training':
        _openGameTraining();
        break;
      case 'calendar':
        _openSeasonCalendar();
        break;
      case 'gameChallenges':
        _openGameChallenges();
        break;
      case 'gameWorld':
        _openGameWorld();
        break;
      case 'meetLobby':
        _openMeetLobby();
        break;
      case 'gameStats':
        _openGameStats();
        break;
      case 'sponsor':
        _openSponsorScreen();
        break;
      case 'achievements':
        _openAchievementsScreen();
        break;
      case 'talentTree':
        _openTalentTree();
        break;
      case 'physioRehab':
        _openPhysioRehab();
        break;
      case 'rhythmRunner':
        _openRhythmRunner();
        break;
      case 'raceCompanion':
        _openRaceCompanion();
        break;
      case 'seasonJourney':
        _openSeasonJourney();
        break;
      case 'gameShop':
        _openGameShop();
        break;
      case 'socialHub':
        _openSocialHub();
        break;
      case 'socialFeed':
        _openSocialFeed();
        break;
      case 'newsroom':
        _openNewsroom();
        break;
      case 'newsWatchlist':
        _openNewsWatchlist();
        break;
      case 'conquestMap':
        _openMapConquest();
        break;
    }
  }

  Widget _buildStarterDeckBanner(Color accent) {
    return TopLitSurface(
      borderRadius: 18,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF5AC8FA),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _shellExperience.commandDeckLabel,
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _shellExperience.commandDeckSummary,
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 13,
              height: 1.4,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarterDeckToggle(Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pokročilé signály systému',
            style: TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _showAdvancedStarterDeck
                ? 'Detailní laboratorní telemetrie je rozbalena níže.'
                : 'Otevři detailní systémové signály pro hlubší diagnostiku a analýzu.',
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          CyraFocusableTap(
            onTap: () {
              HapticService.selection();
              setState(() {
                _showAdvancedStarterDeck = !_showAdvancedStarterDeck;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _showAdvancedStarterDeck
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: const Color(0xFF1C1C1E),
                    size: 15,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _showAdvancedStarterDeck
                        ? 'Skrýt pokročilé signály'
                        : 'Zobrazit pokročilé signály',
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _AppleGlassButton(
          icon: Icons.arrow_back_ios_new_rounded,
          iconSize: 16,
          onTap: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Minimalist Carbon Monogram Emblem
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1C1C1E),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),
                  width: 0.5,
                ),
              ),
              child: Center(
                child: ClipOval(
                  child: Image.asset(
                    'assets/runcyra_monogram.png',
                    width: 17,
                    height: 17,
                    fit: BoxFit.contain,
                    cacheWidth: 68,
                    cacheHeight: 68,
                  ),
                ),
              ),
            ),
            Column(
              children: [
                const Text(
                  'Command Deck',
                  style: TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_allCards.length} diagnostických modulů',
                  style: const TextStyle(
                    color: Color(0xFF6E6E73),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ],
        ),
        _AppleGlassButton(
          icon: Icons.tune_rounded,
          iconSize: 18,
          onTap: () {
            HapticService.selection();
            _openWidgetStudio();
          },
        ),
      ],
    );
  }

  Widget _buildLoadError(Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFF9F0A).withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
            ),
            child: const Center(
              child: Icon(
                Icons.wifi_off_rounded,
                color: Color(0xFFB25000),
                size: 15,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _loadError ?? 'Používají se uložená diagnostická data.',
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.1,
              ),
            ),
          ),
          const SizedBox(width: 10),
          CyraFocusableTap(
            onTap: () {
              HapticService.selection();
              _load();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF1C1C1E),
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Obnovit'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLimitedModeBanner(Color accent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Limited mode'.tr(),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Some command layers are temporarily unavailable, so the deck is showing the most reliable surfaces first.'
                .tr(),
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHubCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isPinned = false,
  }) {
    return _TactileDeckCard(
      title: title,
      subtitle: subtitle,
      icon: icon,
      accent: accent,
      onTap: onTap,
      onLongPress: onLongPress,
      isPinned: isPinned,
    );
  }

  Future<void> _openCard(String id) async {
    final profile =
        _profile ?? UserProfile(name: 'Athlete', createdAt: DateTime.now());
    switch (id) {
      case 'performance':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PerformanceLabScreen(
              profile: profile,
              onOpenRecovery: _openProfile,
              onOpenSleep: _openSleep,
              onOpenCycle: _openCycle,
              onOpenSources: _openSignals,
              onOpenTraining: _openTrainingPlan,
              onOpenNutrition: _openNutrition,
              onOpenGlucose: _openGlucose,
              onOpenHabits: _openHabits,
              onOpenChallenges: _openChallenges,
              onOpenCommunity: _openCommunity,
              onOpenReviewInbox: _openReviewInbox,
              onOpenResources: _openResources,
              onOpenPlanExport: _openClientPlanExport,
              onOpenHealthRecords: _openHealthRecords,
              onOpenCoachWeek: _openCoachWeek,
              onOpenCreatorMode: _openWidgetStudio,
            ),
          ),
        );
        return;
      case 'sleep':
        _openSleep();
        return;
      case 'nutrition':
        _openNutrition();
        return;
      case 'habits':
        _openHabits();
        return;
      case 'challenges':
        _openChallenges();
        return;
      case 'protocols':
        _openProtocols();
        return;
      case 'plan_loop':
        _openPlanLoop();
        return;
      case 'forecast':
        _openForecast();
        return;
      case 'scenarios':
        _openScenarios();
        return;
      case 'setup':
        _openSetup();
        return;
      case 'day_planner':
        _openDayPlanner();
        return;
      case 'weekly_autopilot':
        _openWeeklyAutopilot();
        return;
      case 'adaptive_alerts':
        _openAdaptiveAlerts();
        return;
      case 'alert_routing':
        _openAlertRouting();
        return;
      case 'weekly_os':
        _openWeeklyOs();
        return;
      case 'signals':
        _openSignals();
        return;
      case 'resources':
        _openResources();
        return;
    }
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );
  }

  void _openSleep() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SleepCommandCenterScreen()),
    );
  }

  void _openCycle() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CycleCommandCenterScreen()),
    );
  }

  void _openNutrition() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NutritionCommandCenterScreen(
          onOpenLog: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const NutritionScreen()));
          },
        ),
      ),
    );
  }

  void _openCookbook() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeHubScreen(selectedDate: DateTime.now()),
      ),
    );
  }

  void _openNutritionCategorySelector() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            NutritionCategorySelectorScreen(selectedDate: DateTime.now()),
      ),
    );
  }

  void _openBarcodeScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            const BarcodeScannerScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openCustomFoodBuilder() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            const CustomFoodScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openRecipeBuilder() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            const RecipeBuilderScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openIntakeRecommendation() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RecommendationScreen()),
    );
  }

  void _openNutritionTips() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NutritionTipsScreen()),
    );
  }

  void _openTrainingPlan() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TrainingPlanScreen()),
    );
  }

  void _openZoneCalibration() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ZoneCalibrationScreen()),
    );
  }

  void _openActivityRecorder() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ActivityRecordingScreen()),
    );
  }

  void _openManualSessionEntry() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AddEditTrainingSessionScreen(),
      ),
    );
  }

  void _openTrainingCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TrainingCalendarScreen()),
    );
  }

  void _openGlucose() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const GlucoseCommandCenterScreen(),
      ),
    );
  }

  void _openHabits() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HabitsCommandScreen()),
    );
  }

  void _openChallenges() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChallengeControlCenterScreen(profile: profile),
      ),
    );
  }

  void _openAthleteAcademy() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AthleteAcademyScreen(profile: profile),
      ),
    );
  }

  String _resolveAthleticsDiscipline(String focusEvent) {
    final available = AthleticsService.getAllDisciplines().toSet();
    if (available.contains(focusEvent)) {
      return focusEvent;
    }
    switch (focusEvent) {
      case '5K':
        return available.contains('5000m') ? '5000m' : '1500m';
      case '10K':
        return available.contains('10000m') ? '10000m' : '5000m';
      default:
        return available.contains('100m') ? '100m' : available.first;
    }
  }

  String _resolveAthleticsGender(AthleteGender gender) {
    switch (gender) {
      case AthleteGender.female:
        return 'women';
      case AthleteGender.male:
        return 'men';
      case AthleteGender.nonBinary:
      case AthleteGender.undisclosed:
        return 'women';
    }
  }

  Future<List<TopListEntry>> _loadAthleticsEntries() async {
    final profile = _profile;
    final identity = _identity;
    if (profile == null || identity == null) {
      return const <TopListEntry>[];
    }
    return _athleticsService.getTopList(
      discipline: _resolveAthleticsDiscipline(identity.focusEvent),
      gender: _resolveAthleticsGender(profile.gender),
      year: DateTime.now().year.toString(),
      ageCategory: 'senior',
      environment: 'outdoor',
    );
  }

  Future<void> _openAthleteSpotlight(TopListEntry entry) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => AthleteSpotlightScreen(entry: entry),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  Future<void> _openMeetRadar() async {
    final entries = await _loadAthleticsEntries();
    if (!mounted || entries.isEmpty) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => MeetRadarScreen(
          entries: entries,
          onOpenAthlete: _openAthleteSpotlight,
          onOpenEventHub: _openEventHub,
        ),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  Future<void> _openEventHub() async {
    final entries = await _loadAthleticsEntries();
    final identity = _identity;
    if (!mounted || entries.isEmpty || identity == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => EventHubScreen(
          entries: entries,
          scheduledSessions: _sessions,
          discipline: _resolveAthleticsDiscipline(identity.focusEvent),
        ),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  Future<void> _openFantasyAthletics() async {
    final entries = await _loadAthleticsEntries();
    final identity = _identity;
    if (!mounted || entries.isEmpty || identity == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => FantasyAthleticsScreen(
          entries: entries,
          discipline: _resolveAthleticsDiscipline(identity.focusEvent),
        ),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  Future<void> _toggleDeckFollowedAthlete({
    required TopListEntry entry,
    required bool isCurrentlyFollowed,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final followed = Set<String>.from(
      prefs.getStringList(_followedAthletesKey) ?? <String>[],
    );
    if (isCurrentlyFollowed) {
      followed.remove(entry.athleteId);
    } else {
      followed.add(entry.athleteId);
    }
    await prefs.setStringList(_followedAthletesKey, followed.toList()..sort());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isCurrentlyFollowed
              ? 'Removed from athlete watchlist'
              : 'Added to athlete watchlist',
        ),
      ),
    );
  }

  Future<void> _toggleDeckFantasyPick({
    required TopListEntry entry,
    required bool isCurrentlyPicked,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final picks = Set<String>.from(
      prefs.getStringList(_fantasyPicksKey) ?? <String>[],
    );
    if (isCurrentlyPicked) {
      picks.remove(entry.athleteId);
    } else {
      if (picks.length >= 6) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Fantasy board is full. Remove one ticket before adding another.'
                  .tr(),
            ),
          ),
        );
        return;
      }
      picks.add(entry.athleteId);
    }
    await prefs.setStringList(_fantasyPicksKey, picks.toList()..sort());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isCurrentlyPicked
              ? 'Removed from fantasy board'
              : 'Added to fantasy board',
        ),
      ),
    );
  }

  Future<void> _openAthleticsBoard() async {
    final profile = _profile;
    final identity = _identity;
    if (profile == null || identity == null) {
      return;
    }
    final entries = await _loadAthleticsEntries();
    if (!mounted || entries.isEmpty) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final followed = Set<String>.from(
      prefs.getStringList(_followedAthletesKey) ?? <String>[],
    );
    final fantasy = Set<String>.from(
      prefs.getStringList(_fantasyPicksKey) ?? <String>[],
    );
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => AthleticsLeaderboardScreen(
          entries: entries,
          discipline: _resolveAthleticsDiscipline(identity.focusEvent),
          gender: _resolveAthleticsGender(profile.gender),
          environment: 'outdoor',
          year: DateTime.now().year.toString(),
          followedAthleteIds: followed,
          fantasyPickIds: fantasy,
          onOpenAthlete: _openAthleteSpotlight,
          onToggleFollow: (entry) {
            _toggleDeckFollowedAthlete(
              entry: entry,
              isCurrentlyFollowed: followed.contains(entry.athleteId),
            );
          },
          onToggleFantasy: (entry) {
            _toggleDeckFantasyPick(
              entry: entry,
              isCurrentlyPicked: fantasy.contains(entry.athleteId),
            );
          },
          onOpenWatchlist: _openAthleticsWatchlist,
          onOpenMeetRadar: _openMeetRadar,
        ),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  Future<void> _openAthleticsWatchlist() async {
    final identity = _identity;
    if (identity == null) {
      return;
    }
    final entries = await _loadAthleticsEntries();
    if (!mounted || entries.isEmpty) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final followed = Set<String>.from(
      prefs.getStringList(_followedAthletesKey) ?? <String>[],
    );
    final trackedVenues = Set<String>.from(
      prefs.getStringList(_trackedVenuesKey) ?? <String>[],
    );
    final followedEntries =
        entries.where((entry) => followed.contains(entry.athleteId)).toList()
          ..sort((a, b) {
            final rankCompare = a.rank.compareTo(b.rank);
            if (rankCompare != 0) {
              return rankCompare;
            }
            return b.date.compareTo(a.date);
          });
    if (followedEntries.isEmpty) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => AthleticsWatchlistScreen(
          entries: followedEntries,
          discipline: _resolveAthleticsDiscipline(identity.focusEvent),
          trackedVenuesCount: trackedVenues.length,
          onOpenAthlete: _openAthleteSpotlight,
          onOpenEventHub: _openEventHub,
          onOpenFantasy: _openFantasyAthletics,
          onToggleFollow: (entry) {
            _toggleDeckFollowedAthlete(entry: entry, isCurrentlyFollowed: true);
          },
        ),
      ),
    );
    if (mounted) {
      _load();
    }
  }

  void _openProtocols() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProtocolCommandCenterScreen(profile: profile),
      ),
    );
  }

  void _openPlanLoop() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlanAcknowledgmentCommandScreen(profile: profile),
      ),
    );
  }

  void _openForecast() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ForecastCommandCenterScreen(profile: profile),
      ),
    );
  }

  void _openScenarios() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ScenarioCommandCenterScreen(profile: profile),
      ),
    );
  }

  void _openSetup() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdaptiveSetupCommandScreen(profile: profile),
      ),
    );
  }

  void _openDayPlanner() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DayPlannerCommandScreen(profile: profile),
      ),
    );
  }

  void _openWeeklyAutopilot() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WeeklyAutopilotCommandScreen(profile: profile),
      ),
    );
  }

  void _openAdaptiveAlerts() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdaptiveAlertCommandScreen(profile: profile),
      ),
    );
  }

  void _openAlertRouting() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            AdaptiveAlertRoutingCommandScreen(profile: profile),
      ),
    );
  }

  void _openWeeklyOs() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WeeklyOperatingSystemScreen(profile: profile),
      ),
    );
  }

  void _openClientPlanExport() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClientPlanExportScreen(profile: profile),
      ),
    );
  }

  void _openCoachWeek() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CoachWeeklyOrchestrationScreen(profile: profile),
      ),
    );
  }

  void _openSocialHub() {
    final social = _social;
    final challenges = _challenges;
    if (social == null || challenges == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SocialHubScreen(
          social: social,
          challenges: challenges,
          onOpenChallengeForge: () {
            Navigator.of(context).pop();
            _openChallenges();
          },
          onOpenGame: () {
            Navigator.of(context).pop();
            _openChallenges();
          },
          onOpenAthletics: () {
            Navigator.of(context).pop();
            _openCommunity();
          },
          onOpenShareCards: () {
            Navigator.of(context).pop();
            _openWidgetStudio();
          },
          onForgeMission: () {
            Navigator.of(context).pop();
            _openChallenges();
          },
        ),
      ),
    );
  }

  void _openCommunity() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CommunityCommandCenterScreen(
          profile: profile,
          onOpenReviewInbox: _openReviewInbox,
        ),
      ),
    );
  }

  void _openReviewInbox() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewInboxCommandScreen(profile: profile),
      ),
    );
  }

  void _openResources() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ResourceVaultCommandScreen(profile: profile),
      ),
    );
  }

  void _openHealthRecords() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HealthRecordsVaultScreen(profile: profile),
      ),
    );
  }

  Future<void> _openWellnessDetail() async {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    final snapshotFuture = _wellnessService.getSnapshot();
    final sourcesFuture = _wellnessService.getSources();
    final snapshot = await snapshotFuture;
    final sources = await sourcesFuture;
    final insight = _functionalAgeService.build(
      profile: profile,
      snapshot: snapshot,
      sessions: _sessions,
      referenceDate: DateTime.now(),
      vo2Service: _vo2Service,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WellnessDetailScreen(
          snapshot: snapshot,
          sources: sources,
          functionalAgeInsight: insight,
          onOpenSources: _openSignals,
        ),
      ),
    );
  }

  void _openSignals() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DeviceSignalCommandScreen(onUpdated: _load),
      ),
    );
  }

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            body,
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PremiumIconBadge(
                icon: icon,
                accent: const Color(0xFF007AFF),
                background: const Color(0xFFF2F2F7),
                size: 30,
                iconSize: 14,
                active: false,
              ),
              const SizedBox(width: 8),
              Text(
                label.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _accentFor(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFF38BDF8);
    }
    return const Color(0xFFF59E0B);
  }

  void _openWidgetStudio() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WidgetStudioScreen(profile: profile),
      ),
    );
  }

  void _openShoewiseRoutePlanner() {
    final profile = _profile;
    if (profile == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ShoewiseRoutePlannerScreen(profile: profile, sessions: _sessions),
      ),
    );
  }

  void _openMuscleOxygenSimulator() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const MuscleOxygenSimulatorScreen(),
      ),
    );
  }

  void _openStroopTest() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StroopTestScreen(
          onTestComplete: (biometrics) {
            debugPrint(
              '[CNS Test Complete] Reaction: ${biometrics.cognitiveReactionTimeMs}ms',
            );
          },
        ),
      ),
    );
  }

  void _openHrvBreathing() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HrvBreathingScreen()),
    );
  }

  void _openEegFlowState() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HrvBreathingScreen()),
    );
  }

  void _openCircadianOptimizer() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CircadianOptimizerScreen()),
    );
  }

  void _openDnaGenotype() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HrvTrendAnalysisScreen()),
    );
  }

  void _openLactateCortisol() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const LactateCortisolScreen()),
    );
  }

  void _openBiometricResonanceCore() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HrvTrendAnalysisScreen()),
    );
  }

  void _openGymAnatomyAtlas() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GymAnatomyAtlasScreen()),
    );
  }

  void _openP2PWagerDuels() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const P2PWagerDuelsScreen()),
    );
  }

  void _openEkgGuildRaid() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EkgGuildRaidScreen()),
    );
  }

  void _openCgmGlucose() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CgmGlucoseScreen()),
    );
  }

  void _openAiAutopilot() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AiAutopilotScreen()),
    );
  }

  void _openVo2MaxEstimator() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const Vo2MaxEstimatorScreen()),
    );
  }

  void _openAiShadowDuel() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AiShadowDuelScreen()),
    );
  }

  void _openShoeInsoleTelemetry() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ShoeInsoleTelemetryScreen(),
      ),
    );
  }

  void _openHydrationOptimizer() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HydrationOptimizerScreen()),
    );
  }

  void _openGuildFortress() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GuildFortressScreen()),
    );
  }

  void _openCognitiveReflex() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CognitiveReflexScreen()),
    );
  }

  void _openInteractivePacing() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const InteractivePacingScreen()),
    );
  }

  void _openVirtualGearAnalyzer() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const VirtualGearAnalyzerScreen(),
      ),
    );
  }

  void _openSensorFusion() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SensorFusionScreen()),
    );
  }

  void _openDigitalWellness() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const DigitalWellnessScreen()),
    );
  }

  void _openMetabolicZones() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MetabolicZonesScreen()),
    );
  }

  void _openHrvTrendAnalysis() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HrvTrendAnalysisScreen()),
    );
  }

  void _openChronicLoad() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChronicLoadScreen()),
    );
  }

  void _openSweatSodium() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SweatSodiumScreen()),
    );
  }

  void _openCardioDrift() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CardioDriftScreen()),
    );
  }

  void _openAltitudeAcclimatization() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AltitudeAcclimatizationScreen(),
      ),
    );
  }

  void _openRacePredictor() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RacePredictorScreen()),
    );
  }

  void _openHormoneLoadPlanner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const HormoneLoadPlannerScreen()),
    );
  }

  void _openSupercompensationTaper() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SupercompensationTaperScreen(),
      ),
    );
  }

  void _openActivityStoryOverlay() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ActivityStoryOverlayScreen(),
      ),
    );
  }

  void _openWeeklyAuraShare() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const WeeklyAuraShareScreen()),
    );
  }

  Future<void> _openShareableCards() async {
    final profile = _profile;
    final identity = _identity;
    final social = _social;
    final challenges = _challenges;
    if (profile == null ||
        identity == null ||
        social == null ||
        challenges == null) {
      _openWidgetStudio();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final latestPhotoFinish =
        prefs.getString('latest_photo_finish_base64') ?? '';

    final streakDays = await _streakService.getCurrentStreak();
    if (!mounted) return;

    final List<ShareableAthleteCard> cards = _shareableAthleteCardService.build(
      identity: identity,
      sessions: _sessions,
      challenges: challenges,
      social: social,
      streakDays: streakDays,
      latestPhotoFinish: latestPhotoFinish,
    );

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShareableAthleteCardsScreen(
          cards: cards,
          athleteName: profile.name,
          onOpenCreatorMode: _openWidgetStudio,
        ),
      ),
    );
  }

  void _openSocialFeed() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const FeedScreen(currentUserId: 'me'),
      ),
    );
  }

  void _openNewsroom() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const NewsScreen()),
    );
  }

  Future<void> _openNewsWatchlist() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLinks = Set<String>.from(
      prefs.getStringList(_savedArticlesKey) ?? <String>[],
    );
    final articles = await _newsService.fetchAllNews();
    final savedArticles = articles
        .where((article) => savedLinks.contains(article.link.trim()))
        .toList(growable: false);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NewsWatchlistScreen(
          savedArticles: savedArticles,
          onOpenArticle: _openNewsArticle,
          onToggleSaved: _toggleSavedNewsArticle,
          onShareArticle: _shareNewsArticle,
          regionLabel: _newsRegionLabel,
        ),
      ),
    );
  }

  Future<void> _openPostSessionStory() async {
    if (_sessions.isEmpty) {
      _openTrainingPlan();
      return;
    }
    final latestSession = List<TrainingSession>.from(_sessions)
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final session = latestSession.first;
    final summary = _activityStorytellingService.build(session);
    final distanceLabel = session.distance.toStringAsFixed(
      session.distance >= 10 ? 0 : 1,
    );
    final metadataLine =
        '${DateFormat.yMMMd().format(session.dateTime)} · '
        '${session.activityType.displayName} · '
        '$distanceLabel km · '
        '${session.duration.inMinutes} min';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PostSessionStoryScreen(
          label: summary.label,
          headline: summary.meaningHeadline,
          meaningBody: summary.meaningBody,
          tomorrowHeadline: summary.tomorrowHeadline,
          tomorrowBody: summary.tomorrowBody,
          carryoverLabel: summary.carryoverLabel,
          recoveryLabel: summary.recoveryLabel,
          keySignals: summary.keySignals,
          metadataLine: metadataLine,
          raceSignal: summary.raceAnalysis?.headline,
          primaryActionLabel: 'Open session detail',
          onPrimaryAction: () {
            Navigator.of(context).pop();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    TrainingSessionDetailScreen(session: session),
              ),
            );
          },
          secondaryActionLabel: 'Open nutrition',
          onSecondaryAction: () {
            Navigator.of(context).pop();
            _openNutrition();
          },
        ),
      ),
    );
  }

  Future<void> _openStreakMeaning() async {
    final nutritionService = await NutritionService.init();
    final meals = await nutritionService.getMealEntries();
    final checkIns = await _habitService.getRecoveryCheckIns();
    final snapshot = _streakMeaningService.build(
      sessions: _sessions,
      meals: meals,
      proteinTarget: 150,
      recoveryCheckIns: checkIns,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StreakMeaningScreen(
          snapshot: snapshot,
          onOpenTraining: () {
            Navigator.of(context).pop();
            _openTrainingPlan();
          },
          onOpenNutrition: () {
            Navigator.of(context).pop();
            _openNutrition();
          },
          onOpenRecovery: () {
            Navigator.of(context).pop();
            _openProfile();
          },
        ),
      ),
    );
  }

  Future<void> _openNewsArticle(String url) async {
    await SafeUrlLauncher.launch(url);
  }

  Future<void> _toggleSavedNewsArticle(NewsArticle article) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = Set<String>.from(
      prefs.getStringList(_savedArticlesKey) ?? <String>[],
    );
    final key = article.link.trim();
    final wasSaved = updated.remove(key);
    if (!wasSaved) {
      updated.add(key);
    }
    await prefs.setStringList(_savedArticlesKey, updated.toList()..sort());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasSaved ? 'Removed from saved stories' : 'Saved to your watchlist',
        ),
      ),
    );
  }

  Future<void> _shareNewsArticle(NewsArticle article) async {
    await Share.share(
      '${article.title}\n${article.link}',
      subject: article.title,
    );
  }

  String _newsRegionLabel(NewsRegion? region) {
    switch (region) {
      case NewsRegion.world:
        return 'World';
      case NewsRegion.europe:
        return 'Europe';
      case NewsRegion.americas:
        return 'Americas';
      case NewsRegion.africa:
        return 'Africa';
      case NewsRegion.asiaPacific:
        return 'Asia Pacific';
      case null:
        return '--';
    }
  }

  void _openMapConquest() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MapScreen()),
    );
  }

  String _careerTierRouteValue(GameModeAthlete athlete) {
    final overall = athlete.overall;
    if (overall >= 92) return 'world';
    if (overall >= 82) return 'continental';
    if (overall >= 72) return 'national';
    if (overall >= 62) return 'regional';
    return 'local';
  }

  CalendarData _buildSeasonCalendarData(GameModeAthlete athlete) {
    const meetLabels = <String>[
      'Academy Opener',
      'Regional Test',
      'National Window',
      'Diamond Night',
      'Continental Finals',
      'Season Championship',
    ];
    final currentWeek = athlete.seasonWeek.clamp(1, meetLabels.length).toInt();
    final weeks = List<CalendarWeek>.generate(meetLabels.length, (index) {
      final week = index + 1;
      return CalendarWeek(
        week: week,
        hasMeet: true,
        meetId: '${meetLabels[index].toLowerCase().replaceAll(' ', '_')}_$week',
        eventName: athlete.focusEvent,
        round: index == meetLabels.length - 1 ? 'championship' : 'final',
        completed: week < currentWeek,
        tier: _careerTierRouteValue(athlete),
        isActive: week == currentWeek,
        isFuture: week > currentWeek,
        weekLabel: 'Week $week',
      );
    });
    return CalendarData(
      season: athlete.season,
      currentWeek: currentWeek,
      tier: _careerTierRouteValue(athlete),
      weeks: weeks,
    );
  }

  List<ChallengeData> _buildDailyChallengesSeed(GameModeAthlete athlete) {
    final trainingTarget = math.max(4, athlete.seasonWeek + 2);
    final podiumTarget = athlete.season == 1 ? 1 : 3;
    final prestigeTarget = 220 + ((athlete.season - 1) * 40);
    const readinessTarget = 85.0;
    return <ChallengeData>[
      ChallengeData(
        id: 'deck_train_session',
        type: 'daily',
        label: 'Close one quality session',
        desc:
            'Use today to log one clean training action so the academy story stays active.',
        progress: athlete.trainingSessions > 0 ? 1.0 : 0.0,
        target: 1.0,
        xpReward: 180,
        coinReward: 45,
        completed: false,
        claimable: athlete.trainingSessions > 0,
      ),
      ChallengeData(
        id: 'deck_readiness_window',
        type: 'daily',
        label: 'Hold race-ready body',
        desc: 'Keep readiness in the green so the next meet still feels live.',
        progress: athlete.readiness.toDouble(),
        target: readinessTarget,
        xpReward: 160,
        coinReward: 35,
        completed: false,
        claimable: athlete.readiness >= readinessTarget,
      ),
      ChallengeData(
        id: 'deck_fan_signal',
        type: 'daily',
        label: 'Keep the fans moving',
        desc: 'Audience momentum is part of the return loop, not decoration.',
        progress: athlete.fans.toDouble(),
        target: 600.0,
        xpReward: 200,
        coinReward: 60,
        completed: false,
        claimable: athlete.fans >= 600,
      ),
      ChallengeData(
        id: 'deck_training_block',
        type: 'weekly',
        label: 'Complete the weekly block',
        desc:
            'Hit the session count that protects this week before the next pressure point arrives.',
        progress: athlete.trainingSessions.toDouble(),
        target: trainingTarget.toDouble(),
        xpReward: 320,
        coinReward: 90,
        completed: false,
        claimable: athlete.trainingSessions >= trainingTarget,
      ),
      ChallengeData(
        id: 'deck_podium_pressure',
        type: 'weekly',
        label: podiumTarget == 1 ? 'Take first podium' : 'Secure podiums',
        desc:
            'Placings are how the academy becomes real to the rest of the board.',
        progress: athlete.podiums.toDouble(),
        target: podiumTarget.toDouble(),
        xpReward: 360,
        coinReward: 110,
        completed: false,
        claimable: athlete.podiums >= podiumTarget,
      ),
      ChallengeData(
        id: 'deck_prestige_checkpoint',
        type: 'weekly',
        label: 'Reach prestige checkpoint',
        desc:
            'Push the narrative weight of the whole project into the next tier band.',
        progress: athlete.prestige.toDouble(),
        target: prestigeTarget.toDouble(),
        xpReward: 420,
        coinReward: 140,
        completed: false,
        claimable: athlete.prestige >= prestigeTarget,
      ),
    ];
  }

  void _openCareerHub() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CareerHubScreen(athleteName: athlete.name),
      ),
    );
  }

  void _openGameTraining() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TrainingScreen(
          energy: athlete.energy,
          morale: athlete.morale,
          coins: 0,
          trainingLoad: math.min(100, athlete.trainingSessions * 12),
          injuryStatus: 'healthy',
        ),
      ),
    );
  }

  void _openSeasonCalendar() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            CalendarScreen(data: _buildSeasonCalendarData(athlete)),
      ),
    );
  }

  void _openGameChallenges() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DailyChallengesScreen(
          challenges: _buildDailyChallengesSeed(athlete),
        ),
      ),
    );
  }

  void _openGameWorld() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => UnityWorldScreen(
          athlete: athlete,
          initialAtmosphereKey: _campusAtmosphereKeyNow(),
        ),
      ),
    );
  }

  Future<void> _openMeetLobby() async {
    final profile = _profile;
    final athlete = _gameAthlete;
    if (profile == null || athlete == null) {
      return;
    }
    final snapshot = await _leaderboardService.getSnapshot(
      profile: profile,
      athlete: athlete,
    );
    if (!mounted) return;
    final player = snapshot.currentUser;
    final rivals =
        <GameLeaderboardEntry>[
            ...snapshot.visibleEntries,
            ...snapshot.top200,
            ...snapshot.aroundUser,
          ].where((entry) => entry.userId != player.userId).toList()
          ..sort((a, b) {
            final aGap = (a.overall - player.overall).abs();
            final bGap = (b.overall - player.overall).abs();
            return aGap.compareTo(bGap);
          });
    final meetName = _deckMeetName(athlete);
    final location = _deckMeetLocation(athlete);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => MeetLobbyScreen(
          data: MeetLobbyData(
            meetId: _slugify('${meetName}_${athlete.seasonWeek}'),
            meetName: meetName,
            tier: _deckMeetTier(athlete),
            round: 'final',
            heat: 1,
            week: athlete.seasonWeek,
            eventName: athlete.focusEvent,
            lane: 4,
            stadiumName: '$location Stadium',
            weather: _deckMeetWeather(athlete),
            windSpeed: _deckMeetWindSpeed(athlete),
            energy: athlete.energy,
            morale: athlete.morale,
            trainingLoad: math.max(0, 100 - athlete.readiness),
            injuryStatus: 'healthy',
            startList: _buildMeetLobbyStartList(player, rivals),
          ),
        ),
      ),
    );
  }

  Future<void> _openGameStats() async {
    final profile = _profile;
    final athlete = _gameAthlete;
    if (profile == null || athlete == null) {
      return;
    }
    final leaderboard = await _leaderboardService.getSnapshot(
      profile: profile,
      athlete: athlete,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            StatsScreen(data: _buildAthleteStatsData(athlete, leaderboard)),
      ),
    );
  }

  Future<void> _openSponsorScreen() async {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SponsorScreen(
          state: SponsorState(
            contractId: '',
            prestige: athlete.prestige,
            fans: athlete.fans,
            raceWins: athlete.wins,
          ),
        ),
      ),
    );
  }

  Future<void> _openAchievementsScreen() async {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    final hasPb = athlete.raceHistory.any(
      (result) => result.summary.toLowerCase().contains('personal best'),
    );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AchievementsScreen(
          data: AchievementsData.fromGameState(
            wins: athlete.wins,
            fans: athlete.fans,
            prestige: athlete.prestige,
            hasPb: hasPb,
          ),
        ),
      ),
    );
  }

  Future<void> _openTalentTree() async {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TalentTreeScreen(athlete: athlete),
      ),
    );
  }

  Future<void> _openPhysioRehab() async {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PhysioRehabScreen(athlete: athlete),
      ),
    );
  }

  Future<void> _openRhythmRunner() async {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RhythmRunnerScreen(athlete: athlete),
      ),
    );
  }

  AthleteStatsData _buildAthleteStatsData(
    GameModeAthlete athlete,
    GameLeaderboardSnapshot leaderboard,
  ) {
    final current = leaderboard.currentUser;
    int xpForLevel(int level) => math.max(40, level * 120);
    int xpNextForLevel(int level) => math.max(200, level * 200);
    final personalBests = current.bestByEvent.entries
        .where((entry) => entry.value > 0)
        .map(
          (entry) => PBEntry(
            event: entry.key,
            time: entry.value,
            season: athlete.season,
          ),
        )
        .toList(growable: false);
    return AthleteStatsData(
      speedLevel: athlete.speed,
      speedXP: xpForLevel(athlete.speed),
      speedXPNext: xpNextForLevel(athlete.speed),
      enduranceLevel: athlete.endurance,
      enduranceXP: xpForLevel(athlete.endurance),
      enduranceXPNext: xpNextForLevel(athlete.endurance),
      strengthLevel: athlete.power,
      strengthXP: xpForLevel(athlete.power),
      strengthXPNext: xpNextForLevel(athlete.power),
      techniqueLevel: athlete.technique,
      techniqueXP: xpForLevel(athlete.technique),
      techniqueXPNext: xpNextForLevel(athlete.technique),
      mentalLevel: athlete.mental,
      mentalXP: xpForLevel(athlete.mental),
      mentalXPNext: xpNextForLevel(athlete.mental),
      prestige: athlete.prestige,
      racesRun: athlete.raceCount,
      raceWins: athlete.wins,
      podiumFinishes: athlete.podiums,
      goldMedals: athlete.raceHistory
          .where((result) => result.place == 1)
          .length,
      silverMedals: athlete.raceHistory
          .where((result) => result.place == 2)
          .length,
      bronzeMedals: athlete.raceHistory
          .where((result) => result.place == 3)
          .length,
      nationalRank: current.rank ?? 999,
      worldRank: current.rank ?? 999,
      fans: athlete.fans,
      personalBests: personalBests,
    );
  }

  List<StartListEntry> _buildMeetLobbyStartList(
    GameLeaderboardEntry player,
    List<GameLeaderboardEntry> rivals,
  ) {
    final entries = <StartListEntry>[
      StartListEntry(
        lane: 4,
        name: player.displayName,
        personalBestMs: (_resolveLeaderboardPb(player) * 1000).round(),
        isPlayer: true,
      ),
    ];
    final laneOrder = <int>[3, 5, 2, 6, 1, 7, 8];
    for (var i = 0; i < math.min(7, rivals.length); i++) {
      final rival = rivals[i];
      entries.add(
        StartListEntry(
          lane: laneOrder[i],
          name: rival.displayName,
          personalBestMs: (_resolveLeaderboardPb(rival) * 1000).round(),
          isRival: i < 2,
        ),
      );
    }
    entries.sort((a, b) => a.lane.compareTo(b.lane));
    return entries;
  }

  double _resolveLeaderboardPb(GameLeaderboardEntry entry, {String? event}) {
    final preferredEvent = event ?? entry.focusEvent;
    final direct = entry.bestByEvent[preferredEvent];
    if (direct != null && direct > 0) {
      return direct;
    }
    for (final value in entry.bestByEvent.values) {
      if (value > 0) {
        return value;
      }
    }
    return 0;
  }

  String _deckMeetName(GameModeAthlete athlete) {
    const meetLabels = <String>[
      'Academy Opener',
      'Regional Test',
      'National Window',
      'Diamond Night',
      'Continental Finals',
      'Season Championship',
    ];
    return meetLabels[(athlete.seasonWeek - 1).clamp(0, meetLabels.length - 1)];
  }

  String _deckMeetLocation(GameModeAthlete athlete) {
    const locations = <String>[
      'Prague',
      'Berlin',
      'Oslo',
      'Eugene',
      'Tokyo',
      'Zurich',
    ];
    return locations[(athlete.seasonWeek - 1).clamp(0, locations.length - 1)];
  }

  String _deckMeetTier(GameModeAthlete athlete) {
    if (athlete.overall >= 86) return 'diamond';
    if (athlete.overall >= 78) return 'gold';
    if (athlete.overall >= 70) return 'silver';
    return 'local';
  }

  String _deckMeetWeather(GameModeAthlete athlete) {
    if (athlete.overall >= 84) return 'clear';
    if (athlete.overall >= 76) return 'windy';
    if (athlete.overall >= 68) return 'humid';
    return 'rain';
  }

  double _deckMeetWindSpeed(GameModeAthlete athlete) {
    if (athlete.overall >= 84) return 1.6;
    if (athlete.overall >= 76) return 0.8;
    if (athlete.overall >= 68) return -0.3;
    return 0.2;
  }

  String _slugify(String value) {
    final normalized = value.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '-',
    );
    return normalized.replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Future<void> _openRaceCompanion() async {
    final brief = await _buildDeckTodayBrief();
    if (!mounted || brief == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RaceCompanionScreen(
          companion: brief.raceCompanion,
          onPrimaryAction: () {
            Navigator.of(context).pop();
            _openBriefRoute(brief.raceCompanion.route);
          },
        ),
      ),
    );
  }

  Future<void> _openSeasonJourney() async {
    final brief = await _buildDeckTodayBrief();
    if (!mounted || brief == null) {
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SeasonJourneyScreen(
          title: brief.headline,
          subtitle:
              'The season should read like one timeline: goals, load, recovery windows, and the game-world bridge in one place.',
          moments: brief.seasonJourney,
        ),
      ),
    );
  }

  Future<TodayBriefSnapshot?> _buildDeckTodayBrief() async {
    final profile = _profile;
    final identity = _identity;
    final athlete = _gameAthlete;
    final social = _social;
    final challenges = _challenges;
    if (profile == null ||
        identity == null ||
        athlete == null ||
        social == null ||
        challenges == null) {
      return null;
    }

    final prefs = await SharedPreferences.getInstance();
    final followedAthletes =
        prefs.getStringList(_followedAthletesKey) ?? <String>[];
    final trackedVenues = prefs.getStringList(_trackedVenuesKey) ?? <String>[];
    final savedArticles = prefs.getStringList(_savedArticlesKey) ?? <String>[];
    final nutritionService = NutritionService(prefs);

    final today = DateTime.now();
    final nutritionFuture = _nutritionCommandService.build();
    final habitsFuture = _habitService.getDashboardSnapshot();
    final wellnessFuture = _wellnessService.getSnapshot();
    final glucoseFuture = _glucoseCommandService.build();
    final mealsFuture = nutritionService.getMealEntries(date: today);
    final hydrationFuture = nutritionService.getHydrationEntries(date: today);
    final goalsFuture = nutritionService.getGoals();
    final entriesFuture = _loadAthleticsEntries();

    final nutrition = await nutritionFuture;
    final habits = await habitsFuture;
    final wellness = await wellnessFuture;
    final glucose = await glucoseFuture;
    final meals = await mealsFuture;
    final hydration = await hydrationFuture;
    final goals = await goalsFuture;
    final entries = await entriesFuture;

    final athletics = entries.isEmpty
        ? null
        : const EventHubService().build(
            entries: entries,
            followedAthleteIds: followedAthletes.toSet(),
            trackedVenues: trackedVenues.toSet(),
            discipline: _resolveAthleticsDiscipline(identity.focusEvent),
            scheduledSessions: _sessions,
          );

    final proteinToday = meals.fold<double>(
      0,
      (sum, entry) => sum + entry.protein,
    );
    final waterTodayLiters =
        hydration.fold<double>(0, (sum, entry) => sum + entry.amountMl) / 1000;
    final proteinTarget = goals
        .where((goal) => goal.metric == MacroMetric.protein)
        .map((goal) => goal.targetValue)
        .fold<double>(150, (current, value) => value);

    return _todayBriefService.build(
      identity: identity,
      sessions: _sessions,
      nutrition: nutrition,
      habits: habits,
      challenges: challenges,
      gameAthlete: athlete,
      social: social,
      wellness: wellness,
      proteinToday: proteinToday,
      proteinTarget: proteinTarget,
      waterTodayLiters: waterTodayLiters,
      followedAthletesCount: followedAthletes.length,
      savedArticlesCount: savedArticles.length,
      athletics: athletics,
      glucose: glucose,
    );
  }

  void _openBriefRoute(TodayBriefRoute route) {
    switch (route) {
      case TodayBriefRoute.training:
        _openTrainingPlan();
        break;
      case TodayBriefRoute.nutrition:
        _openNutrition();
        break;
      case TodayBriefRoute.profile:
        _openProfile();
        break;
      case TodayBriefRoute.game:
        _openCareerHub();
        break;
      case TodayBriefRoute.athletics:
        _openAthleticsBoard();
        break;
    }
  }

  String _campusAtmosphereKeyNow() {
    final hour = DateTime.now().hour;
    if (hour < 6) return 'night';
    if (hour < 10) return 'dawn';
    if (hour < 17) return 'day';
    if (hour < 21) return 'dusk';
    return 'night';
  }

  void _openGameShop() {
    final athlete = _gameAthlete;
    if (athlete == null) {
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EquipmentShopScreen(
          initialCoins: 0,
          initialPrestige: athlete.prestige,
          equippedIds: const <String>{},
        ),
      ),
    );
  }
}

class _AppleGlassButton extends StatefulWidget {
  const _AppleGlassButton({
    required this.icon,
    required this.onTap,
    this.iconSize = 17,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double iconSize;

  @override
  State<_AppleGlassButton> createState() => _AppleGlassButtonState();
}

class _AppleGlassButtonState extends State<_AppleGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          ),
          child: Center(
            child: Icon(
              widget.icon,
              color: const Color(0xFF1C1C1E),
              size: widget.iconSize,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tactile High-Precision Hub Card for Pinned & Frequently Used Modules
class _TactileDeckCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isPinned;

  const _TactileDeckCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.onLongPress,
    this.isPinned = false,
  });

  @override
  State<_TactileDeckCard> createState() => _TactileDeckCardState();
}

class _TactileDeckCardState extends State<_TactileDeckCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticService.medium();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _isPressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isPinned
                  ? widget.accent.withValues(alpha: 0.45)
                  : const Color(0xFFE5E5EA),
              width: widget.isPinned ? 1.0 : 0.8,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(widget.icon, color: widget.accent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.isPinned) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.push_pin_rounded,
                              color: widget.accent,
                              size: 12,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(
                          color: Color(0xFF6E6E73),
                          fontSize: 11,
                          letterSpacing: -0.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Color(0xFFC7C7CC),
                  size: 11,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
