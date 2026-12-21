import 'package:flutter/material.dart';

import '../../models/adaptive_alert_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/rule_engine_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_autopilot_models.dart';
import '../autopilot/weekly_autopilot_service.dart';
import '../rules/rule_engine_service.dart';
import '../truth/data_truth_service.dart';

class AdaptiveAlertService {
  AdaptiveAlertService({
    WeeklyAutopilotService? weeklyAutopilotService,
    RuleEngineService? ruleEngineService,
    DataTruthService? dataTruthService,
  }) : _weeklyAutopilotService =
           weeklyAutopilotService ?? WeeklyAutopilotService(),
       _ruleEngineService = ruleEngineService ?? RuleEngineService(),
       _dataTruthService = dataTruthService ?? DataTruthService();

  final WeeklyAutopilotService _weeklyAutopilotService;
  final RuleEngineService _ruleEngineService;
  final DataTruthService _dataTruthService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static AdaptiveAlertSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<AdaptiveAlertSnapshot>? _inFlightBuild;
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

  Future<AdaptiveAlertSnapshot> build({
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

  Future<AdaptiveAlertSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final weeklyFuture = _weeklyAutopilotService.build(profile: profile);
    final rulesFuture = _ruleEngineService.build(profile: profile);
    final truthFuture = _dataTruthService.build(profile: profile);
    await Future.wait([weeklyFuture, rulesFuture, truthFuture]);
    final weeklyAutopilot = await weeklyFuture;
    final rules = await rulesFuture;
    final truth = await truthFuture;

    final activeRules = rules.rules.where((rule) => rule.enabled).length;
    final score =
        ((weeklyAutopilot.commandScore * 0.42) +
                (rules.commandScore * 0.28) +
                (truth.commandScore * 0.30))
            .round()
            .clamp(0, 100);

    final alerts = _buildAlerts(
      weeklyAutopilot: weeklyAutopilot,
      rules: rules,
      truth: truth,
    );

    return AdaptiveAlertSnapshot(
      commandScore: score,
      commandLabel: score >= 82
          ? 'Alerts Tuned'
          : score >= 64
          ? 'Alerts Useful'
          : 'Alerts Conservative',
      commandSummary:
          'This layer is stronger than basic notifications because it only raises an alert when synced data depth, active rules, and weekly context align strongly enough to justify intervention.',
      metrics: <AdaptiveAlertMetric>[
        AdaptiveAlertMetric(
          label: 'Truth gate',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'If synced physiology is thin, alerts should stay conservative instead of pretending precision.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF06B6D4),
        ),
        AdaptiveAlertMetric(
          label: 'Rules online',
          value: '$activeRules',
          unit: '/${rules.rules.length}',
          status: activeRules >= 3
              ? 'Active'
              : activeRules >= 1
              ? 'Partial'
              : 'Idle',
          summary:
              'Alerts are more useful when they can cite an active personal rule instead of shouting generic warnings.',
          progress: rules.rules.isEmpty ? 0 : activeRules / rules.rules.length,
          accent: const Color(0xFF8B5CF6),
        ),
        AdaptiveAlertMetric(
          label: 'Week context',
          value: '${weeklyAutopilot.commandScore}',
          unit: '/100',
          status: weeklyAutopilot.commandLabel,
          summary:
              'A premium alert system understands whether the current week can absorb stress or needs protection.',
          progress: weeklyAutopilot.commandScore / 100,
          accent: const Color(0xFF34D399),
        ),
      ],
      alerts: alerts,
    );
  }

  List<AdaptiveAlertCard> _buildAlerts({
    required WeeklyAutopilotSnapshot weeklyAutopilot,
    required RuleEngineSnapshot rules,
    required DataTruthSnapshot truth,
  }) {
    final firstGuardrail = weeklyAutopilot.guardrails.isNotEmpty
        ? weeklyAutopilot.guardrails.first
        : null;
    final firstRule = rules.rules.isNotEmpty ? rules.rules.first : null;
    return <AdaptiveAlertCard>[
      AdaptiveAlertCard(
        title: 'Truth-first protection alert',
        triggerLabel: truth.commandScore >= 70
            ? 'Enough sync depth'
            : 'Coverage too thin',
        action: truth.commandScore >= 70
            ? 'Allow stronger weekly defaults and raise targeted protection alerts.'
            : 'Hold alerts to broad caution until sleep, HRV, and resting HR regain enough density.',
        reason:
            'This alert exists to stop the system from sounding smarter than the underlying data.',
        priorityLabel: truth.commandScore >= 70 ? 'Operational' : 'Capped',
        accent: const Color(0xFF06B6D4),
        progress: truth.commandScore / 100,
      ),
      AdaptiveAlertCard(
        title: 'Known bend-point alert',
        triggerLabel: firstRule?.trigger ?? 'When pressure rises',
        action:
            firstRule?.action ??
            'Switch into the safest preloaded mode before the bend compounds.',
        reason:
            firstRule?.reason ??
            'The point is to intervene before a familiar failure pattern repeats.',
        priorityLabel: rules.commandScore >= 70 ? 'High value' : 'Learning',
        accent: firstRule?.accent ?? const Color(0xFFF59E0B),
        progress: rules.commandScore / 100,
      ),
      AdaptiveAlertCard(
        title: 'Weekly carryover alert',
        triggerLabel: firstGuardrail?.trigger ?? 'When the week starts leaking',
        action:
            firstGuardrail?.action ??
            'Protect the next 24-48 hours instead of forcing the original plan.',
        reason:
            'A week-aware alert should protect carryover, not just react to isolated moments.',
        priorityLabel: weeklyAutopilot.commandScore >= 70
            ? 'Ready'
            : 'Conservative',
        accent: firstGuardrail?.accent ?? const Color(0xFF34D399),
        progress: weeklyAutopilot.commandScore / 100,
      ),
    ];
  }
}
