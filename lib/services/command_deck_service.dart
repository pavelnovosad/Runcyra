// ignore_for_file: unused_import, unused_field
import 'package:flutter/material.dart';

import '../models/adaptive_setup_models.dart';
import '../models/adaptive_alert_models.dart';
import '../models/adaptive_alert_routing_models.dart';
import '../models/action_window_models.dart';
import '../models/autopilot_day_models.dart';
import '../models/challenge_hub_models.dart';
import '../models/completion_loop_models.dart';
import '../models/command_deck_models.dart';
import '../models/confidence_decay_radar_models.dart';
import '../models/confidence_preservation_models.dart';
import '../models/confidence_recovery_eta_models.dart';
import '../models/confidence_envelope_models.dart';
import '../models/counterfactual_coach_models.dart';
import '../models/data_truth_models.dart';
import '../models/decision_validity_horizon_models.dart';
import '../models/decision_drift_guard_models.dart';
import '../models/day_planner_command_models.dart';
import '../models/decision_replay_models.dart';
import '../models/evidence_sufficiency_models.dart';
import '../models/fallback_mode_models.dart';
import '../models/execution_dose_models.dart';
import '../models/forecast_command_models.dart';
import '../models/habit_models.dart';
import '../models/intervention_impact_models.dart';
import '../models/intervention_memory_models.dart';
import '../models/intervention_queue_models.dart';
import '../models/nutrition_command_models.dart';
import '../models/outcome_timeline_models.dart';
import '../models/performance_center_snapshot.dart';
import '../models/plan_acknowledgment_models.dart';
import '../models/pressure_relief_proof_models.dart';
import '../models/protocol_command_models.dart';
import '../models/recovery_delta_proof_models.dart';
import '../models/recommendation_weighting_models.dart';
import '../models/recovery_budget_models.dart';
import '../models/recovery_debt_ledger_models.dart';
import '../models/payback_planner_models.dart';
import '../models/revalidation_cascade_models.dart';
import '../models/revalidation_deferral_models.dart';
import '../models/revalidation_opportunity_cost_models.dart';
import '../models/revalidation_regret_models.dart';
import '../models/revalidation_payload_models.dart';
import '../models/revalidation_roi_models.dart';
import '../models/revalidation_trigger_map_models.dart';
import '../models/signal_acquisition_models.dart';
import '../models/signal_conflict_resolver_models.dart';
import '../models/stress_cost_allocator_models.dart';
import '../models/trust_arbitration_models.dart';
import '../models/rule_engine_models.dart';
import '../models/sleep_command_models.dart';
import '../models/strain_spend_map_models.dart';
import '../models/user_profile.dart';
import '../models/device_signal_command_models.dart';
import '../models/experiment_sprint_models.dart';
import '../models/resource_vault_models.dart';
import '../models/scenario_command_models.dart';
import '../models/weekly_autopilot_models.dart';
import '../models/weekly_os_models.dart';
import '../services/challenges/challenge_hub_service.dart';
import '../services/alerts/action_window_service.dart';
import '../services/alerts/completion_loop_service.dart';
import '../services/alerts/confidence_decay_radar_service.dart';
import '../services/alerts/confidence_preservation_service.dart';
import '../services/alerts/confidence_recovery_eta_service.dart';
import '../services/alerts/confidence_envelope_service.dart';
import '../services/alerts/counterfactual_coach_service.dart';
import '../services/alerts/decision_drift_guard_service.dart';
import '../services/alerts/decision_validity_horizon_service.dart';
import '../services/alerts/evidence_sufficiency_service.dart';
import '../services/alerts/fallback_mode_service.dart';
import '../services/alerts/execution_dose_service.dart';
import '../services/alerts/revalidation_trigger_map_service.dart';
import '../services/autopilot/autopilot_day_service.dart';
import '../services/alerts/adaptive_alert_service.dart';
import '../services/alerts/adaptive_alert_routing_service.dart';
import '../services/alerts/intervention_queue_service.dart';
import '../services/day_planner/day_planner_command_service.dart';
import '../services/truth/data_truth_service.dart';
import '../services/decisions/decision_replay_service.dart';
import '../services/experiment/experiment_sprint_service.dart';
import '../services/forecast/forecast_command_service.dart';
import '../services/habits/habit_service.dart';
import '../services/intervention/intervention_impact_service.dart';
import '../services/alerts/intervention_memory_service.dart';
import '../services/nutrition/nutrition_command_service.dart';
import '../services/outcomes/outcome_timeline_service.dart';
import '../services/performance/performance_center_service.dart';
import '../services/plan_export/plan_acknowledgment_service.dart';
import '../services/alerts/pressure_relief_proof_service.dart';
import '../services/protocol/protocol_command_service.dart';
import '../services/alerts/recovery_delta_proof_service.dart';
import '../services/alerts/recommendation_weighting_service.dart';
import '../services/alerts/recovery_budget_service.dart';
import '../services/alerts/recovery_debt_ledger_service.dart';
import '../services/alerts/payback_planner_service.dart';
import '../services/alerts/revalidation_cascade_service.dart';
import '../services/alerts/revalidation_deferral_service.dart';
import '../services/alerts/revalidation_opportunity_cost_service.dart';
import '../services/alerts/revalidation_regret_service.dart';
import '../services/alerts/revalidation_payload_service.dart';
import '../services/alerts/revalidation_roi_service.dart';
import '../services/alerts/signal_acquisition_service.dart';
import '../services/alerts/signal_conflict_resolver_service.dart';
import '../services/alerts/stress_cost_allocator_service.dart';
import '../services/alerts/trust_arbitration_service.dart';
import '../services/alerts/strain_spend_map_service.dart';
import '../services/resources/resource_vault_service.dart';
import '../services/rules/rule_engine_service.dart';
import '../services/scenario/scenario_command_service.dart';
import '../services/setup/adaptive_setup_service.dart';
import '../services/autopilot/weekly_autopilot_service.dart';
import '../services/weekly/weekly_os_service.dart';
import '../services/wellness/device_signal_command_service.dart';
import '../services/wellness/sleep_command_service.dart';

