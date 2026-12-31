import '../services/crash_reporting_service.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import '../services/preferences/unit_preferences_service.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/command_deck_models.dart';
import '../widgets/cyra/cyra.dart';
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
import '../models/wellness_functional_age.dart';
import '../models/wellness_snapshot.dart';
import '../services/athletics_service.dart';
import '../services/accessibility_announcer.dart';
import '../services/activity/activity_storytelling_service.dart';
import '../services/command_deck_service.dart';
import '../services/event_hub_service.dart';
import '../services/habits/habit_service.dart';
import '../services/haptic_service.dart';
import '../services/nutrition/nutrition_command_service.dart';
import '../services/nutrition/nutrition_service.dart';
import '../services/nutrition/glucose_command_service.dart';
import '../models/game_leaderboard.dart';
import '../services/setup/athlete_identity_service.dart';
import '../services/setup/shell_experience_service.dart';
import '../services/training/training_service.dart';
import '../services/game_mode_service.dart';
import '../services/game_leaderboard_service.dart';
import '../services/challenges/challenge_hub_service.dart';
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
import 'nutrition/add_food_screen.dart';
import 'nutrition/barcode_scanner_screen.dart';
import 'nutrition/custom_food_screen.dart';
import 'nutrition/glucose_command_center_screen.dart';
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
import 'profile/wellness_detail_screen.dart';
import '../localization/app_strings.dart';
import '../services/screen_registry.dart';
import 'command_deck/athlete_identity_hub.dart';
import 'command_deck/coach_decision_priorities.dart';
import 'command_deck/biofeedback_system_hub.dart';
import 'command_deck/unified_command_center_hub.dart';
import 'command_deck/priority_launches_hub.dart';

