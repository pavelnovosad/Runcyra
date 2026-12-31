import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../common/accessible_visual_encoding.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../models/nutrition_models.dart';
import '../../theme/app_theme.dart';
import '../../models/training_plan.dart';
import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/calendar_date_utils.dart';
import '../../utils/formatters.dart';
import '../cyra/cyra_focusable_tap.dart';

final Map<String, DateFormat> _calendarDateFormatCache = <String, DateFormat>{};

DateFormat cachedCalendarDateFormat(String pattern, [String? locale]) {
  final key = '$pattern|${locale ?? ''}';
  final existing = _calendarDateFormatCache[key];
  if (existing != null) return existing;
  if (_calendarDateFormatCache.length >= 32) {
    _calendarDateFormatCache.remove(_calendarDateFormatCache.keys.first);
  }
  DateFormat format;
  try {
    format = locale == null || locale.isEmpty
        ? DateFormat(pattern)
        : DateFormat(pattern, locale);
  } catch (_) {
    format = DateFormat(pattern);
  }
  _calendarDateFormatCache[key] = format;
  return format;
}

bool _matchesCalendarSport(ActivityType type, ActivityType? sportFilter) {
  if (sportFilter == null) return true;
  if (sportFilter == ActivityType.running) {
    return type == ActivityType.running || type == ActivityType.trailRunning;
  }
  if (sportFilter == ActivityType.cycling) {
    return type == ActivityType.cycling || type == ActivityType.mountainBiking;
  }
  if (sportFilter == ActivityType.strengthTraining) {
    return type == ActivityType.strengthTraining ||
        type == ActivityType.workout ||
        type == ActivityType.yoga;
  }
  if (sportFilter == ActivityType.walking) {
    return type == ActivityType.walking || type == ActivityType.hiking;
  }
  if (sportFilter == ActivityType.swimming) {
    return type == ActivityType.swimming || type == ActivityType.rowing;
  }
  return type == sportFilter;
}

/// Precomputed per-week rollup data so day taps and unrelated rebuilds avoid
/// rescanning training sessions inside build().
class CalendarWeekSummary {
  final List<DateTime> days;
  final double distance;
  final Duration duration;
  final double elevation;
  final int workoutCount;

  const CalendarWeekSummary({
    required this.days,
    required this.distance,
    required this.duration,
    required this.elevation,
    required this.workoutCount,
  });

  static List<List<DateTime>> generateWeeksForMonth(DateTime focusedMonth) {
    final firstDayOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final lastDayOfMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    );
    final firstMonday = firstDayOfMonth.subtract(
      Duration(days: firstDayOfMonth.weekday - 1),
    );
    final weeks = <List<DateTime>>[];
    var currentMonday = DateTime(
      firstMonday.year,
      firstMonday.month,
      firstMonday.day,
    );
    while (currentMonday.isBefore(lastDayOfMonth) ||
        isSameCalendarDay(currentMonday, lastDayOfMonth)) {
      weeks.add(
        List.generate(
          7,
          (i) => currentMonday.add(Duration(days: i)),
          growable: false,
        ),
      );
      currentMonday = currentMonday.add(const Duration(days: 7));
    }
    return weeks;
  }

  static ({List<CalendarWeekSummary> weeks, double maxMetricValue})
  computeForMonth({
    required DateTime focusedMonth,
    required Map<DateTime, List<TrainingSession>> sessionsByDate,
    required StravaCalendarMetric metric,
    ActivityType? sportFilter,
  }) {
    double maxVal = 10.0;
    for (final sessions in sessionsByDate.values) {
      for (final s in sessions) {
        if (!_matchesCalendarSport(s.activityType, sportFilter)) continue;
        final val = metric.valueOf(s);
        if (val > maxVal) maxVal = val;
      }
    }

    final weeks = generateWeeksForMonth(focusedMonth);
    final summaries = <CalendarWeekSummary>[];
    for (final days in weeks) {
      double distance = 0;
      Duration duration = Duration.zero;
      double elevation = 0;
      int workoutCount = 0;
      for (final date in days) {
        final raw = sessionsByDate[calendarDay(date)];
        if (raw == null) continue;
        for (final s in raw) {
          if (!_matchesCalendarSport(s.activityType, sportFilter)) continue;
          distance += s.distance;
          duration += s.duration;
          elevation += s.elevationGain ?? 0;
          workoutCount++;
        }
      }
      summaries.add(
        CalendarWeekSummary(
          days: days,
          distance: distance,
          duration: duration,
          elevation: elevation,
          workoutCount: workoutCount,
        ),
      );
    }
    return (weeks: summaries, maxMetricValue: maxVal);
  }
}

// ── Strava Sport Theme & Palettes ──────────────────────────────────────────────

class StravaSportPalette {
  static const Color runOrange = Color(0xFFFC4C02); // Signature Strava Orange
  static const Color rideCyan = Color(
    0xFF00A7E1,
  ); // Strava Electric Blue / Cyan
  static const Color swimTeal = Color(0xFF00C49F); // Strava Aqua / Teal
  static const Color strengthAmber = Color(
    0xFFF59E0B,
  ); // Strava Workout Gold / Amber
  static const Color walkGreen = Color(0xFF10B981); // Forest / Hike Green
  static const Color otherViolet = Color(0xFF8B5CF6); // Winter & Other Sports

  static Color colorFor(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return runOrange;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return rideCyan;
      case ActivityType.swimming:
      case ActivityType.rowing:
        return swimTeal;
      case ActivityType.strengthTraining:
      case ActivityType.workout:
      case ActivityType.yoga:
      case ActivityType.elliptical:
        return strengthAmber;
      case ActivityType.walking:
      case ActivityType.hiking:
        return walkGreen;
      case ActivityType.skiing:
      case ActivityType.snowboarding:
      case ActivityType.skating:
      case ActivityType.soccer:
      case ActivityType.other:
        return otherViolet;
    }
  }

  static IconData iconFor(ActivityType type) {
    switch (type) {
      case ActivityType.running:
      case ActivityType.trailRunning:
      case ActivityType.treadmill:
        return Icons.directions_run_rounded;
      case ActivityType.cycling:
      case ActivityType.mountainBiking:
        return Icons.directions_bike_rounded;
      case ActivityType.swimming:
        return Icons.pool_rounded;
      case ActivityType.rowing:
        return Icons.rowing_rounded;
      case ActivityType.strengthTraining:
      case ActivityType.workout:
        return Icons.fitness_center_rounded;
      case ActivityType.yoga:
        return Icons.self_improvement_rounded;
      case ActivityType.walking:
      case ActivityType.hiking:
        return Icons.directions_walk_rounded;
      case ActivityType.skiing:
      case ActivityType.snowboarding:
        return Icons.downhill_skiing_rounded;
      case ActivityType.skating:
        return Icons.ice_skating_rounded;
      case ActivityType.soccer:
        return Icons.sports_soccer_rounded;
      default:
        return Icons.sports_rounded;
    }
  }

  static String nameFor(ActivityType type) {
    switch (type) {
      case ActivityType.running:
        return 'Run'.tr();
      case ActivityType.trailRunning:
        return 'Trail run'.tr();
      case ActivityType.treadmill:
        return 'Treadmill'.tr();
      case ActivityType.cycling:
        return 'Ride'.tr();
      case ActivityType.mountainBiking:
        return 'Mountain bike'.tr();
      case ActivityType.swimming:
        return 'Swim'.tr();
      case ActivityType.rowing:
        return 'Rowing'.tr();
      case ActivityType.strengthTraining:
        return 'Strength'.tr();
      case ActivityType.workout:
        return 'Conditioning'.tr();
      case ActivityType.yoga:
        return 'Yoga'.tr();
      case ActivityType.walking:
        return 'Walk'.tr();
      case ActivityType.hiking:
        return 'Hike'.tr();
      default:
        return type.displayName;
    }
  }
}

