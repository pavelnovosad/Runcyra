import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../localization/app_locale_controller.dart';

import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/adaptive_plan_companion_service.dart';
import '../../services/training/live_interval_controller.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/training_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_stepper_scope.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../widgets/cyra/cyra.dart';
import '../map/map_screen.dart';
import '../map/mapy_route_planner_screen.dart';
import 'activity_recording_screen.dart';
import '../../models/user_profile.dart';
import '../../services/push_notification_handler.dart';
import '../../services/notifications/notification_preferences_service.dart';

part 'training_plan_insights_part.dart';
part 'training_plan_painters_part.dart';

class _CoachWorkspaceInputs {
  final CoachAthleteProfile profile;
  final CoachConnectedSnapshot snapshot;
  final CoachWeek rollingWeek;
  final WeeklyPlan? rollingPlan;
  final CoachDailyCheckIn? dailyCheckIn;
  final CoachTodayRecommendation recommendation;
  final CoachWeekExecutionSummary? weekSummary;

  const _CoachWorkspaceInputs({
    required this.profile,
    required this.snapshot,
    required this.rollingWeek,
    required this.rollingPlan,
    required this.dailyCheckIn,
    required this.recommendation,
    required this.weekSummary,
  });
}

class TrainingPlanScreen extends StatefulWidget {
  final int refreshRevision;

  const TrainingPlanScreen({super.key, this.refreshRevision = 0});

  @override
  State<TrainingPlanScreen> createState() => _TrainingPlanScreenState();
}

class _TrainingPlanScreenState extends State<TrainingPlanScreen> {
  void _setPlanState(VoidCallback fn) => setState(fn);

  final TrainingPlanService _planService = TrainingPlanService();
  final TrainingService _trainingService = TrainingService();
  final PageController _coachDeckController = PageController(
    viewportFraction: 0.82,
  );
  final PageController _coachWorkoutDeckController = PageController(
    viewportFraction: 0.82,
  );

