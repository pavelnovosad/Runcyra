import 'package:flutter/material.dart';

import '../../models/data_truth_models.dart';
import '../../models/habit_models.dart';
import '../../models/performance_center_snapshot.dart';
import '../../models/revalidation_trigger_map_models.dart';
import '../../models/signal_acquisition_models.dart';
import '../../models/trust_arbitration_models.dart';
import '../../models/user_profile.dart';
import '../habits/habit_service.dart';
import '../performance/performance_center_service.dart';
import '../truth/data_truth_service.dart';
import 'decision_validity_horizon_service.dart';
import 'signal_acquisition_service.dart';
import 'trust_arbitration_service.dart';

class RevalidationTriggerMapService {
  RevalidationTriggerMapService({
    DecisionValidityHorizonService? decisionValidityHorizonService,
    DataTruthService? dataTruthService,
    SignalAcquisitionService? signalAcquisitionService,
    TrustArbitrationService? trustArbitrationService,
    PerformanceCenterService? performanceCenterService,
    HabitService? habitService,
  }) : _decisionValidityHorizonService =
           decisionValidityHorizonService ?? DecisionValidityHorizonService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _signalAcquisitionService =
           signalAcquisitionService ?? SignalAcquisitionService(),
       _trustArbitrationService =
           trustArbitrationService ?? TrustArbitrationService(),
       _performanceCenterService =
           performanceCenterService ?? PerformanceCenterService(),
       _habitService = habitService ?? HabitService();

  final DecisionValidityHorizonService _decisionValidityHorizonService;
  final DataTruthService _dataTruthService;
  final SignalAcquisitionService _signalAcquisitionService;
  final TrustArbitrationService _trustArbitrationService;
  final PerformanceCenterService _performanceCenterService;
  final HabitService _habitService;

  Future<RevalidationTriggerMapSnapshot> build({
    required UserProfile profile,
  }) async {
    final horizon = await _decisionValidityHorizonService.build(
      profile: profile,
    );
    final truth = await _dataTruthService.build(profile: profile);
    final acquisition = await _signalAcquisitionService.build(profile: profile);
    final trust = await _trustArbitrationService.build(profile: profile);
    final performance = await _performanceCenterService.build(profile: profile);
    final habits = await _habitService.getDashboardSnapshot();
    final latestCheckIn = habits.latestCheckIn;

    final syncForce = _syncForce(
      truth: truth,
      horizonScore: horizon.commandScore,
      performance: performance,
    );
    final checkInForce = _checkInForce(
      latestCheckIn: latestCheckIn,
      trust: trust,
      performance: performance,
    );
    final fuelForce = _fuelForce(performance);
    final loadForce = _loadForce(performance);
    final score =
        ((syncForce * 0.28) +
                (checkInForce * 0.24) +
                (fuelForce * 0.18) +
                (loadForce * 0.18) +
                (truth.commandScore * 0.12))
            .round()
            .clamp(0, 100);

    return RevalidationTriggerMapSnapshot(
      commandScore: score,
      commandLabel: score >= 84
          ? 'Trigger Map Clear'
          : score >= 68
          ? 'Triggers Mapped'
          : 'Triggers Fragile',
      commandSummary:
          'This layer is stronger than a normal refresh hint because it shows exactly which real synced event or logged change will invalidate the current recommendation fastest.',
      metrics: _buildMetrics(
        syncForce: syncForce,
        checkInForce: checkInForce,
        fuelForce: fuelForce,
        loadForce: loadForce,
      ),
      lanes: _buildLanes(
        syncForce: syncForce,
        checkInForce: checkInForce,
        fuelForce: fuelForce,
        loadForce: loadForce,
        truth: truth,
        trust: trust,
        acquisition: acquisition,
        performance: performance,
        latestCheckIn: latestCheckIn,
      ),
      evidence: _buildEvidence(
        truth: truth,
        acquisition: acquisition,
        trust: trust,
        performance: performance,
        latestCheckIn: latestCheckIn,
      ),
    );
  }