class CommandDeckService {
  CommandDeckService({
    PerformanceCenterService? performanceService,
    NutritionCommandService? nutritionService,
    SleepCommandService? sleepService,
    HabitService? habitService,
    ChallengeHubService? challengeService,
    ResourceVaultService? resourceVaultService,
    DeviceSignalCommandService? deviceSignalService,
    PlanAcknowledgmentService? planAcknowledgmentService,
    InterventionImpactService? interventionImpactService,
    ExperimentSprintService? experimentSprintService,
    OutcomeTimelineService? outcomeTimelineService,
    DecisionReplayService? decisionReplayService,
    RuleEngineService? ruleEngineService,
    ProtocolCommandService? protocolCommandService,
    ForecastCommandService? forecastCommandService,
    ScenarioCommandService? scenarioCommandService,
    AdaptiveSetupService? adaptiveSetupService,
    DayPlannerCommandService? dayPlannerCommandService,
    WeeklyOsService? weeklyOsService,
    AutopilotDayService? autopilotDayService,
    DataTruthService? dataTruthService,
    WeeklyAutopilotService? weeklyAutopilotService,
    AdaptiveAlertService? adaptiveAlertService,
    AdaptiveAlertRoutingService? adaptiveAlertRoutingService,
    InterventionQueueService? interventionQueueService,
    CompletionLoopService? completionLoopService,
    RecoveryDeltaProofService? recoveryDeltaProofService,
    PressureReliefProofService? pressureReliefProofService,
    InterventionMemoryService? interventionMemoryService,
    RecommendationWeightingService? recommendationWeightingService,
    CounterfactualCoachService? counterfactualCoachService,
    ConfidenceEnvelopeService? confidenceEnvelopeService,
    DecisionDriftGuardService? decisionDriftGuardService,
    ActionWindowService? actionWindowService,
    ExecutionDoseService? executionDoseService,
    RecoveryBudgetService? recoveryBudgetService,
    StrainSpendMapService? strainSpendMapService,
    RecoveryDebtLedgerService? recoveryDebtLedgerService,
    PaybackPlannerService? paybackPlannerService,
    StressCostAllocatorService? stressCostAllocatorService,
    SignalConflictResolverService? signalConflictResolverService,
    TrustArbitrationService? trustArbitrationService,
    EvidenceSufficiencyService? evidenceSufficiencyService,
    FallbackModeService? fallbackModeService,
    SignalAcquisitionService? signalAcquisitionService,
    ConfidenceRecoveryEtaService? confidenceRecoveryEtaService,
    ConfidenceDecayRadarService? confidenceDecayRadarService,
    ConfidencePreservationService? confidencePreservationService,
    DecisionValidityHorizonService? decisionValidityHorizonService,
    RevalidationCascadeService? revalidationCascadeService,
    RevalidationDeferralService? revalidationDeferralService,
    RevalidationOpportunityCostService? revalidationOpportunityCostService,
    RevalidationRegretService? revalidationRegretService,
    RevalidationPayloadService? revalidationPayloadService,
    RevalidationRoiService? revalidationRoiService,
    RevalidationTriggerMapService? revalidationTriggerMapService,
  }) : _performanceService = performanceService ?? PerformanceCenterService(),
       _nutritionService = nutritionService ?? NutritionCommandService(),
       _sleepService = sleepService ?? SleepCommandService(),
       _habitService = habitService ?? HabitService(),
       _challengeService = challengeService ?? ChallengeHubService(),
       _resourceVaultService = resourceVaultService ?? ResourceVaultService(),
       _deviceSignalService =
           deviceSignalService ?? DeviceSignalCommandService(),
       _planAcknowledgmentService =
           planAcknowledgmentService ?? PlanAcknowledgmentService(),
       _interventionImpactService =
           interventionImpactService ?? InterventionImpactService(),
       _experimentSprintService =
           experimentSprintService ?? ExperimentSprintService(),
       _outcomeTimelineService =
           outcomeTimelineService ?? OutcomeTimelineService(),
       _decisionReplayService =
           decisionReplayService ?? DecisionReplayService(),
       _ruleEngineService = ruleEngineService ?? RuleEngineService(),
       _protocolCommandService =
           protocolCommandService ?? ProtocolCommandService(),
       _forecastCommandService =
           forecastCommandService ?? ForecastCommandService(),
       _scenarioCommandService =
           scenarioCommandService ?? ScenarioCommandService(),
       _adaptiveSetupService = adaptiveSetupService ?? AdaptiveSetupService(),
       _dayPlannerCommandService =
           dayPlannerCommandService ?? DayPlannerCommandService(),
       _weeklyOsService = weeklyOsService ?? WeeklyOsService(),
       _autopilotDayService = autopilotDayService ?? AutopilotDayService(),
       _dataTruthService = dataTruthService ?? DataTruthService(),
       _weeklyAutopilotService =
           weeklyAutopilotService ?? WeeklyAutopilotService(),
       _adaptiveAlertService = adaptiveAlertService ?? AdaptiveAlertService(),
       _adaptiveAlertRoutingService =
           adaptiveAlertRoutingService ?? AdaptiveAlertRoutingService(),
       _interventionQueueService =
           interventionQueueService ?? InterventionQueueService(),
       _completionLoopService =
           completionLoopService ?? CompletionLoopService(),
       _recoveryDeltaProofService =
           recoveryDeltaProofService ?? RecoveryDeltaProofService(),
       _pressureReliefProofService =
           pressureReliefProofService ?? PressureReliefProofService(),
       _interventionMemoryService =
           interventionMemoryService ?? InterventionMemoryService(),
       _recommendationWeightingService =
           recommendationWeightingService ?? RecommendationWeightingService(),
       _counterfactualCoachService =
           counterfactualCoachService ?? CounterfactualCoachService(),
       _confidenceEnvelopeService =
           confidenceEnvelopeService ?? ConfidenceEnvelopeService(),
       _decisionDriftGuardService =
           decisionDriftGuardService ?? DecisionDriftGuardService(),
       _actionWindowService = actionWindowService ?? ActionWindowService(),
       _executionDoseService = executionDoseService ?? ExecutionDoseService(),
       _recoveryBudgetService =
           recoveryBudgetService ?? RecoveryBudgetService(),
       _strainSpendMapService =
           strainSpendMapService ?? StrainSpendMapService(),
       _recoveryDebtLedgerService =
           recoveryDebtLedgerService ?? RecoveryDebtLedgerService(),
       _paybackPlannerService =
           paybackPlannerService ?? PaybackPlannerService(),
       _stressCostAllocatorService =
           stressCostAllocatorService ?? StressCostAllocatorService(),
       _signalConflictResolverService =
           signalConflictResolverService ?? SignalConflictResolverService(),
       _trustArbitrationService =
           trustArbitrationService ?? TrustArbitrationService(),
       _evidenceSufficiencyService =
           evidenceSufficiencyService ?? EvidenceSufficiencyService(),
       _fallbackModeService = fallbackModeService ?? FallbackModeService(),
       _signalAcquisitionService =
           signalAcquisitionService ?? SignalAcquisitionService(),
       _confidenceRecoveryEtaService =
           confidenceRecoveryEtaService ?? ConfidenceRecoveryEtaService(),
       _confidenceDecayRadarService =
           confidenceDecayRadarService ?? ConfidenceDecayRadarService(),
       _confidencePreservationService =
           confidencePreservationService ?? ConfidencePreservationService(),
       _decisionValidityHorizonService =
           decisionValidityHorizonService ?? DecisionValidityHorizonService(),
       _revalidationCascadeService =
           revalidationCascadeService ?? RevalidationCascadeService(),
       _revalidationDeferralService =
           revalidationDeferralService ?? RevalidationDeferralService(),
       _revalidationOpportunityCostService =
           revalidationOpportunityCostService ??
           RevalidationOpportunityCostService(),
       _revalidationRegretService =
           revalidationRegretService ?? RevalidationRegretService(),
       _revalidationPayloadService =
           revalidationPayloadService ?? RevalidationPayloadService(),
       _revalidationRoiService =
           revalidationRoiService ?? RevalidationRoiService(),
       _revalidationTriggerMapService =
           revalidationTriggerMapService ?? RevalidationTriggerMapService();

