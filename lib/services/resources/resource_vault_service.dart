import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/community_command_models.dart';
import '../../models/habit_models.dart';
import '../../models/resource_vault_models.dart';
import '../../models/user_profile.dart';
import '../../models/wellness_snapshot.dart';
import '../community/community_command_service.dart';
import '../habits/habit_service.dart';
import '../review/review_inbox_service.dart';
import '../aws/aws_backup_service.dart';
import '../wellness/wellness_service.dart';

class ResourceVaultService {
  ResourceVaultService({
    WellnessService? wellnessService,
    HabitService? habitService,
    CommunityCommandService? communityService,
    ReviewInboxService? reviewService,
  }) : _wellnessService = wellnessService ?? WellnessService.instance,
       _habitService = habitService ?? HabitService(),
       _communityService = communityService ?? CommunityCommandService(),
       _reviewService = reviewService ?? ReviewInboxService();

  static const String _progressKey = 'resource_vault_progress_v1';
  static const Duration _cacheTtl = Duration(minutes: 5);
  static ResourceVaultSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static String? _cachedProfileKey;
  static Future<ResourceVaultSnapshot>? _inFlightBuild;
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

  final WellnessService _wellnessService;
  final HabitService _habitService;
  final CommunityCommandService _communityService;
  final ReviewInboxService _reviewService;

