import 'package:flutter/material.dart';

import '../../models/coach_ops_models.dart';
import '../../models/coach_weekly_orchestration_models.dart';
import '../../models/user_profile.dart';
import '../../models/weekly_os_models.dart';
import '../community/community_command_service.dart';
import '../review/review_inbox_service.dart';
import '../weekly/weekly_os_service.dart';
import 'coach_ops_service.dart';

class CoachWeeklyOrchestrationService {
  CoachWeeklyOrchestrationService({
    CoachOpsService? coachOpsService,
    WeeklyOsService? weeklyOsService,
    ReviewInboxService? reviewInboxService,
    CommunityCommandService? communityCommandService,
  }) : _coachOpsService = coachOpsService ?? CoachOpsService(),
       _weeklyOsService = weeklyOsService ?? WeeklyOsService(),
       _reviewInboxService = reviewInboxService ?? ReviewInboxService(),
       _communityCommandService =
           communityCommandService ?? CommunityCommandService();

  final CoachOpsService _coachOpsService;
  final WeeklyOsService _weeklyOsService;
  final ReviewInboxService _reviewInboxService;
  final CommunityCommandService _communityCommandService;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static CoachWeeklyOrchestrationSnapshot? _cachedSnapshot;
  static DateTime? _cachedAt;
  static String? _cachedProfileKey;
  static Future<CoachWeeklyOrchestrationSnapshot>? _inFlightBuild;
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