  final PerformanceCenterService _performanceService;
  final NutritionCommandService _nutritionService;
  final SleepCommandService _sleepService;
  final HabitService _habitService;
  final ChallengeHubService _challengeService;
  final ResourceVaultService _resourceVaultService;
  final DeviceSignalCommandService _deviceSignalService;
  final PlanAcknowledgmentService _planAcknowledgmentService;
  final InterventionImpactService _interventionImpactService;
  final ExperimentSprintService _experimentSprintService;
  final OutcomeTimelineService _outcomeTimelineService;
  final DecisionReplayService _decisionReplayService;
  final RuleEngineService _ruleEngineService;
  final ProtocolCommandService _protocolCommandService;
  final ForecastCommandService _forecastCommandService;
  final ScenarioCommandService _scenarioCommandService;
  final AdaptiveSetupService _adaptiveSetupService;
  final DayPlannerCommandService _dayPlannerCommandService;
  final WeeklyOsService _weeklyOsService;
  final AutopilotDayService _autopilotDayService;
  final DataTruthService _dataTruthService;
  final WeeklyAutopilotService _weeklyAutopilotService;
  final AdaptiveAlertService _adaptiveAlertService;
  final AdaptiveAlertRoutingService _adaptiveAlertRoutingService;
  final InterventionQueueService _interventionQueueService;
  final CompletionLoopService _completionLoopService;
  final RecoveryDeltaProofService _recoveryDeltaProofService;
  final PressureReliefProofService _pressureReliefProofService;
  final InterventionMemoryService _interventionMemoryService;
  final RecommendationWeightingService _recommendationWeightingService;
  final CounterfactualCoachService _counterfactualCoachService;
  final ConfidenceEnvelopeService _confidenceEnvelopeService;
  final DecisionDriftGuardService _decisionDriftGuardService;
  final ActionWindowService _actionWindowService;
  final ExecutionDoseService _executionDoseService;
  final RecoveryBudgetService _recoveryBudgetService;
  final StrainSpendMapService _strainSpendMapService;
  final RecoveryDebtLedgerService _recoveryDebtLedgerService;
  final PaybackPlannerService _paybackPlannerService;
  final StressCostAllocatorService _stressCostAllocatorService;
  final SignalConflictResolverService _signalConflictResolverService;
  final TrustArbitrationService _trustArbitrationService;
  final EvidenceSufficiencyService _evidenceSufficiencyService;
  final FallbackModeService _fallbackModeService;
  final SignalAcquisitionService _signalAcquisitionService;
  final ConfidenceRecoveryEtaService _confidenceRecoveryEtaService;
  final ConfidenceDecayRadarService _confidenceDecayRadarService;
  final ConfidencePreservationService _confidencePreservationService;
  final DecisionValidityHorizonService _decisionValidityHorizonService;
  final RevalidationCascadeService _revalidationCascadeService;
  final RevalidationDeferralService _revalidationDeferralService;
  final RevalidationOpportunityCostService _revalidationOpportunityCostService;
  final RevalidationRegretService _revalidationRegretService;
  final RevalidationPayloadService _revalidationPayloadService;
  final RevalidationRoiService _revalidationRoiService;
  final RevalidationTriggerMapService _revalidationTriggerMapService;