  List<RevalidationTriggerMetric> _buildMetrics({
    required int syncForce,
    required int checkInForce,
    required int fuelForce,
    required int loadForce,
  }) {
    return <RevalidationTriggerMetric>[
      RevalidationTriggerMetric(
        label: 'Sync trigger force',
        value: '$syncForce',
        unit: '/100',
        status: syncForce >= 76
            ? 'Fast invalidator'
            : syncForce >= 60
            ? 'Meaningful'
            : 'Secondary',
        summary:
            'How strongly the next valid health sync can change the recommendation frame.',
        progress: syncForce / 100,
        accent: const Color(0xFF38BDF8),
      ),
      RevalidationTriggerMetric(
        label: 'Check-in trigger force',
        value: '$checkInForce',
        unit: '/100',
        status: checkInForce >= 76
            ? 'Immediate'
            : checkInForce >= 60
            ? 'Watch'
            : 'Low',
        summary:
            'How much a fresh recovery check-in could change what the app should trust next.',
        progress: checkInForce / 100,
        accent: const Color(0xFF22C55E),
      ),
      RevalidationTriggerMetric(
        label: 'Fuel trigger force',
        value: '$fuelForce',
        unit: '/100',
        status: fuelForce >= 76
            ? 'Interpretation gap'
            : fuelForce >= 60
            ? 'Supportive'
            : 'Minor',
        summary:
            'How likely better nutrition and hydration logging is to materially reframe fatigue and readiness.',
        progress: fuelForce / 100,
        accent: const Color(0xFF14B8A6),
      ),
      RevalidationTriggerMetric(
        label: 'Load shift force',
        value: '$loadForce',
        unit: '/100',
        status: loadForce >= 76
            ? 'Structure-sensitive'
            : loadForce >= 60
            ? 'Responsive'
            : 'Stable',
        summary:
            'How much a meaningful body-energy or load-alignment shift should force a recommendation refresh.',
        progress: loadForce / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];
  }

  List<RevalidationTriggerLane> _buildLanes({
    required int syncForce,
    required int checkInForce,
    required int fuelForce,
    required int loadForce,
    required DataTruthSnapshot truth,
    required TrustArbitrationSnapshot trust,
    required SignalAcquisitionSnapshot acquisition,
    required PerformanceCenterSnapshot performance,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    final lanes = <RevalidationTriggerLane>[
      _lane(
        title: 'Next clean health sync',
        score: syncForce,
        triggerLabel: syncForce >= 76
            ? '$syncForce/100 • Revalidate on next valid sync'
            : syncForce >= 60
            ? '$syncForce/100 • Next sync could materially shift plan'
            : '$syncForce/100 • Next sync is supportive, not dominant',
        sourceLabel:
            '${truth.commandScore}/100 truth • ${performance.wellnessSnapshot.confidence.score}/100 sync confidence',
        invalidationLabel:
            'A new Apple Health or platform sleep, HRV, or resting-HR packet should refresh the current recommendation because the physiology floor is still moving.',
        actionLabel: syncForce >= 76
            ? 'As soon as the next valid sleep, HRV, or resting-HR sync lands, rerun the decision stack before escalating.'
            : syncForce >= 60
            ? 'Plan a refresh on the next clean sync if body state starts to drift.'
            : 'Keep syncing in the background, but do not treat the next packet as an automatic reset.',
      ),
      _lane(
        title: 'Fresh recovery check-in',
        score: checkInForce,
        triggerLabel: checkInForce >= 76
            ? '$checkInForce/100 • New lived-state input can overrule current frame'
            : checkInForce >= 60
            ? '$checkInForce/100 • Subjective refresh can tighten the plan'
            : '$checkInForce/100 • Current self-report still holds',
        sourceLabel: latestCheckIn == null
            ? 'No recent check-in • Recovery log missing'
            : '${_checkInFreshness(latestCheckIn)}/100 freshness • ${latestCheckIn.readinessSignal}/100 readiness signal',
        invalidationLabel:
            'If how the user feels changes enough to produce a materially different check-in, the recommendation should be reweighted immediately.',
        actionLabel: checkInForce >= 76
            ? 'Log a fresh energy, mood, stress, soreness, and sleep-quality check-in before trusting the current move much longer.'
            : checkInForce >= 60
            ? 'Use a new check-in as the next revalidation checkpoint if the day starts feeling different than the physiology says.'
            : 'Only force a refresh if subjective state clearly diverges from the current plan.',
      ),
      _lane(
        title: 'Fuel and hydration closure',
        score: fuelForce,
        triggerLabel: fuelForce >= 76
            ? '$fuelForce/100 • Under-fueling can invalidate the read'
            : fuelForce >= 60
            ? '$fuelForce/100 • Fuel closure may change interpretation'
            : '$fuelForce/100 • Fuel layer is not the main trigger',
        sourceLabel:
            '${performance.fuelScore}/100 fuel • ${(performance.hydrationProgress * 100).round()}% hydration logged',
        invalidationLabel:
            'Thin meal or hydration coverage can make low energy look like poor recovery, so closing the fuel layer should trigger a fresh read.',
        actionLabel: fuelForce >= 76
            ? 'Finish the biggest missing meal or hydration block, then refresh before deciding the body is truly under-recovered.'
            : fuelForce >= 60
            ? 'If energy feels off, close fuel and hydration first and then rerun the plan.'
            : 'Fuel logging is mostly supportive right now, not the primary invalidator.',
      ),
      _lane(
        title: 'Load or body-energy shift',
        score: loadForce,
        triggerLabel: loadForce >= 76
            ? '$loadForce/100 • Structure drift can flip the recommendation'
            : loadForce >= 60
            ? '$loadForce/100 • Midday load shift matters'
            : '$loadForce/100 • Current structure is stable enough',
        sourceLabel:
            '${performance.bodyEnergy}/100 body energy • ${performance.loadAlignment}/100 load alignment',
        invalidationLabel:
            'When body energy drains faster than expected or load alignment slides, the current plan can expire even without new physiology.',
        actionLabel: loadForce >= 76
            ? 'If body energy drops sharply or load alignment breaks, treat that as an immediate revalidation event.'
            : loadForce >= 60
            ? 'Use the next meaningful energy or load shift as a guarded refresh point.'
            : 'Small intra-day changes should not automatically invalidate the plan right now.',
      ),
    ];

    lanes.sort((a, b) => b.progress.compareTo(a.progress));
    return lanes;
  }

  RevalidationTriggerLane _lane({
    required String title,
    required int score,
    required String triggerLabel,
    required String sourceLabel,
    required String invalidationLabel,
    required String actionLabel,
  }) {
    return RevalidationTriggerLane(
      title: title,
      triggerLabel: triggerLabel,
      sourceLabel: sourceLabel,
      invalidationLabel: invalidationLabel,
      actionLabel: actionLabel,
      whyItMatters:
          'This matters because a premium system should not only say how long a recommendation survives, but exactly what real event will invalidate it next.',
      accent: _accentForScore(score),
      progress: score / 100,
    );
  }

  List<RevalidationTriggerEvidenceRow> _buildEvidence({
    required DataTruthSnapshot truth,
    required SignalAcquisitionSnapshot acquisition,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
    required RecoveryCheckIn? latestCheckIn,
  }) {
    return <RevalidationTriggerEvidenceRow>[
      RevalidationTriggerEvidenceRow(
        label: 'Truth floor',
        value: '${truth.commandScore}/100',
        source: 'Data Truth',
        contextLabel:
            'Defines how much the next clean synced physiology packet can still reshape the recommendation.',
        accent: const Color(0xFF38BDF8),
      ),
      RevalidationTriggerEvidenceRow(
        label: 'Acquisition path',
        value: '${acquisition.commandScore}/100',
        source: 'Signal Acquisition Planner',
        contextLabel:
            'Shows which missing signal can restore the most decision quality with the least effort.',
        accent: const Color(0xFF14B8A6),
      ),
      RevalidationTriggerEvidenceRow(
        label: 'Trust order',
        value: trust.ranks.isNotEmpty
            ? '#${trust.ranks.first.rank} ${trust.ranks.first.title}'
            : '${trust.commandScore}/100',
        source: 'Trust Arbitration',
        contextLabel:
            'The current leader in the trust stack changes which trigger deserves the fastest refresh.',
        accent: const Color(0xFF22C55E),
      ),
      RevalidationTriggerEvidenceRow(
        label: 'Check-in freshness',
        value: '${_checkInFreshness(latestCheckIn)}/100',
        source: 'Recovery Check-in log',
        contextLabel:
            'Freshness controls whether a new lived-state report should immediately outrank the existing subjective layer.',
        accent: const Color(0xFFF59E0B),
      ),
      RevalidationTriggerEvidenceRow(
        label: 'Energy and load structure',
        value:
            '${performance.bodyEnergy}/100 energy • ${performance.loadAlignment}/100 load',
        source: 'Performance layer',
        contextLabel:
            'These two signals define whether the current day structure itself should trigger a mid-course recommendation refresh.',
        accent: const Color(0xFF8B5CF6),
      ),
    ];
  }

  int _syncForce({
    required DataTruthSnapshot truth,
    required int horizonScore,
    required PerformanceCenterSnapshot performance,
  }) {
    return (((100 - truth.commandScore) * 0.42) +
            ((100 - horizonScore) * 0.26) +
            ((100 - performance.wellnessSnapshot.confidence.score) * 0.32))
        .round()
        .clamp(0, 100);
  }

  int _checkInForce({
    required RecoveryCheckIn? latestCheckIn,
    required TrustArbitrationSnapshot trust,
    required PerformanceCenterSnapshot performance,
  }) {
    final freshnessGap = 100 - _checkInFreshness(latestCheckIn);
    return ((freshnessGap * 0.46) +
            ((100 - trust.commandScore) * 0.24) +
            ((100 - performance.bodyEnergy) * 0.16) +
            (latestCheckIn == null ? 14 : 0))
        .round()
        .clamp(0, 100);
  }

  int _fuelForce(PerformanceCenterSnapshot performance) {
    final hydrationGap =
        ((1 - performance.hydrationProgress).clamp(0.0, 1.0) * 100).round();
    final proteinGap = ((1 - performance.proteinProgress).clamp(0.0, 1.0) * 100)
        .round();
    return (((100 - performance.fuelScore) * 0.52) +
            (hydrationGap * 0.28) +
            (proteinGap * 0.20))
        .round()
        .clamp(0, 100);
  }

  int _loadForce(PerformanceCenterSnapshot performance) {
    final loadGap = 100 - performance.loadAlignment;
    final energyGap = 100 - performance.bodyEnergy;
    final trainingPressure = performance.rollingTrainingLoad <= 0
        ? 28
        : ((performance.todaysTrainingLoad / performance.rollingTrainingLoad)
                      .clamp(0.0, 1.35) *
                  100)
              .round();
    return ((loadGap * 0.42) + (energyGap * 0.36) + (trainingPressure * 0.22))
        .round()
        .clamp(0, 100);
  }

  int _checkInFreshness(RecoveryCheckIn? latestCheckIn) {
    if (latestCheckIn == null) {
      return 12;
    }
    final hours = DateTime.now().difference(latestCheckIn.date).inHours;
    if (hours <= 8) {
      return 96;
    }
    if (hours <= 16) {
      return 82;
    }
    if (hours <= 24) {
      return 70;
    }
    if (hours <= 48) {
      return 52;
    }
    return 34;
  }

  Color _accentForScore(int score) {
    if (score >= 76) {
      return const Color(0xFFEF4444);
    }
    if (score >= 60) {
      return const Color(0xFFF59E0B);
    }
    return const Color(0xFF22C55E);
  }
}
