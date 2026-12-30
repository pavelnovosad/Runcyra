import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../widgets/common/cyra_snack_bar.dart';
import 'package:flutter/semantics.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../models/training_plan.dart';
import '../../services/crash_reporting_service.dart';
import '../../services/training/training_plan_service.dart';
import '../../services/training/training_service.dart';
import '../../services/nutrition/nutrition_service.dart';
import '../../services/streak_service.dart';
import '../../services/strava/strava_auth_service.dart';
import '../../services/strava/strava_service.dart';
import '../../services/sync/activity_sync_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../models/training_session.dart';
import '../../utils/calendar_date_utils.dart';
import '../../utils/formatters.dart';
import '../../widgets/calendar/activity_calendar.dart';
import '../../widgets/cyra/cyra.dart';
import 'training_session_detail_screen.dart';
import 'add_edit_training_session_screen.dart';
import '../../services/haptic_service.dart';

class TrainingCalendarScreen extends StatefulWidget {
  final int refreshRevision;

  const TrainingCalendarScreen({super.key, this.refreshRevision = 0});

  @override
  State<TrainingCalendarScreen> createState() => _TrainingCalendarScreenState();
}

class _TrainingCalendarScreenState extends State<TrainingCalendarScreen> {
  final TrainingService _trainingService = TrainingService();
  final TrainingPlanService _planService = TrainingPlanService();
  late final NutritionService _nutritionService;
  bool _nutritionInitialized = false;
  final StreakService _streakService = StreakService();
  late final StravaAuthService _stravaAuthService;
  late final ActivitySyncService _syncService;

  DateTime _focusedMonth = DateTime.now();
  DateTime? _cachedNutritionMonth;
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = true;
  bool _isSyncing = false;

  // View state (Strava Training Log vs Month Grid)
  String _viewMode = 'log'; // 'log' = Strava Weekly Log, 'month' = Month Grid
  StravaCalendarMetric _metric = StravaCalendarMetric.distance;
  ActivityType? _sportFilter;

  Map<DateTime, List<TrainingSession>> _sessionsByDate = {};
  Map<DateTime, List<FoodEntry>> _mealEntriesByDate = {};
  Map<DateTime, List<HydrationEntry>> _hydrationEntriesByDate = {};
  Map<DateTime, List<SupplementRoutineEntry>> _supplementEntriesByDate = {};
  Map<String, List<({WeeklyPlan plan, PlannedWorkout workout})>>
  _plannedByDateKey = const {};
  Map<DateTime, List<PlannedWorkout>> _plannedWorkoutsByDate = const {};

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  double _monthDistance = 0;
  Duration _monthDuration = Duration.zero;
  double _monthElevation = 0;
  int _currentStreak = 0;
  int _longestStreak = 0;
  List<FoodEntry>? _cachedAllMealEntries;
  List<HydrationEntry>? _cachedAllHydrationEntries;
  List<SupplementRoutineEntry>? _cachedAllSupplementEntries;
  bool _streaksComputed = false;
  double _cachedMaxMetricValue = 10.0;
  List<CalendarWeekSummary> _cachedWeekSummaries = const [];

  void _rebuildCalendarMetricsCache() {
    final result = CalendarWeekSummary.computeForMonth(
      focusedMonth: _focusedMonth,
      sessionsByDate: _sessionsByDate,
      metric: _metric,
      sportFilter: _sportFilter,
    );
    _cachedMaxMetricValue = result.maxMetricValue;
    _cachedWeekSummaries = result.weeks;
  }

  @override
  void initState() {
    super.initState();
    _stravaAuthService = StravaAuthService.instance;
    _syncService = ActivitySyncService(
      authService: _stravaAuthService,
      stravaService: StravaService(_stravaAuthService),
      trainingService: _trainingService,
    );
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _initialize();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant TrainingCalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision &&
        _nutritionInitialized) {
      unawaited(
        _loadData(forceRefreshNutrition: true, skipBackgroundSync: true),
      );
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    super.dispose();
  }

  Future<void> _initialize() async {
    final results = await Future.wait([
      _stravaAuthService.init(),
      NutritionService.init(),
    ]);
    _nutritionService = results[1] as NutritionService;
    _nutritionInitialized = true;
    await _loadData();
  }

