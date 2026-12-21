import 'package:flutter/material.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/community_command_models.dart';
import '../../models/habit_models.dart';
import '../../models/nutrition_command_models.dart';
import '../../models/user_profile.dart';
import '../../services/challenges/challenge_hub_service.dart';
import '../../services/habits/habit_service.dart';
import '../../services/nutrition/nutrition_command_service.dart';

class CommunityCommandService {
  CommunityCommandService({
    HabitService? habitService,
    NutritionCommandService? nutritionService,
    ChallengeHubService? challengeService,
  }) : _habitService = habitService ?? HabitService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _challengeService = challengeService ?? ChallengeHubService();

  final HabitService _habitService;
  final NutritionCommandService _nutritionService;
  final ChallengeHubService _challengeService;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static CommunityCommandSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<CommunityCommandSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cacheTimestamp = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  static String _profileKey(UserProfile profile) =>
      '${profile.name}:${profile.unlockedChallenges.length}:${profile.pinnedChallenges.length}';

  Future<CommunityCommandSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final key = _profileKey(profile);
    if (!forceRefresh) {
      if (_cachedSnapshot != null &&
          _cacheTimestamp != null &&
          _cachedProfileKey == key &&
          DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
        return Future.value(_cachedSnapshot!);
      }
      if (_inFlightBuild != null && _inFlightProfileKey == key) {
        return _inFlightBuild!;
      }
    }

