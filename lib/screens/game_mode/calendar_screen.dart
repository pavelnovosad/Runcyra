import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

/// Season calendar screen.
///
/// Displays the full season calendar as a week-by-week list.
/// Each week row shows: week number, meet name (if any), round type,
/// completion status, and a "REST" label for empty weeks.
///
/// The current week is highlighted. Past weeks are dimmed.
/// Tapping a future meet week shows details.
///
/// On init, sends `request_calendar` to Unity and updates the list
/// when `calendar_data` arrives.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.data});
  final CalendarData data;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _cyan = Color(0xFF00D1FA);
  static const _green = Color(0xFF44CC88);
  static const _orange = Color(0xFFFF6B35);
  static const _sub = Color(0xFF8A9BB5);
  static const _text = Color(0xFFE8EDF4);
  static const _grey = Color(0xFF3A4A60);

  late CalendarData _data;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    // Request fresh calendar from Unity — response arrives as 'calendar_data'
    unawaited(UnityBridge.instance.send('request_calendar', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if (type == 'calendar_data' && mounted) {
      setState(() => _data = CalendarData.fromBridge(msg));
    }
  }

  CalendarData get data => _data;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Season Calendar',
      variant: AppBackgroundVariant.game,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'SEASON {season} CALENDAR'.trWith({
              'season': data.season,
            }),
            eyebrow: _tierName(data.tier),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: _buildProgressHeader(),
            ),
          ),
          if (data.weeks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    color: _cyan,
                    semanticsLabel: 'Loading'.tr(),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              sliver: SliverList.builder(
                itemCount: data.weeks.length,
                itemBuilder: (context, i) =>
                    _buildWeekRow(context, data.weeks[i]),
              ),
            ),
        ],
      ),
    );
  }

  // ── Season progress header ────────────────────────────────────────────────────
  Widget _buildProgressHeader() {
    final totalMeets = data.weeks.where((w) => w.hasMeet).length;
    final completedMeets = data.weeks
        .where((w) => w.hasMeet && w.completed)
        .length;
    final progress = totalMeets > 0
        ? (completedMeets / totalMeets).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1522).withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '{completed} / {total} MEETS COMPLETED'.trWith({
                        'completed': completedMeets,
                        'total': totalMeets,
                      }),
                      style: const TextStyle(
                        color: _sub,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${(progress * 100).round()}% Completed'.tr(),
                      style: const TextStyle(
                        color: _text,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: 'Week {week}'.trWith({'week': data.currentWeek}),
                accent: _cyan,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation<Color>(_cyan),
              minHeight: 4,
              semanticsLabel: 'Season progress',
            ),
          ),
        ],
      ),
    );
  }

  // ── Week row ──────────────────────────────────────────────────────────────────
  // Tier accent colours for meet rows
  static Color _tierAccent(String tier) {
    switch (tier.toLowerCase()) {
      case 'world':
        return const Color(0xFFFFD122); // gold
      case 'continental':
        return const Color(0xFFBB6EFF); // purple
      case 'national':
        return const Color(0xFF00D1FA); // cyan
      case 'regional':
        return const Color(0xFFFF6B35); // orange
      default:
        return const Color(0xFF44CC88); // green (local)
    }
  }

  Widget _buildWeekRow(BuildContext context, CalendarWeek w) {
    // Use isActive/isFuture from Unity if available; fall back to computed values
    final isCurrent = w.isActive || w.week == data.currentWeek;
    final isPast = !isCurrent && !w.isFuture && w.week < data.currentWeek;
    final isFuture = w.isFuture || w.week > data.currentWeek;

    // Tier-based accent when available; fall back to state-based colour
    Color accent;
    if (w.completed) {
      accent = _green;
    } else if (isCurrent) {
      accent = _cyan;
    } else if (!w.hasMeet) {
      accent = _grey;
    } else if (w.tier.isNotEmpty) {
      accent = _tierAccent(w.tier);
    } else {
      accent = _orange;
    }

    final isTappable = w.hasMeet && !w.completed && !isPast;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: isPast && !w.completed ? 0.45 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: isCurrent
                ? Colors.white.withValues(alpha: 0.07)
                : const Color(0xFF0F1522).withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isCurrent
                  ? _cyan.withValues(alpha: 0.40)
                  : Colors.white.withValues(alpha: 0.06),
              width: isCurrent ? 1.2 : 0.8,
            ),
          ),
          child: CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            borderRadius: BorderRadius.circular(14),
            onTap: isTappable
                ? () {
                    HapticService.selection();
                    _showMeetDetail(context, w);
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  _WeekBadge(week: w.week, colour: accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                w.hasMeet
                                    ? _meetName(w.meetId)
                                    : 'Rest Week'.tr(),
                                style: TextStyle(
                                  color: w.hasMeet ? _text : _sub,
                                  fontWeight: w.hasMeet
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  fontSize: 14.5,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            if (isCurrent && !w.completed) ...[
                              const SizedBox(width: 8),
                              CyraBadge(
                                label: 'NOW'.tr(),
                                accent: _cyan,
                                variant: CyraBadgeVariant.subtle,
                              ),
                            ],
                          ],
                        ),
                        if (w.hasMeet) ...[
                          const SizedBox(height: 3),
                          Text(
                            [
                              if (w.tier.isNotEmpty)
                                _tierName(w.tier).toUpperCase(),
                              _roundName(w.round),
                              if (w.eventName.isNotEmpty)
                                w.eventName.toUpperCase(),
                            ].join(' · '),
                            style: TextStyle(
                              color: w.tier.isNotEmpty
                                  ? _tierAccent(w.tier).withValues(alpha: 0.85)
                                  : _sub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (w.completed)
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: _green,
                        size: 16,
                      ),
                    )
                  else if (w.hasMeet && isFuture)
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        color: _sub,
                        size: 16,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMeetDetail(BuildContext context, CalendarWeek w) {
    final tierColor = w.tier.isNotEmpty ? _tierAccent(w.tier) : _cyan;
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: w.eventName.trim().isNotEmpty
          ? w.eventName.trim()
          : 'Meet details'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0C111C),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: tierColor.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  _meetName(w.meetId),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFE8EDF4),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Week {week} · {round} · {event}'.trWith({
                  'week': w.week,
                  'round': _roundName(w.round),
                  'event': w.eventName.toUpperCase(),
                }),
                style: const TextStyle(
                  color: Color(0xFF8A9BB5),
                  fontSize: 12.5,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _DetailChip(
                      label: 'ROUND'.tr(),
                      value: _roundName(w.round),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DetailChip(
                      label: 'EVENT'.tr(),
                      value: w.eventName.toUpperCase(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DetailChip(label: 'WEEK'.tr(), value: '${w.week}'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              CyraButton(
                label: 'CLOSE'.tr(),
                variant: CyraButtonVariant.secondary,
                expand: true,
                onPressed: () {
                  HapticService.selection();
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────
  static String _meetName(String id) => id
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) => w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  static String _roundName(String r) => switch (r.toLowerCase()) {
    'heat' => 'HEAT'.tr(),
    'semi' => 'SEMI-FINAL'.tr(),
    'final' => 'FINAL'.tr(),
    _ => r.toUpperCase(),
  };

  static String _tierName(String t) => switch (t.toLowerCase()) {
    'local' => 'LOCAL'.tr(),
    'regional' => 'REGIONAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'continental' => 'CONTINENTAL'.tr(),
    'world' => 'WORLD'.tr(),
    'diamond' => 'DIAMOND'.tr(),
    _ => t.toUpperCase(),
  };
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _WeekBadge extends StatelessWidget {
  const _WeekBadge({required this.week, required this.colour});
  final int week;
  final Color colour;
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: colour.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: colour.withValues(alpha: 0.35)),
    ),
    alignment: Alignment.center,
    child: Text(
      'W$week',
      style: TextStyle(
        color: colour,
        fontSize: 12,
        fontWeight: FontWeight.w800,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => CyraCard(
    radius: 16,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    child: Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8A9BB5),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFFE8EDF4),
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

// ── Data models ────────────────────────────────────────────────────────────────
class CalendarData {
  const CalendarData({
    required this.season,
    required this.currentWeek,
    required this.tier,
    required this.weeks,
  });
  final int season, currentWeek;
  final String tier;
  final List<CalendarWeek> weeks;

  factory CalendarData.fromBridge(Map<String, dynamic> p) {
    final rawWeeks = p['weeks'] as List<dynamic>? ?? [];
    return CalendarData(
      season: (p['season'] as num?)?.toInt() ?? 1,
      currentWeek: (p['seasonWeek'] as num?)?.toInt() ?? 1,
      tier: p['currentTier'] as String? ?? 'local',
      weeks: rawWeeks
          .map((w) => CalendarWeek.fromMap(w as Map<String, dynamic>))
          .toList(),
    );
  }
}

class CalendarWeek {
  const CalendarWeek({
    required this.week,
    required this.hasMeet,
    required this.meetId,
    required this.eventName,
    required this.round,
    required this.completed,
    this.tier = '',
    this.isActive = false,
    this.isFuture = false,
    this.weekLabel = '',
  });
  final int week;
  final bool hasMeet, completed, isActive, isFuture;
  final String meetId, eventName, round, tier, weekLabel;

  factory CalendarWeek.fromMap(Map<String, dynamic> m) => CalendarWeek(
    week: (m['week'] as num?)?.toInt() ?? 1,
    hasMeet: m['hasMeet'] as bool? ?? false,
    meetId: m['meetId'] as String? ?? '',
    eventName: m['eventName'] as String? ?? '',
    round: m['round'] as String? ?? 'final',
    completed: m['completed'] as bool? ?? false,
    tier: m['tier'] as String? ?? '',
    isActive: m['isActive'] as bool? ?? false,
    isFuture: m['isFuture'] as bool? ?? false,
    weekLabel: m['weekLabel'] as String? ?? '',
  );
}