  Future<void> _loadData({
    bool forceRefreshNutrition = false,
    bool skipBackgroundSync = false,
  }) async {
    setState(() => _isLoading = true);

    final monthKey = DateTime(_focusedMonth.year, _focusedMonth.month);
    final needNutrition =
        forceRefreshNutrition ||
        _cachedNutritionMonth != monthKey ||
        _cachedAllMealEntries == null ||
        _cachedAllHydrationEntries == null ||
        _cachedAllSupplementEntries == null;
    final needStreaks = forceRefreshNutrition || !_streaksComputed;

    final monthStart = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final monthEnd = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0);
    final mealEntriesFuture = needNutrition
        ? _nutritionService.getMealEntries(start: monthStart, end: monthEnd)
        : Future.value(_cachedAllMealEntries!);
    final hydrationEntriesFuture = needNutrition
        ? _nutritionService.getHydrationEntries(
            start: monthStart,
            end: monthEnd,
          )
        : Future.value(_cachedAllHydrationEntries!);
    final supplementEntriesFuture = needNutrition
        ? _nutritionService.getSupplementEntries(
            start: monthStart,
            end: monthEnd,
          )
        : Future.value(_cachedAllSupplementEntries!);
    final allSessionsFuture = needStreaks
        ? _loadAllStreakSessions()
        : Future.value(const <TrainingSession>[]);
    final monthSessionsFuture = needStreaks
        ? Future.value(const <TrainingSession>[])
        : _trainingService.getSessionsForMonth(
            _focusedMonth.year,
            _focusedMonth.month,
          );
    final weeklyPlansFuture = _planService.getAllWeeklyPlans();

    await Future.wait([
      monthSessionsFuture,
      mealEntriesFuture,
      hydrationEntriesFuture,
      supplementEntriesFuture,
      allSessionsFuture,
      weeklyPlansFuture,
    ]);

    final monthSessionsRaw = await monthSessionsFuture;
    final allMealEntries = await mealEntriesFuture;
    final allHydrationEntries = await hydrationEntriesFuture;
    final allSupplementEntries = await supplementEntriesFuture;
    final streakSessions = await allSessionsFuture;
    final weeklyPlans = await weeklyPlansFuture;
    final sessions = needStreaks
        ? streakSessions
              .where(
                (s) =>
                    s.dateTime.year == _focusedMonth.year &&
                    s.dateTime.month == _focusedMonth.month,
              )
              .toList(growable: false)
        : monthSessionsRaw;
    var streakData = _currentStreak;
    var longestStreakData = _longestStreak;

    _cachedNutritionMonth = monthKey;
    _cachedAllMealEntries = allMealEntries;
    _cachedAllHydrationEntries = allHydrationEntries;
    _cachedAllSupplementEntries = allSupplementEntries;

    final sessionsByDate = <DateTime, List<TrainingSession>>{};
    final mealEntriesByDate = <DateTime, List<FoodEntry>>{};
    final hydrationEntriesByDate = <DateTime, List<HydrationEntry>>{};
    final supplementEntriesByDate = <DateTime, List<SupplementRoutineEntry>>{};

    for (final session in sessions) {
      final date = calendarDay(session.dateTime);
      sessionsByDate.putIfAbsent(date, () => []).add(session);
    }

    for (final entry in allMealEntries) {
      if (entry.timestamp.year == _focusedMonth.year &&
          entry.timestamp.month == _focusedMonth.month) {
        mealEntriesByDate
            .putIfAbsent(calendarDay(entry.timestamp), () => [])
            .add(entry);
      }
    }

    for (final entry in allHydrationEntries) {
      if (entry.timestamp.year == _focusedMonth.year &&
          entry.timestamp.month == _focusedMonth.month) {
        hydrationEntriesByDate
            .putIfAbsent(calendarDay(entry.timestamp), () => [])
            .add(entry);
      }
    }

    for (final entry in allSupplementEntries) {
      if (entry.timestamp.year == _focusedMonth.year &&
          entry.timestamp.month == _focusedMonth.month) {
        supplementEntriesByDate
            .putIfAbsent(calendarDay(entry.timestamp), () => [])
            .add(entry);
      }
    }