  static CommandDeckSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static const Duration _cacheTtl = Duration(minutes: 5);

  /// Clears in-memory snapshot cache.
  static void clearCache() {
    _cachedSnapshot = null;
    _cacheTimestamp = null;
  }

  Future<CommandDeckSnapshot> build({
    required UserProfile profile,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedSnapshot != null && _cacheTimestamp != null) {
      if (DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
        return _cachedSnapshot!;
      }
    }

    final performanceFuture = _safeValue<PerformanceCenterSnapshot?>(
      () => _performanceService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final nutritionFuture = _safeValue<NutritionCommandSnapshot?>(
      () =>
          _nutritionService.build().timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final sleepFuture = _safeValue<SleepCommandSnapshot?>(
      () => _sleepService.build().timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final habitsFuture = _safeValue<HabitsDashboardSnapshot?>(
      () => _habitService.getDashboardSnapshot().timeout(
        const Duration(milliseconds: 2500),
      ),
      orElse: () async => null,
    );
    final challengesFuture = _safeValue<ChallengeHubSnapshot?>(
      () => _challengeService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final deviceSignalsFuture = _safeValue<DeviceSignalSnapshot?>(
      () => _deviceSignalService.build().timeout(
        const Duration(milliseconds: 2500),
      ),
      orElse: () async => null,
    );
    final protocolsFuture = _safeValue<ProtocolCommandSnapshot?>(
      () => _protocolCommandService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final forecastFuture = _safeValue<ForecastCommandSnapshot?>(
      () => _forecastCommandService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final scenariosFuture = _safeValue<ScenarioCommandSnapshot?>(
      () => _scenarioCommandService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final setupFuture = _safeValue<AdaptiveSetupSnapshot?>(
      () => _adaptiveSetupService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final dayPlannerFuture = _safeValue<DayPlannerCommandSnapshot?>(
      () => _dayPlannerCommandService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );
    final weeklyOsFuture = _safeValue<WeeklyOsSnapshot?>(
      () => _weeklyOsService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2500)),
      orElse: () async => null,
    );

    final results = await Future.wait([
      performanceFuture,
      nutritionFuture,
      sleepFuture,
      habitsFuture,
      challengesFuture,
      deviceSignalsFuture,
      protocolsFuture,
      forecastFuture,
      scenariosFuture,
      setupFuture,
      dayPlannerFuture,
      weeklyOsFuture,
    ]);

    final performance = results[0] as PerformanceCenterSnapshot?;
    final nutrition = results[1] as NutritionCommandSnapshot?;
    final sleep = results[2] as SleepCommandSnapshot?;
    final habits = results[3] as HabitsDashboardSnapshot?;
    final challenges = results[4] as ChallengeHubSnapshot?;
    final deviceSignals = results[5] as DeviceSignalSnapshot?;
    final protocols = results[6] as ProtocolCommandSnapshot?;
    final forecast = results[7] as ForecastCommandSnapshot?;
    final scenarios = results[8] as ScenarioCommandSnapshot?;
    final setup = results[9] as AdaptiveSetupSnapshot?;
    final dayPlanner = results[10] as DayPlannerCommandSnapshot?;
    final weeklyOs = results[11] as WeeklyOsSnapshot?;

    final readinessScore = performance?.edgeScore ?? 75;
    final fuelScore = nutrition?.fuelScore ?? 70;
    final protectionScore = sleep?.nextDayProtectionScore ?? 72;
    final habitsScore = ((habits?.completionRate ?? 0.70) * 100).round();
    final challengeScore = challenges?.momentumScore ?? 68;
    final deviceScore = deviceSignals?.commandScore ?? 74;
    final protocolScore = protocols?.commandScore ?? 76;
    final forecastScore = forecast?.forecastScore ?? 72;
    final scenarioScore = scenarios?.scenarioScore ?? 70;
    final setupScore = setup?.setupScore ?? 80;
    final plannerScore = dayPlanner?.plannerScore ?? 75;
    final weekScore = weeklyOs?.weekScore ?? 73;

    final deckScore =
        ((readinessScore * 0.20) +
                (fuelScore * 0.15) +
                (protectionScore * 0.15) +
                (habitsScore * 0.12) +
                (challengeScore * 0.08) +
                (protocolScore * 0.06) +
                (forecastScore * 0.06) +
                (scenarioScore * 0.05) +
                (setupScore * 0.05) +
                (plannerScore * 0.04) +
                (weekScore * 0.04))
            .round()
            .clamp(0, 100);

    final metrics = <CommandDeckMetric>[
      CommandDeckMetric(
        label: 'Recovery edge',
        value: '$readinessScore',
        unit: '/100',
        status: performance?.edgeLabel ?? 'Stabilní',
        progress: readinessScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
      CommandDeckMetric(
        label: 'Fuel readiness',
        value: '$fuelScore',
        unit: '/100',
        status: nutrition?.fuelLabel ?? 'Optimální',
        progress: fuelScore / 100,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckMetric(
        label: 'Tomorrow protection',
        value: '$protectionScore',
        unit: '/100',
        status: sleep?.sleepLabel ?? 'Chráněno',
        progress: protectionScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      CommandDeckMetric(
        label: 'Protocol mode',
        value: '$protocolScore',
        unit: '/100',
        status: protocols?.commandLabel ?? 'Aktivní',
        progress: protocolScore / 100,
        accent: const Color(0xFF14B8A6),
      ),
      CommandDeckMetric(
        label: '3-day forecast',
        value: '$forecastScore',
        unit: '/100',
        status: forecast?.forecastLabel ?? 'Příznivá',
        progress: forecastScore / 100,
        accent: const Color(0xFF06B6D4),
      ),
      CommandDeckMetric(
        label: 'Scenario prep',
        value: '$scenarioScore',
        unit: '/100',
        status: scenarios?.scenarioLabel ?? 'Připraveno',
        progress: scenarioScore / 100,
        accent: const Color(0xFF0EA5E9),
      ),
      CommandDeckMetric(
        label: 'Adaptive setup',
        value: '$setupScore',
        unit: '/100',
        status: setup?.setupLabel ?? 'Kalibrováno',
        progress: setupScore / 100,
        accent: const Color(0xFF10B981),
      ),
      CommandDeckMetric(
        label: 'Day execution',
        value: '$plannerScore',
        unit: '/100',
        status: dayPlanner?.plannerLabel ?? 'V plánu',
        progress: plannerScore / 100,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckMetric(
        label: 'Week rhythm',
        value: '$weekScore',
        unit: '/100',
        status: weeklyOs?.weekLabel ?? 'Rovnoměrný',
        progress: weekScore / 100,
        accent: const Color(0xFF34D399),
      ),
      CommandDeckMetric(
        label: 'Signal trust',
        value: '$deviceScore',
        unit: '/100',
        status: deviceSignals?.commandLabel ?? 'Důvěryhodný',
        progress: deviceScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];

    final priorityCards = _buildPriorityCards(
      performance: performance,
      nutrition: nutrition,
      sleep: sleep,
      habits: habits,
      challenges: challenges,
      protocols: protocols,
      forecast: forecast,
      scenarios: scenarios,
      setup: setup,
      dayPlanner: dayPlanner,
      weeklyOs: weeklyOs,
      deviceSignals: deviceSignals,
    );

    final snapshot = CommandDeckSnapshot(
      deckScore: deckScore,
      deckLabel: deckScore >= 82
          ? 'Command Deck Locked'
          : deckScore >= 66
          ? 'Command Deck Active'
          : 'Command Deck Needs Attention',
      deckSummary:
          'This layer is stronger than a basic dashboard because it compresses multiple command systems into one decision surface and makes the next best move obvious.',
      metrics: metrics,
      priorityCards: priorityCards,
    );

    _cachedSnapshot = snapshot;
    _cacheTimestamp = DateTime.now();
    return snapshot;
  }

  Future<CommandDeckSnapshot> buildLite({required UserProfile profile}) async {
    if (_cachedSnapshot != null) {
      return _cachedSnapshot!;
    }

    final performance = await _safeValue(
      () => _performanceService
          .build(profile: profile)
          .timeout(const Duration(milliseconds: 2000)),
      orElse: () async => null,
    );
    final nutrition = await _safeValue(
      () =>
          _nutritionService.build().timeout(const Duration(milliseconds: 2000)),
      orElse: () async => null,
    );
    final sleep = await _safeValue(
      () => _sleepService.build().timeout(const Duration(milliseconds: 2000)),
      orElse: () async => null,
    );
    final habits = await _safeValue(
      () => _habitService.getDashboardSnapshot().timeout(
        const Duration(milliseconds: 2000),
      ),
      orElse: () async => null,
    );
    final deviceSignals = await _safeValue(
      () => _deviceSignalService.build().timeout(
        const Duration(milliseconds: 2000),
      ),
      orElse: () async => null,
    );

    final readinessScore = performance?.edgeScore ?? 58;
    final fuelScore = nutrition?.fuelScore ?? 55;
    final protectionScore = sleep?.nextDayProtectionScore ?? 57;
    final habitsScore = ((habits?.completionRate ?? 0.52) * 100).round();
    final deviceScore = deviceSignals?.commandScore ?? 60;

    final deckScore =
        ((readinessScore * 0.28) +
                (fuelScore * 0.22) +
                (protectionScore * 0.22) +
                (habitsScore * 0.14) +
                (deviceScore * 0.14))
            .round()
            .clamp(0, 100);

    final metrics = <CommandDeckMetric>[
      CommandDeckMetric(
        label: 'Recovery edge',
        value: '$readinessScore',
        unit: '/100',
        status: performance?.edgeLabel ?? 'Limited data',
        progress: readinessScore / 100,
        accent: const Color(0xFF38BDF8),
      ),
      CommandDeckMetric(
        label: 'Fuel readiness',
        value: '$fuelScore',
        unit: '/100',
        status: nutrition?.fuelLabel ?? 'Limited data',
        progress: fuelScore / 100,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckMetric(
        label: 'Tomorrow protection',
        value: '$protectionScore',
        unit: '/100',
        status: sleep?.sleepLabel ?? 'Limited data',
        progress: protectionScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
      CommandDeckMetric(
        label: 'Signal trust',
        value: '$deviceScore',
        unit: '/100',
        status: deviceSignals?.commandLabel ?? 'Fallback mode',
        progress: deviceScore / 100,
        accent: const Color(0xFFF59E0B),
      ),
    ];

    final priorityCards = <CommandDeckActionCard>[
      CommandDeckActionCard(
        id: 'performance',
        title: 'Performance Lab',
        headline: performance?.edgeSummary ?? 'Recovery and training edge',
        summary:
            'This is the most reliable place to start when the full deck cannot resolve every secondary command layer.',
        priorityLabel: readinessScore < 70 ? 'Open first' : 'Ready',
        progressLabel: '$readinessScore/100 edge',
        progress: readinessScore / 100,
        icon: Icons.speed_rounded,
        accent: const Color(0xFF38BDF8),
      ),
      CommandDeckActionCard(
        id: 'sleep',
        title: 'Sleep Command',
        headline: sleep?.sleepSummary ?? 'Protect tonight to protect tomorrow.',
        summary:
            'Sleep remains available because it is one of the highest-leverage command layers in the system.',
        priorityLabel: protectionScore < 70 ? 'Protect tonight' : 'Stable',
        progressLabel: '$protectionScore/100 protected',
        progress: protectionScore / 100,
        icon: Icons.bedtime_rounded,
        accent: const Color(0xFF8B5CF6),
      ),
      CommandDeckActionCard(
        id: 'nutrition',
        title: 'Nutrition Command',
        headline:
            nutrition?.fuelSummary ??
            'Fuel, hydration, and timing support the day.',
        summary:
            'Fuel guidance stays exposed even in limited mode so the day still has a clear operating surface.',
        priorityLabel: fuelScore < 70 ? 'Fuel gap' : 'On track',
        progressLabel: '$fuelScore/100 ready',
        progress: fuelScore / 100,
        icon: Icons.restaurant_rounded,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckActionCard(
        id: 'habits',
        title: 'Habits Command',
        headline:
            '${habits?.activeStreaks ?? 0} live streaks • $habitsScore% closure',
        summary:
            'If some advanced services fail, habits still provide a dependable control surface for staying on track.',
        priorityLabel: habitsScore < 70 ? 'Close the day' : 'Solid',
        progressLabel: '${habits?.activeStreaks ?? 0} live streaks',
        progress: habitsScore / 100,
        icon: Icons.checklist_rounded,
        accent: const Color(0xFFAA00FF),
      ),
    ];

    return CommandDeckSnapshot(
      deckScore: deckScore,
      deckLabel: 'Command Deck Limited Mode',
      deckSummary:
          'Some command layers are temporarily unavailable, but the deck is still loading the most reliable operating surfaces.',
      metrics: metrics,
      priorityCards: priorityCards,
    );
  }

  Future<T> _safeValue<T>(
    Future<T> Function() load, {
    required Future<T> Function() orElse,
  }) async {
    try {
      return await load();
    } catch (_) {
      return orElse();
    }
  }

  List<CommandDeckActionCard> _buildPriorityCards({
    PerformanceCenterSnapshot? performance,
    NutritionCommandSnapshot? nutrition,
    SleepCommandSnapshot? sleep,
    HabitsDashboardSnapshot? habits,
    ChallengeHubSnapshot? challenges,
    ProtocolCommandSnapshot? protocols,
    ForecastCommandSnapshot? forecast,
    ScenarioCommandSnapshot? scenarios,
    AdaptiveSetupSnapshot? setup,
    DayPlannerCommandSnapshot? dayPlanner,
    WeeklyOsSnapshot? weeklyOs,
    DeviceSignalSnapshot? deviceSignals,
  }) {
    final readinessScore = performance?.edgeScore ?? 75;
    final fuelScore = nutrition?.fuelScore ?? 70;
    final protectionScore = sleep?.nextDayProtectionScore ?? 72;
    final habitsScore = ((habits?.completionRate ?? 0.70) * 100).round();
    final challengeScore = challenges?.momentumScore ?? 68;
    final protocolScore = protocols?.commandScore ?? 76;
    final forecastScore = forecast?.forecastScore ?? 72;
    final scenarioScore = scenarios?.scenarioScore ?? 70;
    final setupScore = setup?.setupScore ?? 80;
    final plannerScore = dayPlanner?.plannerScore ?? 75;
    final weekScore = weeklyOs?.weekScore ?? 73;
    final deviceScore = deviceSignals?.commandScore ?? 74;

    final cards = <CommandDeckActionCard>[
      CommandDeckActionCard(
        id: 'performance',
        title: 'Performance Lab',
        headline: performance?.callouts.isNotEmpty == true
            ? performance!.callouts.first.title
            : (performance?.edgeSummary ?? 'Recovery and training edge'),
        summary:
            'The lab is the fastest way to understand training pressure, energy friction, and confidence in the full system.',
        priorityLabel: readinessScore < 70 ? 'Open first' : 'Ready',
        progressLabel: '$readinessScore/100 edge',
        progress: readinessScore / 100,
        icon: Icons.speed_rounded,
        accent: const Color(0xFF38BDF8),
      ),
      CommandDeckActionCard(
        id: 'sleep',
        title: 'Sleep Command',
        headline: sleep?.protectionCards.isNotEmpty == true
            ? sleep!.protectionCards.first.title
            : (sleep?.sleepSummary ?? 'Protect tonight to protect tomorrow.'),
        summary:
            'Sleep is elevated from a report into a protective planning surface for the next day.',
        priorityLabel: protectionScore < 72 ? 'Protect tonight' : 'Stable',
        progressLabel: '$protectionScore/100 protected',
        progress: protectionScore / 100,
        icon: Icons.bedtime_rounded,
        accent: const Color(0xFF8B5CF6),
      ),
      CommandDeckActionCard(
        id: 'nutrition',
        title: 'Nutrition Command',
        headline: nutrition?.timingWindows.isNotEmpty == true
            ? nutrition!.timingWindows.first.title
            : (nutrition?.fuelSummary ??
                  'Fuel, hydration, and timing support the day.'),
        summary:
            'Fuel guidance becomes operational when timing, hydration, and weekly compliance are visible together.',
        priorityLabel: fuelScore < 70 ? 'Fuel gap' : 'On track',
        progressLabel: '$fuelScore/100 ready',
        progress: fuelScore / 100,
        icon: Icons.restaurant_rounded,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckActionCard(
        id: 'habits',
        title: 'Habits Command',
        headline: '$habitsScore% day closure',
        summary:
            'Habits remain valuable because they sit next to readiness and challenge pressure, not in a separate utility screen.',
        priorityLabel: habitsScore < 75 ? 'Close the day' : 'Solid',
        progressLabel: '${habits?.activeStreaks ?? 0} live streaks',
        progress: (habitsScore / 100).clamp(0.0, 1.0),
        icon: Icons.checklist_rounded,
        accent: const Color(0xFFAA00FF),
      ),
      CommandDeckActionCard(
        id: 'challenges',
        title: 'Challenge Forge',
        headline: challenges?.squadBattles.isNotEmpty == true
            ? challenges!.squadBattles.first.leadLabel
            : (challenges?.momentumLabel ??
                  'Squad and personal missions active'),
        summary:
            'Custom forged missions and squad battles turn challenge pressure into a real retention loop.',
        priorityLabel: challengeScore < 68 ? 'Build momentum' : 'Hot',
        progressLabel: '$challengeScore/100 momentum',
        progress: challengeScore / 100,
        icon: Icons.emoji_events_rounded,
        accent: const Color(0xFFF97316),
      ),
      CommandDeckActionCard(
        id: 'protocols',
        title: 'Protocol Command',
        headline:
            protocols?.activeProtocol?.title ??
            (protocols?.protocols.isNotEmpty == true
                ? protocols!.protocols.first.triggerReason
                : (protocols?.commandSummary ?? 'Operating sequences ready')),
        summary:
            'Operating modes turn sleep, fuel, load, and consistency into short executable sequences instead of scattered advice.',
        priorityLabel: protocols?.activeProtocol != null
            ? 'Active mode'
            : 'Mode ready',
        progressLabel: '$protocolScore/100',
        progress: protocolScore / 100,
        icon: Icons.alt_route_rounded,
        accent: const Color(0xFF14B8A6),
      ),
      CommandDeckActionCard(
        id: 'forecast',
        title: 'Forecast Command',
        headline: forecast?.horizons.isNotEmpty == true
            ? forecast!.horizons.first.priorityAction
            : (forecast?.forecastSummary ??
                  'A 72-hour trajectory view of athlete momentum.'),
        summary:
            'A 72-hour trajectory view makes the app proactive by showing where today’s choices are likely to bend the next few days.',
        priorityLabel: forecastScore < 68 ? 'Bend ahead' : 'Clear line',
        progressLabel: '$forecastScore/100 outlook',
        progress: forecastScore / 100,
        icon: Icons.timeline_rounded,
        accent: const Color(0xFF06B6D4),
      ),
      CommandDeckActionCard(
        id: 'scenarios',
        title: 'Scenario Planner',
        headline: scenarios?.scenarios.isNotEmpty == true
            ? scenarios!.scenarios.first.forecastEffect
            : (scenarios?.scenarioSummary ??
                  'Pre-built travel, race week, and reset logic.'),
        summary:
            'Pre-built travel, race week, and reset logic helps the user prepare for hard days before they become recovery problems.',
        priorityLabel: scenarioScore < 66 ? 'Prepare now' : 'Scenarios ready',
        progressLabel: '$scenarioScore/100 prep',
        progress: scenarioScore / 100,
        icon: Icons.alt_route_rounded,
        accent: const Color(0xFF0EA5E9),
      ),
      CommandDeckActionCard(
        id: 'setup',
        title: 'Adaptive Setup',
        headline: setup?.primaryLane.title ?? 'Primary configuration lane',
        summary:
            'Adaptive setup turns onboarding into a first working stack, so the user knows what to start with instead of browsing the whole system.',
        priorityLabel: setupScore < 68 ? 'Stack first' : 'Ready',
        progressLabel: '$setupScore/100 setup',
        progress: setupScore / 100,
        icon: Icons.tune_rounded,
        accent: const Color(0xFF10B981),
      ),
      CommandDeckActionCard(
        id: 'day_planner',
        title: 'Day Planner Command',
        headline: dayPlanner?.timeline.isNotEmpty == true
            ? dayPlanner!.timeline.first.intent
            : (dayPlanner?.plannerSummary ?? 'Executable daily plan'),
        summary:
            'The daily planner organizes workouts, meals, recovery, and cognitive demands into clear execution blocks.',
        priorityLabel: plannerScore < 70 ? 'Plan pending' : 'Structured',
        progressLabel: '$plannerScore/100 execution',
        progress: plannerScore / 100,
        icon: Icons.today_rounded,
        accent: const Color(0xFF22C55E),
      ),
      CommandDeckActionCard(
        id: 'weekly_os',
        title: 'Weekly OS',
        headline: weeklyOs?.rhythm.isNotEmpty == true
            ? weeklyOs!.rhythm.first.modeLabel
            : (weeklyOs?.weekSummary ?? 'Weekly push-build-reset rhythm'),
        summary:
            'The weekly operating system turns a pile of days into a push-build-protect-reset rhythm the body can actually absorb.',
        priorityLabel: weekScore < 68
            ? 'Structure the week'
            : 'Week rhythm ready',
        progressLabel: '$weekScore/100 week',
        progress: weekScore / 100,
        icon: Icons.view_week_rounded,
        accent: const Color(0xFF34D399),
      ),
      CommandDeckActionCard(
        id: 'signals',
        title: 'Device Signal',
        headline: deviceSignals?.recommendations.isNotEmpty == true
            ? deviceSignals!.recommendations.first.title
            : (deviceSignals?.commandSummary ?? 'Sensor fidelity and sync'),
        summary:
            'The app surfaces data quality explicitly, which makes every other command surface more trustworthy.',
        priorityLabel: deviceScore < 72 ? 'Upgrade ingest' : 'Strong',
        progressLabel: '$deviceScore/100 trust',
        progress: deviceScore / 100,
        icon: Icons.radar_rounded,
        accent: const Color(0xFFF59E0B),
      ),
    ];

    cards.sort((a, b) => b.progress.compareTo(a.progress));
    return cards;
  }
}