  Future<CoachWeeklyOrchestrationSnapshot> build({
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

  Future<CoachWeeklyOrchestrationSnapshot> _computeBuild({
    required UserProfile profile,
  }) async {
    final coachOpsFuture = _coachOpsService.build(profile: profile);
    final weeklyOsFuture = _weeklyOsService.build(profile: profile);
    final communityFuture = _communityCommandService.build(profile: profile);
    await Future.wait([coachOpsFuture, weeklyOsFuture, communityFuture]);
    final coachOps = await coachOpsFuture;
    final weeklyOs = await weeklyOsFuture;
    final community = await communityFuture;
    final review = await _reviewInboxService.build(
      communitySnapshot: community,
    );

    final orchestrationScore =
        ((coachOps.workspaceScore * 0.40) +
                (weeklyOs.weekScore * 0.34) +
                (_reviewPressureScore(review.pendingSubmissions.length) * 0.26))
            .round()
            .clamp(0, 100);

    return CoachWeeklyOrchestrationSnapshot(
      orchestrationScore: orchestrationScore,
      orchestrationLabel: orchestrationScore >= 80
          ? 'Coach Week Controlled'
          : orchestrationScore >= 64
          ? 'Coach Week Active'
          : 'Coach Week Under Pressure',
      orchestrationSummary:
          'This layer is stronger than a normal coach dashboard because it stages the week into intervention windows, load windows, and renewal protection windows instead of showing one flat queue.',
      metrics: <CoachWeeklyMetric>[
        CoachWeeklyMetric(
          label: 'Week control',
          value: '$orchestrationScore',
          unit: '/100',
          status: orchestrationScore >= 80
              ? 'Commanded'
              : orchestrationScore >= 64
              ? 'Usable'
              : 'Slipping',
          summary:
              'Measures whether the coach week is sequenced tightly enough to absorb review, team load, and client risk without quality leaking.',
          progress: orchestrationScore / 100,
          accent: const Color(0xFF34D399),
        ),
        CoachWeeklyMetric(
          label: 'Workspace carry',
          value: '${coachOps.workspaceScore}',
          unit: '/100',
          status: coachOps.workspaceLabel,
          summary:
              'A stronger orchestration layer turns workspace state into a weekly operating sequence instead of one more scoreboard.',
          progress: coachOps.workspaceScore / 100,
          accent: const Color(0xFF38BDF8),
        ),
        CoachWeeklyMetric(
          label: 'Review pressure',
          value: '${review.pendingSubmissions.length}',
          unit: 'pending',
          status: review.pendingSubmissions.length <= 2
              ? 'Contained'
              : 'Stacking',
          summary:
              'Weekly coaching quality usually bends first at the review queue, so that pressure needs its own dedicated timing.',
          progress:
              (_reviewPressureScore(review.pendingSubmissions.length) / 100)
                  .clamp(0.0, 1.0),
          accent: const Color(0xFFF59E0B),
        ),
      ],
      lanes: _buildLanes(
        coachOps: coachOps,
        weeklyOs: weeklyOs,
        reviewCount: review.pendingSubmissions.length,
      ),
      pressures: _buildPressures(
        coachOps: coachOps,
        weeklyOs: weeklyOs,
        reviewCount: review.pendingSubmissions.length,
      ),
    );
  }

  List<CoachWeeklyLane> _buildLanes({
    required CoachOpsSnapshot coachOps,
    required WeeklyOsSnapshot weeklyOs,
    required int reviewCount,
  }) {
    return <CoachWeeklyLane>[
      CoachWeeklyLane(
        title: 'Early-week triage',
        windowLabel: 'Start of week',
        modeLabel: 'Risk first',
        summary:
            'Open the week by clearing the riskiest cohort and the heaviest review pressure before new work starts stacking on top of unresolved drift.',
        guardrail:
            'Do not spend early-week attention on low-risk clients while the risk board still contains active red signals.',
        accent: const Color(0xFF38BDF8),
      ),
      CoachWeeklyLane(
        title: 'Midweek follow-through',
        windowLabel: 'Build window',
        modeLabel: weeklyOs.rhythm.length > 1
            ? weeklyOs.rhythm[1].modeLabel
            : 'Build',
        summary:
            'Use the strongest part of the week to convert plans into visible client wins and to push accountability while energy is cheapest.',
        guardrail: 'Midweek should create outcomes, not just inbox motion.',
        accent: const Color(0xFF22C55E),
      ),
      CoachWeeklyLane(
        title: 'Renewal and response shield',
        windowLabel: 'Late-week protection',
        modeLabel: reviewCount > 2 ? 'Clear backlog' : 'Protect renewals',
        summary:
            'Reserve a specific late-week lane for renewal-sensitive clients, delayed reviews, and anything that should not be left to weekend spillover.',
        guardrail:
            'Never let late-week admin steal the only window where renewals and fragile clients can still be stabilized.',
        accent: const Color(0xFFF59E0B),
      ),
      CoachWeeklyLane(
        title: 'Seat rebalance and reset',
        windowLabel: 'Week close',
        modeLabel: coachOps.seats.any((seat) => seat.loadScore < 58)
            ? 'Reassign'
            : 'Reset clean',
        summary:
            'Close the week by rebalancing overloaded seats and stripping avoidable carryover out of the next one.',
        guardrail:
            'If the week closes with hidden overload, the next week starts already expensive.',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  List<CoachWeeklyPressureCard> _buildPressures({
    required CoachOpsSnapshot coachOps,
    required WeeklyOsSnapshot weeklyOs,
    required int reviewCount,
  }) {
    return <CoachWeeklyPressureCard>[
      CoachWeeklyPressureCard(
        title: 'Review pile-up risk',
        levelLabel: reviewCount <= 2 ? 'Low' : 'High',
        summary: reviewCount <= 2
            ? 'The review queue is unlikely to distort the rest of the week.'
            : 'Pending reviews are high enough that they will start warping coach attention unless timed deliberately.',
        accent: const Color(0xFFF59E0B),
        positive: reviewCount <= 2,
      ),
      CoachWeeklyPressureCard(
        title: 'Seat load asymmetry',
        levelLabel: coachOps.seats.any((seat) => seat.loadScore < 58)
            ? 'Uneven'
            : 'Stable',
        summary: coachOps.seats.any((seat) => seat.loadScore < 58)
            ? 'At least one seat is overloaded enough that the week needs deliberate redistribution.'
            : 'Seat load is balanced enough that weekly quality should not be lost to hidden overload.',
        accent: const Color(0xFF38BDF8),
        positive: !coachOps.seats.any((seat) => seat.loadScore < 58),
      ),
      CoachWeeklyPressureCard(
        title: 'Client-week absorbability',
        levelLabel: weeklyOs.weekScore >= 68 ? 'Absorbable' : 'Brittle',
        summary: weeklyOs.weekScore >= 68
            ? 'The client week has enough structure that coach interventions should land inside a stable rhythm.'
            : 'The client week is brittle enough that coach effort may be wasted unless week structure is tightened first.',
        accent: const Color(0xFF34D399),
        positive: weeklyOs.weekScore >= 68,
      ),
    ];
  }

  int _reviewPressureScore(int pendingCount) {
    return (100 - pendingCount * 14).clamp(32, 100);
  }
}