WellnessFunctionalAgeInsight? _computeFunctionalAgeIsolate(
  ({
    UserProfile profile,
    WellnessSnapshot snapshot,
    List<TrainingSession> sessions,
    DateTime referenceDate,
  })
  args,
) => const WellnessFunctionalAgeService().build(
  profile: args.profile,
  snapshot: args.snapshot,
  sessions: args.sessions,
  referenceDate: args.referenceDate,
  vo2Service: Vo2MaxEstimationService(),
);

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

  static const String _freqMapPrefsKey = 'command_deck_freq_map_v1';
  static const Map<int, String> _czechDiacriticMap = <int, String>{
    0x00E1: 'a', // á
    0x00E9: 'e', // é
    0x011B: 'e', // ě
    0x00ED: 'i', // í
    0x00F3: 'o', // ó
    0x00FA: 'u', // ú
    0x016F: 'u', // ů
    0x00FD: 'y', // ý
    0x017E: 'z', // ž
    0x0161: 's', // š
    0x010D: 'c', // č
    0x0159: 'r', // ř
    0x010F: 'd', // ď
    0x0165: 't', // ť
    0x0148: 'n', // ň
    0x00C1: 'a', // Á
    0x00C9: 'e', // É
    0x011A: 'e', // Ě
    0x00CD: 'i', // Í
    0x00D3: 'o', // Ó
    0x00DA: 'u', // Ú
    0x016E: 'u', // Ů
    0x00DD: 'y', // Ý
    0x017D: 'z', // Ž
    0x0160: 's', // Š
    0x010C: 'c', // Č
    0x0158: 'r', // Ř
    0x010E: 'd', // Ď
    0x0164: 't', // Ť
    0x0147: 'n', // Ň
  };

  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounceTimer;
  SharedPreferences? _prefsCache;
  String _searchQuery = '';
  List<String> _pinnedCardIds = [];
  Map<String, int> _frequentCardCounts = {};
  List<AppScreenItem> _allCards = [];
  List<AppScreenItem> _filteredCards = const [];
  List<AppScreenItem> _pinnedItems = const [];
  List<AppScreenItem> _topFrequentItems = const [];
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
    _filteredCards = _allCards;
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
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<SharedPreferences> _getPrefs() async =>
      _prefsCache ??= await SharedPreferences.getInstance();

  void _rebuildFilteredCards() {
    final trimmedQuery = _searchQuery.trim();
    if (trimmedQuery.isEmpty) {
      _filteredCards = _allCards;
      return;
    }
    final query = _normalizeDeckQuery(trimmedQuery);
    final index = _normalizedCardSearchIndex;
    _filteredCards = [
      for (int i = 0; i < _allCards.length; i++)
        if (index[i].contains(query)) _allCards[i],
    ];
  }

  void _rebuildQuickAccessLists() {
    final pinnedSet = _pinnedCardIds.toSet();
    _pinnedItems = _allCards
        .where((c) => pinnedSet.contains(c.onTapName))
        .toList(growable: false);

    final frequentItems =
        _allCards
            .where((c) => (_frequentCardCounts[c.onTapName] ?? 0) > 0)
            .toList()
          ..sort(
            (a, b) => (_frequentCardCounts[b.onTapName] ?? 0).compareTo(
              _frequentCardCounts[a.onTapName] ?? 0,
            ),
          );
    _topFrequentItems = frequentItems.take(6).toList(growable: false);
  }

  void _onSearchChanged(String val) {
    _searchDebounceTimer?.cancel();
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      if (_searchQuery.isEmpty) return;
      setState(() {
        _searchQuery = '';
        _rebuildFilteredCards();
      });
      return;
    }
    _searchDebounceTimer = Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _searchQuery == trimmed) return;
      setState(() {
        _searchQuery = trimmed;
        _rebuildFilteredCards();
      });
    });
  }

  Future<void> _loadPreferences() async {
    final prefs = await _getPrefs();
    final pinned = prefs.getStringList('command_deck_pinned_v1') ?? [];

    final Map<String, int> frequent = {};
    final encodedFreqMap = prefs.getString(_freqMapPrefsKey);
    if (encodedFreqMap != null && encodedFreqMap.isNotEmpty) {
      try {
        final decoded = jsonDecode(encodedFreqMap);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final count = entry.value is num ? (entry.value as num).toInt() : 0;
            if (count > 0) {
              frequent[entry.key.toString()] = count;
            }
          }
        }
      } catch (_) {
        // Fall through to empty map if stored JSON is corrupted.
      }
    } else {
      // One-time migration from legacy per-card frequency keys.
      final keys = prefs.getKeys();
      for (final key in keys) {
        if (key.startsWith('command_deck_freq_v1_')) {
          final cardId = key.substring('command_deck_freq_v1_'.length);
          final count = prefs.getInt(key) ?? 0;
          if (count > 0) {
            frequent[cardId] = count;
          }
        }
      }
      if (frequent.isNotEmpty) {
        unawaited(prefs.setString(_freqMapPrefsKey, jsonEncode(frequent)));
      }
    }

    if (mounted) {
      setState(() {
        _pinnedCardIds = pinned;
        _frequentCardCounts = frequent;
        _rebuildQuickAccessLists();
      });
    }
  }

  Future<void> _togglePin(String cardId) async {
    final prefs = await _getPrefs();
    final updated = List<String>.from(_pinnedCardIds);
    if (updated.contains(cardId)) {
      updated.remove(cardId);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Unpinned screen'.tr(context))));
      }
    } else {
      updated.add(cardId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pinned screen to top'.tr(context))),
        );
      }
    }
    await prefs.setStringList('command_deck_pinned_v1', updated);
    if (!mounted) return;
    setState(() {
      _pinnedCardIds = updated;
      _rebuildQuickAccessLists();
    });
  }

  Future<void> _recordTap(String cardId) async {
    final current = _frequentCardCounts[cardId] ?? 0;
    final next = current + 1;
    _frequentCardCounts[cardId] = next;
    _rebuildQuickAccessLists();
    try {
      final prefs = await _getPrefs();
      await prefs.setString(_freqMapPrefsKey, jsonEncode(_frequentCardCounts));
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
          cyraPageRoute(
            routeName: '/${card.onTapName}',
            title: card.title,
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
              .build(profile: profile, forceRefresh: forceRefresh)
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
          .timeout(const Duration(seconds: 5))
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
        _loadError = 'Using cached diagnostic data (offline mode).'.tr();
      });
    }
  }

  String _normalizeDeckQuery(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final mapped = _czechDiacriticMap[rune];
      if (mapped != null) {
        buffer.write(mapped);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot.deckScore);
    final filteredCards = _filteredCards;

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: AppTheme.shellBackground,
        body: SafeArea(
          child: Column(
            children: [
              if (_isRefreshing)
                Semantics(
                  liveRegion: true,
                  child: const LinearProgressIndicator(
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppTheme.accessibleGreen,
                    ),
                    semanticsLabel: 'Refreshing Command Deck',
                  ),
                ),
              Semantics(
                liveRegion: true,
                container: true,
                label: _searchQuery.trim().isEmpty
                    ? ''
                    : '{n} module|{n} modules|{n} modules'.trPlural(
                        filteredCards.length,
                        context,
                      ),
                child: const SizedBox(width: double.infinity, height: 0),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: const Color(0xFF007AFF),
                  backgroundColor: Colors.white,
                  onRefresh: () => _load(forceRefresh: true),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final horizontalPad = math.max(
                        16.0,
                        (constraints.maxWidth - 1280.0) / 2.0,
                      );
                      return CustomScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPad,
                              12,
                              horizontalPad,
                              0,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildTopBar(),
                                  const SizedBox(height: 16),
                                  _buildSearchBar(accent),
                                  const SizedBox(height: 18),
                                ],
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            ..._buildSearchResultsSlivers(
                              filteredCards,
                              horizontalPad,
                            )
                          else ...[
                            ..._buildPinnedAndFrequentSlivers(horizontalPad),
                            SliverPadding(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontalPad,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (_loadError != null) ...[
                                      _buildLoadError(accent),
                                      const SizedBox(height: 18),
                                    ],
                                    ...(_shellExperience.isStarterMode
                                        ? _buildStarterDeckContent(
                                            snapshot,
                                            accent,
                                          )
                                        : <Widget>[
                                            _buildResponsiveHubs(
                                              snapshot,
                                              accent,
                                            ),
                                          ]),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SliverToBoxAdapter(child: SizedBox(height: 36)),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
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
            cyraPageRoute(
              routeName: '/${card.onTapName}',
              title: card.title,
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
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.inputBorderColor, width: 0.8),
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
                labelText: 'Search {count}+ lab modules'.trWith({
                  'count': '${_allCards.length}',
                }, context),
                hintText:
                    '${'Search {count}+ lab modules'.trWith({'count': '${_allCards.length}'}, context)}...',
                hintStyle: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, value, _) {
              if (value.text.trim().isNotEmpty) {
                return Tooltip(
                  message: 'Clear search'.tr(context),
                  excludeFromSemantics: true,
                  child: CyraFocusableTap(
                    semanticLabel: 'Clear search'.tr(context),
                    onTap: () {
                      HapticService.selection();
                      _searchDebounceTimer?.cancel();
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _rebuildFilteredCards();
                      });
                      AccessibilityAnnouncer.announce(
                        context,
                        'Search cleared: {count} shown'.trWith({
                          'count': '{n} module|{n} modules|{n} modules'
                              .trPlural(_allCards.length, context),
                        }, context),
                      );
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
                );
              }
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFFE5E5EA),
                    width: 0.8,
                  ),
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
              );
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPinnedAndFrequentSlivers(double horizontalPad) {
    final pinnedItems = _pinnedItems;
    final topFrequent = _topFrequentItems;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    final gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 320,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      mainAxisExtent: 64.0 * (1.0 + (textScale - 1.0) * 0.6),
    );

    return <Widget>[
      if (pinnedItems.isNotEmpty) ...[
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPad),
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _sectionHeader(
                'Pinned shortcuts'.tr(context),
                'Your favorite diagnostic modules and quick tools.'.tr(context),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 18),
          sliver: SliverGrid.builder(
            gridDelegate: gridDelegate,
            itemCount: pinnedItems.length,
            itemBuilder: (context, index) =>
                _buildHubCardById(pinnedItems[index].onTapName),
          ),
        ),
      ],
      if (topFrequent.isNotEmpty) ...[
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPad),
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _sectionHeader(
                'Frequently used'.tr(context),
                'Quick access to recently opened modules.'.tr(context),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 18),
          sliver: SliverGrid.builder(
            gridDelegate: gridDelegate,
            itemCount: topFrequent.length,
            itemBuilder: (context, index) =>
                _buildHubCardById(topFrequent[index].onTapName),
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildSearchResultsSlivers(
    List<AppScreenItem> items,
    double horizontalPad,
  ) {
    if (items.isEmpty) {
      return <Widget>[
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPad),
          sliver: SliverToBoxAdapter(
            child: Center(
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
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'No matching modules found.'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF1C1C1E),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try adjusting your search or browse categories below.'
                              .tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    CyraFocusableTap(
                      onTap: () {
                        _searchDebounceTimer?.cancel();
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _rebuildFilteredCards();
                        });
                        AccessibilityAnnouncer.announce(
                          context,
                          'Search cleared: {count} shown'.trWith({
                            'count': '{n} module|{n} modules|{n} modules'
                                .trPlural(_allCards.length, context),
                          }, context),
                        );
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
                        child: Text(
                          'Clear search'.tr(context),
                          style: const TextStyle(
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
            ),
          ),
        ),
      ];
    }

    return <Widget>[
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _sectionHeader(
              'Search results'.tr(context),
              'Found {count} matching modules.'.trWith({
                'count': '${items.length}',
              }, context),
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 320,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent:
                64.0 *
                (1.0 +
                    (MediaQuery.textScalerOf(
                              context,
                            ).scale(1.0).clamp(1.0, 2.0) -
                            1.0) *
                        0.6),
          ),
          itemCount: items.length,
          itemBuilder: (context, index) =>
              _buildHubCardById(items[index].onTapName),
        ),
      ),
    ];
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
              cyraPageRoute(
                routeName: '/${card.onTapName}',
                title: card.title,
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
        border: Border.all(color: AppTheme.inputBorderColor, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Advanced system signals'.tr(context),
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _showAdvancedStarterDeck
                ? 'Detailed lab telemetry is expanded below.'.tr(context)
                : 'Open detailed system signals for deeper diagnostics and analysis.'
                      .tr(context),
            style: const TextStyle(
              color: Color(0xFF6E6E73),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          CyraDisclosureToggle.focusable(
            isExpanded: _showAdvancedStarterDeck,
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
                border: Border.all(
                  color: AppTheme.inputBorderColor,
                  width: 0.8,
                ),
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
                        ? 'Hide advanced signals'.tr(context)
                        : 'Show advanced signals'.tr(context),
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
          semanticLabel: 'Back'.tr(context),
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
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Semantics(
                  header: true,
                  headingLevel: 1,
                  child: const Text(
                    'Command Deck',
                    style: TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '{count} diagnostic modules'.trWith({
                    'count': '${_allCards.length}',
                  }, context),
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
          semanticLabel: 'Customize widgets'.tr(context),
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
            child: Semantics(
              liveRegion: true,
              child: Text(
                _loadError ?? 'Using cached diagnostic data.'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.1,
                ),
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
                border: Border.all(
                  color: AppTheme.inputBorderColor,
                  width: 0.8,
                ),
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
          cyraPageRoute(
            routeName: '/performance_lab_screen',
            title: 'Performance Lab',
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
      cyraPageRoute(
        routeName: '/profile_screen',
        title: 'Profile',
        builder: (context) => const ProfileScreen(),
      ),
    );
  }

  void _openSleep() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/sleep_command_center_screen',
        title: 'Sleep Command Center',
        builder: (context) => const SleepCommandCenterScreen(),
      ),
    );
  }

  void _openCycle() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/cycle_command_center_screen',
        title: 'Cycle Command Center',
        builder: (context) => const CycleCommandCenterScreen(),
      ),
    );
  }

  void _openNutrition() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/nutrition_command_center_screen',
        title: 'Nutrition Command Center',
        builder: (context) => NutritionCommandCenterScreen(
          onOpenLog: () {
            Navigator.of(context).push(
              cyraPageRoute(
                routeName: '/nutrition_screen',
                title: 'Nutrition',
                builder: (_) => const NutritionScreen(),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openCookbook() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/recipe_hub_screen',
        title: 'Recipe Hub',
        builder: (context) => RecipeHubScreen(selectedDate: DateTime.now()),
      ),
    );
  }

  void _openNutritionCategorySelector() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_food_screen',
        title: 'Add Food',
        builder: (context) => AddFoodScreen(
          selectedDate: DateTime.now(),
          category: NutritionCategory.meal,
          initialTabIndex: 1,
        ),
      ),
    );
  }

  void _openBarcodeScanner() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/barcode_scanner_screen',
        title: 'Barcode Scanner',
        builder: (context) =>
            const BarcodeScannerScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openCustomFoodBuilder() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/custom_food_screen',
        title: 'Custom Food',
        builder: (context) =>
            const CustomFoodScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openRecipeBuilder() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/recipe_builder_screen',
        title: 'Recipe Builder',
        builder: (context) =>
            const RecipeBuilderScreen(category: NutritionCategory.meal),
      ),
    );
  }

  void _openIntakeRecommendation() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/recommendation_screen',
        title: 'Recommendation',
        builder: (context) => const RecommendationScreen(),
      ),
    );
  }

  void _openNutritionTips() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/nutrition_tips_screen',
        title: 'Nutrition Tips',
        builder: (context) => const NutritionTipsScreen(),
      ),
    );
  }

  void _openTrainingPlan() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/training_plan_screen',
        title: 'Training Plan',
        builder: (context) => const TrainingPlanScreen(),
      ),
    );
  }

  void _openZoneCalibration() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/zone_calibration_screen',
        title: 'Zone Calibration',
        builder: (context) => const ZoneCalibrationScreen(),
      ),
    );
  }

  void _openActivityRecorder() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (context) => const ActivityRecordingScreen(),
      ),
    );
  }

  void _openManualSessionEntry() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/add_edit_training_session_screen',
        title: 'Add Edit Training Session',
        builder: (context) => const AddEditTrainingSessionScreen(),
      ),
    );
  }

  void _openTrainingCalendar() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/training_calendar_screen',
        title: 'Training Calendar',
        builder: (context) => const TrainingCalendarScreen(),
      ),
    );
  }

  void _openGlucose() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/glucose_command_center_screen',
        title: 'Glucose Command Center',
        builder: (context) => const GlucoseCommandCenterScreen(),
      ),
    );
  }

  void _openHabits() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/habits_command_screen',
        title: 'Habits Command',
        builder: (context) => const HabitsCommandScreen(),
      ),
    );
  }

  void _openChallenges() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/challenge_control_center_screen',
        title: 'Challenge Control Center',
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
      cyraPageRoute(
        routeName: '/athlete_academy_screen',
        title: 'Athlete Academy',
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
      cyraPageRoute<void>(
        routeName: '/athlete_spotlight_screen',
        title: 'Athlete Spotlight',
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
      cyraPageRoute<void>(
        routeName: '/meet_radar_screen',
        title: 'Meet Radar',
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
      cyraPageRoute<void>(
        routeName: '/event_hub_screen',
        title: 'Event Hub',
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
      cyraPageRoute<void>(
        routeName: '/fantasy_athletics_screen',
        title: 'Fantasy Athletics',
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
    final prefs = await _getPrefs();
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
    final prefs = await _getPrefs();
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
    final prefs = await _getPrefs();
    if (!mounted) return;
    final followed = Set<String>.from(
      prefs.getStringList(_followedAthletesKey) ?? <String>[],
    );
    final fantasy = Set<String>.from(
      prefs.getStringList(_fantasyPicksKey) ?? <String>[],
    );
    await Navigator.push(
      context,
      cyraPageRoute<void>(
        routeName: '/athletics_leaderboard_screen',
        title: 'Athletics Leaderboard',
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
    final prefs = await _getPrefs();
    if (!mounted) return;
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
      cyraPageRoute<void>(
        routeName: '/athletics_watchlist_screen',
        title: 'Athletics Watchlist',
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
      cyraPageRoute(
        routeName: '/protocol_command_center_screen',
        title: 'Protocol Command Center',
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
      cyraPageRoute(
        routeName: '/plan_acknowledgment_command_screen',
        title: 'Plan Acknowledgment Command',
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
      cyraPageRoute(
        routeName: '/forecast_command_center_screen',
        title: 'Forecast Command Center',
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
      cyraPageRoute(
        routeName: '/scenario_command_center_screen',
        title: 'Scenario Command Center',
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
      cyraPageRoute(
        routeName: '/adaptive_setup_command_screen',
        title: 'Adaptive Setup Command',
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
      cyraPageRoute(
        routeName: '/day_planner_command_screen',
        title: 'Day Planner Command',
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
      cyraPageRoute(
        routeName: '/weekly_autopilot_command_screen',
        title: 'Weekly Autopilot Command',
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
      cyraPageRoute(
        routeName: '/adaptive_alert_command_screen',
        title: 'Adaptive Alert Command',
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
      cyraPageRoute(
        routeName: '/adaptive_alert_routing_command_screen',
        title: 'Adaptive Alert Routing Command',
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
      cyraPageRoute(
        routeName: '/weekly_operating_system_screen',
        title: 'Weekly Operating System',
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
      cyraPageRoute(
        routeName: '/client_plan_export_screen',
        title: 'Client Plan Export',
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
      cyraPageRoute(
        routeName: '/coach_weekly_orchestration_screen',
        title: 'Coach Weekly Orchestration',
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
      cyraPageRoute(
        routeName: '/social_hub_screen',
        title: 'Social Hub',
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
    _openSocialHub();
  }

  void _openReviewInbox() {
    final profile = _profile;
    if (profile == null) {
      return;
    }
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/review_inbox_command_screen',
        title: 'Review Inbox Command',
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
      cyraPageRoute(
        routeName: '/resource_vault_command_screen',
        title: 'Resource Vault Command',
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
      cyraPageRoute(
        routeName: '/health_records_vault_screen',
        title: 'Health Records Vault',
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
    final insight = await compute(_computeFunctionalAgeIsolate, (
      profile: profile,
      snapshot: snapshot,
      sessions: _sessions,
      referenceDate: DateTime.now(),
    ));
    if (!mounted) return;
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/wellness_detail_screen',
        title: 'Wellness Detail',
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
      cyraPageRoute(
        routeName: '/device_signal_command_screen',
        title: 'Device Signal Command',
        builder: (context) => DeviceSignalCommandScreen(onUpdated: _load),
      ),
    );
  }

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title,
            style: const TextStyle(
              color: Color(0xFF1C1C1E),
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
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
      cyraPageRoute(
        routeName: '/widget_studio_screen',
        title: 'Widget Studio',
        builder: (context) => WidgetStudioScreen(profile: profile),
      ),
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

    final prefs = await _getPrefs();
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
      cyraPageRoute(
        routeName: '/shareable_athlete_cards_screen',
        title: 'Shareable Athlete Cards',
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
      cyraPageRoute(
        routeName: '/feed_screen',
        title: 'Feed',
        builder: (context) => const FeedScreen(currentUserId: 'me'),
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
    final units = UnitPreferencesService.instance;
    final distanceLabel = units.formatDistance(
      session.distance,
      decimals: session.distance >= 10 ? 0 : 1,
    );
    final metadataLine =
        '${DateFormat.yMMMd().format(session.dateTime)} · '
        '${session.activityType.displayName} · '
        '$distanceLabel · '
        '${session.duration.inMinutes} min';

    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/post_session_story_screen',
        title: 'Post Session Story',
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
              cyraPageRoute(
                routeName: '/training_session_detail_screen',
                title: 'Training Session Detail',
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
    final mealsFuture = nutritionService.getMealsForProteinStreak(
      proteinTarget: 150,
    );
    final checkInsFuture = _habitService.getRecoveryCheckIns();
    await Future.wait([mealsFuture, checkInsFuture]);
    final meals = await mealsFuture;
    final checkIns = await checkInsFuture;
    final snapshot = _streakMeaningService.build(
      sessions: _sessions,
      meals: meals,
      proteinTarget: 150,
      recoveryCheckIns: checkIns,
    );
    if (!mounted) return;
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/streak_meaning_screen',
        title: 'Streak Meaning',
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

  void _openMapConquest() {
    Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/map_screen',
        title: 'Map',
        builder: (context) => const MapScreen(),
      ),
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
      cyraPageRoute(
        routeName: '/career_hub_screen',
        title: 'Career Hub',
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
      cyraPageRoute(
        routeName: '/training_screen',
        title: 'Training',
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
      cyraPageRoute(
        routeName: '/calendar_screen',
        title: 'Calendar',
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
      cyraPageRoute(
        routeName: '/daily_challenges_screen',
        title: 'Daily Challenges',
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
      cyraPageRoute(
        routeName: '/unity_world_screen',
        title: 'Unity World',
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
      cyraPageRoute<void>(
        routeName: '/meet_lobby_screen',
        title: 'Meet Lobby',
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
      cyraPageRoute(
        routeName: '/stats_screen',
        title: 'Stats',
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
      cyraPageRoute(
        routeName: '/sponsor_screen',
        title: 'Sponsor',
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
      cyraPageRoute(
        routeName: '/achievements_screen',
        title: 'Achievements',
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
      cyraPageRoute(
        routeName: '/talent_tree_screen',
        title: 'Talent Tree',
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
      cyraPageRoute(
        routeName: '/physio_rehab_screen',
        title: 'Physio Rehab',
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
      cyraPageRoute(
        routeName: '/rhythm_runner_screen',
        title: 'Rhythm Runner',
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
      cyraPageRoute(
        routeName: '/race_companion_screen',
        title: 'Race Companion',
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
      cyraPageRoute(
        routeName: '/season_journey_screen',
        title: 'Season Journey',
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

    final prefs = await _getPrefs();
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
      cyraPageRoute(
        routeName: '/equipment_shop_screen',
        title: 'Equipment Shop',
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
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double iconSize;
  final String? semanticLabel;

  @override
  State<_AppleGlassButton> createState() => _AppleGlassButtonState();
}

class _AppleGlassButtonState extends State<_AppleGlassButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      semanticLabel: widget.semanticLabel,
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
            border: Border.all(color: AppTheme.inputBorderColor, width: 0.8),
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
    return AnimatedScale(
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
        child: Row(
          children: [
            Expanded(
              child: CyraFocusableTap(
                behavior: HitTestBehavior.opaque,
                semanticLabel: cyraJoinSemanticParts([
                  widget.title,
                  widget.subtitle,
                ]),
                excludeSemantics: true,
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
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: widget.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          widget.icon,
                          color: AppTheme.resolveLightForeground(
                            widget.accent,
                            AppTheme.shellSurface,
                            tintAlpha: 0.12,
                            minRatio: 3.0,
                          ),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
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
                    ],
                  ),
                ),
              ),
            ),
            if (widget.onLongPress != null)
              Semantics(
                toggled: widget.isPinned,
                child: IconButton(
                  tooltip:
                      '${widget.isPinned ? 'Unpin'.tr(context) : 'Pin'.tr(context)} ${widget.title}',
                  onPressed: () {
                    HapticService.medium();
                    widget.onLongPress!();
                  },
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    widget.isPinned
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    color: widget.isPinned
                        ? AppTheme.resolveLightForeground(
                            widget.accent,
                            AppTheme.shellSurface,
                            minRatio: 3.0,
                          )
                        : AppTheme.lightDisclosureChevronColor,
                    size: 16,
                  ),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppTheme.lightDisclosureChevronColor,
                  size: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
