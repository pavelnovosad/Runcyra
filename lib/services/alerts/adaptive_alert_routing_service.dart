import 'package:flutter/material.dart';

import '../../models/adaptive_alert_models.dart';
import '../../models/adaptive_alert_routing_models.dart';
import '../../models/data_truth_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_autopilot_models.dart';
import '../truth/data_truth_service.dart';
import '../autopilot/weekly_autopilot_service.dart';
import 'adaptive_alert_service.dart';

class AdaptiveAlertRoutingService {
  AdaptiveAlertRoutingService({
    AdaptiveAlertService? adaptiveAlertService,
    DataTruthService? dataTruthService,
    WeeklyAutopilotService? weeklyAutopilotService,
  }) : _adaptiveAlertService = adaptiveAlertService ?? AdaptiveAlertService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _weeklyAutopilotService =
           weeklyAutopilotService ?? WeeklyAutopilotService();

  final AdaptiveAlertService _adaptiveAlertService;
  final DataTruthService _dataTruthService;
  final WeeklyAutopilotService _weeklyAutopilotService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static AdaptiveAlertRoutingSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<AdaptiveAlertRoutingSnapshot>? _inFlightBuild;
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

  Future<AdaptiveAlertRoutingSnapshot> build({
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

  Future<AdaptiveAlertRoutingSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final alertsFuture = _adaptiveAlertService.build(profile: profile);
    final truthFuture = _dataTruthService.build(profile: profile);
    final weeklyFuture = _weeklyAutopilotService.build(profile: profile);
    await Future.wait([alertsFuture, truthFuture, weeklyFuture]);
    final alerts = await alertsFuture;
    final truth = await truthFuture;
    final weekly = await weeklyFuture;

    final routes = _buildRoutes(alerts: alerts, truth: truth, weekly: weekly);
    final blockedCount = routes.where((route) => route.isBlocked).length;
    final routedCount = routes.length - blockedCount;

    final score =
        ((alerts.commandScore * 0.42) +
                (truth.commandScore * 0.34) +
                (weekly.commandScore * 0.24))
            .round()
            .clamp(0, 100);

    return AdaptiveAlertRoutingSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Routing Locked'
          : score >= 68
          ? 'Routing Active'
          : 'Routing Guarded',
      commandSummary:
          'This layer is stronger than ordinary notifications because it decides not only when to intervene, but how hard to intervene based on synced data trust and real operating pressure.',
      metrics: <AdaptiveAlertRoutingMetric>[
        AdaptiveAlertRoutingMetric(
          label: 'Dispatch discipline',
          value: '$routedCount',
          unit: '/${routes.length}',
          status: routedCount >= 2 ? 'Targeted' : 'Tight',
          summary:
              'A stronger alert system routes only the alerts that deserve motion and keeps the rest intentionally quiet.',
          progress: routes.isEmpty ? 0 : routedCount / routes.length,
          accent: const Color(0xFF06B6D4),
        ),
        AdaptiveAlertRoutingMetric(
          label: 'Truth threshold',
          value: '${truth.commandScore}',
          unit: '/100',
          status: truth.commandLabel,
          summary:
              'If synced sleep, HRV, resting heart rate, and step coverage are too thin, routing should prefer hold over false urgency.',
          progress: truth.commandScore / 100,
          accent: const Color(0xFF0EA5E9),
        ),
        AdaptiveAlertRoutingMetric(
          label: 'Week pressure',
          value: '${weekly.commandScore}',
          unit: '/100',
          status: weekly.commandLabel,
          summary:
              'Routing becomes premium when it knows whether the current week needs protection or can absorb a stronger push.',
          progress: weekly.commandScore / 100,
          accent: const Color(0xFF34D399),
        ),
      ],
      routes: routes,
    );
  }

  List<AdaptiveAlertRouteCard> _buildRoutes({
    required AdaptiveAlertSnapshot alerts,
    required DataTruthSnapshot truth,
    required WeeklyAutopilotSnapshot weekly,
  }) {
    return alerts.alerts
        .map((alert) {
          final route = _resolveRoute(
            alert: alert,
            truth: truth,
            weekly: weekly,
          );
          return AdaptiveAlertRouteCard(
            title: alert.title,
            routeLabel: route.label,
            action: route.action,
            windowLabel: route.windowLabel,
            whyNow: route.whyNow,
            holdReason: route.holdReason,
            accent: route.accent,
            progress: route.progress,
            isBlocked: route.isBlocked,
          );
        })
        .toList(growable: false);
  }

  _ResolvedRoute _resolveRoute({
    required AdaptiveAlertCard alert,
    required DataTruthSnapshot truth,
    required WeeklyAutopilotSnapshot weekly,
  }) {
    final truthScore = truth.commandScore;
    final weeklyScore = weekly.commandScore;
    final alertSignal = (alert.progress * 100).round();

    if (truthScore < 58) {
      return _ResolvedRoute(
        label: 'Hold',
        action: 'Do not interrupt yet. Wait for stronger synced coverage.',
        windowLabel: 'Re-check after next health sync',
        whyNow:
            'The data trust floor is still too low to justify a precise interruption.',
        holdReason:
            'Sleep, HRV, or resting heart rate coverage is not dense enough for a confident route.',
        accent: const Color(0xFF64748B),
        progress: truthScore / 100,
        isBlocked: true,
      );
    }

    if (weeklyScore < 66 || alert.title.toLowerCase().contains('carryover')) {
      return _ResolvedRoute(
        label: 'Protect',
        action: 'Send a protective intervention and reduce near-term load.',
        windowLabel: 'Next 3-6 hours',
        whyNow:
            'Week pressure is elevated, so the safest high-value move is protection rather than more push.',
        holdReason: 'None',
        accent: const Color(0xFF22C55E),
        progress: ((truthScore + weeklyScore) / 200).clamp(0.0, 1.0),
        isBlocked: false,
      );
    }

    if (truthScore >= 78 && weeklyScore >= 74 && alertSignal >= 74) {
      return _ResolvedRoute(
        label: 'Escalate',
        action: 'Raise a stronger interruption with a direct next action.',
        windowLabel: 'Now',
        whyNow:
            'Signal trust is high and the pattern is strong enough to justify a sharper push.',
        holdReason: 'None',
        accent: const Color(0xFFF97316),
        progress: ((truthScore + weeklyScore + alertSignal) / 300).clamp(
          0.0,
          1.0,
        ),
        isBlocked: false,
      );
    }

    return _ResolvedRoute(
      label: 'Nudge',
      action:
          'Deliver a light guidance prompt tied to the next available move.',
      windowLabel: 'Next friction window',
      whyNow:
          'The system has enough trust to guide, but not enough urgency to justify a hard interrupt.',
      holdReason: 'None',
      accent: const Color(0xFF06B6D4),
      progress: ((truthScore + alertSignal) / 200).clamp(0.0, 1.0),
      isBlocked: false,
    );
  }
}

class _ResolvedRoute {
  const _ResolvedRoute({
    required this.label,
    required this.action,
    required this.windowLabel,
    required this.whyNow,
    required this.holdReason,
    required this.accent,
    required this.progress,
    required this.isBlocked,
  });

  final String label;
  final String action;
  final String windowLabel;
  final String whyNow;
  final String holdReason;
  final Color accent;
  final double progress;
  final bool isBlocked;
}