  CoachAthleteProfile? _profile;
  CoachPlanBlueprint? _coachPlan;
  CoachConnectedSnapshot? _connectedSnapshot;
  WeeklyPlan? _syncedWeek;
  List<WeeklyPlan> _historicalPlans = const [];
  final Set<String> _expandedBlueprintSections = {'Athlete setup'};
  CoachDailyCheckIn? _dailyCheckIn;
  CoachTodayRecommendation? _coachTodayRecommendation;
  CoachWeekExecutionSummary? _weekExecutionSummary;
  List<String> _coachDebrief = const [];
  CoachRaceStrategy? _raceStrategy;
  CoachSeasonRoadmap? _seasonRoadmap;
  CoachNutritionIntervention? _nutritionIntervention;
  CoachRecoveryProtocol? _recoveryProtocol;
  CoachTransparencySnapshot? _transparencySnapshot;
  List<CoachFallbackOption> _fallbackOptions = const [];
  List<CoachRiskAlert> _riskAlerts = const [];
  List<CoachPriorityItem> _priorityStack = const [];
  CoachProgressSnapshot? _progressSnapshot;
  CoachExecutionRobustness? _executionRobustness;
  List<CoachHabitItem> _habitPlan = const [];
  List<CoachMicroLesson> _microLessons = const [];
  List<CoachSuccessMarker> _successMarkers = const [];
  List<CoachDecisionWindow> _decisionWindows = const [];
  CoachTomorrowPreview? _tomorrowPreview;
  List<CoachScenarioRule> _scenarioRules = const [];
  CoachTrendSnapshot? _trendSnapshot;
  CoachDataAudit? _dataAudit;
  List<CoachLoggingPriority> _loggingPriorities = const [];
  CoachReplanWatch? _replanWatch;
  List<CoachAdaptationOpportunity> _adaptationOpportunities = const [];
  CoachPlanStability? _planStability;
  CoachWeeklyStrategyMemo? _weeklyStrategyMemo;
  List<CoachPhaseGuardrail> _phaseGuardrails = const [];
  CoachRaceReadinessSnapshot? _raceReadinessSnapshot;
  CoachFreshnessBudget? _freshnessBudget;
  List<CoachKeySessionMapEntry> _keySessionMap = const [];
  CoachLoadDistributionSnapshot? _loadDistributionSnapshot;
  CoachConfidencePulse? _confidencePulse;
  CoachRecoveryLadder? _recoveryLadder;
  CoachSupportPressureSnapshot? _supportPressureSnapshot;
  List<CoachFrictionMapItem> _frictionMap = const [];
  CoachConsistencyRescueSnapshot? _consistencyRescueSnapshot;
  List<CoachAutopilotCue> _autopilotCues = const [];
  CoachBlockMomentumSnapshot? _blockMomentumSnapshot;
  List<CoachBenchmarkGap> _benchmarkGaps = const [];
  List<CoachNextBestAction> _nextBestActions = const [];
  CoachDecisionDebtSnapshot? _decisionDebtSnapshot;
  List<CoachSessionCostItem> _sessionCostMap = const [];
  CoachTaperShield? _taperShield;
  CoachComplianceForecast? _complianceForecast;
  List<CoachSignalBlindSpot> _signalBlindSpots = const [];
  CoachOperatingMode? _operatingMode;
  CoachAdaptationScorecard? _adaptationScorecard;
  CoachMicroCycleVerdict? _microCycleVerdict;
  CoachStressBalanceSnapshot? _stressBalanceSnapshot;
  CoachFocusLadder? _focusLadder;
  List<CoachReadinessWindow> _readinessWindows = const [];
  CoachBlockNarrative? _blockNarrative;
  CoachStimulusCoverage? _stimulusCoverage;
  CoachDurabilityWatch? _durabilityWatch;
  CoachContradictionCheck? _contradictionCheck;
  CoachRecoveryConfidence? _recoveryConfidence;
  CoachExecutionSimplicity? _executionSimplicity;
  CoachEventProximityPressure? _eventProximityPressure;
  CoachPhaseExitCriteria? _phaseExitCriteria;
  CoachLoadHonestyCheck? _loadHonestyCheck;
  CoachTrustSummary? _trustSummary;
  CoachFailureModeRadar? _failureModeRadar;
  CoachRaceExecutionConfidence? _raceExecutionConfidence;
  CoachDecisionDigest? _decisionDigest;
  CoachResourceAllocation? _resourceAllocation;
  CoachWeekVolatility? _weekVolatility;
  CoachTrainingIdentity? _trainingIdentity;
  CoachMinimumEffectiveWeek? _minimumEffectiveWeek;
  CoachReadinessDecayRisk? _readinessDecayRisk;
  CoachStrategicPatience? _strategicPatience;
  CoachReplanConfidence? _replanConfidence;
  CoachPhaseFit? _phaseFit;
  CoachSupportBottleneck? _supportBottleneck;
  CoachCostOfAggression? _costOfAggression;
  CoachConsistencyEconomics? _consistencyEconomics;
  CoachGoalPressureAlignment? _goalPressureAlignment;
  PlanLifeModeState _lifeModeState = PlanLifeModeState.normal();
  PaceInsightRecommendation? _paceInsight;
  int _appliedPaceDeltaSecPerKm = 0;
  int? _dismissedPaceDeltaSecPerKm;
  _CoachWorkspaceInputs? _secondaryCoachInputs;
  final Set<int> _computedCoachStackGroups = <int>{};
  bool _isLoading = true;
  int _workspaceLoadGeneration = 0;
  int _coachWorkoutDeckBucketIndex = 1;
  int _coachWorkoutDeckCurrentIndex = 0;
  bool _coachDeckFocused = false;
  int _selectedCoachStackIndex = 0;
  int _currentTab = 0;
  DateTime? _selectedTimelineDate;

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _loadCoachWorkspace();
  }

  @override
  void didUpdateWidget(covariant TrainingPlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      unawaited(_loadCoachWorkspace());
    }
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _coachDeckController.dispose();
    _coachWorkoutDeckController.dispose();
    super.dispose();
  }

  Future<void> _loadCoachWorkspace({bool silent = false}) async {
    final generation = ++_workspaceLoadGeneration;
    if (mounted && !silent) {
      setState(() => _isLoading = true);
    }
    final anchorWeekStart = _mondayOf(DateTime.now());
    final profileFuture = _planService.getCoachProfile();
    final recentSessionsFuture = _recentSessions();
    final historicalPlansFuture = _planService.getAllWeeklyPlans();
    final lifeModeStateFuture = AdaptivePlanCompanionService.instance
        .getLifeMode();

    final recentSessions = await recentSessionsFuture;
    final snapshotFuture = _planService.buildConnectedSnapshot(recentSessions);
    final profile = await profileFuture;
    final historicalPlans = await historicalPlansFuture;
    final snapshot = await snapshotFuture;
    final lifeModeState = await lifeModeStateFuture;
    final syncedWeek = historicalPlans
        .where((plan) => _sameDay(plan.weekStartDate, anchorWeekStart))
        .firstOrNull;

    if (!mounted || generation != _workspaceLoadGeneration) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || generation != _workspaceLoadGeneration) return;

    final rawCoachPlan = await _planService.buildCoachPlanAsync(
      profile: profile,
      recentSessions: recentSessions,
      weeklyPlans: historicalPlans,
      snapshot: snapshot,
      weekStart: anchorWeekStart,
    );
    if (!mounted || generation != _workspaceLoadGeneration) return;
    final lifeModeCoachPlan = AdaptivePlanCompanionService.instance
        .applyLifeModeToCoachPlan(rawCoachPlan, lifeModeState);
    final coachPlan = _planService.reconcileCoachPlanWithWeeklyPlans(
      coachPlan: lifeModeCoachPlan,
      weeklyPlans: historicalPlans,
    );
    final anchorCoachWeek = _planService.coachWeekForDate(
      coachPlan,
      DateTime.now(),
    );
    final focusDate = _focusDateForWeek(
      anchorCoachWeek ?? coachPlan.weeks.first,
    );
    final rollingWeek = _planService.buildRollingCoachWeek(
      coachPlan: coachPlan,
      focusDate: focusDate,
      fallbackWeek: anchorCoachWeek,
    );
    final dailyCheckInFuture = _planService.getCoachCheckIn(focusDate);
    final appliedPaceDeltaFuture = AdaptivePlanCompanionService.instance
        .getAppliedPaceDeltaSecPerKm();
    final dismissedPaceDeltaFuture = AdaptivePlanCompanionService.instance
        .getDismissedPaceDeltaSecPerKm();
    final dailyCheckIn = await dailyCheckInFuture;
    final coachTodayRecommendation = _planService.buildCoachTodayRecommendation(
      profile: coachPlan.profile,
      snapshot: snapshot,
      coachWeek: rollingWeek,
      focusDate: focusDate,
      checkIn: dailyCheckIn,
    );
    final rollingPlan = _planService.buildRollingExecutionPlan(
      rollingWeek: rollingWeek,
      historicalPlans: historicalPlans,
    );
    final weekExecutionSummary = _planService.buildWeekExecutionSummary(
      rollingPlan,
    );
    final secondaryInputs = _CoachWorkspaceInputs(
      profile: profile,
      snapshot: snapshot,
      rollingWeek: rollingWeek,
      rollingPlan: rollingPlan,
      dailyCheckIn: dailyCheckIn,
      recommendation: coachTodayRecommendation,
      weekSummary: weekExecutionSummary,
    );

    final paceInsight = AdaptivePlanCompanionService.instance
        .evaluatePaceInsights(recentSessions);
    final appliedPaceDelta = await appliedPaceDeltaFuture;
    final dismissedPaceDelta = await dismissedPaceDeltaFuture;
    var adaptedSyncedWeek = syncedWeek != null
        ? AdaptivePlanCompanionService.instance.applyLifeModeToWeekPlan(
            syncedWeek,
            lifeModeState,
          )
        : null;
    if (adaptedSyncedWeek != null && appliedPaceDelta != 0) {
      adaptedSyncedWeek = AdaptivePlanCompanionService.instance
          .applyPaceDeltaToWeekPlan(adaptedSyncedWeek, appliedPaceDelta);
    }

    if (!mounted || generation != _workspaceLoadGeneration) return;
    setState(() {
      _profile = profile;
      _coachPlan = coachPlan;
      _connectedSnapshot = snapshot;
      _syncedWeek = adaptedSyncedWeek;
      _lifeModeState = lifeModeState;
      _paceInsight = paceInsight;
      _appliedPaceDeltaSecPerKm = appliedPaceDelta;
      _dismissedPaceDeltaSecPerKm = dismissedPaceDelta;
      _historicalPlans = historicalPlans;
      _dailyCheckIn = dailyCheckIn;
      _coachTodayRecommendation = coachTodayRecommendation;
      _weekExecutionSummary = weekExecutionSummary;
      _secondaryCoachInputs = secondaryInputs;
      _computedCoachStackGroups.clear();
      _isLoading = false;
    });
    if (_currentTab == 2) {
      _scheduleSecondaryCoachModelsComputation();
    }
  }

  bool _secondaryComputeScheduled = false;

  void _scheduleSecondaryCoachModelsComputation() {
    final targetGroup = _selectedCoachStackIndex;
    if (_computedCoachStackGroups.contains(targetGroup) ||
        _secondaryComputeScheduled) {
      return;
    }
    _secondaryComputeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _secondaryComputeScheduled = false;
      if (!mounted || _currentTab != 2) return;
      final groupNow = _selectedCoachStackIndex;
      if (_computedCoachStackGroups.contains(groupNow)) return;
      setState(() => _ensureCoachStackGroupComputed(groupNow));
    });
  }

  void _ensureCoachStackGroupComputed(int groupIndex) {
    if (_computedCoachStackGroups.contains(groupIndex)) return;
    final inputs = _secondaryCoachInputs;
    if (inputs == null) return;
    _computedCoachStackGroups.add(groupIndex);

    final profile = inputs.profile;
    final snapshot = inputs.snapshot;
    final rollingWeek = inputs.rollingWeek;
    final rollingPlan = inputs.rollingPlan;
    final dailyCheckIn = inputs.dailyCheckIn;
    final coachTodayRecommendation = inputs.recommendation;
    final weekExecutionSummary = inputs.weekSummary;

    switch (groupIndex) {
      case 0:
        final trendSnapshot = _planService.buildTrendSnapshot(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final dataAudit = _planService.buildDataAudit(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final loggingPriorities = _planService.buildLoggingPriorities(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          audit: dataAudit,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        _trendSnapshot = trendSnapshot;
        _dataAudit = dataAudit;
        _loggingPriorities = loggingPriorities;
        break;
      case 1:
        final replanWatch = _planService.buildReplanWatch(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          coachWeek: rollingWeek,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final planStability = _planService.buildPlanStability(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          replanWatch: replanWatch,
        );
        final weeklyStrategyMemo = _planService.buildWeeklyStrategyMemo(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final phaseGuardrails = _planService.buildPhaseGuardrails(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
        );
        final blockMomentumSnapshot = _planService.buildBlockMomentumSnapshot(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final microCycleVerdict = _planService.buildMicroCycleVerdict(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final blockNarrative = _planService.buildBlockNarrative(
          profile: profile,
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final phaseExitCriteria = _planService.buildPhaseExitCriteria(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final weekVolatility = _planService.buildWeekVolatility(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final replanConfidence = _planService.buildReplanConfidence(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          replanWatch: replanWatch,
          checkIn: dailyCheckIn,
        );
        final phaseFit = _planService.buildPhaseFit(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        _replanWatch = replanWatch;
        _planStability = planStability;
        _weeklyStrategyMemo = weeklyStrategyMemo;
        _phaseGuardrails = phaseGuardrails;
        _blockMomentumSnapshot = blockMomentumSnapshot;
        _microCycleVerdict = microCycleVerdict;
        _blockNarrative = blockNarrative;
        _phaseExitCriteria = phaseExitCriteria;
        _weekVolatility = weekVolatility;
        _replanConfidence = replanConfidence;
        _phaseFit = phaseFit;
        break;
      case 2:
        final recoveryProtocol = _planService.buildRecoveryProtocol(
          recommendation: coachTodayRecommendation,
          snapshot: snapshot,
          checkIn: dailyCheckIn,
        );
        final raceReadinessSnapshot = _planService.buildRaceReadinessSnapshot(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final freshnessBudget = _planService.buildFreshnessBudget(
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final confidencePulse = _planService.buildConfidencePulse(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final recoveryLadder = _planService.buildRecoveryLadder(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          coachWeek: rollingWeek,
          weekSummary: weekExecutionSummary,
        );
        final stressBalanceSnapshot = _planService.buildStressBalanceSnapshot(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final readinessWindows = _planService.buildReadinessWindows(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
        );
        final durabilityWatch = _planService.buildDurabilityWatch(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final recoveryConfidence = _planService.buildRecoveryConfidence(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final loadHonestyCheck = _planService.buildLoadHonestyCheck(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
        );
        final readinessDecayRisk = _planService.buildReadinessDecayRisk(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        _recoveryProtocol = recoveryProtocol;
        _raceReadinessSnapshot = raceReadinessSnapshot;
        _freshnessBudget = freshnessBudget;
        _confidencePulse = confidencePulse;
        _recoveryLadder = recoveryLadder;
        _stressBalanceSnapshot = stressBalanceSnapshot;
        _readinessWindows = readinessWindows;
        _durabilityWatch = durabilityWatch;
        _recoveryConfidence = recoveryConfidence;
        _loadHonestyCheck = loadHonestyCheck;
        _readinessDecayRisk = readinessDecayRisk;
        break;
      case 3:
        final blockMomentumSnapshot =
            _blockMomentumSnapshot ??
            _planService.buildBlockMomentumSnapshot(
              snapshot: snapshot,
              recommendation: coachTodayRecommendation,
              weekSummary: weekExecutionSummary,
              checkIn: dailyCheckIn,
            );
        _blockMomentumSnapshot = blockMomentumSnapshot;
        final transparencySnapshot =
            _transparencySnapshot ??
            _planService.buildTransparencySnapshot(
              snapshot: snapshot,
              recommendation: coachTodayRecommendation,
              checkIn: dailyCheckIn,
            );
        _transparencySnapshot = transparencySnapshot;
        final riskAlerts = _planService.buildRiskAlerts(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final priorityStack = _planService.buildPriorityStack(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final adaptationOpportunities = _planService
            .buildAdaptationOpportunities(
              profile: profile,
              snapshot: snapshot,
              recommendation: coachTodayRecommendation,
              weekSummary: weekExecutionSummary,
            );
        final keySessionMap = _planService.buildKeySessionMap(
          coachWeek: rollingWeek,
        );
        final loadDistributionSnapshot = _planService
            .buildLoadDistributionSnapshot(
              snapshot: snapshot,
              coachWeek: rollingWeek,
              recommendation: coachTodayRecommendation,
            );
        final supportPressureSnapshot = _planService
            .buildSupportPressureSnapshot(
              snapshot: snapshot,
              weekSummary: weekExecutionSummary,
              checkIn: dailyCheckIn,
            );
        final nextBestActions = _planService.buildNextBestActions(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          momentum: blockMomentumSnapshot,
          checkIn: dailyCheckIn,
        );
        final decisionDebtSnapshot = _planService.buildDecisionDebtSnapshot(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final sessionCostMap = _planService.buildSessionCostMap(
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
        );
        final complianceForecast = _planService.buildComplianceForecast(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final operatingMode = _planService.buildOperatingMode(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final contradictionCheck = _planService.buildContradictionCheck(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          operatingMode: operatingMode,
        );
        final trustSummary = _planService.buildTrustSummary(
          snapshot: snapshot,
          transparency: transparencySnapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final failureModeRadar = _planService.buildFailureModeRadar(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final decisionDigest = _planService.buildDecisionDigest(
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          operatingMode: operatingMode,
          topPriority: priorityStack.firstOrNull,
          weekSummary: weekExecutionSummary,
        );
        final resourceAllocation = _planService.buildResourceAllocation(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final minimumEffectiveWeek = _planService.buildMinimumEffectiveWeek(
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final strategicPatience = _planService.buildStrategicPatience(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final supportBottleneck = _planService.buildSupportBottleneck(
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final costOfAggression = _planService.buildCostOfAggression(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final consistencyEconomics = _planService.buildConsistencyEconomics(
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
          recommendation: coachTodayRecommendation,
        );
        _riskAlerts = riskAlerts;
        _priorityStack = priorityStack;
        _adaptationOpportunities = adaptationOpportunities;
        _keySessionMap = keySessionMap;
        _loadDistributionSnapshot = loadDistributionSnapshot;
        _supportPressureSnapshot = supportPressureSnapshot;
        _nextBestActions = nextBestActions;
        _decisionDebtSnapshot = decisionDebtSnapshot;
        _sessionCostMap = sessionCostMap;
        _complianceForecast = complianceForecast;
        _operatingMode = operatingMode;
        _contradictionCheck = contradictionCheck;
        _trustSummary = trustSummary;
        _failureModeRadar = failureModeRadar;
        _decisionDigest = decisionDigest;
        _resourceAllocation = resourceAllocation;
        _minimumEffectiveWeek = minimumEffectiveWeek;
        _strategicPatience = strategicPatience;
        _supportBottleneck = supportBottleneck;
        _costOfAggression = costOfAggression;
        _consistencyEconomics = consistencyEconomics;
        break;
      case 4:
        final nutritionIntervention = _planService.buildNutritionIntervention(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
        );
        final transparencySnapshot = _planService.buildTransparencySnapshot(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          checkIn: dailyCheckIn,
        );
        final fallbackOptions = _planService.buildFallbackOptions(
          recommendation: coachTodayRecommendation,
          coachWeek: rollingWeek,
        );
        final progressSnapshot = _planService.buildProgressSnapshot(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          weekSummary: weekExecutionSummary,
        );
        final executionRobustness = _planService.buildExecutionRobustness(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final habitPlan = _planService.buildHabitPlan(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final successMarkers = _planService.buildSuccessMarkers(
          snapshot: snapshot,
          coachWeek: rollingWeek,
          weekSummary: weekExecutionSummary,
        );
        final decisionWindows = _planService.buildDecisionWindows(
          profile: profile,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          coachWeek: rollingWeek,
        );
        final tomorrowPreview = _planService.buildTomorrowPreview(
          profile: profile,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
          snapshot: snapshot,
        );
        final scenarioRules = _planService.buildScenarioRules(
          recommendation: coachTodayRecommendation,
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
        );
        final frictionMap = _planService.buildFrictionMap(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          weekSummary: weekExecutionSummary,
        );
        final consistencyRescueSnapshot = _planService
            .buildConsistencyRescueSnapshot(
              snapshot: snapshot,
              recommendation: coachTodayRecommendation,
              weekSummary: weekExecutionSummary,
            );
        final autopilotCues = _planService.buildAutopilotCues(
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          coachWeek: rollingWeek,
        );
        final benchmarkGaps = _planService.buildBenchmarkGaps(
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final taperShield = _planService.buildTaperShield(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
        );
        final signalBlindSpots = _planService.buildSignalBlindSpots(
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
          checkIn: dailyCheckIn,
        );
        final adaptationScorecard = _planService.buildAdaptationScorecard(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
        );
        final focusLadder = _planService.buildFocusLadder(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final stimulusCoverage = _planService.buildStimulusCoverage(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
        );
        final executionSimplicity = _planService.buildExecutionSimplicity(
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
          weekSummary: weekExecutionSummary,
        );
        final eventProximityPressure = _planService.buildEventProximityPressure(
          profile: profile,
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
        );
        final trainingIdentity = _planService.buildTrainingIdentity(
          profile: profile,
          coachWeek: rollingWeek,
          snapshot: snapshot,
          weekSummary: weekExecutionSummary,
        );
        final goalPressureAlignment = _planService.buildGoalPressureAlignment(
          profile: profile,
          coachWeek: rollingWeek,
          snapshot: snapshot,
          recommendation: coachTodayRecommendation,
        );
        _nutritionIntervention = nutritionIntervention;
        _transparencySnapshot = transparencySnapshot;
        _fallbackOptions = fallbackOptions;
        _progressSnapshot = progressSnapshot;
        _executionRobustness = executionRobustness;
        _habitPlan = habitPlan;
        _successMarkers = successMarkers;
        _decisionWindows = decisionWindows;
        _tomorrowPreview = tomorrowPreview;
        _scenarioRules = scenarioRules;
        _frictionMap = frictionMap;
        _consistencyRescueSnapshot = consistencyRescueSnapshot;
        _autopilotCues = autopilotCues;
        _benchmarkGaps = benchmarkGaps;
        _taperShield = taperShield;
        _signalBlindSpots = signalBlindSpots;
        _adaptationScorecard = adaptationScorecard;
        _focusLadder = focusLadder;
        _stimulusCoverage = stimulusCoverage;
        _executionSimplicity = executionSimplicity;
        _eventProximityPressure = eventProximityPressure;
        _trainingIdentity = trainingIdentity;
        _goalPressureAlignment = goalPressureAlignment;
        break;
      case 5:
        final coachDebrief = _planService.buildCoachDebrief(
          plan: rollingPlan,
          coachWeek: rollingWeek,
          snapshot: snapshot,
        );
        final raceStrategy = _planService.buildRaceStrategy(
          profile: profile,
          snapshot: snapshot,
          phase: rollingWeek.phase,
        );
        final seasonRoadmap = _planService.buildSeasonRoadmap(
          profile: profile,
          phase: rollingWeek.phase,
        );
        final microLessons = _planService.buildMicroLessons(
          profile: profile,
          snapshot: snapshot,
          coachWeek: rollingWeek,
          recommendation: coachTodayRecommendation,
        );
        final raceExecutionConfidence = _planService
            .buildRaceExecutionConfidence(
              profile: profile,
              coachWeek: rollingWeek,
              snapshot: snapshot,
              weekSummary: weekExecutionSummary,
              checkIn: dailyCheckIn,
            );
        _coachDebrief = coachDebrief;
        _raceStrategy = raceStrategy;
        _seasonRoadmap = seasonRoadmap;
        _microLessons = microLessons;
        _raceExecutionConfidence = raceExecutionConfidence;
        break;
      default:
        break;
    }
  }

  Future<List<TrainingSession>> _recentSessions() async {
    final sessions = await _trainingService.getAllTrainingSessions();
    final cutoff = DateTime.now().subtract(const Duration(days: 42));
    return sessions
        .where((session) => session.dateTime.isAfter(cutoff))
        .toList();
  }

  Future<void> _updateProfile(CoachAthleteProfile profile) async {
    await _planService.saveCoachProfile(profile);
    if (!mounted) return;
    setState(() => _profile = profile);
    await _loadCoachWorkspace(silent: true);

    // Notify that the AI coach adapted the plan
    final notified = await PushNotificationHandler.instance.notifyPlanAdapted(
      'athlete profile updated'.tr(),
    );
    if (!notified) {
      debugPrint(
        '[TrainingPlanScreen] notifyPlanAdapted skipped (permissions or plugin unavailable)',
      );
    }
  }

  Future<void> _generateCoachWeek() async {
    await _loadCoachWorkspace();
    if (!mounted) return;

    // Schedule training plan notifications using persisted user preferences
    await NotificationPreferencesService.instance.ensureLoaded();
    final todayRec = _coachTodayRecommendation;
    var reminderOk = true;
    if (todayRec != null) {
      reminderOk = await PushNotificationHandler.instance
          .scheduleTrainingReminder(todayRec.headline);
    }
    final summaryOk = await PushNotificationHandler.instance
        .scheduleWeeklySummary();
    if (!reminderOk || !summaryOk) {
      debugPrint(
        '[TrainingPlanScreen] notification schedule incomplete (reminder=$reminderOk, summary=$summaryOk)',
      );
    }
    if (!mounted) return;
    HapticService.success();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Coach rebuilt the week from your availability and data.'.tr(),
        ),
      ),
    );
  }

  Future<void> _exportCurrentWeek() async {
    final profile = _profile;
    final coachPlan = _coachPlan;
    if (profile == null || coachPlan == null) return;

    final focusDate = _coachTodayRecommendation?.focusDate ?? DateTime.now();
    final rollingDays = _getRollingCoachDays(coachPlan, focusDate);
    final impactedWeekStarts =
        rollingDays.map((day) => _mondayOf(day.date)).toSet().toList()..sort();

    for (final weekStart in impactedWeekStarts) {
      final coachWeek = coachPlan.weeks.firstWhere(
        (week) => _sameDay(week.startDate, weekStart),
        orElse: () => coachPlan.weeks.first,
      );
      await _planService.exportCoachWeek(
        profile: profile,
        coachWeek: coachWeek,
      );
    }
    await _loadCoachWorkspace();

    if (!mounted) return;
    HapticService.success();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          impactedWeekStarts.length > 1
              ? 'Coach horizon exported into the training calendar.'.tr()
              : 'Coach week exported into the training calendar.'.tr(),
        ),
      ),
    );
  }

  DateTime _focusDateForWeek(CoachWeek week) {
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    for (final day in week.days) {
      if (_sameDay(day.date, normalizedToday)) return normalizedToday;
    }
    final future = week.days.where((day) => day.date.isAfter(normalizedToday));
    if (future.isNotEmpty) return future.first.date;
    return week.days.first.date;
  }

  Widget _buildSegmentedTabSelector() {
    final tabs = [
      'Today'.tr(context),
      'Outlook'.tr(context),
      'Analysis'.tr(context),
    ];

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E5EA), width: 0.5),
        ),
      ),
      child: Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: List.generate(tabs.length, (index) {
            final isSelected = _currentTab == index;
            return Expanded(
              child: CyraFocusableTap(
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                semanticRole: SemanticsRole.tab,
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticService.selection();
                  setState(() {
                    _currentTab = index;
                  });
                  if (index == 2 &&
                      !_computedCoachStackGroups.contains(
                        _selectedCoachStackIndex,
                      )) {
                    _scheduleSecondaryCoachModelsComputation();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isSelected
                            ? const Color(0xFF111111)
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    tabs[index],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected
                          ? const Color(0xFF111111)
                          : AppTheme.shellMuted,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  static final DateFormat _dfDayMonthTime = DateFormat('d MMM, HH:mm');
  static final DateFormat _dfDayMonthYear = DateFormat('d MMM yyyy');
  static final DateFormat _dfWeekdayDayMonthYear = DateFormat(
    'EEE, d MMM yyyy',
  );
  static final DateFormat _dfDayMonth = DateFormat('d MMM');
  static final DateFormat _dfWeekdayDayMonth = DateFormat('EEE, d MMM');
  static final DateFormat _dfWeekday = DateFormat('EEE');
  static final DateFormat _dfDayTwoDigit = DateFormat('dd');
  static final Map<String, DateFormat> _dfLocalizedShortDate =
      <String, DateFormat>{};

  CoachPlanBlueprint? _cachedRollingPlan;
  int _cachedRollingDateKey = -1;
  List<CoachDayPlan> _cachedRollingDays = const [];
  CoachPlanBlueprint? _cachedWeekPlan;
  int _cachedWeekDateKey = -1;
  CoachWeek? _cachedWeekForDate;

  List<CoachDayPlan> _getRollingCoachDays(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final dateKey =
        focusDate.year * 10000 + focusDate.month * 100 + focusDate.day;
    if (identical(_cachedRollingPlan, coachPlan) &&
        _cachedRollingDateKey == dateKey) {
      return _cachedRollingDays;
    }
    final computed = _planService.buildRollingCoachDays(
      coachPlan: coachPlan,
      focusDate: focusDate,
    );
    _cachedRollingPlan = coachPlan;
    _cachedRollingDateKey = dateKey;
    _cachedRollingDays = computed;
    return computed;
  }

  CoachWeek? _getCoachWeekForDate(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final dateKey =
        focusDate.year * 10000 + focusDate.month * 100 + focusDate.day;
    if (identical(_cachedWeekPlan, coachPlan) &&
        _cachedWeekDateKey == dateKey) {
      return _cachedWeekForDate;
    }
    final computed = _planService.coachWeekForDate(coachPlan, focusDate);
    _cachedWeekPlan = coachPlan;
    _cachedWeekDateKey = dateKey;
    _cachedWeekForDate = computed;
    return computed;
  }

  String _formatShortDate(DateTime date) {
    final code = AppLocaleController.instance.currentCode;
    try {
      final fmt = _dfLocalizedShortDate.putIfAbsent(
        code,
        () => DateFormat('d. MMM', code),
      );
      return fmt.format(date);
    } catch (_) {
      final fmt = _dfLocalizedShortDate.putIfAbsent(
        '_default',
        () => DateFormat('d. MMM'),
      );
      return fmt.format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _profile == null || _coachPlan == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Semantics(
            liveRegion: true,
            child: CircularProgressIndicator(
              color: AppTheme.blueAccent,
              semanticsLabel: 'Loading'.tr(),
            ),
          ),
        ),
      );
    }

    final profile = _profile!;
    final coachPlan = _coachPlan!;
    final focusDate = _coachTodayRecommendation?.focusDate ?? DateTime.now();
    final connectedSnapshot = _connectedSnapshot;
    final currentWeek =
        _getCoachWeekForDate(coachPlan, focusDate) ?? coachPlan.weeks.first;
    final rollingDays = _getRollingCoachDays(coachPlan, focusDate);
    final horizonRange = rollingDays.isEmpty
        ? ''
        : '${_formatShortDate(rollingDays.first.date)} – ${_formatShortDate(rollingDays.last.date)}';

    return CyraRefreshScope(
      onRefresh: _loadCoachWorkspace,
      child: Scaffold(
        backgroundColor: const Color(0xFFF2F2F7),
        body: RefreshIndicator(
          onRefresh: _loadCoachWorkspace,
          color: AppTheme.blueAccent,
          backgroundColor: Colors.white,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: ListView(
                key: const PageStorageKey('training_plan_list_view'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  _buildHero(profile, coachPlan, horizonRange),
                  const SizedBox(height: 12),
                  _buildLifeModeAndPaceInsightsStrip(),
                  const SizedBox(height: 14),
                  _buildInteractiveWeekTimeline(coachPlan, focusDate),
                  const SizedBox(height: 14),
                  _buildSegmentedTabSelector(),
                  const SizedBox(height: 18),
                  if (_currentTab == 0) ...[
                    _buildCommandStrip(
                      profile: profile,
                      currentWeek: currentWeek,
                      snapshot: connectedSnapshot,
                    ),
                    const SizedBox(height: 18),
                    _buildCoachSwipeDeck(coachPlan, focusDate),
                    const SizedBox(height: 18),
                    if (connectedSnapshot != null) ...[
                      _buildConnectedData(connectedSnapshot),
                      const SizedBox(height: 18),
                    ],
                    _buildDailyCoachCall(coachPlan),
                  ] else if (_currentTab == 1) ...[
                    _buildCoachWeekOutlook(coachPlan, focusDate),
                    const SizedBox(height: 18),
                    _buildWeekExecutionSummary(),
                  ] else if (_currentTab == 2) ...[
                    _buildInsights(coachPlan),
                    const SizedBox(height: 18),
                    _buildProfileStudio(profile),
                    const SizedBox(height: 18),
                    _buildCoachStackSelector(),
                    ..._buildFullCoachStack(coachPlan, currentWeek),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoachStackSelector() {
    final groups = [
      (
        title: 'Signal intelligence'.tr(),
        icon: Icons.sensors_rounded,
        accent: const Color(0xFF5AC8FA),
      ),
      (
        title: 'Week control'.tr(),
        icon: Icons.view_timeline_rounded,
        accent: const Color(0xFFFFD166),
      ),
      (
        title: 'Readiness cockpit'.tr(),
        icon: Icons.monitor_heart_rounded,
        accent: const Color(0xFF22C55E),
      ),
      (
        title: 'Decision engine'.tr(),
        icon: Icons.psychology_alt_rounded,
        accent: const Color(0xFFA855F7),
      ),
      (
        title: 'Athlete behavior'.tr(),
        icon: Icons.bolt_rounded,
        accent: const Color(0xFFFF7A45),
      ),
      (
        title: 'Performance room'.tr(),
        icon: Icons.emoji_events_rounded,
        accent: const Color(0xFF38BDF8),
      ),
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              for (var index = 0; index < groups.length; index++) ...[
                Padding(
                  padding: EdgeInsets.only(
                    left: index == 0 ? 0 : 8,
                    right: index == groups.length - 1 ? 0 : 8,
                    top: 4,
                    bottom: 4,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Semantics(
                      button: false,
                      selected: _selectedCoachStackIndex == index,
                      checked: _selectedCoachStackIndex == index,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        onTap: () {
                          HapticService.selection();
                          setState(() {
                            _selectedCoachStackIndex = index;
                            if (_currentTab == 2 &&
                                !_computedCoachStackGroups.contains(index)) {
                              _ensureCoachStackGroupComputed(index);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedCoachStackIndex == index
                                ? groups[index].accent.withValues(alpha: 0.14)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _selectedCoachStackIndex == index
                                  ? groups[index].accent
                                  : Colors.black.withValues(alpha: 0.07),
                              width: _selectedCoachStackIndex == index
                                  ? 1.5
                                  : 0.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _selectedCoachStackIndex == index
                                    ? groups[index].accent.withValues(
                                        alpha: 0.14,
                                      )
                                    : Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                groups[index].icon,
                                color: _selectedCoachStackIndex == index
                                    ? groups[index].accent
                                    : AppTheme.shellMuted,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                groups[index].title,
                                style: TextStyle(
                                  color: _selectedCoachStackIndex == index
                                      ? AppTheme.shellText
                                      : AppTheme.shellMuted,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFullCoachStack(
    CoachPlanBlueprint coachPlan,
    CoachWeek currentWeek,
  ) {
    final output = <Widget>[];

    if (_selectedCoachStackIndex == 0) {
      output.addAll(
        _buildCoachGroup(
          title: 'Signal intelligence'.tr(),
          subtitle: 'Live data quality, trend direction, logging priorities.',
          icon: Icons.sensors_rounded,
          accent: const Color(0xFF5AC8FA),
          sections: _visibleCoachSections([
            _buildTrendSnapshot(),
            _buildDataAudit(),
            _buildLoggingPriorities(),
          ]),
        ),
      );
    }
    if (_selectedCoachStackIndex == 1) {
      output.addAll(
        _buildCoachGroup(
          title: 'Week control'.tr(),
          subtitle:
              'Replan logic, phase discipline, volatility and guardrails.',
          icon: Icons.view_timeline_rounded,
          accent: const Color(0xFFFFD166),
          sections: _visibleCoachSections([
            _buildReplanWatch(),
            _buildReplanConfidence(),
            _buildWeeklyStrategyMemo(),
            _buildMicroCycleVerdict(),
            _buildPhaseExitCriteria(),
            _buildBlockNarrative(),
            _buildBlockMomentumSnapshot(),
            _buildWeekVolatility(),
            _buildPlanStability(),
            _buildPhaseGuardrails(),
            _buildPhaseFit(),
          ]),
        ),
      );
    }
    if (_selectedCoachStackIndex == 2) {
      output.addAll(
        _buildCoachGroup(
          title: 'Readiness cockpit'.tr(),
          subtitle: 'Recovery, fatigue, freshness and the cost of pushing.',
          icon: Icons.monitor_heart_rounded,
          accent: const Color(0xFF22C55E),
          sections: _visibleCoachSections([
            _buildReadinessDecayRisk(),
            _buildStressBalanceSnapshot(),
            _buildLoadHonestyCheck(),
            _buildDurabilityWatch(),
            _buildRecoveryConfidence(),
            _buildReadinessWindows(),
            _buildRaceReadinessSnapshot(),
            _buildConfidencePulse(),
            _buildFreshnessBudget(),
            _buildRecoveryLadder(),
            _buildRecoveryProtocol(),
          ]),
        ),
      );
    }
    if (_selectedCoachStackIndex == 3) {
      output.addAll(
        _buildCoachGroup(
          title: 'Decision engine'.tr(),
          subtitle: 'Priorities, risks, next moves and trust checks.',
          icon: Icons.psychology_alt_rounded,
          accent: const Color(0xFFA855F7),
          sections: _visibleCoachSections([
            _buildDecisionDebtSnapshot(),
            _buildComplianceForecast(),
            _buildSessionCostMap(),
            _buildMinimumEffectiveWeek(),
            _buildSupportPressureSnapshot(),
            _buildSupportBottleneck(),
            _buildCostOfAggression(),
            _buildKeySessionMap(),
            _buildLoadDistributionSnapshot(),
            _buildAdaptationOpportunities(),
            _buildPriorityStack(),
            _buildRiskAlerts(),
            _buildDecisionDigest(),
            _buildResourceAllocation(),
            _buildConsistencyEconomics(),
            _buildNextBestActions(),
            _buildOperatingMode(),
            _buildContradictionCheck(),
            _buildTrustSummary(),
            _buildStrategicPatience(),
            _buildFailureModeRadar(),
          ]),
        ),
      );
    }
    if (_selectedCoachStackIndex == 4) {
      output.addAll(
        _buildCoachGroup(
          title: 'Athlete behavior'.tr(),
          subtitle: 'Habits, friction, cues and success markers.',
          icon: Icons.bolt_rounded,
          accent: const Color(0xFFFF7A45),
          sections: _visibleCoachSections([
            _buildExecutionSimplicity(),
            _buildFocusLadder(),
            _buildCoachTransparency(),
            _buildTaperShield(),
            _buildFrictionMap(),
            _buildConsistencyRescueSnapshot(),
            _buildAutopilotCues(),
            _buildBenchmarkGaps(),
            _buildSignalBlindSpots(),
            _buildStimulusCoverage(),
            _buildTrainingIdentity(),
            _buildGoalPressureAlignment(),
            _buildEventProximityPressure(),
            _buildAdaptationScorecard(),
            _buildExecutionRobustness(),
            _buildSuccessMarkers(),
            _buildDecisionWindows(),
            _buildTomorrowPreview(),
            _buildScenarioRules(),
            _buildFallbackOptions(),
            _buildNutritionIntervention(),
            _buildProgressSnapshot(),
            _buildHabitPlan(),
          ]),
        ),
      );
    }
    if (_selectedCoachStackIndex == 5) {
      output.addAll(
        _buildCoachGroup(
          title: 'Performance room'.tr(),
          subtitle: 'Race plan, weekly architecture, sessions and roadmap.',
          icon: Icons.emoji_events_rounded,
          accent: const Color(0xFF38BDF8),
          sections: _visibleCoachSections([
            _buildRaceExecutionConfidence(),
            _buildRaceStrategySection(),
            _buildSeasonRoadmapSection(),
            _buildMicroLessons(),
            _buildArchitecture(currentWeek),
            _buildSchedule(currentWeek),
            _buildKnowledge(coachPlan),
            _buildCoachDebriefSection(),
            _buildRoadmap(coachPlan.weeks),
            _buildProCoachRoadmap(coachPlan),
          ]),
        ),
      );
    }

    return output;
  }

  List<Widget> _visibleCoachSections(List<Widget> sections) {
    return sections
        .where((section) => section is! SizedBox)
        .toList(growable: false);
  }

  List<Widget> _buildCoachGroup({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required List<Widget> sections,
  }) {
    if (sections.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      _coachStageTitle(
        title: title,
        subtitle: subtitle.tr(),
        icon: icon,
        accent: accent,
        count: sections.length,
      ),
      for (final section in sections) ...[const SizedBox(height: 12), section],
    ];
  }

  Widget _buildCommandStrip({
    required CoachAthleteProfile profile,
    required CoachWeek currentWeek,
    required CoachConnectedSnapshot? snapshot,
  }) {
    final recommendation = _coachTodayRecommendation;
    final execution = _weekExecutionSummary;
    final readiness =
        recommendation?.effectiveReadiness ?? snapshot?.readinessScore;
    final fatigue = recommendation?.effectiveFatigue ?? snapshot?.fatigueScore;
    final totalTraining =
        currentWeek.runningKmTarget + (currentWeek.cyclingHoursTarget * 8);

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 680;
          final tileWidth = compact
              ? constraints.maxWidth
              : (constraints.maxWidth - 36) / 4;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _commandStripTile(
                width: tileWidth,
                icon: Icons.monitor_heart_rounded,
                label: 'Readiness',
                value: readiness == null ? '--' : '$readiness%',
                detail: fatigue == null
                    ? 'Live signal pending'
                    : 'Fatigue $fatigue%',
                accent: const Color(0xFF22C55E),
                progress: readiness == null ? null : readiness / 100,
              ),
              _commandStripTile(
                width: tileWidth,
                icon: Icons.view_week_rounded,
                label: 'Architecture',
                value: currentWeek.phase.displayName,
                detail:
                    '${UnitPreferencesService.instance.formatDistance(currentWeek.runningKmTarget, decimals: 0)} run • ${currentWeek.cyclingHoursTarget.toStringAsFixed(1)} h bike',
                accent: _phaseColor(currentWeek.phase),
                progress: (totalTraining / 120).clamp(0.0, 1.0),
              ),
              _commandStripTile(
                width: tileWidth,
                icon: Icons.task_alt_rounded,
                label: 'Execution',
                value: execution == null
                    ? 'Not synced'
                    : '${execution.executionScore}%',
                detail: execution == null
                    ? 'Export to unlock scoring'
                    : '${(execution.completionRate * 100).round()}% complete',
                accent: const Color(0xFFFFD166),
                progress: execution == null
                    ? null
                    : execution.executionScore / 100,
              ),
              _commandStripTile(
                width: tileWidth,
                icon: Icons.auto_awesome_rounded,
                label: 'Coach mode',
                value: profile.intensityModel.displayName,
                detail:
                    '${profile.level.displayName} • ${profile.goal.displayName}',
                accent: const Color(0xFFFF7A45),
                progress: profile.injurySensitive ? 0.62 : 0.84,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _commandStripTile({
    required double width,
    required IconData icon,
    required String label,
    required String value,
    required String detail,
    required Color accent,
    double? progress,
  }) {
    return SizedBox(
      width: width,
      child: Container(
        constraints: const BoxConstraints(minHeight: 132),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 19),
                ),
                const Spacer(),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.08,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                height: 1.32,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (progress != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 6,
                  color: accent,
                  backgroundColor: AppTheme.progressTrackColor,
                  semanticsLabel: label,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _coachStageTitle({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accent,
    required int count,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
            child: Text(
              '{n} module|{n} modules|{n} modules'.trPlural(count),
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveWeekTimeline(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final now = DateTime.now();
    final selectedDate = _selectedTimelineDate ?? focusDate;
    final visibleDays = _getRollingCoachDays(coachPlan, focusDate);

    final selectedDay =
        visibleDays.firstWhereOrNull((d) => _sameDay(d.date, selectedDate)) ??
        (visibleDays.isNotEmpty ? visibleDays.first : null);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Weekly overview'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                '{count} days'.trWith({
                  'count': '${visibleDays.length}',
                }, context),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Row(
              children: visibleDays.take(7).map((day) {
                final isSelected = _sameDay(day.date, selectedDate);
                final isToday = _sameDay(day.date, now);
                final hasWorkout = day.workouts.isNotEmpty;
                final dayKm = day.workouts.fold<double>(
                  0.0,
                  (sum, w) => sum + (w.distanceKm ?? 0.0),
                );

                final localizedDays = [
                  'MON'.tr(context),
                  'TUE'.tr(context),
                  'WED'.tr(context),
                  'THU'.tr(context),
                  'FRI'.tr(context),
                  'SAT'.tr(context),
                  'SUN'.tr(context),
                ];
                final dayIndex = (day.date.weekday - 1) % 7;
                final dayName = localizedDays[dayIndex];
                final tierLabel = hasWorkout
                    ? (dayKm >= 15
                          ? 'High volume'.tr(context)
                          : 'Standard workout'.tr(context))
                    : 'Rest day'.tr(context);
                final daySemanticLabel = hasWorkout
                    ? '$dayName ${day.date.day}, ${UnitPreferencesService.instance.formatDistance(dayKm, decimals: 0)}, $tierLabel'
                    : '$dayName ${day.date.day}, $tierLabel';

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: CyraFocusableTap(
                      selected: isSelected,
                      inMutuallyExclusiveGroup: true,
                      semanticLabel: daySemanticLabel,
                      excludeSemantics: true,
                      onTap: () {
                        HapticService.selection();
                        setState(() {
                          _selectedTimelineDate = day.date;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF111111)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              dayName,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white70
                                    : (isToday
                                          ? AppTheme.resolveLightForeground(
                                              AppTheme.trackOrange,
                                              AppTheme.shellSurface,
                                              minRatio: 4.5,
                                            )
                                          : AppTheme.shellMuted),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${day.date.day}',
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : const Color(0xFF111111),
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            CyraStatusIndicator(
                              shape: hasWorkout
                                  ? (dayKm >= 15
                                        ? VisualGlyphShape.triangle
                                        : VisualGlyphShape.circle)
                                  : VisualGlyphShape.dashedRing,
                              color: isSelected
                                  ? (hasWorkout
                                        ? const Color(0xFFFF5E3A)
                                        : Colors.white70)
                                  : (hasWorkout
                                        ? (dayKm >= 15
                                              ? const Color(0xFFFF5E3A)
                                              : const Color(0xFF248A3D))
                                        : const Color(0xFF8E8E93)),
                              surfaceColor: isSelected
                                  ? const Color(0xFF111111)
                                  : Colors.white,
                              size: 7,
                              strokeWidth: 1.2,
                              excludeSemantics: true,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hasWorkout
                                  ? (UnitPreferencesService.instance.isImperial
                                        ? '${UnitPreferencesService.instance.distanceInPreferredUnit(dayKm).toStringAsFixed(0)}mi'
                                        : '${dayKm.toStringAsFixed(0)}k')
                                  : '—',
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white70
                                    : (hasWorkout
                                          ? const Color(0xFF6C6C70)
                                          : AppTheme.shellMuted),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          if (selectedDay != null) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  Icon(
                    selectedDay.workouts.isNotEmpty
                        ? ((selectedDay.workouts.first.sport
                                      .toLowerCase()
                                      .contains('cycl') ||
                                  selectedDay.workouts.first.sport
                                      .toLowerCase()
                                      .contains('bike') ||
                                  selectedDay.workouts.first.sport
                                      .toLowerCase()
                                      .contains('ride'))
                              ? Icons.directions_bike_rounded
                              : Icons.directions_run_rounded)
                        : Icons.nightlight_round,
                    color: const Color(0xFF111111),
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedDay.workouts.isNotEmpty
                              ? _czechWorkoutTitle(
                                  selectedDay.workouts.first.title.isNotEmpty
                                      ? selectedDay.workouts.first.title
                                      : selectedDay.title,
                                )
                              : 'Rest and recovery day'.tr(),
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selectedDay.workouts.isNotEmpty
                              ? '${selectedDay.workouts.first.distanceKm != null ? '${UnitPreferencesService.instance.formatDistance(selectedDay.workouts.first.distanceKm!, decimals: 1)} · ' : ''}${selectedDay.workouts.first.duration.inMinutes} min · ${_czechIntensityLabel(selectedDay.workouts.first.intensityLabel)}'
                              : 'Active rest, sleep, and recovery'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selectedDay.workouts.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Text(
                      selectedDay.workouts.first.distanceKm != null
                          ? UnitPreferencesService.instance.formatDistance(
                              selectedDay.workouts.first.distanceKm!,
                              decimals: 0,
                            )
                          : '${selectedDay.workouts.first.duration.inMinutes} min',
                      style: const TextStyle(
                        color: Color(0xFF111111),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHero(
    CoachAthleteProfile profile,
    CoachPlanBlueprint coachPlan,
    String horizonRange,
  ) {
    final sessionTarget = _weeklySessionTarget(profile);
    final activeDays = WeekDay.values
        .where((day) => _availabilityForProfile(profile, day).parts.isNotEmpty)
        .length;
    final primaryTarget = _primaryTargetEvent(profile);
    final targetLabel = primaryTarget == null
        ? 'No target race'.tr()
        : '${primaryTarget.name} · ${_formatShortDate(primaryTarget.date)}';
    final double runKmTarget = coachPlan.weeks.isNotEmpty
        ? coachPlan.weeks.first.runningKmTarget
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      _czechPhaseLabel(coachPlan.currentPhase).toUpperCase(),
                      style: TextStyle(
                        color: AppTheme.resolveLightForeground(
                          AppTheme.trackOrange,
                          AppTheme.shellSurface,
                          minRatio: 4.5,
                        ),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (horizonRange.isNotEmpty) ...[
                      const Text(
                        '·',
                        style: TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        horizonRange,
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_syncedWeek != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Color(0xFF248A3D),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Synced'.tr(context),
                      style: const TextStyle(
                        color: Color(0xFF248A3D),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              CyraRefreshButton(
                onRefresh: _loadCoachWorkspace,
                visualSize: 32,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              _czechGoalLabel(profile.goal),
              style: const TextStyle(
                color: Color(0xFF111111),
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.08,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_czechDisciplineLabel(profile.discipline)} · $targetLabel',
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          UnitPreferencesService.instance.formatDistance(
                            runKmTarget,
                            decimals: 0,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Run / week'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 0.5,
                    height: 32,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: const Color(0xFFE5E5EA),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$sessionTarget',
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Workouts'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 0.5,
                    height: 32,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: const Color(0xFFE5E5EA),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$activeDays',
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Active days'.tr(context),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
          const SizedBox(height: 12),
          Text(
            'Model: {model} · Readiness {score}/100'.trWith({
              'model': _czechModelLabel(profile.intensityModel),
              'score': '${coachPlan.snapshot.readinessScore}',
            }, context),
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _exportCurrentWeek,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF111111),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ).withDualContrastFocus(),
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: Text(
                'Export week to calendar'.tr(context),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsights(CoachPlanBlueprint coachPlan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Coach signal'.tr(),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
        ),
        Column(
          children: [
            for (int row = 0; row < coachPlan.insights.length; row += 2) ...[
              if (row > 0) const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int col = 0; col < 2; col++) ...[
                    if (col > 0) const SizedBox(width: 12),
                    Expanded(
                      child: (row + col < coachPlan.insights.length)
                          ? AspectRatio(
                              aspectRatio: 1.2,
                              child: _surface(
                                color: Colors.white,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      coachPlan.insights[row + col].label
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        color: Color(0xFF7B776C),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      coachPlan.insights[row + col].value,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      coachPlan.insights[row + col].detail,
                                      style: const TextStyle(
                                        color: Color(0xFF42626C),
                                        fontSize: 12.5,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildConnectedData(CoachConnectedSnapshot snapshot) {
    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Connected data'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: snapshot.hasSyncedData
                      ? const Color(0xFFB7E4C7)
                      : const Color(0xFFEAFBFF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  snapshot.hasSyncedData ? 'Synced' : 'Local only',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    color: Color(0xFF06364D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.summary,
            style: const TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _miniTag(snapshot.primarySource),
              _miniTag('Detected ${snapshot.detectedDiscipline.displayName}'),
              _miniTag('Recent sessions ${snapshot.recentSessions}'),
              _miniTag('Consistency ${snapshot.consistencyDays} days'),
              _miniTag('Max HR ${snapshot.maxHeartRate} bpm'),
              if (snapshot.runningCriticalPower != null)
                _miniTag('Run CP ${snapshot.runningCriticalPower} W'),
              if (snapshot.lastReplanReason != null)
                _miniTag('Auto-replan: ${snapshot.lastReplanReason}'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Readiness',
                  '${snapshot.readinessScore}%',
                  'Recovered enough to absorb quality',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Fatigue',
                  '${snapshot.fatigueScore}%',
                  'Current stress and freshness cost',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Threshold pace',
                  snapshot.thresholdPaceSeconds == null
                      ? '--'
                      : _formatPace(snapshot.thresholdPaceSeconds!),
                  'Detected from running history',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Bike FTP',
                  snapshot.cyclingFtp == null
                      ? '--'
                      : '${snapshot.cyclingFtp} W',
                  snapshot.hasPowerData
                      ? 'Estimated from power data'
                      : 'Needs rides with power',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Run volume',
                  '${UnitPreferencesService.instance.formatDistance(snapshot.recentRunKm, decimals: 1)} / 28d',
                  'Used to scale safe weekly progression',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Bike volume',
                  '${snapshot.recentRideHours.toStringAsFixed(1)} h / 28d',
                  'Used to calibrate aerobic support',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Nutrition',
                  '${snapshot.nutritionScore}%',
                  'Protein ${snapshot.proteinTargetHitPercent.toStringAsFixed(0)}% • Carbs ${snapshot.carbTargetHitPercent.toStringAsFixed(0)}%',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Hydration',
                  '${snapshot.hydrationScore}%',
                  '${snapshot.hydrationTargetHitPercent.toStringAsFixed(0)}% of target today',
                ),
              ),
            ],
          ),
          if (snapshot.predictedRace != null &&
              snapshot.predictedRaceTime != null &&
              snapshot.goalPace != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _connectedMetric(
                    'Race prediction',
                    '${snapshot.predictedRaceTime}',
                    snapshot.predictedRace!,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _connectedMetric(
                    'Goal pace',
                    snapshot.goalPace!,
                    'Current recommended benchmark pace',
                  ),
                ),
              ],
            ),
          ],
          if (snapshot.lastDataChangeAt != null) ...[
            const SizedBox(height: 12),
            Text(
              'Last auto-replan trigger: ${_dfDayMonthTime.format(snapshot.lastDataChangeAt!)}',
              style: const TextStyle(
                color: Color(0xFF6E675A),
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileStudio(CoachAthleteProfile profile) {
    final sessionTarget = _weeklySessionTarget(profile);
    final activeDays = WeekDay.values
        .where((day) => _availabilityForProfile(profile, day).parts.isNotEmpty)
        .length;
    final primaryTarget = _primaryTargetEvent(profile);
    final raceLabel = primaryTarget == null
        ? 'No race'.tr(context)
        : _dfDayMonthYear.format(primaryTarget.date);

    return _surface(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Athlete blueprint'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Set your athlete profile, realistic capacity, and exact weekly windows so the coach can build a tailored plan automatically.'
                .tr(),
            style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.shellBackground,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Coach snapshot'.tr(),
                            style: const TextStyle(
                              color: AppTheme.blueAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${profile.goal.displayName} • ${profile.discipline.displayName}',
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'First tell the coach who you are, how much you can handle, and when you can actually train. The rest is calculated for you.'
                                .tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.auto_awesome_outlined,
                            color: AppTheme.blueAccent,
                            size: 22,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '$sessionTarget',
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'session slots'.tr(),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _summaryPill(
                      profile.level.displayName,
                      icon: Icons.stacked_line_chart_rounded,
                    ),
                    _summaryPill(
                      '{count} active days'.trWith({'count': '$activeDays'}),
                      icon: Icons.calendar_view_week_rounded,
                    ),
                    _summaryPill(raceLabel, icon: Icons.flag_outlined),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _blueprintSection(
            title: 'Athlete setup',
            subtitle:
                'Pick only the essentials. The coach will derive the right planning style from them.'
                    .tr(),
            icon: Icons.person_outline_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel('Discipline'),
                Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: CoachDiscipline.values
                        .map(
                          (discipline) => _selectionCard(
                            label: discipline.displayName,
                            subtitle: switch (discipline) {
                              CoachDiscipline.running =>
                                'Running is the main focus of the plan'.tr(),
                              CoachDiscipline.cycling =>
                                'Cycling is the main focus of the plan'.tr(),
                              CoachDiscipline.hybrid =>
                                'Combination of running and cycling'.tr(),
                            },
                            selected: profile.discipline == discipline,
                            accent: const Color(0xFF00A7C2),
                            icon: switch (discipline) {
                              CoachDiscipline.running =>
                                Icons.directions_run_rounded,
                              CoachDiscipline.cycling =>
                                Icons.pedal_bike_rounded,
                              CoachDiscipline.hybrid => Icons.sync_alt_rounded,
                            },
                            onTap: () => _updateProfile(
                              profile.copyWith(discipline: discipline),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 18),
                _sectionLabel('Goal'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _goalsFor(profile.discipline)
                      .map(
                        (goal) => ChoiceChip(
                          label: Text(goal.displayName),
                          selected: profile.goal == goal,
                          onSelected: (_) =>
                              _updateProfile(profile.copyWith(goal: goal)),
                          selectedColor: const Color(0xFFF4A261),
                          labelStyle: TextStyle(
                            color: profile.goal == goal
                                ? const Color(0xFF1E1E1E)
                                : const Color(0xFF473E33),
                            fontWeight: FontWeight.w700,
                          ),
                          backgroundColor: const Color(0xFFEAFBFF),
                          side: BorderSide(
                            color: profile.goal == goal
                                ? const Color(0xFFF4A261)
                                : const Color(0xFFD9CCB8),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _miniSelectorGroup<CoachLevel>(
                        title: 'Level',
                        value: profile.level,
                        values: CoachLevel.values,
                        accent: const Color(0xFF00A7C2),
                        labelBuilder: (item) => item.displayName,
                        onSelected: (item) =>
                            _updateProfile(profile.copyWith(level: item)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _miniSelectorGroup<CoachIntensityModel>(
                        title: 'Intensity',
                        value: profile.intensityModel,
                        values: CoachIntensityModel.values,
                        accent: const Color(0xFF7C5535),
                        labelBuilder: (item) => item.displayName,
                        onSelected: (item) => _updateProfile(
                          profile.copyWith(intensityModel: item),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _sectionLabel('Focus areas'),
                Text(
                  'Check only what is truly a priority right now. The coach will adapt workout types accordingly.'
                      .tr(),
                  style: TextStyle(
                    color: Color(0xFF42626C),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CoachFocusArea.values
                      .map(
                        (focus) => FilterChip(
                          label: Text(focus.displayName),
                          selected: profile.focusAreas.contains(focus),
                          onSelected: (_) => _toggleFocus(profile, focus),
                          selectedColor: const Color(0xFF07111E),
                          labelStyle: TextStyle(
                            color: profile.focusAreas.contains(focus)
                                ? Colors.white
                                : const Color(0xFF06364D),
                            fontWeight: FontWeight.w700,
                          ),
                          backgroundColor: const Color(0xFFE9FBFF),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _blueprintSection(
            title: 'Current capacity',
            subtitle:
                'Reality matters most here. The more accurate your input, the better your sessions.'
                    .tr(),
            icon: Icons.tune_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _capacityStat(
                      label: 'Run days',
                      value: '${profile.runningDaysPerWeek}x',
                      accent: const Color(0xFF386641),
                    ),
                    _capacityStat(
                      label: 'Bike days',
                      value: '${profile.cyclingDaysPerWeek}x',
                      accent: const Color(0xFF457B9D),
                    ),
                    _capacityStat(
                      label: 'Strength',
                      value: '${profile.strengthDaysPerWeek}x',
                      accent: const Color(0xFF6D597A),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _metricSliderCard(
                  title: 'Weekly run volume',
                  valueLabel: UnitPreferencesService.instance.formatDistance(
                    profile.currentWeeklyRunKm,
                    decimals: 0,
                  ),
                  valueFormatter: (v) => UnitPreferencesService.instance
                      .formatDistance(v, decimals: 0),
                  helper:
                      'Set to 0 if you do not want to plan running right now.'
                          .tr(),
                  value: profile.currentWeeklyRunKm,
                  min: 0,
                  max: 120,
                  accent: const Color(0xFF00A7C2),
                  onChanged: (_) {},
                  onChangeEnd: (value) => _updateProfile(
                    (_profile ?? profile).copyWith(currentWeeklyRunKm: value),
                  ),
                ),
                const SizedBox(height: 10),
                _metricSliderCard(
                  title: 'Weekly bike volume',
                  valueLabel:
                      '${profile.currentWeeklyRideHours.toStringAsFixed(1)} h',
                  valueFormatter: (v) => '${v.toStringAsFixed(1)} h',
                  helper: 'Set to 0 if you do not want cycling in your plan.'
                      .tr(),
                  value: profile.currentWeeklyRideHours,
                  min: 0,
                  max: 14,
                  accent: const Color(0xFF4D6C8C),
                  onChanged: (_) {},
                  onChangeEnd: (value) => _updateProfile(
                    (_profile ?? profile).copyWith(
                      currentWeeklyRideHours: value,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _metricSliderCard(
                        title: 'Longest run',
                        valueLabel: UnitPreferencesService.instance
                            .formatDistance(profile.longestRunKm, decimals: 0),
                        valueFormatter: (v) => UnitPreferencesService.instance
                            .formatDistance(v, decimals: 0),
                        helper: 'What you can safely handle right now.'.tr(),
                        value: profile.longestRunKm,
                        min: 0,
                        max: 40,
                        accent: const Color(0xFF386641),
                        onChanged: (_) {},
                        onChangeEnd: (value) => _updateProfile(
                          (_profile ?? profile).copyWith(longestRunKm: value),
                        ),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metricSliderCard(
                        title: 'Longest ride',
                        valueLabel:
                            '${profile.longestRideHours.toStringAsFixed(1)} h',
                        valueFormatter: (v) => '${v.toStringAsFixed(1)} h',
                        helper: 'Current safe long ride distance.'.tr(),
                        value: profile.longestRideHours,
                        min: 0,
                        max: 7,
                        accent: const Color(0xFF457B9D),
                        onChanged: (_) {},
                        onChangeEnd: (value) => _updateProfile(
                          (_profile ?? profile).copyWith(
                            longestRideHours: value,
                          ),
                        ),
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _stepperCard(
                        title: 'Run days',
                        value: profile.runningDaysPerWeek,
                        min: 0,
                        max: 7,
                        onChanged: (value) => _updateProfile(
                          profile.copyWith(runningDaysPerWeek: value),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stepperCard(
                        title: 'Bike days',
                        value: profile.cyclingDaysPerWeek,
                        min: 0,
                        max: 6,
                        onChanged: (value) => _updateProfile(
                          profile.copyWith(cyclingDaysPerWeek: value),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _stepperCard(
                        title: 'Strength',
                        value: profile.strengthDaysPerWeek,
                        min: 0,
                        max: 4,
                        onChanged: (value) => _updateProfile(
                          profile.copyWith(strengthDaysPerWeek: value),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _blueprintSection(
            title: 'Weekly rhythm',
            subtitle:
                'Select only realistic windows. Each selected window is one specific coach session slot.'
                    .tr(),
            icon: Icons.schedule_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAFBFF),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '{count} planned session slots'.trWith({
                                'count': '$sessionTarget',
                              }),
                              style: const TextStyle(
                                color: Color(0xFF06364D),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'The coach fills every selected slot with a specific workout for that part of the day.'
                                  .tr(),
                              style: TextStyle(
                                color: Color(0xFF42626C),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF06364D),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          '{count} active days'.trWith({
                            'count': '$activeDays',
                          }),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...WeekDay.values.map(
                  (day) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _availabilityRow(
                      day: day,
                      availability: _availabilityForProfile(profile, day),
                      onToggle: (part) =>
                          _toggleAvailabilityPart(profile, day, part),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _blueprintSection(
            title: 'Protection and target',
            subtitle:
                'Configure the factors that most affect safety and quality in the final days before your goal.'
                    .tr(),
            icon: Icons.flag_circle_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAFBFF),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SwitchListTile(
                    value: profile.injurySensitive,
                    onChanged: (value) => _updateProfile(
                      profile.copyWith(injurySensitive: value),
                    ),
                    title: Text(
                      'Injury-sensitive mode'.tr(),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'The coach will be more conservative with progression, doubles, and workout substitutions.'
                          .tr(),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    activeThumbColor: const Color(0xFF06364D),
                    activeTrackColor: const Color(0xFF9BC8AD),
                  ),
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final events = _sortedTargetEvents(profile);
                    final primaryTarget = _primaryTargetEvent(profile);
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAFBFF),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF06364D,
                              ).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.flag_outlined,
                              color: Color(0xFF06364D),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  primaryTarget?.name ?? 'Target race day',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  primaryTarget == null
                                      ? 'No race day set yet.'.tr()
                                      : 'Priority race: ${_dfWeekdayDayMonthYear.format(primaryTarget.date)}',
                                  style: const TextStyle(
                                    color: Color(0xFF42626C),
                                    height: 1.35,
                                  ),
                                ),
                                if (events.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: List.generate(events.length, (
                                      index,
                                    ) {
                                      final event = events[index];
                                      return CyraFocusableTap(
                                        useMaterialInk: true,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        onTap: () => _showTargetEventEditor(
                                          profile,
                                          existing: event,
                                          index: profile.targetEvents.indexOf(
                                            event,
                                          ),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: event.isPriority
                                                ? const Color(0xFF06364D)
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: event.isPriority
                                                  ? const Color(0xFF06364D)
                                                  : const Color(0xFFBDEAF5),
                                            ),
                                          ),
                                          child: Text(
                                            '${_dfDayMonth.format(event.date)} · ${event.disciplineLabel ?? event.name} • ${event.tier.name.toUpperCase()}',
                                            style: TextStyle(
                                              color: event.isPriority
                                                  ? Colors.white
                                                  : const Color(0xFF06364D),
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  'The coach uses this to dial in your taper, final pre-race days, warm-up, and race-day script.'
                                      .tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF42626C),
                                    height: 1.35,
                                  ),
                                ),
                                if (primaryTarget?.notes != null &&
                                    primaryTarget!.notes!
                                        .trim()
                                        .isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    primaryTarget.notes!,
                                    style: const TextStyle(
                                      color: Color(0xFF315866),
                                      height: 1.35,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  '{venue} • {surface} • travel {days} d'
                                      .trWith({
                                        'venue':
                                            primaryTarget?.venue.displayName ??
                                            CoachEventVenue.outdoor.displayName,
                                        'surface':
                                            primaryTarget
                                                ?.surface
                                                .displayName ??
                                            CoachEventSurface.track.displayName,
                                        'days':
                                            primaryTarget?.travelDaysBefore ??
                                            0,
                                      }),
                                  style: const TextStyle(
                                    color: Color(0xFF6C6559),
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton(
                            onPressed: () => _showTargetEventEditor(profile),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF06364D),
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              events.isEmpty
                                  ? 'Add'.tr(context)
                                  : 'Add another'.tr(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _blueprintSection(
            title: 'Route planning & maps'.tr(),
            subtitle: 'Plan a route with AI or explore the territory map.'.tr(),
            icon: Icons.map_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Color(0xFF06364D),
                  ),
                  title: Text(
                    'Route planner'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF06364D),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Plan a route on the map and save it for live navigation'
                        .tr(context),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    showCyraLoadingDialog<void>(
                      context: context,
                      semanticLabel: 'Loading'.tr(),
                    );
                    try {
                      final profileService = UserProfileService();
                      final profile = await profileService.getProfile();
                      if (!mounted) return;
                      Navigator.pop(context); // Dismiss loading dialog
                      Navigator.push(
                        context,
                        cyraPageRoute(
                          routeName: '/mapy_route_planner_screen',
                          title: 'Mapy Route Planner',
                          builder: (context) =>
                              MapyRoutePlannerScreen(profile: profile),
                        ),
                      );
                    } catch (e) {
                      if (!mounted) return;
                      Navigator.pop(context); // Dismiss loading
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Error loading profile: {error}'.trWith({
                              'error': '$e',
                            }),
                          ),
                        ),
                      );
                    }
                  },
                ),
                const Divider(color: Color(0xFFBDEAF5)),
                ListTile(
                  leading: const Icon(
                    Icons.map_outlined,
                    color: Color(0xFF06364D),
                  ),
                  title: Text(
                    'Map Conquest'.tr(),
                    style: const TextStyle(
                      color: Color(0xFF06364D),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Show active territory and captured segments'.tr(context),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.push(
                      context,
                      cyraPageRoute(
                        routeName: '/map_screen',
                        title: 'Map',
                        builder: (context) => const MapScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    HapticService.selection();
                    _generateCoachWeek();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF06364D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(
                    'Generate coach week'.tr(context),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticService.selection();
                    _exportCurrentWeek();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF06364D),
                    side: const BorderSide(color: Color(0xFF06364D)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ).withFocusRingSide(),
                  icon: const Icon(Icons.calendar_month_outlined, size: 18),
                  label: Text(
                    'Sync to calendar'.tr(context),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Once generated, the coach schedules today and the next 6 days based on your slots, goal, and activity history.'
                .tr(),
            style: TextStyle(
              color: Color(0xFF6C6559),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoachSwipeDeck(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final allItems = _coachDeckItems(coachPlan, focusDate);
    if (allItems.isEmpty) return const SizedBox.shrink();

    final buckets = _coachDeckBuckets();
    final safeBucketIndex = math.max(
      0,
      math.min(_coachWorkoutDeckBucketIndex, buckets.length - 1),
    );
    final bucket = buckets[safeBucketIndex];
    final filteredItems = _filterCoachDeckItems(allItems, bucket);
    final items = filteredItems.isEmpty ? allItems : filteredItems;
    final activeIndex = math.max(
      0,
      math.min(_coachWorkoutDeckCurrentIndex, items.length - 1),
    );
    final activeItem = items[activeIndex];
    final accent = _coachWorkoutCardAccent(activeItem.slot.workout, bucket);

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF06111F).withValues(alpha: 0.96),
            Color.alphaBlend(
              accent.withValues(alpha: 0.20),
              const Color(0xFF10203A),
            ),
            const Color(0xFF2A123B).withValues(alpha: 0.92),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.18),
            blurRadius: 34,
            offset: const Offset(-8, -4),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 42,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CoachDeckStagePainter(accent: accent),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [accent, Colors.white],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(19),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 9),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.style_rounded,
                      color: Color(0xFF06111F),
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coach picks'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.7,
                            height: 1.02,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Swipe through the workouts the coach thinks matter most right now.'
                              .tr(),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.70),
                            height: 1.38,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _coachDeckCountPill(items.length, accent),
                ],
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Semantics(
                  role: SemanticsRole.radioGroup,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      for (var i = 0; i < buckets.length; i++) ...[
                        _coachDeckBucketPill(
                          bucket: buckets[i],
                          selected: i == safeBucketIndex,
                          onTap: () => _selectCoachDeckBucket(i),
                        ),
                        if (i != buckets.length - 1) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _coachDeckMessage(bucket, activeItem, accent),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 520;
                  final deckHeight = compact ? 462.0 : 432.0;
                  return CallbackShortcuts(
                    bindings: <ShortcutActivator, VoidCallback>{
                      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                          _goToCoachDeckPage(activeIndex - 1, items.length),
                      const SingleActivator(
                        LogicalKeyboardKey.arrowRight,
                      ): () =>
                          _goToCoachDeckPage(activeIndex + 1, items.length),
                      const SingleActivator(LogicalKeyboardKey.home): () =>
                          _goToCoachDeckPage(0, items.length),
                      const SingleActivator(LogicalKeyboardKey.end): () =>
                          _goToCoachDeckPage(items.length - 1, items.length),
                    },
                    child: Focus(
                      onFocusChange: (focused) {
                        if (_coachDeckFocused != focused) {
                          setState(() => _coachDeckFocused = focused);
                        }
                      },
                      child: DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: _coachDeckFocused
                              ? Border.all(
                                  color: AppTheme.focusRingColor,
                                  width: 2.5,
                                )
                              : null,
                        ),
                        child: SizedBox(
                          height: deckHeight,
                          child: PageView.builder(
                            controller: _coachWorkoutDeckController,
                            clipBehavior: Clip.none,
                            physics: const BouncingScrollPhysics(),
                            itemCount: items.length,
                            onPageChanged: (index) {
                              setState(
                                () => _coachWorkoutDeckCurrentIndex = index,
                              );
                            },
                            itemBuilder: (context, index) {
                              return AnimatedBuilder(
                                animation: _coachWorkoutDeckController,
                                builder: (context, child) {
                                  var page = _coachWorkoutDeckCurrentIndex
                                      .toDouble();
                                  if (_coachWorkoutDeckController.hasClients) {
                                    page =
                                        _coachWorkoutDeckController.page ??
                                        page;
                                  }
                                  if (AppMotion.reduced(context)) {
                                    return child!;
                                  }
                                  final distance = (page - index)
                                      .clamp(-1.0, 1.0)
                                      .toDouble();
                                  final scale = 1 - (distance.abs() * 0.075);
                                  final translateY = distance.abs() * 20;
                                  return Transform.translate(
                                    offset: Offset(0, translateY),
                                    child: Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.identity()
                                        ..setEntry(3, 2, 0.0012)
                                        ..rotateY(distance * -0.08)
                                        ..rotateZ(distance * 0.018)
                                        ..multiply(
                                          Matrix4.diagonal3Values(
                                            scale,
                                            scale,
                                            1,
                                          ),
                                        ),
                                      child: child,
                                    ),
                                  );
                                },
                                child: _coachDeckLayeredCard(
                                  item: items[index],
                                  bucket: bucket,
                                  nextItems: items,
                                  index: index,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _coachDeckDots(items.length, activeIndex, accent),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => _openDailyCheckIn(
                      focusDate:
                          _coachTodayRecommendation?.focusDate ?? focusDate,
                      existing: _dailyCheckIn,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: const Color(0xFF06111F),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                    ),
                    icon: const Icon(Icons.monitor_heart_rounded, size: 18),
                    label: Text(
                      _dailyCheckIn == null
                          ? 'Sharpen readiness'.tr()
                          : 'Update readiness'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _exportCurrentWeek,
                    style:
                        OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                        ).copyWith(
                          side: AppTheme.focusableBorderSide(
                            AppTheme.controlBorder,
                          ),
                        ),
                    icon: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(
                      'Send to calendar'.tr(),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<_CoachWorkoutDeckItem> _coachDeckItems(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final rollingDays = _getRollingCoachDays(coachPlan, focusDate);
    final items = <_CoachWorkoutDeckItem>[];
    for (var dayIndex = 0; dayIndex < rollingDays.length; dayIndex++) {
      final day = rollingDays[dayIndex];
      final slots = _slotsForDay(day);
      for (final slot in slots) {
        if (slot.workout.type == TrainingType.rest) continue;
        items.add(
          _CoachWorkoutDeckItem(
            day: day,
            slot: slot,
            dayIndex: dayIndex,
            isFocusDay: _sameDay(day.date, focusDate),
          ),
        );
      }
    }
    return items.take(12).toList(growable: false);
  }

  List<_CoachWorkoutDeckItem> _filterCoachDeckItems(
    List<_CoachWorkoutDeckItem> items,
    _CoachDeckBucket bucket,
  ) {
    return items
        .where((item) {
          final workout = item.slot.workout;
          switch (bucket.type) {
            case _CoachDeckBucketType.easier:
              return workout.strain == CoachStrain.low ||
                  workout.type == TrainingType.recovery ||
                  workout.type == TrainingType.easyRun;
            case _CoachDeckBucketType.balanced:
              return workout.strain == CoachStrain.moderate ||
                  workout.type == TrainingType.strength ||
                  workout.type == TrainingType.tempoRun ||
                  workout.type == TrainingType.longRun;
            case _CoachDeckBucketType.challenge:
              return workout.strain == CoachStrain.high ||
                  workout.strain == CoachStrain.peak ||
                  workout.isKeySession ||
                  workout.type == TrainingType.intervals ||
                  workout.type == TrainingType.race;
            case _CoachDeckBucketType.variety:
              final sport = workout.sport.toLowerCase();
              return workout.type == TrainingType.crossTraining ||
                  workout.type == TrainingType.strength ||
                  (!sport.contains('run') && !sport.contains('recovery'));
          }
        })
        .toList(growable: false);
  }

  List<_CoachDeckBucket> _coachDeckBuckets() {
    return const [
      _CoachDeckBucket(
        type: _CoachDeckBucketType.easier,
        label: 'Easier',
        subtitle: 'Low stress',
        message: 'Cleaner recovery options without losing momentum.',
        icon: Icons.favorite_border_rounded,
        accent: Color(0xFF5EEAD4),
      ),
      _CoachDeckBucket(
        type: _CoachDeckBucketType.balanced,
        label: 'Balanced',
        subtitle: 'Best fit',
        message: 'Sessions near your current normal load and rhythm.',
        icon: Icons.sync_rounded,
        accent: Color(0xFFA855F7),
      ),
      _CoachDeckBucket(
        type: _CoachDeckBucketType.challenge,
        label: 'Challenge',
        subtitle: 'Harder',
        message: 'Bigger stimulus only when the week can absorb it.',
        icon: Icons.terrain_rounded,
        accent: Color(0xFFFF5A1F),
      ),
      _CoachDeckBucket(
        type: _CoachDeckBucketType.variety,
        label: 'Variety',
        subtitle: 'Fresh stimulus',
        message: 'New movement patterns that support running durability.',
        icon: Icons.shuffle_rounded,
        accent: Color(0xFF65A30D),
      ),
    ];
  }

  void _selectCoachDeckBucket(int index) {
    if (_coachWorkoutDeckBucketIndex == index) return;
    setState(() {
      _coachWorkoutDeckBucketIndex = index;
      _coachWorkoutDeckCurrentIndex = 0;
    });
    if (_coachWorkoutDeckController.hasClients) {
      _coachWorkoutDeckController.animateToPage(
        0,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _coachDeckCountPill(int count, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Text(
        '{n} pick|{n} picks|{n} picks'.trPlural(count),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.88),
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _coachDeckBucketPill({
    required _CoachDeckBucket bucket,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: selected,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      useMaterialInk: true,
      enforceMinTargetSize: false,
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.fromLTRB(
          10,
          selected ? 9 : 8,
          14,
          selected ? 9 : 8,
        ),
        decoration: BoxDecoration(
          color: selected
              ? bucket.accent
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? Colors.white.withValues(alpha: 0.24)
                : Colors.white.withValues(alpha: 0.12),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: bucket.accent.withValues(alpha: 0.30),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF06111F).withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                bucket.icon,
                size: 19,
                color: selected ? const Color(0xFF06111F) : bucket.accent,
              ),
            ),
            const SizedBox(width: 9),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bucket.label.tr(),
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF06111F)
                        : Colors.white.withValues(alpha: 0.88),
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
                Text(
                  bucket.subtitle.tr(),
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF06111F).withValues(alpha: 0.68)
                        : Colors.white.withValues(alpha: 0.48),
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _coachDeckMessage(
    _CoachDeckBucket bucket,
    _CoachWorkoutDeckItem activeItem,
    Color accent,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(Icons.campaign_rounded, color: accent, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bucket.message.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.24,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_dfWeekdayDayMonth.format(activeItem.day.date)} • ${activeItem.slot.partOfDay.displayName} • ${activeItem.slot.workout.sport}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.62),
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coachDeckLayeredCard({
    required _CoachWorkoutDeckItem item,
    required _CoachDeckBucket bucket,
    required List<_CoachWorkoutDeckItem> nextItems,
    required int index,
  }) {
    final workout = item.slot.workout;
    final accent = _coachWorkoutCardAccent(workout, bucket);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: _coachDeckWorkoutCard(
              item: item,
              bucket: bucket,
              onAdvanceCard: () {
                final nextIndex = (index + 1) % nextItems.length;
                _coachWorkoutDeckController.animateToPage(
                  nextIndex,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOutCubic,
                );
              },
            ),
          ),
          Positioned(
            right: 18,
            top: 18,
            child: IgnorePointer(
              child: Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(
                  _workoutTypeIcon(workout.type),
                  color: Colors.white,
                  size: 42,
                ),
              ),
            ),
          ),
          if (item.isFocusDay)
            Positioned(
              left: 18,
              top: 18,
              child: IgnorePointer(
                child: _coachDeckTopBadge(
                  icon: Icons.near_me_rounded,
                  label: 'Today',
                  accent: accent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _coachDeckWorkoutCard({
    required _CoachWorkoutDeckItem item,
    required _CoachDeckBucket bucket,
    required VoidCallback onAdvanceCard,
  }) {
    final workout = item.slot.workout;
    final accent = _coachWorkoutCardAccent(workout, bucket);
    final deep = Color.alphaBlend(Colors.black.withValues(alpha: 0.58), accent);
    final body = _coachDeckCardBody(workout);
    final distanceLabel = workout.distanceKm == null
        ? workout.sport
        : UnitPreferencesService.instance.formatDistance(
            workout.distanceKm!,
            decimals: 1,
          );

    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: 0.10), accent),
            accent,
            deep,
            const Color(0xFF12051E),
          ],
          stops: const [0, 0.34, 0.76, 1],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.28),
            blurRadius: 30,
            offset: const Offset(-8, -2),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 36,
            offset: const Offset(0, 22),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(
                painter: _CoachDeckCardPainter(accent: accent),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CyraFocusableTap(
                  onTap: onAdvanceCard,
                  borderRadius: BorderRadius.circular(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _coachDeckMetric(
                            label: 'Time',
                            value: _durationLabel(workout.duration),
                          ),
                          const SizedBox(width: 18),
                          _coachDeckMetric(
                            label: 'Load',
                            value: workout.intensityLabel,
                          ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        workout.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -1.2,
                          height: 1.02,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        body,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 16,
                          height: 1.36,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _coachDeckFooterPill(
                    icon: Icons.calendar_today_rounded,
                    label: _dfWeekday.format(item.day.date),
                  ),
                  _coachDeckFooterPill(
                    icon: Icons.route_rounded,
                    label: distanceLabel,
                  ),
                  _coachDeckFooterPill(
                    icon: Icons.stacked_line_chart_rounded,
                    label: workout.strain.displayName,
                  ),
                  if (workout.type != TrainingType.rest)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Move'.tr(context),
                          onPressed: () => _openCoachWorkoutActions(workout),
                          icon: const Icon(
                            Icons.event_repeat_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          padding: const EdgeInsets.all(8),
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                        ),
                        const SizedBox(width: 4),
                        CyraFocusableTap(
                          useMaterialInk: true,
                          onTap: () => _startCoachWorkout(workout),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Color(0xFF06111F),
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Start workout'.tr(context),
                                  style: const TextStyle(
                                    color: Color(0xFF06111F),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  DateTime? _weekStartForCoachWorkout(CoachWorkout workout) {
    final coachPlan = _coachPlan;
    if (coachPlan != null) {
      for (final week in coachPlan.weeks) {
        for (final day in week.days) {
          if (day.workouts.any((w) => w.id == workout.id) ||
              day.slots.any((s) => s.workout.id == workout.id)) {
            return week.startDate;
          }
        }
      }
    }
    return _mondayOf(_coachTodayRecommendation?.focusDate ?? DateTime.now());
  }

  Future<void> _openCoachWorkoutActions(CoachWorkout workout) async {
    HapticService.selection();
    final targetWeekStart = _weekStartForCoachWorkout(workout);
    var match = await _planService.findPlanForWorkoutId(
      workout.id,
      preferredWeekStart: targetWeekStart,
    );
    if (match == null) {
      await _exportCurrentWeek();
      match = await _planService.findPlanForWorkoutId(
        workout.id,
        preferredWeekStart: targetWeekStart,
      );
    }
    if (!mounted || match == null || match.workout.isCompleted) return;
    final activeMatch = match;
    final messenger = ScaffoldMessenger.of(context);
    final swappableWorkouts = activeMatch.plan.workouts
        .where(
          (w) =>
              w.id != activeMatch.workout.id &&
              !w.isCompleted &&
              w.type != TrainingType.rest &&
              w.day != activeMatch.workout.day,
        )
        .toList();
    final selection = await CyraModal.showActionSheet<String>(
      context: context,
      title: workout.title,
      actions: <CyraActionSheetItem<String>>[
        for (final day in WeekDay.values)
          if (day != activeMatch.workout.day)
            CyraActionSheetItem<String>(
              label: day.fullName.tr(context),
              value: 'move:${day.name}',
            ),
        for (final other in swappableWorkouts)
          CyraActionSheetItem<String>(
            label:
                '${'Swap with'.tr(context)}: ${other.day.fullName.tr(context)} (${other.title})',
            value: 'swap:${other.id}',
          ),
        CyraActionSheetItem<String>(
          label: 'Skip'.tr(context),
          value: 'skip',
          isDestructive: true,
        ),
      ],
    );
    if (selection == null || !mounted) return;
    final bool ok;
    final String feedback;
    if (selection == 'skip') {
      ok = await _planService.skipWorkout(
        planId: activeMatch.plan.id,
        workoutId: activeMatch.workout.id,
      );
      feedback = 'Workout skipped'.tr();
    } else if (selection.startsWith('swap:')) {
      final otherId = selection.replaceFirst('swap:', '');
      ok = await _planService.swapWorkoutDays(
        planId: activeMatch.plan.id,
        firstWorkoutId: activeMatch.workout.id,
        secondWorkoutId: otherId,
      );
      feedback = 'Workouts swapped'.tr();
    } else {
      final dayName = selection.replaceFirst('move:', '');
      final targetDay = WeekDay.values.firstWhere((d) => d.name == dayName);
      ok = await _planService.moveWorkoutToDay(
        planId: activeMatch.plan.id,
        workoutId: activeMatch.workout.id,
        targetDay: targetDay,
      );
      feedback = 'Workout moved'.tr();
    }
    if (!mounted || !ok) return;
    HapticService.success();
    await _loadCoachWorkspace(silent: true);
    messenger.showSnackBar(SnackBar(content: Text(feedback)));
  }

  Future<void> _startCoachWorkout(CoachWorkout workout) async {
    HapticService.selection();
    final targetWeekStart = _weekStartForCoachWorkout(workout);
    var match = await _planService.findPlanForWorkoutId(
      workout.id,
      preferredWeekStart: targetWeekStart,
    );
    if (match == null) {
      await _exportCurrentWeek();
      match = await _planService.findPlanForWorkoutId(
        workout.id,
        preferredWeekStart: targetWeekStart,
      );
    }
    if (!mounted) return;
    final ActivityType activityType = switch (workout.type) {
      TrainingType.strength => ActivityType.strengthTraining,
      TrainingType.crossTraining => ActivityType.cycling,
      _ => ActivityType.running,
    };
    final double? targetPace =
        (workout.distanceKm != null &&
            workout.distanceKm! > 0 &&
            workout.duration.inSeconds > 0)
        ? (workout.duration.inSeconds / workout.distanceKm!)
              .clamp(150.0, 600.0)
              .toDouble()
        : null;
    final intervalPreset = IntervalWorkoutPreset.fromCoachWorkout(workout);
    await Navigator.push(
      context,
      cyraPageRoute(
        routeName: '/activity_recording_screen',
        title: 'Activity Recording',
        builder: (_) => ActivityRecordingScreen(
          initialActivityType: activityType,
          initialTargetPace: targetPace,
          plannedPlanId: match?.plan.id,
          plannedWorkoutId: match?.workout.id ?? workout.id,
          initialIntervalPreset: intervalPreset,
          openIntervalPickerOnStart:
              (workout.type == TrainingType.intervals ||
                  workout.type == TrainingType.tempoRun) &&
              intervalPreset == null,
        ),
      ),
    );
    if (mounted) {
      unawaited(_loadCoachWorkspace(silent: true));
    }
  }

  Widget _coachDeckMetric({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.tr(),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value.tr(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }

  Widget _coachDeckFooterPill({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          Text(
            label.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _coachDeckTopBadge({
    required IconData icon,
    required String label,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 16),
          const SizedBox(width: 6),
          Text(
            label.tr(),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w900,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }

  void _goToCoachDeckPage(int index, int count) {
    if (count <= 0) return;
    final clamped = index.clamp(0, count - 1);
    setState(() => _coachWorkoutDeckCurrentIndex = clamped);
    if (!_coachWorkoutDeckController.hasClients) return;
    if (AppMotion.reduced(context)) {
      _coachWorkoutDeckController.jumpToPage(clamped);
    } else {
      _coachWorkoutDeckController.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _coachDeckDots(int count, int activeIndex, Color accent) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Previous workout'.tr(),
          onPressed: activeIndex > 0
              ? () => _goToCoachDeckPage(activeIndex - 1, count)
              : null,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          color: Colors.white,
          disabledColor: Colors.white.withValues(alpha: 0.25),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Flexible(
          child: CyraSelectorGroup.radio(
            semanticLabel: 'Workout deck pages'.tr(context),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: List.generate(count, (index) {
                final selected = index == activeIndex;
                return CyraFocusableTap(
                  selected: selected,
                  semanticLabel: '${index + 1} / $count',
                  excludeSemantics: true,
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => _goToCoachDeckPage(index, count),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: selected ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: selected
                            ? accent
                            : Colors.white.withValues(alpha: 0.30),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next workout'.tr(),
          onPressed: activeIndex < count - 1
              ? () => _goToCoachDeckPage(activeIndex + 1, count)
              : null,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          color: Colors.white,
          disabledColor: Colors.white.withValues(alpha: 0.25),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  String _coachDeckCardBody(CoachWorkout workout) {
    return _nonEmpty(workout.objective) ??
        _nonEmpty(workout.executionCue) ??
        _nonEmpty(workout.structure) ??
        'A clean coach-picked session for this week.'.tr();
  }

  Color _coachWorkoutCardAccent(CoachWorkout workout, _CoachDeckBucket bucket) {
    if (bucket.type == _CoachDeckBucketType.challenge) {
      return const Color(0xFFFF4B1F);
    }
    if (bucket.type == _CoachDeckBucketType.variety) {
      return const Color(0xFF3F8E12);
    }
    switch (workout.type) {
      case TrainingType.recovery:
      case TrainingType.easyRun:
        return const Color(0xFF14B8A6);
      case TrainingType.tempoRun:
      case TrainingType.longRun:
        return const Color(0xFFF59E0B);
      case TrainingType.intervals:
      case TrainingType.race:
        return const Color(0xFFEF4444);
      case TrainingType.strength:
        return const Color(0xFFA855F7);
      case TrainingType.crossTraining:
        return const Color(0xFF22C55E);
      case TrainingType.rest:
        return bucket.accent;
    }
  }

  Widget _buildDailyCoachCall(CoachPlanBlueprint coachPlan) {
    final recommendation = _coachTodayRecommendation;
    final checkIn = _dailyCheckIn;
    if (recommendation == null) {
      return const SizedBox.shrink();
    }
    final rollingDays = _getRollingCoachDays(
      coachPlan,
      recommendation.focusDate,
    );
    final focusDay = rollingDays.firstWhere(
      (day) => _sameDay(day.date, recommendation.focusDate),
      orElse: () => rollingDays.first,
    );
    final nextDays = rollingDays
        .where((day) => day.date.isAfter(recommendation.focusDate))
        .take(3)
        .toList();
    final accent = _recommendationColor(recommendation.action);
    final focusLabel = _dfWeekdayDayMonth.format(recommendation.focusDate);

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daily coach call'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  recommendation.action.displayName,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Decision for {date}. The coach is combining training data with your readiness check-in.'
                .trWith({'date': focusLabel}),
            style: const TextStyle(color: Color(0xFF42626C), height: 1.4),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.20),
                  const Color(0xFFFFFFFF).withValues(alpha: 0.90),
                  const Color(0xFFE9FBFF).withValues(alpha: 0.68),
                ],
                stops: const [0, 0.58, 1],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.16),
                  blurRadius: 24,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  recommendation.headline,
                  style: TextStyle(
                    color: accent,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  recommendation.summary,
                  style: const TextStyle(
                    color: Color(0xFF514B40),
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _coachSignalChip(
                      icon: Icons.bolt_rounded,
                      label: 'Readiness',
                      value: '${recommendation.effectiveReadiness}%',
                      accent: accent,
                    ),
                    _coachSignalChip(
                      icon: Icons.waterfall_chart_rounded,
                      label: 'Fatigue',
                      value: '${recommendation.effectiveFatigue}%',
                      accent: accent,
                    ),
                    _coachSignalChip(
                      icon: Icons.today_outlined,
                      label: 'Today',
                      value: focusDay.title,
                      accent: accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _connectedMetric(
                  'Effective readiness',
                  '${recommendation.effectiveReadiness}%',
                  'Baseline plus today\'s subjective signal',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _connectedMetric(
                  'Effective fatigue',
                  '${recommendation.effectiveFatigue}%',
                  'The cost the coach thinks you are carrying into today',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _sectionLabel('Today\'s sessions'),
          if (focusDay.slots.isEmpty && focusDay.workouts.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAFBFF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'No hard work planned today. Keep movement easy and let recovery do the real work.'
                    .tr(),
                style: TextStyle(color: Color(0xFF315866), height: 1.38),
              ),
            )
          else
            ..._slotsForDay(focusDay).map(
              (slot) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildCoachCallSessionCard(slot),
              ),
            ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF4EBDD),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE3D2BA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What to do'.tr(),
                  style: TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                ...recommendation.adjustments.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              color: Color(0xFF315866),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recommendation.athleteSignals.map(_miniTag).toList(),
          ),
          if (nextDays.isNotEmpty) ...[
            const SizedBox(height: 14),
            _sectionLabel('If today goes well, next comes'),
            ...nextDays.map(
              (day) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildNextDayPreviewRow(day),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openDailyCheckIn(
                    focusDate: recommendation.focusDate,
                    existing: checkIn,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF06364D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.monitor_heart_outlined, size: 18),
                  label: Text(
                    checkIn == null ? 'Log readiness' : 'Update readiness',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCoachWeekOutlook(
    CoachPlanBlueprint coachPlan,
    DateTime focusDate,
  ) {
    final recommendation = _coachTodayRecommendation;
    final visibleDays = _getRollingCoachDays(coachPlan, focusDate);

    return _surface(
      color: const Color(0xFFFFFBF3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Coach week outlook'.tr(),
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF06364D).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '{n} day|{n} days|{n} days'.trPlural(visibleDays.length),
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'What today should look like, and how the next 6 days are likely to evolve if you follow the coach cleanly.'
                .tr(),
            style: TextStyle(color: Color(0xFF42626C), height: 1.42),
          ),
          const SizedBox(height: 16),
          ...visibleDays.map(
            (day) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildOutlookDayCard(
                day: day,
                recommendation: recommendation,
                focusDate: recommendation?.focusDate ?? focusDate,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutlookDayCard({
    required CoachDayPlan day,
    required CoachTodayRecommendation? recommendation,
    required DateTime? focusDate,
  }) {
    final isFocusDay = focusDate != null && _sameDay(day.date, focusDate);
    final isToday = _sameDay(day.date, DateTime.now());
    final label = isToday
        ? 'Today'
        : _sameDay(day.date, DateTime.now().add(const Duration(days: 1)))
        ? 'Tomorrow'
        : _dfWeekday.format(day.date);
    final likelyPath = isFocusDay && recommendation != null
        ? recommendation.summary
        : _weekOutlookPath(day);
    final slots = day.slots.isEmpty
        ? day.workouts
              .map(
                (workout) => CoachWorkoutSlot(
                  partOfDay: CoachDayPart.afternoon,
                  workout: workout,
                ),
              )
              .toList()
        : day.slots;
    final accent = isFocusDay
        ? _recommendationColor(
            recommendation?.action ?? CoachRecommendationAction.execute,
          )
        : _strainColor(day.strain);
    final missionTitle = isFocusDay && recommendation != null
        ? recommendation.headline
        : day.title;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.92),
            const Color(0xFFE9FBFF).withValues(alpha: 0.72),
            accent.withValues(alpha: 0.12),
          ],
          stops: const [0, 0.56, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.13),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.72),
            blurRadius: 0,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.20),
                  const Color(0xFFFFFFFF).withValues(alpha: 0.94),
                  const Color(0xFFFFF3D8).withValues(alpha: 0.62),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: accent.withValues(alpha: 0.18)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.10),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _headerPill(
                      '$label • ${_dfDayMonth.format(day.date)}',
                      bg: accent.withValues(alpha: 0.14),
                      fg: accent,
                    ),
                    _headerPill(
                      day.strain.displayName,
                      bg: Colors.white.withValues(alpha: 0.82),
                      fg: const Color(0xFF365046),
                    ),
                    if (slots.isNotEmpty)
                      _headerPill(
                        '${slots.length} session${slots.length == 1 ? '' : 's'}',
                        bg: Colors.white.withValues(alpha: 0.82),
                        fg: const Color(0xFF365046),
                      ),
                    if (isFocusDay)
                      _headerPill(
                        'Coach focus'.tr(),
                        bg: accent,
                        fg: Colors.white,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  missionTitle,
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                    letterSpacing: -0.45,
                    height: 1.06,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  day.subtitle,
                  style: const TextStyle(
                    color: Color(0xFF42626C),
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                _dayMissionPanel(
                  accent: accent,
                  path: likelyPath,
                  checkpointCount: day.checkpoints.length,
                ),
              ],
            ),
          ),
          if (slots.isEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'Rest or very light movement. Keep the day clean and let freshness come back.'
                    .tr(),
                style: TextStyle(color: Color(0xFF42626C), height: 1.4),
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            _dayTimeline(slots: slots, accent: accent),
          ],
          if (day.checkpoints.isNotEmpty) ...[
            const SizedBox(height: 10),
            _coachCheckpointPanel(day.checkpoints.take(3).toList(), accent),
          ],
        ],
      ),
    );
  }

  Widget _dayMissionPanel({
    required Color accent,
    required String path,
    required int checkpointCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.94),
            accent.withValues(alpha: 0.07),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.13)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.20),
                  Colors.white.withValues(alpha: 0.92),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.flag_circle_rounded, color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Day mission'.tr(),
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  path,
                  style: const TextStyle(
                    color: Color(0xFF315866),
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (checkpointCount > 0) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                '$checkpointCount ${'checks'.tr()}',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dayTimeline({
    required List<CoachWorkoutSlot> slots,
    required Color accent,
  }) {
    return Column(
      children: [
        for (var i = 0; i < slots.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == slots.length - 1 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 20,
                  child: Column(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (i != slots.length - 1)
                        Container(
                          width: 2,
                          height: 26,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: accent.withValues(alpha: 0.22),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _buildOutlookSessionCard(slots[i])),
              ],
            ),
          ),
      ],
    );
  }

  Widget _coachCheckpointPanel(List<String> checkpoints, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.92),
            accent.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist_rounded, color: accent, size: 18),
              const SizedBox(width: 8),
              Text(
                'Coach checkpoints'.tr(),
                style: const TextStyle(
                  color: Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...checkpoints.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(Icons.done_rounded, size: 12, color: accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: Color(0xFF42626C),
                        height: 1.38,
                      ),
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

  Widget _buildOutlookSessionCard(CoachWorkoutSlot slot) {
    final workout = slot.workout;
    final color = _trainingColor(workout.type);
    final targetRange = _workoutTargetRange(workout);
    final sections = _workoutStructureSections(workout);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.94),
            color.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sessionHeaderPanel(slot: slot, color: color, compact: true),
          if (targetRange != null) ...[
            const SizedBox(height: 12),
            _targetRangeCard(
              label: 'Target range',
              value: targetRange,
              color: color,
            ),
          ],
          const SizedBox(height: 12),
          _sessionBreakdownCard(
            sections: sections,
            color: color,
            objective: workout.objective,
            cue: workout.executionCue,
            fueling: workout.fueling,
            fallback: workout.fallback,
            compact: true,
          ),
          if (workout.type != TrainingType.rest) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openCoachWorkoutActions(workout),
                    icon: const Icon(Icons.event_repeat_rounded, size: 18),
                    label: Text('Move'.tr(context)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.ensureContrast(
                        color,
                        Colors.white,
                        minRatio: 4.5,
                      ),
                      side: BorderSide(
                        color: AppTheme.ensureContrast(
                          color,
                          Colors.white,
                          minRatio: 3.0,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withFocusRingSide(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _startCoachWorkout(workout),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text('Start workout'.tr(context)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.ensureContrast(
                        color,
                        Colors.white,
                        minRatio: 4.5,
                      ),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<CoachWorkoutSlot> _slotsForDay(CoachDayPlan day) {
    if (day.slots.isNotEmpty) return day.slots;
    return day.workouts
        .map(
          (workout) => CoachWorkoutSlot(
            partOfDay: CoachDayPart.afternoon,
            workout: workout,
          ),
        )
        .toList();
  }

  Widget _buildCoachCallSessionCard(CoachWorkoutSlot slot) {
    final workout = slot.workout;
    final color = _trainingColor(workout.type);
    final targetRange = _workoutTargetRange(workout);
    final sections = _workoutStructureSections(workout);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.16),
            const Color(0xFFFFFFFF).withValues(alpha: 0.90),
            const Color(0xFFE9FBFF).withValues(alpha: 0.68),
          ],
          stops: const [0, 0.56, 1],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.24)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.14),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sessionHeaderPanel(slot: slot, color: color, compact: false),
          if (targetRange != null) ...[
            const SizedBox(height: 12),
            _targetRangeCard(
              label: 'Target range',
              value: targetRange,
              color: color,
            ),
          ],
          const SizedBox(height: 12),
          _sessionBreakdownCard(
            sections: sections,
            color: color,
            objective: workout.objective,
            cue: workout.executionCue,
            fueling: workout.fueling,
            fallback: workout.fallback,
            compact: false,
          ),
        ],
      ),
    );
  }

  Widget _buildNextDayPreviewRow(CoachDayPlan day) {
    final slots = _slotsForDay(day);
    final summary = slots.isEmpty
        ? 'Recovery or no training window.'
        : slots
              .map(
                (slot) => '${slot.partOfDay.shortLabel} ${slot.workout.title}',
              )
              .join(' • ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF3EBDE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3D5C1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _strainColor(day.strain).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _dfWeekday.format(day.date),
              style: TextStyle(
                color: _strainColor(day.strain),
                fontWeight: FontWeight.w800,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day.title,
                  style: const TextStyle(
                    color: Color(0xFF06364D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: const TextStyle(
                    color: Color(0xFF315866),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coachSignalChip({
    required IconData icon,
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.92),
            accent.withValues(alpha: 0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF6B6558),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF06364D),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _weekOutlookPath(CoachDayPlan day) {
    final workouts = day.slots.isEmpty
        ? day.workouts
        : day.slots.map((slot) => slot.workout).toList();
    if (workouts.isEmpty) {
      return 'Let the day stay light so the body can absorb the block.';
    }
    if (workouts.any((workout) => workout.isKeySession)) {
      return 'This is one of the important days of the week, so arrive calm and keep the execution clean.';
    }
    if (day.strain == CoachStrain.low || day.strain == CoachStrain.off) {
      return 'Use this day to rebuild freshness and keep the next hard day feeling available.';
    }
    return 'Keep the day controlled so it supports the week instead of quietly draining it.';
  }

  static DateTime _mondayOf(DateTime date) => DateTime(
    date.year,
    date.month,
    date.day,
  ).subtract(Duration(days: date.weekday - 1));

  Future<void> _selectLifeMode(PlanLifeMode mode) async {
    HapticService.selection();
    final nextState = PlanLifeModeState(mode: mode, startedAt: DateTime.now());
    await AdaptivePlanCompanionService.instance.setLifeMode(nextState);
    if (!mounted) return;
    await _loadCoachWorkspace(silent: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mode == PlanLifeMode.normal
              ? 'Standard training plan restored.'.tr(context)
              : 'Mode "{mode}" activated.'.trWith({
                  'mode': mode.localizedLabel,
                }),
        ),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
      ),
    );
  }

  Future<void> _applyPaceInsight(PaceInsightRecommendation insight) async {
    HapticService.selection();
    await AdaptivePlanCompanionService.instance.applyPaceInsightDelta(
      insight.suggestedDeltaSecPerKm,
    );
    final currentSynced = _syncedWeek;
    if (currentSynced != null) {
      final adjusted = AdaptivePlanCompanionService.instance
          .applyPaceDeltaToWeekPlan(
            currentSynced,
            insight.suggestedDeltaSecPerKm,
          );
      await _planService.saveWeeklyPlan(adjusted);
    }
    if (!mounted) return;
    await _loadCoachWorkspace(silent: true);
    if (!mounted) return;
    final units = UnitPreferencesService.instance;
    final deltaDisplay = units.isImperial
        ? (insight.suggestedDeltaSecPerKm.abs() /
                  UnitPreferencesService.kmToMiles)
              .round()
        : insight.suggestedDeltaSecPerKm.abs();
    final paceSuffix = 's/${units.distanceUnit}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          insight.suggestedDeltaSecPerKm < 0
              ? 'Plan target paces sped up by {delta} {unit}.'.trWith({
                  'delta': '$deltaDisplay',
                  'unit': paceSuffix,
                })
              : 'Plan target paces slowed down by {delta} {unit}.'.trWith({
                  'delta': '$deltaDisplay',
                  'unit': paceSuffix,
                }),
        ),
        duration: const Duration(seconds: 5),
        showCloseIcon: true,
      ),
    );
  }

  Future<void> _dismissPaceInsight(PaceInsightRecommendation insight) async {
    HapticService.selection();
    await AdaptivePlanCompanionService.instance.dismissPaceInsightDelta(
      insight.suggestedDeltaSecPerKm,
    );
    if (!mounted) return;
    setState(() {
      _dismissedPaceDeltaSecPerKm = insight.suggestedDeltaSecPerKm;
    });
  }

  Widget _buildLifeModeAndPaceInsightsStrip() {
    final insight = _paceInsight;
    final showPaceInsight =
        insight != null &&
        insight.shouldAdjust &&
        _dismissedPaceDeltaSecPerKm != insight.suggestedDeltaSecPerKm &&
        _appliedPaceDeltaSecPerKm != insight.suggestedDeltaSecPerKm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Plan mode'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF111111),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _lifeModeState.mode.localizedLabel,
                    style: TextStyle(
                      color: AppTheme.resolveLightForeground(
                        AppTheme.trackOrange,
                        AppTheme.shellSurface,
                        minRatio: 4.5,
                      ),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: PlanLifeMode.values.map((mode) {
                    final selected = _lifeModeState.mode == mode;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(mode.localizedLabel),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: const Color(0xFF111111),
                        backgroundColor: const Color(0xFFF2F2F7),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF6C6C70),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        side: BorderSide(
                          color: selected
                              ? const Color(0xFF111111)
                              : const Color(0xFFE5E5EA),
                          width: 0.6,
                        ),
                        onSelected: (_) => _selectLifeMode(mode),
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (_lifeModeState.mode != PlanLifeMode.normal) ...[
                const SizedBox(height: 8),
                Text(
                  _lifeModeState.mode.localizedDescription,
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (showPaceInsight) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.speed_rounded,
                    color: Color(0xFFFF5E3A),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        insight.localizedHeadline,
                        style: const TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        insight.localizedReason,
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      CyraResponsiveActionRow(
                        children: [
                          FilledButton(
                            key: const Key('pace_insight_apply_button'),
                            onPressed: () => _applyPaceInsight(insight),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF111111),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: Text('Apply'.tr(context)),
                          ),
                          TextButton(
                            key: const Key('pace_insight_dismiss_button'),
                            onPressed: () => _dismissPaceInsight(insight),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF6C6C70),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 34),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: Text('Dismiss'.tr(context)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _czechWorkoutTitle(String raw) {
    final trimmed = raw.trim();
    switch (trimmed.toLowerCase()) {
      case 'cadence support spin':
        return 'Cycling cadence'.tr();
      case 'easy run':
        return 'Easy run'.tr();
      case 'recovery run':
        return 'Recovery run'.tr();
      case 'tempo run':
        return 'Tempo run'.tr();
      case 'long run':
        return 'Long run'.tr();
      case 'intervals':
      case 'interval run':
        return 'Interval training'.tr();
      case 'strength':
      case 'strength session':
        return 'Strength training'.tr();
      case 'easy ride':
      case 'endurance ride':
        return 'Endurance ride'.tr();
      default:
        return trimmed.tr();
    }
  }

  String _czechIntensityLabel(String raw) {
    final trimmed = raw.trim();
    switch (trimmed.toLowerCase()) {
      case 'z1-z2 / easy endurance':
        return 'Z1–Z2 · Easy endurance'.tr();
      case 'easy endurance':
        return 'Easy endurance'.tr();
      case 'moderate aerobic':
        return 'Moderate aerobic'.tr();
      case 'threshold':
      case 'tempo':
        return 'Threshold pace'.tr();
      case 'vo2 max':
      case 'high intensity':
        return 'High intensity'.tr();
      case 'recovery':
        return 'Recovery'.tr();
      default:
        return trimmed.tr();
    }
  }

  String _czechPhaseLabel(CoachPhase phase) {
    switch (phase) {
      case CoachPhase.reset:
        return 'Recovery phase'.tr();
      case CoachPhase.base:
        return 'Base phase'.tr();
      case CoachPhase.build:
        return 'Build phase'.tr();
      case CoachPhase.peak:
        return 'Peak phase'.tr();
      case CoachPhase.taper:
        return 'Taper phase'.tr();
      case CoachPhase.race:
        return 'Race phase'.tr();
      case CoachPhase.transition:
        return 'Transition phase'.tr();
    }
  }

  String _czechDisciplineLabel(CoachDiscipline discipline) {
    switch (discipline) {
      case CoachDiscipline.running:
        return 'Running'.tr();
      case CoachDiscipline.cycling:
        return 'Cycling'.tr();
      case CoachDiscipline.hybrid:
        return 'Run + Bike'.tr();
    }
  }

  String _czechGoalLabel(CoachGoal goal) {
    switch (goal) {
      case CoachGoal.consistency:
        return 'Consistency'.tr();
      case CoachGoal.specialist400m:
        return '400 m';
      case CoachGoal.specialist800m:
        return '800 m';
      case CoachGoal.specialist1500m:
        return '1500 m';
      case CoachGoal.specialist3000m:
        return '3000 m';
      case CoachGoal.first5k:
        return 'First 5K'.tr();
      case CoachGoal.faster5k:
        return 'Faster 5K'.tr();
      case CoachGoal.faster10k:
        return 'Faster 10K'.tr();
      case CoachGoal.halfMarathon:
        return 'Half marathon'.tr();
      case CoachGoal.marathon:
        return 'Marathon'.tr();
      case CoachGoal.ultra:
        return 'Ultra distance'.tr();
      case CoachGoal.bikeBase:
        return 'Cycling base'.tr();
      case CoachGoal.granFondo:
        return 'Gran Fondo';
      case CoachGoal.climbingBlock:
        return 'Climbing block'.tr();
      case CoachGoal.duathlon:
        return 'Duathlon'.tr();
      case CoachGoal.returnToSport:
        return 'Return to sport'.tr();
    }
  }

  String _czechModelLabel(CoachIntensityModel model) {
    switch (model) {
      case CoachIntensityModel.conservative:
        return 'Conservative'.tr();
      case CoachIntensityModel.polarized:
        return 'Polarized'.tr();
      case CoachIntensityModel.pyramidal:
        return 'Pyramidal'.tr();
      case CoachIntensityModel.thresholdFocused:
        return 'Threshold'.tr();
    }
  }
}