    if (needStreaks) {
      final streakResult = await _streakService
          .computeAndSyncStreaksFromSessions(streakSessions);
      _streaksComputed = true;
      streakData = streakResult.currentStreak;
      longestStreakData = streakResult.longestStreak;
    }

    final plannedByDateKey =
        <String, List<({WeeklyPlan plan, PlannedWorkout workout})>>{};
    final plannedWorkoutsByDate = <DateTime, List<PlannedWorkout>>{};
    for (final plan in weeklyPlans) {
      final monday = DateTime(
        plan.weekStartDate.year,
        plan.weekStartDate.month,
        plan.weekStartDate.day,
      );
      for (final workout in plan.workouts) {
        final workoutDate = monday.add(Duration(days: workout.day.index));
        final normalizedDate = calendarDay(workoutDate);
        final key = _dateKey(workoutDate);
        plannedByDateKey.putIfAbsent(key, () => []).add((
          plan: plan,
          workout: workout,
        ));
        plannedWorkoutsByDate
            .putIfAbsent(normalizedDate, () => [])
            .add(workout);
      }
    }

    if (!mounted) return;
    setState(() {
      _sessionsByDate = sessionsByDate;
      _mealEntriesByDate = mealEntriesByDate;
      _hydrationEntriesByDate = hydrationEntriesByDate;
      _supplementEntriesByDate = supplementEntriesByDate;
      _plannedByDateKey = plannedByDateKey;
      _plannedWorkoutsByDate = plannedWorkoutsByDate;
      _monthDistance = sessions.fold<double>(0, (sum, s) => sum + s.distance);
      _monthDuration = sessions.fold<Duration>(
        Duration.zero,
        (sum, s) => sum + s.duration,
      );
      _monthElevation = sessions.fold<double>(
        0,
        (sum, s) => sum + (s.elevationGain ?? 0),
      );
      _currentStreak = streakData;
      _longestStreak = longestStreakData;
      _isLoading = false;
      _rebuildCalendarMetricsCache();
    });