    final epoch = _cacheEpoch;
    final future =
        _computeSnapshot(
          profile: profile,
          profileKey: key,
          epoch: epoch,
        ).whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == key) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = key;
    return future;
  }

  Future<CommunityCommandSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _habitService.getDashboardSnapshot(),
      _nutritionService.build(),
      _challengeService.build(profile: profile),
    ]);
    final habits = results[0] as HabitsDashboardSnapshot;
    final nutrition = results[1] as NutritionCommandSnapshot;
    final challenges = results[2] as ChallengeHubSnapshot;

    final habitSignal = (habits.completionRate * 100).round();
    final challengeSignal = challenges.momentumScore;
    final fuelSignal = nutrition.fuelScore;
    final supportScore =
        ((habitSignal * 0.36) + (challengeSignal * 0.34) + (fuelSignal * 0.30))
            .round()
            .clamp(0, 100);

    final metrics = <CommunityCommandMetric>[
      CommunityCommandMetric(
        label: 'Accountability readiness',
        value: '$supportScore',
        unit: '/100',
        status: supportScore >= 80
            ? 'Strong'
            : supportScore >= 62
            ? 'Usable'
            : 'Thin',
        summary:
            'Measures whether the social layer has enough behavioural momentum to help rather than distract.',
        progress: supportScore / 100,
        accent: const Color(0xFF22C55E),
      ),
      CommunityCommandMetric(
        label: 'Habit signal',
        value: '$habitSignal',
        unit: '/100',
        status: habitSignal >= 75
            ? 'Visible'
            : habitSignal >= 55
            ? 'Building'
            : 'Low',
        summary:
            'A social layer is only useful if it is grounded in actions people actually complete.',
        progress: habitSignal / 100,
        accent: const Color(0xFF38BDF8),
      ),
      CommunityCommandMetric(
        label: 'Challenge momentum',
        value: '${challenges.momentumScore}',
        unit: '/100',
        status: challenges.momentumLabel,
        summary:
            'Turns unlock progress into a group energy signal rather than a private badge graveyard.',
        progress: challenges.momentumScore / 100,
        accent: const Color(0xFFEAB308),
      ),
      CommunityCommandMetric(
        label: 'Fuel support',
        value: '${nutrition.fuelScore}',
        unit: '/100',
        status: nutrition.fuelLabel,
        summary:
            'Keeps community accountability tied to real recovery support, not empty hype.',
        progress: nutrition.fuelScore / 100,
        accent: const Color(0xFFF97316),
      ),
    ];

    final inbox = _buildInbox(
      habits: habits,
      nutrition: nutrition,
      challenges: challenges,
    );
    final feed = _buildFeed(
      habits: habits,
      nutrition: nutrition,
      challenges: challenges,
    );
    final squads = _buildSquads(
      habits: habits,
      nutrition: nutrition,
      challenges: challenges,
    );

    final snapshot = CommunityCommandSnapshot(
      commandScore: supportScore,
      commandLabel: supportScore >= 80
          ? 'Community Engine Live'
          : supportScore >= 62
          ? 'Community Engine Forming'
          : 'Needs Better Accountability',
      commandSummary: supportScore >= 80
          ? 'The social layer is now grounded in real signal. That means accountability can sharpen behaviour instead of becoming noise.'
          : supportScore >= 62
          ? 'The raw materials are here, but the community layer still works best when it pushes one clear next action at a time.'
          : 'Without enough behavioural signal, social features become decoration. This hub keeps the layer useful by anchoring it to real progress.',
      metrics: metrics,
      inbox: inbox,
      feed: feed,
      squads: squads,
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  List<CommunityInboxItem> _buildInbox({
    required HabitsDashboardSnapshot habits,
    required NutritionCommandSnapshot nutrition,
    required ChallengeHubSnapshot challenges,
  }) {
    return <CommunityInboxItem>[
      CommunityInboxItem(
        title: habits.completionRate >= 0.75
            ? 'Share a consistency pulse'
            : 'Ask for a consistency push',
        body: habits.completionRate >= 0.75
            ? 'Today has enough behavioural signal to broadcast a clean progress update and reinforce the streak identity.'
            : 'Today is a better day for accountability than for celebration. Push one visible promise into the group instead of disappearing.',
        priorityLabel: habits.completionRate >= 0.75 ? 'Broadcast' : 'High',
        accent: habits.completionRate >= 0.75
            ? const Color(0xFF22C55E)
            : const Color(0xFFEF4444),
      ),
      CommunityInboxItem(
        title: nutrition.fuelScore >= 70
            ? 'Post recovery win'
            : 'Protect fuel before posting effort',
        body: nutrition.fuelScore >= 70
            ? 'The nutrition layer is supportive enough that a post-workout or meal win becomes a signal worth reinforcing socially.'
            : 'The app should nudge recovery support before performance bragging, so the community feed protects outcomes instead of rewarding burnout.',
        priorityLabel: nutrition.fuelScore >= 70 ? 'Medium' : 'Priority',
        accent: nutrition.fuelScore >= 70
            ? const Color(0xFFF59E0B)
            : const Color(0xFFF97316),
      ),
      CommunityInboxItem(
        title: 'Focus the next unlock',
        body:
            'Challenge momentum is strongest when the group rallies around one visible mission, not ten random badges at once.',
        priorityLabel: challenges.momentumLabel,
        accent: const Color(0xFFEAB308),
      ),
    ];
  }

  List<CommunityFeedEntry> _buildFeed({
    required HabitsDashboardSnapshot habits,
    required NutritionCommandSnapshot nutrition,
    required ChallengeHubSnapshot challenges,
  }) {
    final feed = <CommunityFeedEntry>[
      CommunityFeedEntry(
        title: 'Consistency pulse',
        body:
            '${(habits.completionRate * 100).round()}% of today\'s core habits are already in. A feed entry like this keeps the social layer grounded in repeatable behaviour.',
        tag: 'Habits',
        accent: const Color(0xFF38BDF8),
      ),
      CommunityFeedEntry(
        title: 'Fuel status update',
        body:
            'Fuel support is ${nutrition.fuelScore}/100. That lets the feed celebrate preparation, not just effort after the fact.',
        tag: 'Recovery',
        accent: const Color(0xFFF59E0B),
      ),
      CommunityFeedEntry(
        title: 'Mission focus',
        body:
            'Current challenge momentum is ${challenges.momentumScore}/100. The next feed layer should keep the team aimed at the unlock with the highest behavioural payoff.',
        tag: 'Challenges',
        accent: const Color(0xFFEAB308),
      ),
    ];
    return feed;
  }

  List<CommunitySquadCard> _buildSquads({
    required HabitsDashboardSnapshot habits,
    required NutritionCommandSnapshot nutrition,
    required ChallengeHubSnapshot challenges,
  }) {
    return <CommunitySquadCard>[
      CommunitySquadCard(
        title: 'Consistency Squad',
        summary:
            'Best used when people need visible daily follow-through, not abstract motivation.',
        energyLabel: habits.activeStreaks >= 3 ? 'Hot' : 'Needs ignition',
        accent: const Color(0xFF38BDF8),
      ),
      CommunitySquadCard(
        title: 'Recovery Squad',
        summary:
            'Built around sleep, fuel, and down-regulation so the social layer can protect health instead of rewarding self-sabotage.',
        energyLabel: nutrition.fuelScore >= 70 ? 'Stable' : 'Support needed',
        accent: const Color(0xFFF59E0B),
      ),
      CommunitySquadCard(
        title: 'Unlock Squad',
        summary:
            'A focused micro-group around one challenge lane produces much better engagement than a broad generic feed.',
        energyLabel: challenges.momentumLabel,
        accent: const Color(0xFFEAB308),
      ),
    ];
  }
}
