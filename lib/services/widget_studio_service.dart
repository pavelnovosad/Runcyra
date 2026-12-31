import 'package:flutter/material.dart';

import '../models/command_deck_models.dart';
import '../models/user_profile.dart';
import '../models/widget_studio_models.dart';
import '../services/command_deck_service.dart';
import 'challenges/challenge_hub_service.dart';
import 'game_leaderboard_service.dart';
import 'game_mode_service.dart';
import 'json_local_store.dart';
import 'setup/athlete_identity_service.dart';
import 'share/creator_surface_service.dart';
import 'share/shareable_athlete_card_service.dart';
import 'social/social_engagement_service.dart';
import 'aws/aws_backup_service.dart';
import 'training/training_service.dart';
import 'streak_service.dart';

class WidgetStudioService {
  WidgetStudioService({
    CommandDeckService? commandDeckService,
    AthleteIdentityService? identityService,
    TrainingService? trainingService,
    ChallengeHubService? challengeService,
    GameModeService? gameModeService,
    GameLeaderboardService? leaderboardService,
    SocialEngagementService? socialService,
    StreakService? streakService,
    ShareableAthleteCardService? shareableCardService,
    CreatorSurfaceService? creatorSurfaceService,
  }) : _commandDeckService = commandDeckService ?? CommandDeckService(),
       _identityService = identityService ?? AthleteIdentityService(),
       _trainingService = trainingService ?? TrainingService(),
       _challengeService = challengeService ?? ChallengeHubService(),
       _gameModeService = gameModeService ?? GameModeService(),
       _leaderboardService = leaderboardService ?? GameLeaderboardService(),
       _socialService = socialService ?? const SocialEngagementService(),
       _streakService = streakService ?? StreakService(),
       _shareableCardService =
           shareableCardService ?? const ShareableAthleteCardService(),
       _creatorSurfaceService =
           creatorSurfaceService ?? const CreatorSurfaceService();

  static const String _presetKey = 'widget_studio_presets_v1';
  static final JsonLocalStore<List<WidgetSurfacePreset>?> _presetsStore =
      JsonLocalStore<List<WidgetSurfacePreset>?>(
        key: _presetKey,
        fromJson: (decoded) => decoded is List
            ? decoded
                  .map(
                    (item) => WidgetSurfacePreset.fromJson(
                      item as Map<String, dynamic>,
                    ),
                  )
                  .toList(growable: false)
            : null,
        toJson: (presets) =>
            presets?.map((item) => item.toJson()).toList(growable: false),
        empty: () => null,
        cacheInMemory: false,
      );

  final CommandDeckService _commandDeckService;
  final AthleteIdentityService _identityService;
  final TrainingService _trainingService;
  final ChallengeHubService _challengeService;
  final GameModeService _gameModeService;
  final GameLeaderboardService _leaderboardService;
  final SocialEngagementService _socialService;
  final StreakService _streakService;
  final ShareableAthleteCardService _shareableCardService;
  final CreatorSurfaceService _creatorSurfaceService;