// ── Strava Calendar Metric ───────────────────────────────────────────────────

enum StravaCalendarMetric { distance, duration, elevation }

extension StravaCalendarMetricX on StravaCalendarMetric {
  String get label {
    switch (this) {
      case StravaCalendarMetric.distance:
        return 'Distance'.tr();
      case StravaCalendarMetric.duration:
        return 'Time'.tr();
      case StravaCalendarMetric.elevation:
        return 'Elevation'.tr();
    }
  }

  String get shortUnit {
    switch (this) {
      case StravaCalendarMetric.distance:
        return UnitPreferencesService.instance.isImperial ? 'mi' : 'km';
      case StravaCalendarMetric.duration:
        return 'min';
      case StravaCalendarMetric.elevation:
        return 'm';
    }
  }

  double valueOf(TrainingSession session) {
    switch (this) {
      case StravaCalendarMetric.distance:
        return session.distance;
      case StravaCalendarMetric.duration:
        return session.duration.inMinutes.toDouble();
      case StravaCalendarMetric.elevation:
        return (session.elevationGain ?? 0.0);
    }
  }

  String formatValue(TrainingSession session, {bool compact = false}) {
    switch (this) {
      case StravaCalendarMetric.distance:
        if (session.distance <= 0) {
          final m = session.duration.inMinutes;
          return '${m}m';
        }
        final displayDistance = UnitPreferencesService.instance.isImperial
            ? session.distance * UnitPreferencesService.kmToMiles
            : session.distance;
        return compact
            ? (displayDistance >= 10
                  ? displayDistance.toStringAsFixed(0)
                  : displayDistance.toStringAsFixed(1))
            : RunCyraFormatters.formatDistanceKm(session.distance, decimals: 1);
      case StravaCalendarMetric.duration:
        final d = session.duration;
        final h = d.inHours;
        final m = d.inMinutes.remainder(60);
        if (compact) {
          return h > 0 ? '${h}h' : '${m}m';
        }
        return h > 0 ? '${h}h ${m}m' : '${m}m';
      case StravaCalendarMetric.elevation:
        final elev = (session.elevationGain ?? 0).round();
        return compact ? '$elev' : '+$elev m';
    }
  }
}

// ── The Iconic Strava Activity Bubble ────────────────────────────────────────

class StravaActivityBubble extends StatelessWidget {
  final TrainingSession session;
  final StravaCalendarMetric metric;
  final double maxMetricValue;
  final double minDiameter;
  final double maxDiameter;
  final VoidCallback? onTap;

