import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/decision_replay_models.dart';
import '../../models/rule_engine_models.dart';
import '../../models/user_profile.dart';
import '../decisions/decision_replay_service.dart';
import '../aws/aws_backup_service.dart';

class RuleEngineService {
  RuleEngineService({DecisionReplayService? decisionReplayService})
    : _decisionReplayService = decisionReplayService ?? DecisionReplayService();

  static const String _enabledRulesKey = 'rule_engine_enabled_rules_v1';
  static const Duration _cacheTtl = Duration(seconds: 60);
  static RuleEngineSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<RuleEngineSnapshot>? _inFlightBuild;
  static String? _inFlightProfileKey;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _cachedProfileKey = null;
    _inFlightBuild = null;
    _inFlightProfileKey = null;
  }

  final DecisionReplayService _decisionReplayService;

  Future<RuleEngineSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) {
    final profileKey =
        '${profile.name}|${profile.totalXp}|${profile.unlockedChallenges.length}';
    if (!forceRefresh &&
        _cachedSnapshot != null &&
        _cachedAt != null &&
        _cachedProfileKey == profileKey &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl) {
      return Future.value(_cachedSnapshot!);
    }
    if (!forceRefresh &&
        _inFlightBuild != null &&
        _inFlightProfileKey == profileKey) {
      return _inFlightBuild!;
    }
    final epoch = _cacheEpoch;
    final future = _computeBuild(profile: profile)
        .then((snapshot) {
          if (_cacheEpoch == epoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
            _cachedProfileKey = profileKey;
          }
          return snapshot;
        })
        .whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightProfileKey == profileKey) {
            _inFlightBuild = null;
            _inFlightProfileKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightProfileKey = profileKey;
    return future;
  }

  Future<RuleEngineSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final replayFuture = _decisionReplayService.build(profile: profile);
    final enabledFuture = _loadEnabledIds();
    await Future.wait([replayFuture, enabledFuture]);
    final replay = await replayFuture;
    final enabledIds = await enabledFuture;
    final rules = _buildRules(replay: replay, enabledIds: enabledIds);
    final enabledCount = rules.where((rule) => rule.enabled).length;
    final averageConfidence = rules.isEmpty
        ? 0.0
        : rules.map((rule) => rule.confidence).reduce((a, b) => a + b) /
              rules.length;
    final score =
        ((replay.commandScore * 0.48) +
                (enabledCount / rules.length * 100 * 0.22) +
                (averageConfidence * 100 * 0.30))
            .round()
            .clamp(0, 100);

    return RuleEngineSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Rule Engine Locked'
          : score >= 64
          ? 'Rule Engine Learning'
          : 'Rule Engine Early',
      commandSummary:
          'This layer is stronger than normal recommendations because it converts learned patterns into personal defaults, guardrails, and escalation rules that can protect the next day before it bends.',
      metrics: <RuleEngineMetric>[
        RuleEngineMetric(
          label: 'Rules active',
          value: '$enabledCount',
          unit: '/${rules.length}',
          status: enabledCount >= 3
              ? 'Loaded'
              : enabledCount >= 1
              ? 'Starting'
              : 'Idle',
          summary:
              'The app becomes more valuable when lessons turn into reusable defaults instead of remaining one-time insights.',
          progress: enabledCount / rules.length,
          accent: const Color(0xFF22C55E),
        ),
        RuleEngineMetric(
          label: 'Rule confidence',
          value: '${(averageConfidence * 100).round()}',
          unit: '/100',
          status: averageConfidence >= 0.78
              ? 'Trustable'
              : averageConfidence >= 0.58
              ? 'Useful'
              : 'Early',
          summary:
              'Rules should feel earned. This metric shows whether the defaults are built from strong enough replay patterns to deserve automatic trust.',
          progress: averageConfidence,
          accent: const Color(0xFF38BDF8),
        ),
        RuleEngineMetric(
          label: 'Future protection',
          value: '$score',
          unit: '/100',
          status: score >= 82
              ? 'Protected'
              : score >= 64
              ? 'Guarded'
              : 'Exposed',
          summary:
              'The point of the rule engine is not memory. It is pre-emption. It protects the next decision before the same mistake repeats itself.',
          progress: score / 100,
          accent: const Color(0xFF8B5CF6),
        ),
      ],
      rules: rules,
    );
  }

  Future<void> toggleRule(String ruleId) async {
    final enabled = await _loadEnabledIds();
    if (!enabled.add(ruleId)) {
      enabled.remove(ruleId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _enabledRulesKey,
      jsonEncode(enabled.toList(growable: false)),
    );
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  List<PersonalRuleCard> _buildRules({
    required DecisionReplaySnapshot replay,
    required Set<String> enabledIds,
  }) {
    final top = replay.events.isNotEmpty ? replay.events.first : null;
    final bottom = replay.events.isNotEmpty ? replay.events.last : null;
    final rules = <PersonalRuleCard>[
      if (top != null)
        PersonalRuleCard(
          id: 'repeat_top_choice',
          title: 'Repeat the strongest positive choice',
          trigger: 'When the day starts with usable edge',
          action: 'Use the same first protected lane as the last strong day.',
          reason: top.summary,
          mode: PersonalRuleMode.repeat,
          enabled: enabledIds.contains('repeat_top_choice'),
          confidence: top.confidence,
          accent: top.accent,
        ),
      if (bottom != null)
        PersonalRuleCard(
          id: 'avoid_known_bend',
          title: 'Protect the known bend point',
          trigger: 'When friction rises in the same window',
          action: 'Switch into a lighter rule set before the drift compounds.',
          reason: bottom.summary,
          mode: PersonalRuleMode.protect,
          enabled: enabledIds.contains('avoid_known_bend'),
          confidence: bottom.confidence,
          accent: bottom.accent,
        ),
      PersonalRuleCard(
        id: 'escalate_if_soft',
        title: 'Escalate when signal gets too soft',
        trigger: 'If confidence or carry feels too thin',
        action:
            'Promote the day into a protocol or sprint instead of improvising.',
        reason:
            'Replay patterns are most useful when they are allowed to escalate into stronger operating modes before a whole day is lost.',
        mode: PersonalRuleMode.escalate,
        enabled: enabledIds.contains('escalate_if_soft'),
        confidence: ((replay.commandScore / 100) * 0.82).clamp(0.0, 1.0),
        accent: const Color(0xFF06B6D4),
      ),
      PersonalRuleCard(
        id: 'avoid_loose_spend',
        title: 'Avoid loose spending of edge',
        trigger: 'When readiness is decent but structure is weak',
        action:
            'Default to one decisive priority instead of trying to convert edge in too many directions.',
        reason:
            'The engine should stop the familiar pattern where usable edge gets diluted before it creates a real outcome.',
        mode: PersonalRuleMode.avoid,
        enabled: enabledIds.contains('avoid_loose_spend'),
        confidence: ((replay.commandScore / 100) * 0.76).clamp(0.0, 1.0),
        accent: const Color(0xFFF59E0B),
      ),
    ];
    return rules;
  }

  Future<Set<String>> _loadEnabledIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_enabledRulesKey);
    if (raw == null || raw.isEmpty) {
      return <String>{};
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((item) => item.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }
}