  Future<WidgetStudioSnapshot> build({required UserProfile profile}) async {
    final deckFuture = _commandDeckService.build(profile: profile);
    final identityFuture = _identityService.load(fallbackName: profile.name);
    final sessionsFuture = _trainingService.getAllTrainingSessions();
    final challengesFuture = _challengeService.build(profile: profile);
    final athleteFuture = _gameModeService.getAthlete(
      profileName: profile.name,
    );
    final streakFuture = _streakService.getCurrentStreak();
    final deck = await deckFuture;
    final presets = await _loadPresets(deck);
    final identity = await identityFuture;
    final sessions = await sessionsFuture;
    final challenges = await challengesFuture;
    final athlete = await athleteFuture;
    final streakDays = await streakFuture;
    final leaderboard = await _leaderboardService.getSnapshot(
      profile: profile,
      athlete: athlete,
    );
    final social = _socialService.build(
      identity: identity,
      profile: profile,
      athlete: athlete,
      leaderboard: leaderboard,
      sessions: sessions,
      challenges: challenges,
      streakDays: streakDays,
    );
    final creatorCards = _shareableCardService.build(
      identity: identity,
      sessions: sessions,
      challenges: challenges,
      social: social,
      streakDays: streakDays,
      equipment: profile.equipment,
    );
    final creatorExports = _creatorSurfaceService.build(cards: creatorCards);
    final coverage = (presets.length.clamp(0, 4) / 4 * 100).round();
    final familyCoverage =
        (presets.map((preset) => preset.family).toSet().length /
                SurfaceFamily.values.length *
                100)
            .round();
    final prioritySharpness = deck.priorityCards.isEmpty
        ? 54
        : ((deck.priorityCards
                          .take(4)
                          .map((card) => card.progress)
                          .reduce((a, b) => a + b) /
                      deck.priorityCards.take(4).length) *
                  100)
              .round();
    final studioScore =
        ((coverage * 0.28) +
                (familyCoverage * 0.22) +
                (prioritySharpness * 0.28) +
                (deck.deckScore * 0.22))
            .round()
            .clamp(0, 100);

    final metrics = <WidgetStudioMetric>[
      WidgetStudioMetric(
        label: 'Surface readiness',
        value: '$studioScore',
        unit: '/100',
        status: studioScore >= 82
            ? 'Live'
            : studioScore >= 64
            ? 'Ready'
            : 'Thin',
        summary:
            'A better widget layer is not decorative. It puts the most actionable signals on the fastest surfaces.',
        progress: studioScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
      WidgetStudioMetric(
        label: 'Family coverage',
        value: '$familyCoverage',
        unit: '/100',
        status: familyCoverage >= 75 ? 'Broad' : 'Partial',
        summary:
            'Shows whether lock, home, and watch surfaces are all represented instead of overfitting one screen size.',
        progress: familyCoverage / 100,
        accent: const Color(0xFF22C55E),
      ),
      WidgetStudioMetric(
        label: 'Priority sharpness',
        value: '$prioritySharpness',
        unit: '/100',
        status: prioritySharpness >= 75 ? 'Tight' : 'Soft',
        summary:
            'Strong surfaces choose the right signal to show now instead of trying to mirror the whole app in miniature.',
        progress: prioritySharpness / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];

    return WidgetStudioSnapshot(
      studioScore: studioScore,
      studioLabel: studioScore >= 82
          ? 'Surface System Strong'
          : studioScore >= 64
          ? 'Surface System Ready'
          : 'Needs Better Surface Logic',
      studioSummary:
          'This layer is stronger than standard widgets because it treats surfaces as a decision hierarchy, not as a place to duplicate random dashboard numbers.',
      metrics: metrics,
      presets: presets,
      creatorExports: creatorExports,
    );
  }

  Future<void> savePreset(
    WidgetSurfacePreset preset,
    UserProfile profile,
  ) async {
    final current = await _loadPresets(
      await _commandDeckService.build(profile: profile),
    );
    final next = current.where((item) => item.id != preset.id).toList()
      ..insert(0, preset);
    await _presetsStore.save(next);
    AwsBackupService.instance.scheduleSync();
  }

  Future<List<WidgetSurfacePreset>> _loadPresets(
    CommandDeckSnapshot deck,
  ) async {
    return (await _presetsStore.load()) ?? _defaultPresets(deck);
  }

  List<WidgetSurfacePreset> _defaultPresets(CommandDeckSnapshot deck) {
    final top = deck.priorityCards;
    final first = top.isNotEmpty ? top.first : null;
    final second = top.length > 1 ? top[1] : null;
    final third = top.length > 2 ? top[2] : null;
    return <WidgetSurfacePreset>[
      WidgetSurfacePreset(
        id: 'surface_lock_mini',
        title: 'Morning edge tile',
        family: SurfaceFamily.lockMini,
        primaryMetric: first?.title ?? 'Recovery edge',
        secondaryMetric: first?.progressLabel ?? 'Open deck',
        summary:
            'The lock screen should answer one question instantly: are you clear to push, or should today be protected?',
        priorityLabel: 'Wake first',
        accent: first?.accent ?? const Color(0xFF38BDF8),
      ),
      WidgetSurfacePreset(
        id: 'surface_home_stack',
        title: 'Three-signal stack',
        family: SurfaceFamily.homeStack,
        primaryMetric: second?.title ?? 'Fuel readiness',
        secondaryMetric: third?.title ?? 'Sleep protection',
        summary:
            'The home stack is best when it combines one state signal, one behaviour signal, and one protection signal.',
        priorityLabel: 'Daily cockpit',
        accent: second?.accent ?? const Color(0xFF22C55E),
      ),
      WidgetSurfacePreset(
        id: 'surface_watch_complication',
        title: 'Watch pressure ring',
        family: SurfaceFamily.watchComplication,
        primaryMetric: first?.progressLabel ?? '72/100',
        secondaryMetric: 'Tap for command',
        summary:
            'Complications should show pressure and readiness, not tiny unreadable dashboards.',
        priorityLabel: 'Glance first',
        accent: const Color(0xFF8B5CF6),
      ),
      WidgetSurfacePreset(
        id: 'surface_ig_story',
        title: 'Post-race story card',
        family: SurfaceFamily.instagramStory,
        primaryMetric: first?.progressLabel ?? 'Readiness 82/100',
        secondaryMetric: 'Why it mattered today',
        summary:
            'Story exports should explain the result and the next move, not just screenshot a metric.',
        priorityLabel: 'Creator mode',
        accent: first?.accent ?? const Color(0xFFF97316),
      ),
      WidgetSurfacePreset(
        id: 'surface_ig_portrait',
        title: 'Athlete portrait proof',
        family: SurfaceFamily.instagramPortrait,
        primaryMetric: second?.title ?? 'Long run proof',
        secondaryMetric: 'Season journey angle',
        summary:
            'Portrait cards are best for PBs, streaks, and season-proof moments that need a stronger identity frame.',
        priorityLabel: 'Shareable win',
        accent: second?.accent ?? const Color(0xFF38BDF8),
      ),
      WidgetSurfacePreset(
        id: 'surface_tiktok_vertical',
        title: 'Vertical performance explainer',
        family: SurfaceFamily.tiktokVertical,
        primaryMetric: third?.title ?? 'Coach action',
        secondaryMetric: 'What to do tomorrow',
        summary:
            'TikTok exports should frame cause, meaning, and next action so the card feels alive instead of static.',
        priorityLabel: 'Narrative proof',
        accent: third?.accent ?? const Color(0xFF22C55E),
      ),
      WidgetSurfacePreset(
        id: 'surface_community_proof',
        title: 'Community proof card',
        family: SurfaceFamily.communityProof,
        primaryMetric: 'Club battle',
        secondaryMetric: 'Shared mission progress',
        summary:
            'Community proof exports make rival tension, team progress, and weekly battles visible outside the app.',
        priorityLabel: 'Club pressure',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }
}