    // Fire remote month sync in the background without blocking local calendar rendering.
    if (!skipBackgroundSync) {
      _syncVisibleMonthInBackground();
    }
  }

  void _syncVisibleMonthInBackground() {
    if (!_stravaAuthService.isConnected) return;
    final startOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final endOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
    Future<void>(() async {
      try {
        final imported = await _syncService.syncActivitiesForRangeToLocal(
          startDate: startOfMonth,
          endDate: endOfMonth,
        );
        if (imported > 0 && mounted) {
          await _loadData(skipBackgroundSync: true);
        }
      } catch (e, st) {
        unawaited(
          CrashReportingService.instance.recordError(
            e,
            st,
            reason: 'training_calendar_background_month_sync',
          ),
        );
      }
    });
  }

  Future<void> _syncFromStrava() async {
    if (!_stravaAuthService.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        CyraSnackBar.build(
          message: 'Strava is not connected. Connect your account in settings.'
              .tr(context),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSyncing = true);
    HapticService.selection();

    try {
      final result = await _syncService.syncActivitiesToLocal();
      await _loadData(forceRefreshNutrition: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: 'Strava synced: {count} new workouts.'.trWith({
              'count': result.importedCount,
            }, context),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          CyraSnackBar.build(
            message: '${'Sync error'.tr()}: $e',
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<List<TrainingSession>> _loadAllStreakSessions() async {
    return _trainingService.getAllTrainingSessions();
  }

  Future<void> _previousMonth() async {
    HapticService.selection();
    await _changeMonth(-1);
  }

  Future<void> _nextMonth() async {
    HapticService.selection();
    await _changeMonth(1);
  }

  Future<void> _changeMonth(int delta) async {
    final nextMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + delta,
      1,
    );
    final daysInMonth = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
    final safeDay = math.min(_selectedDate.day, daysInMonth);

    setState(() {
      _focusedMonth = nextMonth;
      _selectedDate = DateTime(nextMonth.year, nextMonth.month, safeDay);
    });
    await _loadData();
  }

  Future<void> _onDaySelected(DateTime date) async {
    HapticService.selection();
    setState(() {
      _selectedDate = calendarDay(date);
      _focusedMonth = monthStart(date);
    });
    await _showDayDetail(date);
  }

  Future<void> _showDayDetail(DateTime date) async {
    final normalized = calendarDay(date);
    final sessions = _sessionsByDate[normalized] ?? const [];
    final mealEntries = _mealEntriesByDate[normalized] ?? const [];
    final hydrationEntries = _hydrationEntriesByDate[normalized] ?? const [];
    final supplementEntries = _supplementEntriesByDate[normalized] ?? const [];
    await showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Day details'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DayActivitySheet(
        date: normalized,
        trainingSessions: sessions,
        plannedWorkouts: _plannedWorkoutsByDate[normalized] ?? const [],
        mealEntries: mealEntries,
        hydrationEntries: hydrationEntries,
        supplementEntries: supplementEntries,
        onTrainingTap: (session) async {
          Navigator.pop(ctx);
          final result = await Navigator.push<bool>(
            context,
            cyraPageRoute(
              routeName: '/training_session_detail_screen',
              title: 'Training Session Detail',
              builder: (context) =>
                  TrainingSessionDetailScreen(session: session),
            ),
          );
          if (result == true) _loadData(forceRefreshNutrition: true);
        },
        onAddTraining: () async {
          Navigator.pop(ctx);
          final result = await Navigator.push(
            context,
            cyraPageRoute(
              routeName: '/add_edit_training_session_screen',
              title: 'Add Edit Training Session',
              builder: (context) =>
                  AddEditTrainingSessionScreen(initialDate: normalized),
            ),
          );
          if (result == true) _loadData(forceRefreshNutrition: true);
        },
      ),
    );
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatCompactDuration(d);

  Widget _buildStravaSummaryBar() {
    final totalSessions = _sessionsByDate.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: TopLitSurface(
        borderRadius: 20,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _buildSummaryItem(
              label: 'Distance'.tr(context),
              value: RunCyraFormatters.formatDistanceKm(
                _monthDistance,
                decimals: 1,
              ),
              accentColor: StravaSportPalette.runOrange,
            ),
            _buildSummaryDivider(),
            _buildSummaryItem(
              label: 'Time'.tr(context),
              value: _formatDuration(_monthDuration),
            ),
            _buildSummaryDivider(),
            _buildSummaryItem(
              label: 'Elevation'.tr(context),
              value: '+${_monthElevation.round()} m',
            ),
            _buildSummaryDivider(),
            _buildSummaryItem(
              label: 'Workouts'.tr(context),
              value: '$totalSessions',
            ),
            _buildSummaryDivider(),
            _buildSummaryItem(
              label: 'Streak'.tr(context),
              value: _longestStreak > _currentStreak
                  ? '$_currentStreak d (${_longestStreak}d max)'
                  : '$_currentStreak d',
              icon: Icons.local_fire_department_rounded,
              iconColor: StravaSportPalette.runOrange,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem({
    required String label,
    required String value,
    Color? accentColor,
    IconData? icon,
    Color? iconColor,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: AppTheme.shellMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: iconColor),
                const SizedBox(width: 2),
              ],
              Flexible(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor ?? AppTheme.shellText,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryDivider() {
    return Container(
      width: 0.8,
      height: 22,
      color: Colors.black.withValues(alpha: 0.08),
    );
  }

  // ── Strava View & Metric Control Deck ────────────────────────────────────────

  Widget _buildStravaControlsDeck() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          // Row 1: Editorial View Switch (Log vs Měsíc) & Inline Metric Toggles
          Row(
            children: [
              Semantics(
                role: SemanticsRole.tabBar,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildModeTab(
                      label: 'Log',
                      isActive: _viewMode == 'log',
                      onTap: () {
                        HapticService.selection();
                        setState(() => _viewMode = 'log');
                      },
                    ),
                    const SizedBox(width: 16),
                    _buildModeTab(
                      label: 'Month'.tr(context),
                      isActive: _viewMode == 'month',
                      onTap: () {
                        HapticService.selection();
                        setState(() => _viewMode = 'month');
                      },
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Semantics(
                role: SemanticsRole.radioGroup,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildMetricLink(
                      UnitPreferencesService.instance.isImperial ? 'mi' : 'km',
                      StravaCalendarMetric.distance,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '·',
                        style: TextStyle(
                          color: Color(0xFFAEAEB2),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    _buildMetricLink(
                      'time'.tr(context),
                      StravaCalendarMetric.duration,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '·',
                        style: TextStyle(
                          color: Color(0xFFAEAEB2),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    _buildMetricLink('m', StravaCalendarMetric.elevation),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Row 2: Sport filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: [
                  _buildSportChip(
                    label: 'All sports'.tr(context),
                    filter: null,
                  ),
                  const SizedBox(width: 6),
                  _buildSportChip(
                    label: 'Running'.tr(context),
                    filter: ActivityType.running,
                    color: StravaSportPalette.runOrange,
                    icon: Icons.directions_run_rounded,
                  ),
                  const SizedBox(width: 6),
                  _buildSportChip(
                    label: 'Cycling'.tr(context),
                    filter: ActivityType.cycling,
                    color: StravaSportPalette.rideCyan,
                    icon: Icons.directions_bike_rounded,
                  ),
                  const SizedBox(width: 6),
                  _buildSportChip(
                    label: 'Strength'.tr(context),
                    filter: ActivityType.strengthTraining,
                    color: StravaSportPalette.strengthAmber,
                    icon: Icons.fitness_center_rounded,
                  ),
                  const SizedBox(width: 6),
                  _buildSportChip(
                    label: 'Walking'.tr(context),
                    filter: ActivityType.walking,
                    color: StravaSportPalette.walkGreen,
                    icon: Icons.directions_walk_rounded,
                  ),
                  const SizedBox(width: 6),
                  _buildSportChip(
                    label: 'Swimming'.tr(context),
                    filter: ActivityType.swimming,
                    color: StravaSportPalette.swimTeal,
                    icon: Icons.pool_rounded,
                  ),
                ],
              ),
            ),
          ),
          Semantics(
            liveRegion: true,
            container: true,
            label: 'Filter {filter}: {count} shown'.trWith({
              'filter': _sportFilter?.displayName ?? 'All'.tr(context),
              'count': '{n} activity|{n} activities|{n} activities'.trPlural(
                _sessionsByDate.values
                    .expand((list) => list)
                    .where(
                      (s) =>
                          _sportFilter == null ||
                          s.activityType == _sportFilter,
                    )
                    .length,
                context,
              ),
            }, context),
            child: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTab({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      selected: isActive,
      inMutuallyExclusiveGroup: true,
      semanticRole: SemanticsRole.tab,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isActive ? const Color(0xFF111111) : Colors.transparent,
              width: 1.8,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? const Color(0xFF111111) : AppTheme.shellMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricLink(String label, StravaCalendarMetric metric) {
    final isActive = _metric == metric;
    return CyraFocusableTap(
      selected: isActive,
      inMutuallyExclusiveGroup: true,
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticService.selection();
        setState(() {
          _metric = metric;
          _rebuildCalendarMetricsCache();
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? const Color(0xFF111111) : AppTheme.shellMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildSportChip({
    required String label,
    required ActivityType? filter,
    Color? color,
    IconData? icon,
  }) {
    final isSelected = _sportFilter == filter;
    final activeColor = color ?? const Color(0xFFFF5E3A);
    final selectedFg = AppTheme.resolveLightForeground(
      activeColor,
      AppTheme.shellBackground,
      tintAlpha: 0.14,
      minRatio: 4.5,
    );

    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _sportFilter = filter;
          _rebuildCalendarMetricsCache();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.14)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? activeColor.withValues(alpha: 0.55)
                : Colors.black.withValues(alpha: 0.07),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: isSelected ? selectedFg : AppTheme.shellMuted,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? selectedFg : const Color(0xFF3C3C43),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatLocaleDate(String pattern, DateTime date) {
    final code = AppLocaleController.instance.currentCode;
    return cachedCalendarDateFormat(pattern, code).format(date);
  }

  Widget _buildMonthNavigationHeader() {
    final rawMonth = _formatLocaleDate('LLLL yyyy', _focusedMonth);
    final monthLabel = rawMonth.isEmpty
        ? rawMonth
        : '${rawMonth[0].toUpperCase()}${rawMonth.substring(1)}';
    final now = DateTime.now();
    final isCurrentMonth =
        _focusedMonth.year == now.year && _focusedMonth.month == now.month;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 6),
      child: Row(
        children: [
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              monthLabel,
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const Spacer(),
          if (!isCurrentMonth) ...[
            CyraFocusableTap(
              onTap: () {
                HapticService.selection();
                setState(() {
                  _focusedMonth = monthStart(now);
                  _selectedDate = now;
                });
                _loadData();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: StravaSportPalette.runOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: StravaSportPalette.runOrange.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  'Today'.tr(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.resolveLightForeground(
                      StravaSportPalette.runOrange,
                      AppTheme.shellBackground,
                      tintAlpha: 0.16,
                      minRatio: 4.5,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          _NavChevronButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Previous month'.tr(context),
            onTap: _previousMonth,
          ),
          const SizedBox(width: 4),
          _NavChevronButton(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Next month'.tr(context),
            onTap: _nextMonth,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Training Calendar',
      onRefresh: () => _loadData(forceRefreshNutrition: true),
      body: RefreshIndicator(
        onRefresh: () => _loadData(forceRefreshNutrition: true),
        edgeOffset: MediaQuery.paddingOf(context).top + 108.0,
        child: CustomScrollView(
          physics: AppMotion.bouncingScroll,
          slivers: [
            CyraSliverNavigationBar(
              largeTitle: 'Calendar'.tr(context),
              eyebrow: cachedCalendarDateFormat(
                'yMMMM',
                Localizations.maybeLocaleOf(context)?.languageCode ?? 'en',
              ).format(_focusedMonth).toUpperCase(),
              onRefresh: () => _loadData(forceRefreshNutrition: true),
              actions: [
                if (_isSyncing)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: Semantics(
                        liveRegion: true,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Loading'.tr(),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            StravaSportPalette.runOrange,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  IconButton(
                    icon: Icon(
                      Icons.sync_rounded,
                      size: 20,
                      color: _stravaAuthService.isConnected
                          ? StravaSportPalette.runOrange
                          : AppTheme.shellText,
                    ),
                    tooltip: 'Synchronizovat se Stravou',
                    onPressed: () {
                      _syncFromStrava();
                    },
                  ),
              ],
            ),
            if (_isLoading)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 2,
                  child: Semantics(
                    liveRegion: true,
                    child: const LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        StravaSportPalette.runOrange,
                      ),
                      semanticsLabel: 'Loading training calendar',
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 120),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Strava Summary Ribbon
                  _buildStravaSummaryBar(),
                  // Strava Controls (Log vs Calendar Mode & Metric switch)
                  _buildStravaControlsDeck(),
                  const SizedBox(height: 6),
                  // Month navigation row
                  if (_viewMode == 'log') _buildMonthNavigationHeader(),
                  // View Selection
                  if (_viewMode == 'log')
                    StravaWeeklyLogView(
                      focusedMonth: _focusedMonth,
                      selectedDate: _selectedDate,
                      onDayTap: _onDaySelected,
                      trainingSessionsByDate: _sessionsByDate,
                      mealEntriesByDate: _mealEntriesByDate,
                      hydrationEntriesByDate: _hydrationEntriesByDate,
                      supplementEntriesByDate: _supplementEntriesByDate,
                      plannedWorkoutsByDate: _plannedWorkoutsByDate,
                      metric: _metric,
                      sportFilter: _sportFilter,
                      maxMetricValueOverride: _cachedMaxMetricValue,
                      precomputedWeeks: _cachedWeekSummaries,
                    )
                  else
                    ActivityMonthCalendar(
                      focusedMonth: _focusedMonth,
                      selectedDate: _selectedDate,
                      onPreviousMonth: _previousMonth,
                      onNextMonth: _nextMonth,
                      onDayTap: _onDaySelected,
                      mealEntriesByDate: _mealEntriesByDate,
                      hydrationEntriesByDate: _hydrationEntriesByDate,
                      supplementEntriesByDate: _supplementEntriesByDate,
                      trainingSessionsByDate: _sessionsByDate,
                      plannedWorkoutsByDate: _plannedWorkoutsByDate,
                      metric: _metric,
                      sportFilter: _sportFilter,
                      maxMetricValueOverride: _cachedMaxMetricValue,
                      precomputedWeeks: _cachedWeekSummaries,
                    ),
                  _buildPlannedWorkoutsSection(),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlannedWorkoutsSection() {
    final items =
        _plannedByDateKey[_dateKey(_selectedDate)] ??
        const <({WeeklyPlan plan, PlannedWorkout workout})>[];
    if (items.isEmpty) return const SizedBox.shrink();

    final dateLabel =
        '${_selectedDate.day}. ${_selectedDate.month}. ${_selectedDate.year}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: CyraGroupedSection(
        header: '${'Planned workouts'.tr(context)} • $dateLabel',
        children: [
          for (final entry in items)
            CyraGroupedTile(
              leading: CyraGroupedIcon(
                icon: entry.workout.isCompleted
                    ? Icons.check_circle_rounded
                    : (entry.workout.type == TrainingType.rest
                          ? Icons.hotel_rounded
                          : Icons.event_note_rounded),
                backgroundColor: entry.workout.isCompleted
                    ? const Color(0xFF34C759)
                    : (entry.workout.type == TrainingType.rest
                          ? const Color(0xFF8E8E93)
                          : StravaSportPalette.runOrange),
              ),
              title: entry.workout.title,
              subtitle: _plannedWorkoutSubtitle(entry.workout),
              trailing:
                  (entry.workout.type == TrainingType.rest ||
                      entry.workout.isCompleted)
                  ? null
                  : IconButton(
                      tooltip: 'Move'.tr(context),
                      icon: const Icon(
                        Icons.event_repeat_rounded,
                        size: 20,
                        color: AppTheme.shellText,
                      ),
                      onPressed: () =>
                          _openPlannedWorkoutActions(entry.plan, entry.workout),
                    ),
            ),
        ],
      ),
    );
  }

  String _plannedWorkoutSubtitle(PlannedWorkout workout) {
    final parts = <String>[
      workout.isCompleted ? 'Completed'.tr(context) : 'Planned'.tr(context),
    ];
    final dist = workout.plannedDistance;
    if (dist != null && dist > 0) {
      parts.add(UnitPreferencesService.instance.formatDistance(dist));
    }
    final dur = workout.plannedDuration;
    if (dur != null && dur.inMinutes > 0) {
      parts.add(RunCyraFormatters.formatCompactDuration(dur));
    }
    return parts.join(' • ');
  }

  Future<void> _openPlannedWorkoutActions(
    WeeklyPlan plan,
    PlannedWorkout workout,
  ) async {
    if (workout.isCompleted || workout.type == TrainingType.rest) return;
    HapticService.selection();
    final messenger = ScaffoldMessenger.of(context);
    final movedMsg = 'Workout moved'.tr(context);
    final swappedMsg = 'Workouts swapped'.tr(context);
    final skippedMsg = 'Workout skipped'.tr(context);
    final swappableWorkouts = plan.workouts
        .where(
          (w) =>
              w.id != workout.id &&
              !w.isCompleted &&
              w.type != TrainingType.rest &&
              w.day != workout.day,
        )
        .toList();
    final selection = await CyraModal.showActionSheet<String>(
      context: context,
      title: workout.title,
      actions: <CyraActionSheetItem<String>>[
        for (final day in WeekDay.values)
          if (day != workout.day)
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
        planId: plan.id,
        workoutId: workout.id,
      );
      feedback = skippedMsg;
    } else if (selection.startsWith('swap:')) {
      final otherId = selection.replaceFirst('swap:', '');
      ok = await _planService.swapWorkoutDays(
        planId: plan.id,
        firstWorkoutId: workout.id,
        secondWorkoutId: otherId,
      );
      feedback = swappedMsg;
    } else {
      final dayName = selection.replaceFirst('move:', '');
      final targetDay = WeekDay.values.firstWhere((d) => d.name == dayName);
      ok = await _planService.moveWorkoutToDay(
        planId: plan.id,
        workoutId: workout.id,
        targetDay: targetDay,
      );
      feedback = movedMsg;
    }
    if (!mounted || !ok) return;
    HapticService.success();
    await _loadData(skipBackgroundSync: true);
    messenger.showSnackBar(SnackBar(content: Text(feedback)));
  }
}

class _NavChevronButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _NavChevronButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        icon: Icon(icon, size: 20, color: AppTheme.shellText),
        padding: EdgeInsets.zero,
        splashRadius: 16,
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}