  Future<ResourceVaultSnapshot> build({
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

  Future<ResourceVaultSnapshot> _computeSnapshot({
    required UserProfile profile,
    required String profileKey,
    required int epoch,
  }) async {
    final results = await Future.wait([
      _wellnessService.getSnapshot(),
      _habitService.getDashboardSnapshot(),
      _communityService.build(profile: profile),
      _loadProgress(),
    ]);
    final wellness = results[0] as WellnessSnapshot;
    final habits = results[1] as HabitsDashboardSnapshot;
    final community = results[2] as CommunityCommandSnapshot;
    final progress = results[3] as List<ResourceProgressEntry>;
    final review = await _reviewService.build(communitySnapshot: community);
    final collections = _defaultCollections;

    final completedIds = progress.map((item) => item.itemId).toSet();
    final allItems = collections
        .expand((collection) => collection.items)
        .toList(growable: false);

    final readinessGap = (100 - wellness.readinessScore).clamp(0, 100);
    final habitGap = ((1 - habits.completionRate) * 100).round().clamp(0, 100);
    final intakeGap = review.pendingSubmissions.isEmpty
        ? 24
        : review.pendingSubmissions.first.priorityScore;
    final communityGap = (100 - community.commandScore).clamp(0, 100);

    final recommendationMap = <String, String>{
      'recovery_reset_audio':
          'Recovery is carrying friction right now, so the fastest win is a low-cost reset resource.',
      'bedtime_lock_protocol':
          'Sleep protection is usually the highest-leverage content when readiness is not clean.',
      'consistency_reboot_checklist':
          'Habit completion is under pressure, so a short reset checklist beats more motivation content.',
      'review_response_protocol':
          'The review inbox is active, which means a response protocol is more useful than generic inspiration.',
      'squad_accountability_guide':
          'Community momentum is not yet strong enough, so the app should nudge structure for accountability.',
    };

    final scoredRecommendations =
        allItems
            .where((item) => !completedIds.contains(item.id))
            .map((item) {
              var score = 40;
              if (item.id == 'recovery_reset_audio') {
                score += readinessGap;
              }
              if (item.id == 'bedtime_lock_protocol') {
                score += (wellness.sleepNeed.debtAdjustmentMinutes).clamp(
                  0,
                  70,
                );
              }
              if (item.id == 'consistency_reboot_checklist') {
                score += habitGap;
              }
              if (item.id == 'review_response_protocol') {
                score += intakeGap;
              }
              if (item.id == 'squad_accountability_guide') {
                score += communityGap;
              }
              return (item: item, score: score);
            })
            .toList(growable: false)
          ..sort((a, b) => b.score.compareTo(a.score));

    final recommendations = scoredRecommendations
        .take(4)
        .map((entry) {
          return ResourceRecommendationCard(
            item: entry.item,
            reason:
                recommendationMap[entry.item.id] ??
                'This resource matches the current operating pressure in the app.',
            priorityLabel: entry.score >= 105
                ? 'Open now'
                : entry.score >= 85
                ? 'High value'
                : 'Useful next',
          );
        })
        .toList(growable: false);

    final contentCoverage = (collections.length.clamp(0, 4) / 4 * 100).round();
    final completionCoverage = allItems.isEmpty
        ? 0
        : ((completedIds.length / allItems.length) * 100).round();
    final nowQueueStrength = recommendations.isEmpty ? 40 : 84;
    final vaultScore =
        ((contentCoverage * 0.28) +
                (completionCoverage * 0.18) +
                (nowQueueStrength * 0.28) +
                (community.commandScore * 0.26))
            .round()
            .clamp(0, 100);

    final metrics = <ResourceVaultMetric>[
      ResourceVaultMetric(
        label: 'Open-now precision',
        value: '${recommendations.length}',
        unit: 'items',
        status: recommendations.isEmpty ? 'Thin' : 'Ready',
        summary:
            'A better vault does not dump a giant library on the user. It curates a very small queue that matches the current state.',
        progress: recommendations.isEmpty ? 0.3 : 0.88,
        accent: const Color(0xFF38BDF8),
      ),
      ResourceVaultMetric(
        label: 'Content coverage',
        value: '$contentCoverage',
        unit: '/100',
        status: contentCoverage >= 75 ? 'Deep' : 'Growing',
        summary:
            'Measures whether the vault has enough differentiated content lanes to support habits, recovery, accountability, and review follow-through.',
        progress: contentCoverage / 100,
        accent: const Color(0xFF22C55E),
      ),
      ResourceVaultMetric(
        label: 'Completion memory',
        value: '$completionCoverage',
        unit: '/100',
        status: completionCoverage >= 45 ? 'Learning' : 'Fresh',
        summary:
            'The app remembers what content has actually been used, so recommendations can keep moving instead of repeating dead weight.',
        progress: completionCoverage / 100,
        accent: const Color(0xFFF59E0B),
      ),
      ResourceVaultMetric(
        label: 'Actionability',
        value: '${community.commandScore}',
        unit: '/100',
        status: community.commandLabel,
        summary:
            'The content layer is strongest when it plugs into the community and accountability engine instead of living on its own island.',
        progress: community.commandScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    final snapshot = ResourceVaultSnapshot(
      vaultScore: vaultScore,
      vaultLabel: vaultScore >= 80
          ? 'Resource Engine Live'
          : vaultScore >= 62
          ? 'Resource Engine Building'
          : 'Needs Smarter Content Flow',
      vaultSummary: recommendations.isEmpty
          ? 'The vault is loaded, but the best version of this feature is directional. As soon as more friction appears, the app will surface what to open first.'
          : 'This vault is stronger than a normal content library because it tells the user what to open now and why, based on the rest of the system.',
      metrics: metrics,
      recommendations: recommendations,
      collections: collections,
      recentProgress: progress.take(6).toList(growable: false),
    );
    if (_cacheEpoch == epoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedProfileKey = profileKey;
    }
    return snapshot;
  }

  Future<void> markCompleted(String itemId) async {
    final progress = await _loadProgress();
    progress.removeWhere((item) => item.itemId == itemId);
    progress.insert(
      0,
      ResourceProgressEntry(itemId: itemId, completedAt: DateTime.now()),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _progressKey,
      jsonEncode(progress.map((item) => item.toJson()).toList(growable: false)),
    );
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<List<ResourceProgressEntry>> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_progressKey);
    if (raw == null || raw.isEmpty) {
      return <ResourceProgressEntry>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final progress =
          decoded
              .map(
                (item) => ResourceProgressEntry.fromJson(
                  item as Map<String, dynamic>,
                ),
              )
              .toList(growable: false)
            ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return progress;
    } catch (_) {
      return <ResourceProgressEntry>[];
    }
  }

  List<ResourceVaultCollection>
  get _defaultCollections => const <ResourceVaultCollection>[
    ResourceVaultCollection(
      id: 'collection_recovery',
      title: 'Recovery Vault',
      summary:
          'Short, high-payoff content for nights, downshifts, and reset windows.',
      accent: Color(0xFF38BDF8),
      items: <ResourceVaultItem>[
        ResourceVaultItem(
          id: 'recovery_reset_audio',
          title: 'Recovery Reset Audio',
          summary:
              'A low-friction downshift when the body needs calming more than more effort.',
          collectionId: 'collection_recovery',
          type: ResourceContentType.audio,
          minutes: 8,
          energyTag: 'Low energy',
          accent: Color(0xFF38BDF8),
        ),
        ResourceVaultItem(
          id: 'bedtime_lock_protocol',
          title: 'Bedtime Lock Protocol',
          summary:
              'A night routine that protects tomorrow when sleep debt is trying to leak into the next day.',
          collectionId: 'collection_recovery',
          type: ResourceContentType.protocol,
          minutes: 6,
          energyTag: 'Night protection',
          accent: Color(0xFF06B6D4),
        ),
      ],
    ),
    ResourceVaultCollection(
      id: 'collection_consistency',
      title: 'Consistency Vault',
      summary:
          'Content that helps behaviour stay repeatable when motivation is not enough.',
      accent: Color(0xFF22C55E),
      items: <ResourceVaultItem>[
        ResourceVaultItem(
          id: 'consistency_reboot_checklist',
          title: 'Consistency Reboot Checklist',
          summary:
              'A practical reset when habits start drifting but the system is still recoverable.',
          collectionId: 'collection_consistency',
          type: ResourceContentType.checklist,
          minutes: 5,
          energyTag: 'Behaviour reset',
          accent: Color(0xFF22C55E),
        ),
        ResourceVaultItem(
          id: 'friction_audit_lesson',
          title: 'Friction Audit Lesson',
          summary:
              'A micro-lesson that helps identify where follow-through is breaking down.',
          collectionId: 'collection_consistency',
          type: ResourceContentType.lesson,
          minutes: 7,
          energyTag: 'Clarity',
          accent: Color(0xFF10B981),
        ),
      ],
    ),
    ResourceVaultCollection(
      id: 'collection_community',
      title: 'Community Vault',
      summary:
          'Content that turns social features into useful accountability instead of noise.',
      accent: Color(0xFF3B82F6),
      items: <ResourceVaultItem>[
        ResourceVaultItem(
          id: 'squad_accountability_guide',
          title: 'Squad Accountability Guide',
          summary:
              'Defines what to post, when to ask for help, and how to keep a squad useful.',
          collectionId: 'collection_community',
          type: ResourceContentType.lesson,
          minutes: 9,
          energyTag: 'Accountability',
          accent: Color(0xFF3B82F6),
        ),
        ResourceVaultItem(
          id: 'momentum_post_template',
          title: 'Momentum Post Template',
          summary:
              'A ready-made structure for updates that reinforce progress instead of performative noise.',
          collectionId: 'collection_community',
          type: ResourceContentType.checklist,
          minutes: 4,
          energyTag: 'Broadcast',
          accent: Color(0xFF2563EB),
        ),
      ],
    ),
    ResourceVaultCollection(
      id: 'collection_review',
      title: 'Review Vault',
      summary:
          'Content that helps intake become useful follow-up instead of archived answers.',
      accent: Color(0xFF8B5CF6),
      items: <ResourceVaultItem>[
        ResourceVaultItem(
          id: 'review_response_protocol',
          title: 'Review Response Protocol',
          summary:
              'A quick operating model for what to do when a questionnaire signals real friction.',
          collectionId: 'collection_review',
          type: ResourceContentType.protocol,
          minutes: 10,
          energyTag: 'Follow-through',
          accent: Color(0xFF8B5CF6),
        ),
        ResourceVaultItem(
          id: 'coach_followup_script',
          title: 'Coach Follow-up Script',
          summary:
              'A simple structure for turning review answers into one clear next decision.',
          collectionId: 'collection_review',
          type: ResourceContentType.lesson,
          minutes: 6,
          energyTag: 'Decision support',
          accent: Color(0xFFA855F7),
        ),
      ],
    ),
  ];
}