  const StravaActivityBubble({
    super.key,
    required this.session,
    this.metric = StravaCalendarMetric.distance,
    this.maxMetricValue = 25.0,
    this.minDiameter = 28.0,
    this.maxDiameter = 48.0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final value = metric.valueOf(session);
    final safeMax = math.max(maxMetricValue, 1.0);
    final ratio = (value / safeMax).clamp(0.0, 1.0);
    // Square root scaling provides true perceptual area scaling like Strava's bubbles
    final scaledDiameter =
        minDiameter + (maxDiameter - minDiameter) * math.sqrt(ratio);
    final sportColor = StravaSportPalette.colorFor(session.activityType);
    final bubbleFill = AppTheme.resolveLightForeground(
      sportColor,
      AppTheme.shellSurface,
      minRatio: 4.8,
    );
    final bubbleEdge = Color.alphaBlend(
      bubbleFill.withValues(alpha: 0.98),
      AppTheme.shellSurface,
    );
    final bubbleFg = AppTheme.onSurfaceForBackground(bubbleEdge, minRatio: 4.5);
    final sportIcon = StravaSportPalette.iconFor(session.activityType);
    final formatted = metric.formatValue(session, compact: true);
    final isRace = session.isRace;

    final bubble = Tooltip(
      message:
          '${session.displayTitle}\n${RunCyraFormatters.formatDistanceKm(session.distance, decimals: 1)} · ${session.duration.inMinutes}m',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        width: scaledDiameter,
        height: scaledDiameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.25, -0.35),
            radius: 0.85,
            colors: [bubbleFill, bubbleFill.withValues(alpha: 0.98)],
          ),
          border: Border.all(
            color: isRace
                ? const Color(0xFFFBBF24)
                : Colors.white.withValues(alpha: 0.35),
            width: isRace ? 2.0 : 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: sportColor.withValues(alpha: isRace ? 0.45 : 0.28),
              blurRadius: isRace ? 8 : 5,
              spreadRadius: isRace ? 1.0 : 0,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (scaledDiameter >= 36) ...[
              Icon(
                sportIcon,
                size: scaledDiameter >= 42 ? 13 : 11,
                color: bubbleFg,
              ),
              const SizedBox(height: 1),
            ],
            Text(
              formatted,
              style: TextStyle(
                fontSize: scaledDiameter >= 42
                    ? 10.5
                    : (scaledDiameter >= 34 ? 9.2 : 8.0),
                fontWeight: FontWeight.w800,
                color: bubbleFg,
                letterSpacing: -0.2,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.clip,
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return bubble;
    return CyraFocusableTap(
      onTap: () {
        HapticService.selection();
        onTap?.call();
      },
      child: bubble,
    );
  }
}

// ── Strava Weekly Log View (Iconic Week Rows + Totals Column) ───────────────────

class StravaWeeklyLogView extends StatelessWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onDayTap;
  final Map<DateTime, List<TrainingSession>> trainingSessionsByDate;
  final Map<DateTime, List<FoodEntry>> mealEntriesByDate;
  final Map<DateTime, List<HydrationEntry>> hydrationEntriesByDate;
  final Map<DateTime, List<SupplementRoutineEntry>> supplementEntriesByDate;
  final Map<DateTime, List<PlannedWorkout>> plannedWorkoutsByDate;
  final StravaCalendarMetric metric;
  final ActivityType? sportFilter;
  final double? maxMetricValueOverride;
  final List<CalendarWeekSummary>? precomputedWeeks;

  const StravaWeeklyLogView({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.onDayTap,
    required this.trainingSessionsByDate,
    required this.mealEntriesByDate,
    required this.hydrationEntriesByDate,
    required this.supplementEntriesByDate,
    this.plannedWorkoutsByDate = const {},
    this.metric = StravaCalendarMetric.distance,
    this.sportFilter,
    this.maxMetricValueOverride,
    this.precomputedWeeks,
  });

  bool _matchesSport(ActivityType type) =>
      _matchesCalendarSport(type, sportFilter);

  List<TrainingSession> _filterSessions(List<TrainingSession> sessions) {
    if (sportFilter == null) return sessions;
    return sessions.where((s) => _matchesSport(s.activityType)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final computed = precomputedWeeks == null || maxMetricValueOverride == null
        ? CalendarWeekSummary.computeForMonth(
            focusedMonth: focusedMonth,
            sessionsByDate: trainingSessionsByDate,
            metric: metric,
            sportFilter: sportFilter,
          )
        : null;
    final weekSummaries = precomputedWeeks ?? computed!.weeks;
    final maxMetricValue = maxMetricValueOverride ?? computed!.maxMetricValue;
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weekday label headers
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _WeekdayHeader('Mon'.tr(context)),
                _WeekdayHeader('Tue'.tr(context)),
                _WeekdayHeader('Wed'.tr(context)),
                _WeekdayHeader('Thu'.tr(context)),
                _WeekdayHeader('Fri'.tr(context)),
                _WeekdayHeader('Sat'.tr(context)),
                _WeekdayHeader('Sun'.tr(context)),
              ],
            ),
          ),
          const SizedBox(height: 2),

          // Stack of weekly training rows (no shrinkWrap ListView inside scroll view)
          Column(
            children: [
              for (var i = 0; i < weekSummaries.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _buildWeekRow(weekSummaries[i], maxMetricValue, now),
              ],
            ],
          ),
          const SizedBox(height: 16),

          // Strava Sport Legend at bottom
          _buildStravaLegend(),
        ],
      ),
    );
  }

  Widget _buildWeekRow(
    CalendarWeekSummary summary,
    double maxMetricValue,
    DateTime now,
  ) {
    final weekDays = summary.days;
    final weekDistance = summary.distance;
    final weekDuration = summary.duration;
    final weekElevation = summary.elevation;
    final workoutCount = summary.workoutCount;

    final firstDay = weekDays.first;
    final lastDay = weekDays.last;
    final weekRangeText =
        '${firstDay.day}. – ${lastDay.day}. ${_localizedMonthAbbr(lastDay.month)}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weekly Rollup Header
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              border: Border(
                bottom: BorderSide(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                // Week range
                Text(
                  weekRangeText,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                // Strava Weekly Totals Pill
                if (workoutCount > 0) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        RunCyraFormatters.formatDistanceKm(
                          weekDistance,
                          decimals: 1,
                        ),
                        style: TextStyle(
                          color: AppTheme.resolveLightForeground(
                            StravaSportPalette.runOrange,
                            AppTheme.shellBackground,
                            minRatio: 4.5,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        ' · ',
                        style: TextStyle(
                          color: Colors.black.withValues(alpha: 0.28),
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        _formatShortDuration(weekDuration),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      if (weekElevation > 0) ...[
                        Text(
                          ' · ',
                          style: TextStyle(
                            color: Colors.black.withValues(alpha: 0.28),
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          '+${weekElevation.round()}m',
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11.5,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$workoutCount',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1C1C1E),
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Text(
                    'Recovery week'.tr(),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // 7-Day Columns with Strava Bubbles
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: weekDays.map((date) {
                  return Expanded(
                    child: _buildDayCell(date, maxMetricValue, now),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayCell(DateTime date, double maxMetricValue, DateTime now) {
    final normalized = calendarDay(date);
    final isToday = isSameCalendarDay(date, now);
    final isSelected =
        selectedDate != null && isSameCalendarDay(selectedDate!, date);
    final isCurrentMonth = date.month == focusedMonth.month;

    final rawSessions = trainingSessionsByDate[normalized] ?? const [];
    final sessions = _filterSessions(rawSessions);
    final hasTraining = sessions.isNotEmpty;

    final meals = mealEntriesByDate[normalized] ?? const [];
    final hydration = hydrationEntriesByDate[normalized] ?? const [];
    final supplements = supplementEntriesByDate[normalized] ?? const [];
    final hasNutrition =
        meals.isNotEmpty || hydration.isNotEmpty || supplements.isNotEmpty;
    final planned = (plannedWorkoutsByDate[normalized] ?? const [])
        .where((w) => w.type != TrainingType.rest)
        .toList();
    final hasPlanned = planned.isNotEmpty;
    final allPlannedDone = hasPlanned && planned.every((w) => w.isCompleted);

    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        onDayTap(date);
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: isSelected
              ? const Color(0xFF007AFF).withValues(alpha: 0.10)
              : (isToday
                    ? StravaSportPalette.runOrange.withValues(alpha: 0.08)
                    : Colors.transparent),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF007AFF)
                : (isToday
                      ? StravaSportPalette.runOrange.withValues(alpha: 0.75)
                      : Colors.transparent),
            width: isSelected ? 1.4 : (isToday ? 1.0 : 0),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Day number
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: isToday
                    ? StravaSportPalette.runOrange
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isToday || isSelected
                      ? FontWeight.w800
                      : (hasTraining ? FontWeight.w700 : FontWeight.w500),
                  color: isToday
                      ? AppTheme.onSurfaceForBackground(
                          StravaSportPalette.runOrange,
                        )
                      : (isCurrentMonth
                            ? (isSelected || hasTraining
                                  ? const Color(0xFF1C1C1E)
                                  : const Color(0xFF6C6C70))
                            : AppTheme.resolveLightForeground(
                                AppTheme.shellMuted,
                                isSelected
                                    ? Color.alphaBlend(
                                        const Color(
                                          0xFF007AFF,
                                        ).withValues(alpha: 0.10),
                                        AppTheme.shellSurface,
                                      )
                                    : AppTheme.shellSurface,
                                minRatio: 4.5,
                              )),
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 6),

            // Strava Activity Bubble Area
            SizedBox(
              height: 52,
              child: Center(
                child: hasTraining
                    ? (sessions.length == 1
                          ? StravaActivityBubble(
                              session: sessions.first,
                              metric: metric,
                              maxMetricValue: maxMetricValue,
                              minDiameter: 26.0,
                              maxDiameter: 44.0,
                            )
                          : _buildMultiSessionStack(
                              sessions,
                              maxMetricValue,
                              () => onDayTap(date),
                            ))
                    : (hasPlanned
                          ? _buildPlannedDayBadge(
                              isCompleted: allPlannedDone,
                              isCurrentMonth: isCurrentMonth,
                            )
                          : _buildRestDayDot(isCurrentMonth)),
              ),
            ),

            const SizedBox(height: 4),
            // Micro-indicators for planned workouts & nutrition
            SizedBox(
              height: 6,
              child: hasNutrition || hasPlanned
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasPlanned)
                          _MicroDot(
                            color: allPlannedDone
                                ? const Color(0xFF34C759)
                                : StravaSportPalette.runOrange,
                            shape: allPlannedDone
                                ? VisualGlyphShape.checkCircle
                                : VisualGlyphShape.hollowSquare,
                          ),
                        if (meals.isNotEmpty) ...[
                          if (hasPlanned) const SizedBox(width: 2.5),
                          const _MicroDot(
                            color: Color(0xFFF59E0B),
                            shape: VisualGlyphShape.diamond,
                          ),
                        ],
                        if (hydration.isNotEmpty) ...[
                          if (hasPlanned || meals.isNotEmpty)
                            const SizedBox(width: 2.5),
                          const _MicroDot(
                            color: Color(0xFF38BDF8),
                            shape: VisualGlyphShape.triangle,
                          ),
                        ],
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiSessionStack(
    List<TrainingSession> sessions,
    double maxMetricValue,
    VoidCallback onTap,
  ) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // First activity bubble
        Positioned(
          left: 2,
          child: StravaActivityBubble(
            session: sessions[0],
            metric: metric,
            maxMetricValue: maxMetricValue,
            minDiameter: 22.0,
            maxDiameter: 32.0,
          ),
        ),
        // Second activity bubble
        Positioned(
          right: 2,
          child: StravaActivityBubble(
            session: sessions[1],
            metric: metric,
            maxMetricValue: maxMetricValue,
            minDiameter: 22.0,
            maxDiameter: 32.0,
          ),
        ),
        if (sessions.length > 2)
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 0.6,
                ),
              ),
              child: Text(
                '+${sessions.length - 2}',
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlannedDayBadge({
    required bool isCompleted,
    required bool isCurrentMonth,
  }) {
    final color = isCompleted
        ? const Color(0xFF34C759)
        : StravaSportPalette.runOrange;
    final fillAlpha = isCurrentMonth ? 0.14 : 0.08;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: fillAlpha),
        border: Border.all(
          color: color.withValues(alpha: isCurrentMonth ? 0.72 : 0.38),
          width: 1.4,
        ),
      ),
      child: Icon(
        isCompleted ? Icons.check_rounded : Icons.event_note_rounded,
        size: 13,
        color: AppTheme.resolveLightForeground(
          color,
          AppTheme.shellSurface,
          tintAlpha: fillAlpha,
          minRatio: 3.0,
        ),
      ),
    );
  }

  Widget _buildRestDayDot(bool isCurrentMonth) {
    return Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(
        color: isCurrentMonth
            ? Colors.black.withValues(alpha: 0.14)
            : Colors.transparent,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildStravaLegend() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          _LegendPill(
            color: StravaSportPalette.runOrange,
            label: 'Run'.tr(),
            icon: Icons.directions_run_rounded,
          ),
          _LegendPill(
            color: StravaSportPalette.rideCyan,
            label: 'Ride'.tr(),
            icon: Icons.directions_bike_rounded,
          ),
          _LegendPill(
            color: StravaSportPalette.strengthAmber,
            label: 'Strength'.tr(),
            icon: Icons.fitness_center_rounded,
          ),
          _LegendPill(
            color: StravaSportPalette.walkGreen,
            label: 'Walk'.tr(),
            icon: Icons.directions_walk_rounded,
          ),
          _LegendPill(
            color: StravaSportPalette.swimTeal,
            label: 'Swim'.tr(),
            icon: Icons.pool_rounded,
          ),
        ],
      ),
    );
  }

  static String _localizedMonthAbbr(int month) {
    const keys = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return keys[month - 1].tr();
  }

  static String _formatShortDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }
}

// ── Activity Month Calendar (Upgraded with Strava Bubbles + Month Matrix) ───────

class ActivityMonthCalendar extends StatelessWidget {
  final DateTime focusedMonth;
  final DateTime? selectedDate;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDayTap;
  final Map<DateTime, List<FoodEntry>> mealEntriesByDate;
  final Map<DateTime, List<HydrationEntry>> hydrationEntriesByDate;
  final Map<DateTime, List<SupplementRoutineEntry>> supplementEntriesByDate;
  final Map<DateTime, List<TrainingSession>> trainingSessionsByDate;
  final Map<DateTime, List<PlannedWorkout>> plannedWorkoutsByDate;
  final StravaCalendarMetric metric;
  final ActivityType? sportFilter;
  final double? maxMetricValueOverride;
  final List<CalendarWeekSummary>? precomputedWeeks;

  const ActivityMonthCalendar({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDayTap,
    required this.mealEntriesByDate,
    required this.hydrationEntriesByDate,
    required this.supplementEntriesByDate,
    required this.trainingSessionsByDate,
    this.plannedWorkoutsByDate = const {},
    this.metric = StravaCalendarMetric.distance,
    this.sportFilter,
    this.maxMetricValueOverride,
    this.precomputedWeeks,
  });

  bool _matchesSport(ActivityType type) =>
      _matchesCalendarSport(type, sportFilter);

  List<TrainingSession> _filterSessions(List<TrainingSession> sessions) {
    if (sportFilter == null) return sessions;
    return sessions.where((s) => _matchesSport(s.activityType)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = cachedCalendarDateFormat(
      'MMMM yyyy',
    ).format(focusedMonth);
    final now = DateTime.now();
    final isCurrentMonth =
        focusedMonth.year == now.year && focusedMonth.month == now.month;
    final computed = precomputedWeeks == null || maxMetricValueOverride == null
        ? CalendarWeekSummary.computeForMonth(
            focusedMonth: focusedMonth,
            sessionsByDate: trainingSessionsByDate,
            metric: metric,
            sportFilter: sportFilter,
          )
        : null;
    final maxMetricValue = maxMetricValueOverride ?? computed!.maxMetricValue;
    final weekSummaries = precomputedWeeks ?? computed!.weeks;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: Month / Year + Navigation ──────────────────────────
          Row(
            children: [
              Expanded(
                child: Text(
                  monthLabel,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (!isCurrentMonth) ...[
                CyraFocusableTap(
                  onTap: () {
                    HapticService.selection();
                    onDayTap(now);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: StravaSportPalette.runOrange.withValues(
                        alpha: 0.16,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: StravaSportPalette.runOrange.withValues(
                          alpha: 0.35,
                        ),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      'Today'.tr(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.resolveLightForeground(
                          StravaSportPalette.runOrange,
                          AppTheme.shellSurface,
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
                tooltip: 'Previous month'.tr(),
                onTap: () {
                  HapticService.selection();
                  onPreviousMonth();
                },
              ),
              const SizedBox(width: 4),
              _NavChevronButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Next month'.tr(),
                onTap: () {
                  HapticService.selection();
                  onNextMonth();
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Weekday Headers ───────────────────────────────────────────
          Row(
            children: [
              _WeekdayCell('Mon'.tr(context)),
              _WeekdayCell('Tue'.tr(context)),
              _WeekdayCell('Wed'.tr(context)),
              _WeekdayCell('Thu'.tr(context)),
              _WeekdayCell('Fri'.tr(context)),
              _WeekdayCell('Sat'.tr(context)),
              _WeekdayCell('Sun'.tr(context)),
            ],
          ),
          const SizedBox(height: 8),

          // ── 7-Column Calendar Grid with Strava Bubbles ────────────────
          _buildMonthGrid(maxMetricValue, now),
          const SizedBox(height: 14),

          // ── Selected Day Bento Drawer ────────────────────────────────
          if (selectedDate != null) ...[
            _buildSelectedDayBentoDrawer(context),
            const SizedBox(height: 14),
          ],

          // ── Bottom Legend ─────────────────────────────────────────────
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              const _LegendDot(
                color: Color(0xFF34C759),
                shape: VisualGlyphShape.checkCircle,
                label: 'Done',
              ),
              _LegendDot(
                color: StravaSportPalette.runOrange,
                shape: VisualGlyphShape.hollowSquare,
                label: 'Workout (Strava)'.tr(),
              ),
              _LegendDot(
                color: const Color(0xFFF59E0B),
                shape: VisualGlyphShape.diamond,
                label: 'Nutrition'.tr(),
              ),
              _LegendDot(
                color: const Color(0xFF38BDF8),
                shape: VisualGlyphShape.triangle,
                label: 'Hydration'.tr(),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Weekly Rollup Breakdown List ──────────────────────────────
          _buildWeeklyBreakdownCards(weekSummaries),
        ],
      ),
    );
  }

  Widget _buildSelectedDayBentoDrawer(BuildContext context) {
    final date = calendarDay(selectedDate!);
    final sessions = _filterSessions(trainingSessionsByDate[date] ?? const []);
    final meals = mealEntriesByDate[date] ?? const [];
    final hydration = hydrationEntriesByDate[date] ?? const [];

    final totalKm = sessions.fold<double>(0.0, (sum, s) => sum + s.distance);
    final totalMl = hydration.fold<double>(0.0, (sum, h) => sum + h.amountMl);
    final totalCalories = meals.fold<double>(0.0, (sum, m) => sum + m.calories);

    final dateLabel = cachedCalendarDateFormat(
      'EEEE, d. MMMM',
      Localizations.maybeLocaleOf(context)?.languageCode ?? 'en',
    ).format(selectedDate!);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 13,
                    color: StravaSportPalette.runOrange,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    dateLabel.toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              if (sessions.isNotEmpty)
                Text(
                  RunCyraFormatters.formatDistanceKm(totalKm, decimals: 1),
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (sessions.isNotEmpty) ...[
            ...sessions.map((s) {
              final color = StravaSportPalette.colorFor(s.activityType);
              final icon = StravaSportPalette.iconFor(s.activityType);
              final avgPaceMin = s.averagePaceMinutesPerKm;
              final paceStr = avgPaceMin != null && avgPaceMin > 0
                  ? RunCyraFormatters.formatPaceSeconds(
                      avgPaceMin * 60,
                      includeUnit: true,
                    )
                  : '${s.duration.inMinutes} min';

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        icon,
                        color: AppTheme.resolveLightForeground(
                          color,
                          AppTheme.shellBackground,
                          tintAlpha: 0.15,
                          minRatio: 3.0,
                        ),
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.activityTypeLabel ?? s.activityType.displayName,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${RunCyraFormatters.formatDistanceKm(s.distance, decimals: 1)} • $paceStr${s.elevationGain != null && s.elevationGain! > 0 ? ' • +${s.elevationGain!.round()}m' : ''}',
                            style: const TextStyle(
                              color: Color(0xFF6C6C70),
                              fontSize: 11,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ] else ...[
            Text(
              'No workout on this day. Recovery.'.tr(),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (totalCalories > 0 || totalMl > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  if (totalCalories > 0) ...[
                    const Icon(
                      Icons.restaurant_rounded,
                      size: 12,
                      color: AppTheme.accessibleAmber,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${totalCalories.round()} kcal',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                  if (totalCalories > 0 && totalMl > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '•',
                        style: TextStyle(color: Color(0xFFAEAEB2)),
                      ),
                    ),
                  if (totalMl > 0) ...[
                    const Icon(
                      Icons.water_drop_rounded,
                      size: 12,
                      color: Color(0xFF007AFF),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${totalMl.round()} ml',
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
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

  Widget _buildMonthGrid(double maxMetricValue, DateTime now) {
    final firstDay = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final startWeekday = firstDay.weekday; // 1 = Monday, 7 = Sunday
    final rowCount = (startWeekday - 1 + daysInMonth + 6) ~/ 7;

    return Semantics(
      role: SemanticsRole.radioGroup,
      container: true,
      explicitChildNodes: true,
      child: Column(
        children: [
          for (var row = 0; row < rowCount; row++) ...[
            if (row > 0) const SizedBox(height: 4),
            SizedBox(
              height: 68,
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++) ...[
                    if (col > 0) const SizedBox(width: 4),
                    Expanded(
                      child: _buildMonthGridCell(
                        index: row * 7 + col,
                        startWeekday: startWeekday,
                        daysInMonth: daysInMonth,
                        maxMetricValue: maxMetricValue,
                        now: now,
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

  Widget _buildMonthGridCell({
    required int index,
    required int startWeekday,
    required int daysInMonth,
    required double maxMetricValue,
    required DateTime now,
  }) {
    final dayOffset = index - (startWeekday - 1) + 1;
    if (dayOffset < 1 || dayOffset > daysInMonth) {
      return const SizedBox.shrink();
    }

    final date = DateTime(focusedMonth.year, focusedMonth.month, dayOffset);
    final isToday = isSameCalendarDay(date, now);
    final isSelected =
        selectedDate != null && isSameCalendarDay(selectedDate!, date);

    final meals = mealEntriesByDate[date] ?? const [];
    final hydration = hydrationEntriesByDate[date] ?? const [];
    final supplements = supplementEntriesByDate[date] ?? const [];
    final rawSessions = trainingSessionsByDate[date] ?? const [];
    final sessions = _filterSessions(rawSessions);

    final hasTraining = sessions.isNotEmpty;
    final hasMeals = meals.isNotEmpty;
    final hasHydration = hydration.isNotEmpty;
    final hasSupplements = supplements.isNotEmpty;
    final hasNutrition = hasMeals || hasHydration || hasSupplements;
    final planned = (plannedWorkoutsByDate[date] ?? const [])
        .where((w) => w.type != TrainingType.rest)
        .toList();
    final hasPlanned = planned.isNotEmpty;
    final allPlannedDone = hasPlanned && planned.every((w) => w.isCompleted);

    final primaryColor = hasTraining
        ? StravaSportPalette.colorFor(sessions.first.activityType)
        : null;
    final Color cellSurface = isSelected
        ? Color.alphaBlend(
            AppTheme.blueAccent.withValues(alpha: 0.12),
            AppTheme.shellSurface,
          )
        : (isToday
              ? Color.alphaBlend(
                  StravaSportPalette.runOrange.withValues(alpha: 0.10),
                  AppTheme.shellSurface,
                )
              : (primaryColor != null
                    ? Color.alphaBlend(
                        primaryColor.withValues(alpha: 0.08),
                        AppTheme.shellSurface,
                      )
                    : AppTheme.shellBackground));

    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        onDayTap(date);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isSelected
              ? AppTheme.blueAccent.withValues(alpha: 0.12)
              : (isToday
                    ? StravaSportPalette.runOrange.withValues(alpha: 0.10)
                    : (primaryColor != null
                          ? primaryColor.withValues(alpha: 0.08)
                          : const Color(0xFFF2F2F7))),
          border: Border.all(
            color: isSelected
                ? AppTheme.blueAccent
                : (isToday
                      ? StravaSportPalette.runOrange.withValues(alpha: 0.75)
                      : (primaryColor != null
                            ? primaryColor.withValues(alpha: 0.25)
                            : Colors.black.withValues(alpha: 0.04))),
            width: isSelected ? 1.5 : (isToday ? 1.2 : 0.6),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            // Day number
            Text(
              '$dayOffset',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isToday || isSelected
                    ? FontWeight.w800
                    : (hasTraining ? FontWeight.w700 : FontWeight.w500),
                color: isToday
                    ? AppTheme.resolveLightForeground(
                        StravaSportPalette.runOrange,
                        AppTheme.shellSurface,
                        tintAlpha: 0.10,
                        minRatio: 4.5,
                      )
                    : (isSelected || hasTraining
                          ? const Color(0xFF1C1C1E)
                          : const Color(0xFF6C6C70)),
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),

            // Strava Activity Bubble or quiet center
            Expanded(
              child: Center(
                child: hasTraining
                    ? (sessions.length == 1
                          ? StravaActivityBubble(
                              session: sessions.first,
                              metric: metric,
                              maxMetricValue: maxMetricValue,
                              minDiameter: 22.0,
                              maxDiameter: 36.0,
                            )
                          : _buildMiniBubbleCluster(sessions))
                    : (hasPlanned
                          ? Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    (allPlannedDone
                                            ? const Color(0xFF34C759)
                                            : StravaSportPalette.runOrange)
                                        .withValues(alpha: 0.14),
                                border: Border.all(
                                  color:
                                      (allPlannedDone
                                              ? const Color(0xFF34C759)
                                              : StravaSportPalette.runOrange)
                                          .withValues(alpha: 0.7),
                                  width: 1.2,
                                ),
                              ),
                              child: Icon(
                                allPlannedDone
                                    ? Icons.check_rounded
                                    : Icons.event_note_rounded,
                                size: 10,
                                color: AppTheme.resolveLightForeground(
                                  allPlannedDone
                                      ? const Color(0xFF34C759)
                                      : StravaSportPalette.runOrange,
                                  AppTheme.shellBackground,
                                  tintAlpha: 0.14,
                                  minRatio: 3.0,
                                ),
                              ),
                            )
                          : Container(
                              width: 3,
                              height: 3,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                            )),
              ),
            ),

            // Micro dots for planned workouts & nutrition
            SizedBox(
              height: 6,
              child: hasNutrition || hasPlanned
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasPlanned)
                          _MicroDot(
                            color: allPlannedDone
                                ? const Color(0xFF34C759)
                                : StravaSportPalette.runOrange,
                            shape: allPlannedDone
                                ? VisualGlyphShape.checkCircle
                                : VisualGlyphShape.hollowSquare,
                            surface: cellSurface,
                          ),
                        if (hasMeals) ...[
                          if (hasPlanned) const SizedBox(width: 2.5),
                          _MicroDot(
                            color: const Color(0xFFF59E0B),
                            shape: VisualGlyphShape.diamond,
                            surface: cellSurface,
                          ),
                        ],
                        if (hasHydration) ...[
                          if (hasPlanned || hasMeals)
                            const SizedBox(width: 2.5),
                          _MicroDot(
                            color: const Color(0xFF38BDF8),
                            shape: VisualGlyphShape.triangle,
                            surface: cellSurface,
                          ),
                        ],
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 3),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniBubbleCluster(List<TrainingSession> sessions) {
    final firstFill = AppTheme.resolveLightForeground(
      StravaSportPalette.colorFor(sessions[0].activityType),
      AppTheme.shellSurface,
      minRatio: 3.0,
    );
    final secondFill = AppTheme.resolveLightForeground(
      StravaSportPalette.colorFor(sessions[1].activityType),
      AppTheme.shellSurface,
      minRatio: 3.0,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(shape: BoxShape.circle, color: firstFill),
          alignment: Alignment.center,
          child: Icon(
            StravaSportPalette.iconFor(sessions[0].activityType),
            size: 10,
            color: AppTheme.onSurfaceForBackground(firstFill, minRatio: 3.0),
          ),
        ),
        const SizedBox(width: 2),
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(shape: BoxShape.circle, color: secondFill),
          alignment: Alignment.center,
          child: Icon(
            StravaSportPalette.iconFor(sessions[1].activityType),
            size: 10,
            color: AppTheme.onSurfaceForBackground(secondFill, minRatio: 3.0),
          ),
        ),
      ],
    );
  }

  Widget _buildWeeklyBreakdownCards(List<CalendarWeekSummary> weekSummaries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Weekly summaries'.tr().toUpperCase(),
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Color(0xFF6C6C70),
            ),
          ),
        ),
        Column(
          children: [
            for (var index = 0; index < weekSummaries.length; index++) ...[
              if (index > 0) const SizedBox(height: 6),
              _buildWeeklyBreakdownCard(weekSummaries[index]),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildWeeklyBreakdownCard(CalendarWeekSummary summary) {
    final dist = summary.distance;
    final dur = summary.duration;
    final elev = summary.elevation;
    final hasSessions = summary.workoutCount > 0;
    final first = summary.days.first;
    final last = summary.days.last;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Text(
            '${first.day}. – ${last.day}. ${StravaWeeklyLogView._localizedMonthAbbr(last.month)}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const Spacer(),
          if (hasSessions) ...[
            Text(
              RunCyraFormatters.formatDistanceKm(dist, decimals: 1),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.resolveLightForeground(
                  StravaSportPalette.runOrange,
                  AppTheme.shellSurface,
                  minRatio: 4.5,
                ),
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const Text(' · ', style: TextStyle(color: Color(0xFFAEAEB2))),
            Text(
              StravaWeeklyLogView._formatShortDuration(dur),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1C1C1E),
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            if (elev > 0) ...[
              const Text(' · ', style: TextStyle(color: Color(0xFFAEAEB2))),
              Text(
                '+${elev.round()}m',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF6C6C70),
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ] else ...[
            Text(
              'Rest'.tr(),
              style: const TextStyle(fontSize: 12, color: AppTheme.shellMuted),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Sub-components for Calendar Grid ──────────────────────────────────────────

class _WeekdayCell extends StatelessWidget {
  final String label;
  const _WeekdayCell(this.label);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  final String label;
  const _WeekdayHeader(this.label);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

class _MicroDot extends StatelessWidget {
  final Color color;
  final VisualGlyphShape shape;
  final Color surface;
  const _MicroDot({
    required this.color,
    this.shape = VisualGlyphShape.circle,
    this.surface = AppTheme.shellBackground,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: VisualGlyphBadge(
        shape: shape,
        color: AppTheme.resolveLightStatusTone(
          color,
          surface: surface,
          isNonText: true,
        ),
        size: 5.5,
        strokeWidth: 1.2,
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final VisualGlyphShape shape;

  const _LegendDot({
    required this.color,
    required this.label,
    this.shape = VisualGlyphShape.circle,
  });

  @override
  Widget build(BuildContext context) {
    return AccessibleLegendItem(
      swatch: VisualGlyphBadge(
        shape: shape,
        color: AppTheme.resolveLightForeground(
          color,
          AppTheme.shellSurface,
          minRatio: 3.0,
        ),
        size: 9.0,
        strokeWidth: 1.4,
      ),
      label: label,
      textStyle: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: Color(0xFF6C6C70),
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  final Color color;
  final String label;
  final IconData icon;

  const _LegendPill({
    required this.color,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 12,
          color: AppTheme.resolveLightForeground(
            color,
            AppTheme.shellSurface,
            minRatio: 3.0,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1C1C1E),
          ),
        ),
      ],
    );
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
        icon: Icon(icon, size: 20, color: const Color(0xFF1C1C1E)),
        padding: EdgeInsets.zero,
        splashRadius: 16,
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}

// ── Day Activity Sheet (Strava-Inspired Workout Inspector & Daily Story) ────────

class DayActivitySheet extends StatefulWidget {
  final DateTime date;
  final List<TrainingSession> trainingSessions;
  final List<PlannedWorkout> plannedWorkouts;
  final List<FoodEntry> mealEntries;
  final List<HydrationEntry> hydrationEntries;
  final List<SupplementRoutineEntry> supplementEntries;
  final ValueChanged<TrainingSession>? onTrainingTap;
  final ValueChanged<FoodEntry>? onMealTap;
  final ValueChanged<FoodEntry>? onMealDelete;
  final VoidCallback? onAddTraining;
  final VoidCallback? onAddNutrition;

  const DayActivitySheet({
    super.key,
    required this.date,
    required this.trainingSessions,
    this.plannedWorkouts = const [],
    required this.mealEntries,
    required this.hydrationEntries,
    required this.supplementEntries,
    this.onTrainingTap,
    this.onMealTap,
    this.onMealDelete,
    this.onAddTraining,
    this.onAddNutrition,
  });

  @override
  State<DayActivitySheet> createState() => _DayActivitySheetState();
}

class _DayActivitySheetState extends State<DayActivitySheet> {
  int _selectedTabIndex = 0; // 0 = Strava Workouts, 1 = Nutrition & Habits

  @override
  Widget build(BuildContext context) {
    final totalCalories = widget.mealEntries.fold<double>(
      0,
      (sum, e) => sum + e.calories,
    );
    final totalWater = widget.hydrationEntries.fold<double>(
      0,
      (sum, e) => sum + e.amountMl,
    );
    final totalDistance = widget.trainingSessions.fold<double>(
      0,
      (sum, e) => sum + e.distance,
    );
    final totalDuration = widget.trainingSessions.fold<Duration>(
      Duration.zero,
      (sum, e) => sum + e.duration,
    );
    final totalElevation = widget.trainingSessions.fold<double>(
      0,
      (sum, e) => sum + (e.elevationGain ?? 0),
    );

    final nutritionItemCount =
        widget.mealEntries.length +
        widget.hydrationEntries.length +
        widget.supplementEntries.length;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFF2F2F7),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 12),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header Row: Date & Action Pills
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            cachedCalendarDateFormat(
                              'EEEE',
                            ).format(widget.date),
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cachedCalendarDateFormat(
                            'yMMMMd',
                          ).format(widget.date),
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 12.5,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onAddTraining != null)
                    _QuickActionPill(
                      icon: Icons.add_rounded,
                      label: 'Workout'.tr(),
                      color: StravaSportPalette.runOrange,
                      onTap: widget.onAddTraining!,
                    ),
                  if (widget.onAddNutrition != null) ...[
                    const SizedBox(width: 8),
                    _QuickActionPill(
                      icon: Icons.restaurant_rounded,
                      label: 'Nutrition'.tr(),
                      color: const Color(0xFFF59E0B),
                      onTap: widget.onAddNutrition!,
                    ),
                  ],
                ],
              ),
            ),

            // Daily 3-stat Strip (Contextual based on selected tab)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.06),
                    width: 0.8,
                  ),
                ),
                child: _selectedTabIndex == 0
                    ? Row(
                        children: [
                          _DayMetricCell(
                            label: 'Distance'.tr(),
                            value: RunCyraFormatters.formatDistanceKm(
                              totalDistance,
                              decimals: 1,
                            ),
                            accent: StravaSportPalette.runOrange,
                          ),
                          _Divider(),
                          _DayMetricCell(
                            label: 'Moving time'.tr(),
                            value: _formatDuration(totalDuration),
                            accent: const Color(0xFF007AFF),
                          ),
                          _Divider(),
                          _DayMetricCell(
                            label: 'Elevation'.tr(),
                            value: '+${totalElevation.round()} m',
                            accent: const Color(0xFF34C759),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          _DayMetricCell(
                            label: 'Calories'.tr(),
                            value: '${totalCalories.toStringAsFixed(0)} kcal',
                            accent: const Color(0xFFF59E0B),
                          ),
                          _Divider(),
                          _DayMetricCell(
                            label: 'Hydration'.tr(),
                            value: '${totalWater.toStringAsFixed(0)} ml',
                            accent: const Color(0xFF007AFF),
                          ),
                          _Divider(),
                          _DayMetricCell(
                            label: 'Supplements'.tr(),
                            value: '${widget.supplementEntries.length}',
                            accent: const Color(0xFFAF52DE),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),

            // Modern Segmented Pill Selector
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5E5EA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Semantics(
                  role: SemanticsRole.tabBar,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: _PillTabButton(
                          label: 'Sessions'.tr(),
                          count: widget.trainingSessions.length,
                          isActive: _selectedTabIndex == 0,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _selectedTabIndex = 0);
                          },
                        ),
                      ),
                      Expanded(
                        child: _PillTabButton(
                          label: 'Nutrition & recovery'.tr(),
                          count: nutritionItemCount,
                          isActive: _selectedTabIndex == 1,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _selectedTabIndex = 1);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Tab Content
            Expanded(
              child: _selectedTabIndex == 0
                  ? _buildStravaWorkoutsList()
                  : _buildNutritionList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStravaWorkoutsList() {
    final planned = widget.plannedWorkouts;
    if (widget.trainingSessions.isEmpty && planned.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.directions_run_rounded,
                size: 36,
                color: Color(0xFFAEAEB2),
              ),
              const SizedBox(height: 10),
              Text(
                'No workout logged'.tr(),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap the button above to add a new entry'.tr(),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final totalCount =
        (planned.isNotEmpty ? planned.length + 1 : 0) +
        widget.trainingSessions.length;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: totalCount,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (planned.isNotEmpty) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(left: 4, top: 2),
              child: Text(
                'Planned workouts'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            );
          }
          if (index <= planned.length) {
            return _buildPlannedWorkoutCard(planned[index - 1]);
          }
          return _buildStravaWorkoutCard(
            widget.trainingSessions[index - planned.length - 1],
          );
        }
        return _buildStravaWorkoutCard(widget.trainingSessions[index]);
      },
    );
  }

  Widget _buildPlannedWorkoutCard(PlannedWorkout workout) {
    final isRest = workout.type == TrainingType.rest;
    final accent = workout.isCompleted
        ? const Color(0xFF34C759)
        : (isRest ? const Color(0xFF8E8E93) : StravaSportPalette.runOrange);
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.28), width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              workout.isCompleted
                  ? Icons.check_circle_rounded
                  : (isRest ? Icons.hotel_rounded : Icons.event_note_rounded),
              color: AppTheme.resolveLightForeground(
                accent,
                AppTheme.shellSurface,
                tintAlpha: 0.14,
                minRatio: 3.0,
              ),
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workout.title,
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  parts.join(' • '),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStravaWorkoutCard(TrainingSession session) {
    final sportColor = StravaSportPalette.colorFor(session.activityType);
    final sportIcon = StravaSportPalette.iconFor(session.activityType);
    final sportName = StravaSportPalette.nameFor(session.activityType);
    final paceOrSpeed = _formatPaceOrSpeed(session);
    final elevation = (session.elevationGain ?? 0).round();
    final isRace = session.isRace;

    return CyraFocusableTap(
      onTap: widget.onTrainingTap == null
          ? null
          : () => widget.onTrainingTap!(session),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isRace
                ? const Color(0xFFF59E0B).withValues(alpha: 0.5)
                : Colors.black.withValues(alpha: 0.06),
            width: isRace ? 1.2 : 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top sport badge + time + race badge
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: sportColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: sportColor.withValues(alpha: 0.30),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        sportIcon,
                        size: 13,
                        color: AppTheme.resolveLightForeground(
                          sportColor,
                          AppTheme.shellSurface,
                          tintAlpha: 0.14,
                          minRatio: 4.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        sportName.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.resolveLightForeground(
                            sportColor,
                            AppTheme.shellSurface,
                            tintAlpha: 0.14,
                            minRatio: 4.5,
                          ),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isRace) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.emoji_events_rounded,
                          size: 12,
                          color: AppTheme.ensureContrastOnTint(
                            const Color(0xFFD97706),
                            const Color(0xFFF59E0B),
                            AppTheme.shellSurface,
                            alpha: 0.14,
                            minRatio: 4.5,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'RACE'.tr(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ensureContrastOnTint(
                              const Color(0xFFD97706),
                              const Color(0xFFF59E0B),
                              AppTheme.shellSurface,
                              alpha: 0.14,
                              minRatio: 4.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  cachedCalendarDateFormat('Hm').format(session.dateTime),
                  style: const TextStyle(
                    color: Color(0xFF6C6C70),
                    fontSize: 12,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Workout Title
            Text(
              session.displayTitle,
              style: const TextStyle(
                color: Color(0xFF1C1C1E),
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),

            // 4-Metric Grid
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _StravaMetricColumn(
                    label: 'Distance'.tr(),
                    value: session.distance > 0
                        ? RunCyraFormatters.formatDistanceKm(
                            session.distance,
                            decimals: 2,
                          )
                        : '—',
                    accentColor: sportColor,
                  ),
                  _StravaMetricColumn(
                    label:
                        session.activityType == ActivityType.cycling ||
                            session.activityType == ActivityType.mountainBiking
                        ? 'Speed'.tr()
                        : 'Pace'.tr(),
                    value: paceOrSpeed,
                  ),
                  _StravaMetricColumn(
                    label: 'Time'.tr(),
                    value: _formatDuration(session.duration),
                  ),
                  _StravaMetricColumn(
                    label: 'Elevation'.tr(),
                    value: elevation > 0 ? '+$elevation m' : '—',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Secondary metrics row (HR + Exertion)
            Row(
              children: [
                if (session.averageHeartRate != null &&
                    session.averageHeartRate! > 0) ...[
                  Icon(
                    Icons.favorite_rounded,
                    size: 13,
                    color: AppTheme.resolveLightForeground(
                      _getZoneColor(session.heartRateZone),
                      AppTheme.shellSurface,
                      minRatio: 3.0,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${session.averageHeartRate!.round()} bpm',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1C1C1E),
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: _getZoneColor(
                        session.heartRateZone,
                      ).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Z${session.heartRateZone}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.resolveLightForeground(
                          _getZoneColor(session.heartRateZone),
                          AppTheme.shellSurface,
                          tintAlpha: 0.14,
                          minRatio: 4.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                if (session.perceivedExertion > 0) ...[
                  const Icon(
                    Icons.bolt_rounded,
                    size: 13,
                    color: Color(0xFF6C6C70),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'Effort: {value}/10'.trWith({
                      'value': '${session.perceivedExertion}',
                    }),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6C6C70),
                    ),
                  ),
                ],
                const Spacer(),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: AppTheme.shellMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatPaceOrSpeed(TrainingSession session) {
    if (session.distance <= 0 || session.duration.inSeconds <= 0) return '—';
    if (session.activityType == ActivityType.cycling ||
        session.activityType == ActivityType.mountainBiking) {
      final isImperial = UnitPreferencesService.instance.isImperial;
      final kmh = session.distance / (session.duration.inSeconds / 3600.0);
      final speed = isImperial ? kmh * UnitPreferencesService.kmToMiles : kmh;
      return '${speed.toStringAsFixed(1)} ${isImperial ? 'mph' : 'km/h'}';
    }
    final paceSecPerKm = session.duration.inSeconds / session.distance;
    if (paceSecPerKm > 3600 || paceSecPerKm <= 0) return '—';
    return RunCyraFormatters.formatPaceSeconds(paceSecPerKm, includeUnit: true);
  }

  Widget _buildNutritionList() {
    final hasNoNutrition =
        widget.mealEntries.isEmpty &&
        widget.hydrationEntries.isEmpty &&
        widget.supplementEntries.isEmpty;

    if (hasNoNutrition) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.restaurant_outlined,
                size: 32,
                color: Color(0xFFAEAEB2),
              ),
              const SizedBox(height: 10),
              Text(
                'No meals logged'.tr(),
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        // Meals
        if (widget.mealEntries.isNotEmpty) ...[
          ..._groupMeals().entries.map((entry) {
            final mealType = entry.key;
            final items = entry.value;
            final mealCalories = items.fold<double>(
              0,
              (s, i) => s + i.calories,
            );

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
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
                      Icon(
                        mealType.icon,
                        size: 16,
                        color: AppTheme.accessibleAmber,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        mealType.displayName,
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${mealCalories.toStringAsFixed(0)} kcal',
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: CyraFocusableTap(
                              onTap: widget.onMealTap == null
                                  ? null
                                  : () => widget.onMealTap!(item),
                              borderRadius: BorderRadius.circular(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.food.name,
                                    style: const TextStyle(
                                      color: Color(0xFF1C1C1E),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    '${item.amount.toStringAsFixed(0)} ${item.food.servingUnit} · ${item.calories.toStringAsFixed(0)} kcal',
                                    style: const TextStyle(
                                      color: Color(0xFF6C6C70),
                                      fontSize: 11,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (widget.onMealDelete != null)
                            CyraFocusableTap(
                              semanticLabel: 'Delete meal'.tr(context),
                              onTap: () => widget.onMealDelete!(item),
                              child: const SizedBox(
                                width: 28,
                                height: 28,
                                child: Center(
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 15,
                                    color: Color(0xFF8E8E93),
                                  ),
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
          }),
        ],

        // Hydration
        if (widget.hydrationEntries.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    color: Color(0xFF007AFF),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hydration'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '{n} entry|{n} entries|{n} entries'.trPlural(
                          widget.hydrationEntries.length,
                        ),
                        style: const TextStyle(
                          color: Color(0xFF6C6C70),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${widget.hydrationEntries.fold<double>(0, (s, e) => s + e.amountMl).toStringAsFixed(0)} ml',
                  style: const TextStyle(
                    color: Color(0xFF1C1C1E),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],

        // Supplements
        if (widget.supplementEntries.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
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
                    const Icon(
                      Icons.bolt_rounded,
                      size: 16,
                      color: Color(0xFFAF52DE),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Supplements'.tr(),
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...widget.supplementEntries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          entry.isTaken
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 16,
                          color: entry.isTaken
                              ? AppTheme.accessibleGreen
                              : AppTheme.shellMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.name,
                            style: const TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          entry.dosage,
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Map<MealType, List<FoodEntry>> _groupMeals() {
    final groups = <MealType, List<FoodEntry>>{};
    for (final item in widget.mealEntries) {
      groups.putIfAbsent(item.mealType, () => []).add(item);
    }
    return groups;
  }

  Color _getZoneColor(int zone) {
    switch (zone) {
      case 1:
        return const Color(0xFF60A5FA);
      case 2:
        return const Color(0xFF34D399);
      case 3:
        return const Color(0xFFFBBF24);
      case 4:
        return const Color(0xFFF97316);
      case 5:
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF94A3B8);
    }
  }

  String _formatDuration(Duration d) =>
      RunCyraFormatters.formatCompactDuration(d);
}

// ── Minimalist Sheet Helpers ───────────────────────────────────────────────────

class _StravaMetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final Color? accentColor;

  const _StravaMetricColumn({
    required this.label,
    required this.value,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: Color(0xFF6C6C70),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: accentColor == null
                  ? const Color(0xFF1C1C1E)
                  : AppTheme.resolveLightForeground(
                      accentColor!,
                      AppTheme.shellBackground,
                      minRatio: 4.5,
                    ),
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = AppTheme.resolveLightForeground(
      color,
      AppTheme.shellBackground,
      tintAlpha: 0.14,
      minRatio: 4.5,
    );
    return CyraFocusableTap(
      onTap: () {
        HapticService.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.30), width: 0.8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _DayMetricCell({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Color(0xFF6C6C70),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.resolveLightForeground(
                accent,
                AppTheme.shellSurface,
                minRatio: 4.5,
              ),
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 0.8,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.black.withValues(alpha: 0.08),
    );
  }
}

class _PillTabButton extends StatelessWidget {
  final String label;
  final int count;
  final bool isActive;
  final VoidCallback onTap;

  const _PillTabButton({
    required this.label,
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      semanticRole: SemanticsRole.tab,
      selected: isActive,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? const Color(0xFF1C1C1E)
                    : AppTheme.ensureContrast(
                        AppTheme.shellMuted,
                        AppTheme.shellSurfaceAlt,
                        minRatio: 4.5,
                      ),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isActive
                      ? const Color(0xFF007AFF).withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isActive
                        ? AppTheme.resolveLightForeground(
                            const Color(0xFF007AFF),
                            AppTheme.shellSurface,
                            tintAlpha: 0.12,
                            minRatio: 4.5,
                          )
                        : AppTheme.ensureContrast(
                            AppTheme.shellMuted,
                            Color.alphaBlend(
                              Colors.black.withValues(alpha: 0.06),
                              AppTheme.shellSurfaceAlt,
                            ),
                            minRatio: 4.5,
                          ),
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
