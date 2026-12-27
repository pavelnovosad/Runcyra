import 'dart:math' as math;
import '../cyra/accessible_draggable_sheet.dart';
import '../cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import '../common/accessible_visual_encoding.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../localization/app_strings.dart';
import '../../models/wellness_functional_age.dart';
import '../../models/wellness_snapshot.dart';
import '../../theme/app_motion.dart';
import '../common/accessible_chart_scope.dart';
import '../cyra/cyra_focusable_tap.dart';

// Apple OLED & Modern Telemetry Design Tokens
const Color _cardBg = Color(0xFF141416);
const Color _cardElevated = Color(0xFF1C1C1E);
const Color _borderColor = Color(0x14FFFFFF); // 0.08 alpha hairline
const Color _textPrimary = Colors.white;
const Color _textSecondary = Color(0xFF8E8E93);
const Color _textTertiary = Color(0xFF636366);

// Apple Semantic Biometric Accents
const Color _colorReady = Color(0xFF30D158); // Apple Green
const Color _colorCaution = Color(0xFFFF9F0A); // Apple Amber
const Color _colorLow = Color(0xFFFF453A); // Apple Red
const Color _colorSky = Color(0xFF64D2FF); // Apple Sky Cyan
const Color _colorBlue = Color(0xFF0A84FF); // Apple System Blue
const Color _colorPurple = Color(0xFFBF5AF2); // Apple Purple

/// Clean Apple-style Recovery Overview Card for summary hubs and entry points.
class WellnessCockpitCard extends StatelessWidget {
  const WellnessCockpitCard({
    super.key,
    required this.snapshot,
    required this.functionalAgeInsight,
    required this.onOpenDetails,
    required this.onOpenSources,
  });

  final WellnessSnapshot snapshot;
  final WellnessFunctionalAgeInsight? functionalAgeInsight;
  final VoidCallback onOpenDetails;
  final VoidCallback onOpenSources;

  @override
  Widget build(BuildContext context) {
    final palette = _readinessPalette(snapshot.readinessScore);
    final scoreColor = palette.accent;
    final topMetrics = snapshot.metrics.take(3).toList();
    final ageInsight = functionalAgeInsight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final double chipWidth = compact
            ? math.max((constraints.maxWidth - 10) / 2, 0).toDouble()
            : 120.0;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onOpenDetails();
            },
            borderRadius: BorderRadius.circular(22),
            child: Ink(
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _borderColor, width: 0.5),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top header row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: scoreColor,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'TELEMETRIE REGENERACE'.tr(),
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.soft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: scoreColor.withValues(alpha: 0.25),
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            palette.label.toUpperCase(),
                            style: TextStyle(
                              color: scoreColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Main score & summary lockup
                    if (compact)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${snapshot.readinessScore}',
                                style: TextStyle(
                                  color: scoreColor,
                                  fontSize: 48,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.5,
                                  height: 1.0,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                '/100',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              _heroReadinessOrb(
                                score: snapshot.readinessScore,
                                scoreColor: scoreColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            snapshot.readinessTitle,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            snapshot.morningBrief,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      '${snapshot.readinessScore}',
                                      style: TextStyle(
                                        color: scoreColor,
                                        fontSize: 48,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -1.5,
                                        height: 1.0,
                                        fontFeatures: const [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Text(
                                      '/100',
                                      style: TextStyle(
                                        color: _textSecondary,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  snapshot.readinessTitle,
                                  style: const TextStyle(
                                    color: _textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  snapshot.morningBrief,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          _heroReadinessOrb(
                            score: snapshot.readinessScore,
                            scoreColor: scoreColor,
                          ),
                        ],
                      ),
                    const SizedBox(height: 16),

                    // Biometrics summary chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (ageInsight != null)
                          SizedBox(
                            width: chipWidth,
                            child: _summaryChip(
                              title: 'Functional age'.tr(),
                              value: ageInsight.functionalAge.toString(),
                              subtitle: ageInsight.statusLabel,
                              scoreColor: scoreColor,
                            ),
                          ),
                        ...topMetrics.map(
                          (metric) => SizedBox(
                            width: chipWidth,
                            child: _summaryChip(
                              title: metric.label,
                              value: metric.unit.isEmpty
                                  ? metric.value
                                  : '${metric.value} ${metric.unit}',
                              scoreColor: scoreColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Action footer row
                    Row(
                      children: [
                        Text(
                          'Open the full recovery dashboard'.tr(),
                          style: const TextStyle(
                            color: _colorSky,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: _colorSky,
                          size: 11,
                        ),
                        const Spacer(),
                        CyraFocusableTap(
                          onTap: onOpenSources,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _cardElevated,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _borderColor,
                                width: 0.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.link_rounded,
                                  size: 13,
                                  color: _textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Sources'.tr(),
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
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
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _summaryChip({
    required String title,
    required String value,
    required Color scoreColor,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _textTertiary,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroReadinessOrb({required int score, required Color scoreColor}) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: score / 100),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: ExcludeSemantics(
                  child: CircularProgressIndicator(
                    value: 1.0,
                    strokeWidth: 6,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      scoreColor.withValues(alpha: 0.15),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 76,
                height: 76,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                  semanticsLabel: 'Readiness score',
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$score',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    snapshot.isLive ? 'LIVE' : 'SETUP',
                    style: TextStyle(
                      color: scoreColor,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Minimalist modern Apple-style Recovery Dashboard section.
class WellnessDashboardSection extends StatefulWidget {
  const WellnessDashboardSection({
    super.key,
    required this.snapshot,
    required this.sources,
    required this.functionalAgeInsight,
    required this.onOpenSources,
    this.visibleDays = 14,
  });

  final WellnessSnapshot snapshot;
  final List<WellnessSourceInfo> sources;
  final WellnessFunctionalAgeInsight? functionalAgeInsight;
  final VoidCallback onOpenSources;
  final int visibleDays;

  @override
  State<WellnessDashboardSection> createState() =>
      _WellnessDashboardSectionState();
}

class _WellnessDashboardSectionState extends State<WellnessDashboardSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _didInitMotion = false;
  final Map<int, CurvedAnimation> _revealAnimations = <int, CurvedAnimation>{};

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitMotion) {
      _didInitMotion = true;
      if (AppMotion.reduced(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void didUpdateWidget(covariant WellnessDashboardSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.refreshedAt != widget.snapshot.refreshedAt ||
        oldWidget.visibleDays != widget.visibleDays) {
      if (AppMotion.reduced(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    for (final animation in _revealAnimations.values) {
      animation.dispose();
    }
    _revealAnimations.clear();
    _controller.dispose();
    super.dispose();
  }

  String _safeFormatDate(
    DateTime date,
    String pattern, {
    String fallback = '',
  }) {
    try {
      return DateFormat(pattern).format(date);
    } catch (_) {
      if (fallback.isNotEmpty) return fallback;
      return '${date.day}.${date.month}.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = _visiblePoints();
    final todayPoint = _latestMeaningfulPoint();
    final hasMeaningfulData = todayPoint != null;

    return FadeTransition(
      opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _reveal(0, _buildHero(context, points)),
          const SizedBox(height: 14),
          if (todayPoint != null)
            _reveal(1, _buildTodayCard(todayPoint))
          else
            _reveal(1, _buildSyncPlaceholderCard()),
          const SizedBox(height: 14),
          if (widget.functionalAgeInsight != null)
            _reveal(2, _buildFunctionalAgeCard()),
          if (widget.functionalAgeInsight != null) const SizedBox(height: 14),
          _reveal(3, _buildSleepNeedAndStrainCard()),
          const SizedBox(height: 14),
          _reveal(4, _buildActionPlanCard()),
          const SizedBox(height: 14),
          _reveal(5, _buildConfidenceAndReview()),
          const SizedBox(height: 14),
          _reveal(6, _buildScoreDriversCard()),
          const SizedBox(height: 14),
          _reveal(7, _buildAlertsCard()),
          const SizedBox(height: 14),
          _reveal(8, _buildSleepCoachCard()),
          const SizedBox(height: 14),
          _reveal(
            9,
            hasMeaningfulData ? _buildHighlights() : _buildLoadingHighlights(),
          ),
          const SizedBox(height: 14),
          _reveal(10, _buildMetricGrid()),
          const SizedBox(height: 14),
          _reveal(11, _buildBreakdownCard()),
          const SizedBox(height: 14),
          _reveal(12, _buildReadinessChart(points)),
          const SizedBox(height: 14),
          _reveal(13, _buildSleepChart(points)),
          const SizedBox(height: 14),
          _reveal(14, _buildSignalsChart(points)),
          const SizedBox(height: 14),
          _reveal(15, _buildLoadChart(points)),
          const SizedBox(height: 14),
          ...widget.snapshot.insights.map(
            (insight) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _reveal(16, _buildInsightCard(insight)),
            ),
          ),
          if (widget.sources.isNotEmpty) ...[
            const SizedBox(height: 6),
            _reveal(17, _buildSourcePreviewCard()),
          ],
        ],
      ),
    );
  }

  List<WellnessDailySummary> _visiblePoints() {
    if (widget.snapshot.dailySummaries.length <= widget.visibleDays) {
      return widget.snapshot.dailySummaries;
    }
    return widget.snapshot.dailySummaries.sublist(
      widget.snapshot.dailySummaries.length - widget.visibleDays,
    );
  }

  WellnessDailySummary? _latestMeaningfulPoint() {
    for (final point in widget.snapshot.dailySummaries.reversed) {
      if (_hasMeaningfulData(point)) {
        return point;
      }
    }
    return null;
  }

  bool _hasMeaningfulData(WellnessDailySummary point) {
    return point.sleepMinutes > 0 ||
        point.steps > 0 ||
        point.exerciseMinutes > 0 ||
        point.hrv != null ||
        point.restingHr != null ||
        point.respiratoryRate != null;
  }

  CurvedAnimation _revealAnimationFor(int index) {
    return _revealAnimations.putIfAbsent(index, () {
      final start = (index * 0.03).clamp(0.0, 0.7);
      final end = (start + 0.30).clamp(0.0, 1.0);
      return CurvedAnimation(
        parent: _controller,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      );
    });
  }

  Widget _reveal(int index, Widget child) {
    final animation = _revealAnimationFor(index);
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, builtChild) {
          return Transform.translate(
            offset: Offset(0, 12 * (1 - animation.value)),
            child: builtChild,
          );
        },
      ),
    );
  }

  Widget _buildHero(BuildContext context, List<WellnessDailySummary> points) {
    final palette = _readinessPalette(widget.snapshot.readinessScore);
    final rangeAverage = points.isEmpty
        ? widget.snapshot.readinessScore.toDouble()
        : points.map((point) => point.readinessScore).reduce((a, b) => a + b) /
              points.length;
    final trendDelta = points.length >= 2
        ? points.last.readinessScore - points.first.readinessScore
        : 0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _borderColor, width: 0.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 520;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header status row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.accent,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'PŘIPRAVENOST NA ZÁTĚŽ',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: palette.soft,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.25),
                        width: 0.5,
                      ),
                    ),
                    child: Text(
                      palette.label.toUpperCase(),
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Hero Score Lockup
              if (compact)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${widget.snapshot.readinessScore}',
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 54,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                            height: 1.0,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          '/100',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const Spacer(),
                        _buildReadinessHeroDial(palette),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.snapshot.readinessTitle,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.snapshot.morningBrief,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${widget.snapshot.readinessScore}',
                                style: TextStyle(
                                  color: palette.accent,
                                  fontSize: 56,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.5,
                                  height: 1.0,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                '/100',
                                style: TextStyle(
                                  color: _textSecondary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.snapshot.readinessTitle,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.snapshot.morningBrief,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    _buildReadinessHeroDial(palette),
                  ],
                ),
              const SizedBox(height: 18),

              // Expanded Hero Pills
              _buildExpandedHeroPills(palette, rangeAverage, trendDelta),
              const SizedBox(height: 16),

              // Signal Deck & Sparkline
              _buildHeroSignalDeck(points, palette, rangeAverage, trendDelta),
              const SizedBox(height: 16),

              // Bottom status bar
              Row(
                children: [
                  _heroPill(
                    icon: widget.snapshot.isLive
                        ? Icons.wifi_tethering_rounded
                        : Icons.settings_rounded,
                    label: widget.snapshot.isLive
                        ? 'Live data'.tr()
                        : 'Setup needed'.tr(),
                    color: _textSecondary,
                  ),
                  const SizedBox(width: 8),
                  _heroPill(
                    icon: Icons.schedule_rounded,
                    label:
                        'Updated ${DateFormat('HH:mm').format(widget.snapshot.refreshedAt)}'
                            .tr(),
                    color: _textSecondary,
                  ),
                  const Spacer(),
                  CyraFocusableTap(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onOpenSources();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _cardElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _borderColor, width: 0.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.link_rounded,
                            size: 14,
                            color: _colorSky,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Sources'.tr(),
                            style: const TextStyle(
                              color: _colorSky,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeroSignalDeck(
    List<WellnessDailySummary> points,
    _ReadinessPalette palette,
    double rangeAverage,
    int trendDelta,
  ) {
    final latest = points.isEmpty ? null : points.last;
    final sleepValue = latest == null
        ? 'No data'.tr()
        : _formatHours(latest.sleepMinutes.toDouble());
    final loadValue = latest == null
        ? 'No data'.tr()
        : _formatSteps(latest.steps);
    final hrvValue = latest?.hrv == null
        ? 'No data'.tr()
        : '${latest!.hrv!.toStringAsFixed(0)} ms';

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final sparkline = _buildHeroSparkline(points, palette);
        final tiles = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _heroSignalTile(
              icon: Icons.bedtime_rounded,
              label: 'Sleep'.tr(),
              value: sleepValue,
              accent: _colorPurple,
            ),
            _heroSignalTile(
              icon: Icons.monitor_heart_rounded,
              label: 'HRV'.tr(),
              value: hrvValue,
              accent: _colorSky,
            ),
            _heroSignalTile(
              icon: trendDelta >= 0
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              label: 'Trend'.tr(),
              value: '${trendDelta >= 0 ? '+' : ''}$trendDelta pts',
              accent: palette.accent,
            ),
            _heroSignalTile(
              icon: Icons.analytics_rounded,
              label: '${widget.visibleDays}d avg'.tr(),
              value: '${rangeAverage.round()}/100',
              accent: _colorReady,
            ),
            _heroSignalTile(
              icon: Icons.directions_run_rounded,
              label: 'Movement'.tr(),
              value: loadValue,
              accent: _colorCaution,
            ),
          ],
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [sparkline, const SizedBox(height: 10), tiles],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: sparkline),
            const SizedBox(width: 12),
            Expanded(flex: 6, child: tiles),
          ],
        );
      },
    );
  }

  Widget _buildExpandedHeroPills(
    _ReadinessPalette palette,
    double rangeAverage,
    int trendDelta,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _heroPill(
          icon: palette.icon,
          label: palette.label,
          color: palette.accent,
        ),
        _heroPill(
          icon: trendDelta >= 0
              ? Icons.trending_up_rounded
              : Icons.trending_down_rounded,
          label:
              '${trendDelta >= 0 ? '+' : ''}$trendDelta pts (${widget.visibleDays}d)',
          color: _textSecondary,
        ),
        _heroPill(
          icon: Icons.analytics_outlined,
          label: 'Avg: ${rangeAverage.round()}/100',
          color: _textSecondary,
        ),
      ],
    );
  }

  Widget _buildReadinessHeroDial(_ReadinessPalette palette) {
    return CyraFocusableTap(
      semanticLabel:
          '${'Readiness'.tr()}: ${widget.snapshot.readinessScore}/100',
      onTap: () {
        HapticFeedback.lightImpact();
        _showMetricDetailSheet(
          title: 'Readiness'.tr(),
          value: '${widget.snapshot.readinessScore}/100',
          accent: palette.accent,
          detail: widget.snapshot.readinessTitle,
          body:
              '${widget.snapshot.morningBrief}\n\n${widget.snapshot.recoverySummary}',
          progress: widget.snapshot.readinessScore / 100,
        );
      },
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: 0,
          end: widget.snapshot.readinessScore / 100,
        ),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: ExcludeSemantics(
                    child: CircularProgressIndicator(
                      value: 1.0,
                      strokeWidth: 7,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.accent.withValues(alpha: 0.16),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 88,
                  height: 88,
                  child: CircularProgressIndicator(
                    value: value,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                    semanticsLabel: 'Recovery score',
                  ),
                ),
                Icon(palette.icon, color: palette.accent, size: 30),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroSparkline(
    List<WellnessDailySummary> points,
    _ReadinessPalette palette,
  ) {
    final spots = points
        .asMap()
        .entries
        .map(
          (entry) => FlSpot(
            entry.key.toDouble(),
            entry.value.readinessScore.toDouble(),
          ),
        )
        .toList();

    return Container(
      height: 124,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: points.isEmpty
          ? Center(
              child: Text(
                'Waiting for signal'.tr(),
                style: const TextStyle(
                  color: _textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recovery contour'.tr(),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${points.last.readinessScore}',
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Semantics(
                    image: true,
                    label:
                        'Readiness sparkline, ${points.length} days, latest score ${points.last.readinessScore}',
                    child: LineChart(
                      LineChartData(
                        minY: 20,
                        maxY: 100,
                        clipData: const FlClipData.all(),
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(show: false),
                        borderData: FlBorderData(show: false),
                        lineTouchData: const LineTouchData(enabled: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            barWidth: 2.5,
                            color: palette.accent,
                            dotData: const FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  palette.accent.withValues(alpha: 0.20),
                                  palette.accent.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _heroSignalTile({
    required IconData icon,
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 104, maxWidth: 140),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 18),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayCard(WellnessDailySummary point) {
    final palette = _readinessPalette(point.readinessScore);
    final isToday = _isSameDay(point.date, DateTime.now());
    final title = isToday ? 'Today'.tr() : 'Latest synced day'.tr();
    final subtitle = isToday
        ? 'This is the clearest read of how your system looks right now.'.tr()
        : 'Today is not fully synced yet, so this is the most recent day with enough data.'
              .tr();

    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.soft,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: palette.accent.withValues(alpha: 0.25),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              title,
                              style: TextStyle(
                                color: palette.accent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _safeFormatDate(point.date, 'EEE d MMM'),
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${point.readinessScore}',
                            style: TextStyle(
                              color: palette.accent,
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.0,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Text(
                            '/100',
                            style: TextStyle(
                              color: _textSecondary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '{state} recovery state'.trWith({
                          'state': palette.label,
                        }),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.soft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.25),
                      width: 0.5,
                    ),
                  ),
                  child: Icon(palette.icon, color: palette.accent, size: 24),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _borderColor, width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.snapshot.actionPlan.label.toUpperCase(),
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.snapshot.actionPlan.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.snapshot.actionPlan.trainingContext,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildTodayActivityRings(point),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayActivityRings(WellnessDailySummary point) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 640;
        final cardWidth = isWide
            ? (constraints.maxWidth - 24) / 3
            : (constraints.maxWidth - 12) / 2;
        final items = [
          _buildActivityRingTile(
            width: cardWidth,
            label: 'Sleep'.tr(),
            value: _formatHours(point.sleepMinutes.toDouble()),
            detail: 'vs 8h target'.tr(),
            percent: (point.sleepMinutes / 480).clamp(0.0, 1.0),
            accent: _colorPurple,
            body:
                'Sleep is compared against an 8 hour target so you can see quickly whether recovery got enough overnight support.'
                    .tr(),
          ),
          _buildActivityRingTile(
            width: cardWidth,
            label: 'HRV'.tr(),
            value: point.hrv == null
                ? 'No data'.tr()
                : point.hrv!.toStringAsFixed(0),
            suffix: point.hrv == null ? '' : 'ms',
            detail: 'recovery tone'.tr(),
            percent: point.hrv == null ? 0 : (point.hrv! / 90).clamp(0.0, 1.0),
            accent: _colorSky,
            body:
                'HRV helps frame how recovered your nervous system looks relative to a healthy personal range.'
                    .tr(),
          ),
          _buildActivityRingTile(
            width: cardWidth,
            label: 'Resting HR'.tr(),
            value: point.restingHr == null
                ? 'No data'.tr()
                : point.restingHr!.toStringAsFixed(0),
            suffix: point.restingHr == null ? '' : 'bpm',
            detail: 'lower is better'.tr(),
            percent: point.restingHr == null
                ? 0
                : (1 - ((point.restingHr! - 45) / 25).clamp(0.0, 1.0)).clamp(
                    0.0,
                    1.0,
                  ),
            accent: _colorLow,
            body:
                'Resting heart rate is inverted here, so a lower number fills more of the ring and usually signals better recovery.'
                    .tr(),
          ),
          _buildActivityRingTile(
            width: cardWidth,
            label: 'Steps'.tr(),
            value: _formatSteps(point.steps),
            detail: 'vs 10k mark'.tr(),
            percent: (point.steps / 10000).clamp(0.0, 1.0),
            accent: _colorReady,
            body:
                'Steps are shown against a 10k marker to make overall movement load easier to compare day to day.'
                    .tr(),
          ),
          _buildActivityRingTile(
            width: cardWidth,
            label: 'Exercise'.tr(),
            value: point.exerciseMinutes.toStringAsFixed(0),
            suffix: 'min',
            detail: 'vs 60 min'.tr(),
            percent: (point.exerciseMinutes / 60).clamp(0.0, 1.0),
            accent: _colorCaution,
            body:
                'Exercise minutes show how much formal training or sustained activity is already sitting inside today.'
                    .tr(),
          ),
        ];
        return Wrap(spacing: 12, runSpacing: 12, children: items);
      },
    );
  }

  Widget _buildActivityRingTile({
    required double width,
    required String label,
    required String value,
    required String detail,
    required double percent,
    required Color accent,
    String suffix = '',
    String? body,
  }) {
    final pct = (percent.clamp(0.0, 1.0) * 100).round();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticFeedback.lightImpact();
        _showMetricDetailSheet(
          title: label,
          value: suffix.isEmpty ? value : '$value $suffix',
          accent: accent,
          detail: detail,
          body: body ?? 'A focused look at $label for the current synced day.',
          progress: percent,
        );
      },
      child: Container(
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _cardElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$pct%',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: _ringGauge(
                percent: percent,
                accent: accent,
                size: 72,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: value.length > 5 ? 11 : 13.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    if (suffix.isNotEmpty)
                      Text(
                        suffix,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _textTertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _todayMetricPill({
    required String label,
    required String value,
    required Color accent,
    required Color soft,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncPlaceholderCard() {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _colorSky.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _colorSky.withValues(alpha: 0.25),
                      width: 0.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.sync_rounded,
                    color: _colorSky,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Waiting for enough synced data'.tr(),
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'The dashboard is connected, but it still needs a few usable Apple Health samples before today can be scored well.'
                            .tr(),
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildPlaceholderTile()),
                const SizedBox(width: 10),
                Expanded(child: _buildPlaceholderTile()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholderTile() {
    return Container(
      height: 100,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const Spacer(),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FractionallySizedBox(
                      widthFactor: 0.6,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFunctionalAgeCard() {
    final insight = widget.functionalAgeInsight!;
    final palette = insight.deltaYears <= -1.5
        ? const _ReadinessPalette(
            label: 'Younger',
            accent: _colorReady,
            soft: Color(0x2230D158),
            icon: Icons.auto_graph_rounded,
          )
        : insight.deltaYears >= 1.5
        ? const _ReadinessPalette(
            label: 'Older',
            accent: _colorLow,
            soft: Color(0x22FF453A),
            icon: Icons.trending_up_rounded,
          )
        : const _ReadinessPalette(
            label: 'On pace',
            accent: _colorSky,
            soft: Color(0x2264D2FF),
            icon: Icons.timeline_rounded,
          );

    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                        'Functional Age'.tr(),
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        insight.summary,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.soft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.25),
                      width: 0.5,
                    ),
                  ),
                  child: Icon(palette.icon, color: palette.accent, size: 24),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Functional'.tr(),
                    value: insight.functionalAge.toString(),
                    percent: (insight.functionalAge / 100).clamp(0.0, 1.0),
                    detail: insight.statusLabel,
                    accent: palette.accent,
                    dark: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Real age'.tr(),
                    value: insight.chronologicalAge.toStringAsFixed(0),
                    percent: (insight.chronologicalAge / 100).clamp(0.0, 1.0),
                    detail:
                        '${insight.deltaYears > 0 ? '+' : ''}${insight.deltaYears.toStringAsFixed(1)} y',
                    accent: _textSecondary,
                    dark: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Pace'.tr(),
                    value: insight.paceOfAging.toString(),
                    suffix: 'x',
                    percent: (1 - ((insight.paceOfAging - 0.75) / 0.6)).clamp(
                      0.0,
                      1.0,
                    ),
                    detail: insight.paceLabel,
                    accent: insight.paceOfAging <= 0.92
                        ? _colorReady
                        : insight.paceOfAging <= 1.08
                        ? _colorSky
                        : _colorLow,
                    dark: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Main contributors'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ...insight.contributors.map((contributor) {
              final color = contributor.positive ? _colorReady : _colorLow;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _cardElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderColor, width: 0.5),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${contributor.impactYears > 0 ? '+' : ''}${contributor.impactYears.toStringAsFixed(1)}y',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contributor.label,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              contributor.detail,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (insight.missingSignals.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Still missing: {signals}'.trWith({
                  'signals': insight.missingSignals.join(', '),
                }),
                style: const TextStyle(
                  color: _textTertiary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Healthspan-inspired estimate using the data currently available in the app, not a medical or vendor-authenticated age model.'
                  .tr(),
              style: const TextStyle(
                color: _textTertiary,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRingMetricCard({
    required String label,
    required String value,
    required double percent,
    required String detail,
    required Color accent,
    String suffix = '',
    bool dark = false,
    String? body,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticFeedback.lightImpact();
        _showMetricDetailSheet(
          title: label,
          value: suffix.isEmpty ? value : '$value $suffix',
          accent: accent,
          detail: detail,
          body:
              body ?? 'A quick read of $label inside your recovery telemetry.',
          progress: percent,
        );
      },
      child: Container(
        width: 116,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor, width: 0.5),
        ),
        child: Column(
          children: [
            _ringGauge(
              percent: percent,
              accent: accent,
              size: 64,
              center: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent,
                      fontSize: value.length > 5 ? 11 : 13.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  if (suffix.isNotEmpty)
                    Text(
                      suffix,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _textTertiary,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSleepNeedAndStrainCard() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sleepCard = _buildSleepNeedCard();
        final strainCard = _buildStrainTargetCard();
        if (constraints.maxWidth < 680) {
          return Column(
            children: [sleepCard, const SizedBox(height: 12), strainCard],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: sleepCard),
            const SizedBox(width: 12),
            Expanded(child: strainCard),
          ],
        );
      },
    );
  }

  Widget _buildSleepNeedCard() {
    final need = widget.snapshot.sleepNeed;
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sleep Need'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              need.label,
              style: const TextStyle(
                color: _colorSky,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _formatHours(need.recommendedMinutes.toDouble()),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              need.summary,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Need'.tr(),
                    value: _formatHours(need.recommendedMinutes.toDouble()),
                    percent: (need.recommendedMinutes / 600).clamp(0.0, 1.0),
                    detail: 'Tonight'.tr(),
                    accent: _colorSky,
                    dark: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Strain'.tr(),
                    value: need.strainAdjustmentMinutes.toString(),
                    suffix: 'm',
                    percent: (need.strainAdjustmentMinutes / 120).clamp(
                      0.0,
                      1.0,
                    ),
                    detail: 'Added'.tr(),
                    accent: _colorCaution,
                    dark: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildRingMetricCard(
                    label: 'Debt'.tr(),
                    value: need.debtAdjustmentMinutes.toString(),
                    suffix: 'm',
                    percent: (need.debtAdjustmentMinutes / 180).clamp(0.0, 1.0),
                    detail: 'Still owed'.tr(),
                    accent: _colorLow,
                    dark: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStrainTargetCard() {
    final strain = widget.snapshot.strainTarget;
    final targetProgress = (strain.target / 21).clamp(0.0, 1.0);
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Strain Target'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strain.label,
              style: const TextStyle(
                color: _colorReady,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: _ringGauge(
                percent: targetProgress,
                accent: _colorReady,
                size: 110,
                strokeWidth: 7,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      strain.target.toStringAsFixed(1),
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const Text(
                      '/ 21',
                      style: TextStyle(
                        color: _textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              strain.summary,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionPlanCard() {
    final palette = _readinessPalette(widget.snapshot.readinessScore);
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: palette.soft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.25),
                      width: 0.5,
                    ),
                  ),
                  child: Icon(palette.icon, color: palette.accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'What To Do Today'.tr(),
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.snapshot.actionPlan.label,
                        style: TextStyle(
                          color: palette.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              widget.snapshot.actionPlan.title,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.snapshot.actionPlan.body,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor, width: 0.5),
              ),
              child: Text(
                widget.snapshot.actionPlan.trainingContext,
                style: const TextStyle(
                  color: _textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfidenceAndReview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            children: [
              _buildConfidenceCard(),
              const SizedBox(height: 12),
              _buildWeeklyReviewCard(),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildConfidenceCard()),
            const SizedBox(width: 12),
            Expanded(child: _buildWeeklyReviewCard()),
          ],
        );
      },
    );
  }

  Widget _buildConfidenceCard() {
    final confidence = widget.snapshot.confidence;
    final progressColor = confidence.score >= 80
        ? _colorReady
        : confidence.score >= 60
        ? _colorCaution
        : _colorLow;
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confidence'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: _ringGauge(
                percent: confidence.score / 100,
                accent: progressColor,
                size: 96,
                strokeWidth: 6.5,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${confidence.score}',
                      style: TextStyle(
                        color: progressColor,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      confidence.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              confidence.summary,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            if (confidence.missingSignals.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: confidence.missingSignals
                    .map(
                      (signal) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _cardElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: _borderColor, width: 0.5),
                        ),
                        child: Text(
                          signal,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyReviewCard() {
    final review = widget.snapshot.weeklyReview;
    final progressColor = review.averageReadiness >= 75
        ? _colorReady
        : review.averageReadiness >= 55
        ? _colorCaution
        : _colorLow;
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weekly Review'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: _ringGauge(
                percent: review.averageReadiness / 100,
                accent: progressColor,
                size: 96,
                strokeWidth: 6.5,
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${review.averageReadiness}',
                      style: TextStyle(
                        color: progressColor,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'Avg readiness'.tr(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _miniReviewRow(
              'Best day'.tr(),
              '${review.bestDayLabel} ${review.bestDayScore}',
            ),
            const SizedBox(height: 6),
            _miniReviewRow(
              'Worst day'.tr(),
              '${review.worstDayLabel} ${review.worstDayScore}',
            ),
            const SizedBox(height: 10),
            Text(
              review.limitingFactor,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniReviewRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildScoreDriversCard() {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Why The Score Moved'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'The biggest drivers versus the previous meaningful synced day.'
                  .tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ...widget.snapshot.scoreDrivers.map((driver) {
              final color = driver.positive ? _colorReady : _colorLow;
              final sign = driver.impact > 0 ? '+' : '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _cardElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _borderColor, width: 0.5),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$sign${driver.impact}',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              driver.label,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              driver.detail,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertsCard() {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recovery Alerts'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Short signals worth your attention before you compare longer trends.'
                  .tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ...widget.snapshot.alerts.map((alert) => _buildAlertTile(alert)),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertTile(WellnessAlert alert) {
    final color = switch (alert.severity) {
      WellnessAlertSeverity.info => _colorSky,
      WellnessAlertSeverity.caution => _colorCaution,
      WellnessAlertSeverity.high => _colorLow,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.30), width: 0.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: color, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.title,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alert.body,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSleepCoachCard() {
    final coach = widget.snapshot.sleepCoach;
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sleep Timing Coach'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              coach.title,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              coach.body,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _todayMetricPill(
                  label: 'Target bedtime'.tr(),
                  value: coach.targetBedtime,
                  accent: _colorPurple,
                  soft: const Color(0x22BF5AF2),
                ),
                _todayMetricPill(
                  label: 'Regularity gap'.tr(),
                  value: '${coach.regularityGapMinutes} min',
                  accent: _colorSky,
                  soft: const Color(0x2264D2FF),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHighlights() {
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: widget.snapshot.highlights.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final highlight = widget.snapshot.highlights[index];
          return Container(
            width: 210,
            decoration: _panelDecoration(borderRadius: 18),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  highlight.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  highlight.value,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  highlight.detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textTertiary,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadingHighlights() {
    return SizedBox(
      height: 100,
      child: Row(
        children: [
          Expanded(child: _buildPlaceholderTile()),
          const SizedBox(width: 10),
          Expanded(child: _buildPlaceholderTile()),
          const SizedBox(width: 10),
          Expanded(child: _buildPlaceholderTile()),
        ],
      ),
    );
  }

  Widget _buildMetricGrid() {
    final metrics = widget.snapshot.metrics;
    if (metrics.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = ((constraints.maxWidth - 10) / 2).clamp(0.0, 600.0);
        final tileHeight = tileWidth / 0.98;
        final rows = <Widget>[];
        for (int i = 0; i < metrics.length; i += 2) {
          if (i > 0) rows.add(const SizedBox(height: 10));
          rows.add(
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: tileHeight,
                    child: _buildMetricTile(i),
                  ),
                ),
                const SizedBox(width: 10),
                if (i + 1 < metrics.length)
                  Expanded(
                    child: SizedBox(
                      height: tileHeight,
                      child: _buildMetricTile(i + 1),
                    ),
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }

  Widget _buildMetricTile(int index) {
    final metric = widget.snapshot.metrics[index];
    final color = _accent(index);
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(_trendIcon(metric.trend), color: color, size: 16),
            ],
          ),
          const Spacer(),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: metric.value,
                  style: TextStyle(
                    color: color,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
                if (metric.unit.isNotEmpty)
                  TextSpan(
                    text: ' ${metric.unit}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              metric.status,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 10.5,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: metric.progress.clamp(0, 1),
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              semanticsLabel: metric.label,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            metric.context,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textTertiary,
              fontSize: 11,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownCard() {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Readiness Breakdown'.tr(),
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'How the recovery score is being built from the health-store data today.'
                  .tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            ...widget.snapshot.breakdown.asMap().entries.map((entry) {
              final color = _accent(entry.key);
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.label,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          '${item.score}',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (item.score / 100).clamp(0, 1),
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                        semanticsLabel: '${item.label}: ${item.score}/100',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.detail,
                      style: const TextStyle(
                        color: _textTertiary,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildReadinessChart(List<WellnessDailySummary> points) {
    final maxY = math.max(
      100,
      points.map((point) => point.readinessScore).fold<int>(0, math.max),
    );

    return _chartCard(
      title: '${widget.visibleDays}-Day Readiness Trend'.tr(),
      subtitle:
          'The color bands show when your system looks open, cautious, or under strain. Tap a point for the exact day.'
              .tr(),
      child: SizedBox(
        height: 210,
        child: AccessibleChartScope(
          label:
              '${widget.visibleDays}-day readiness trend chart, ${points.length} days, latest ${points.isNotEmpty ? points.last.readinessScore : 0} out of 100',
          itemCount: points.length,
          showActiveReadout: true,
          valueBuilder: (index) {
            final p = points[index];
            return '${_safeFormatDate(p.date, 'E d MMM')}: ${p.readinessScore}/100';
          },
          child: LineChart(
            LineChartData(
              minY: 20,
              maxY: maxY.toDouble(),
              rangeAnnotations: RangeAnnotations(
                horizontalRangeAnnotations: [
                  HorizontalRangeAnnotation(
                    y1: 20,
                    y2: 54,
                    color: _colorLow.withValues(alpha: 0.06),
                  ),
                  HorizontalRangeAnnotation(
                    y1: 55,
                    y2: 74,
                    color: _colorCaution.withValues(alpha: 0.06),
                  ),
                  HorizontalRangeAnnotation(
                    y1: 75,
                    y2: 100,
                    color: _colorReady.withValues(alpha: 0.06),
                  ),
                ],
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 20,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.white.withValues(alpha: 0.06),
                  strokeWidth: 0.5,
                ),
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => _cardElevated,
                  getTooltipItems: (spots) {
                    return spots.map((spot) {
                      final point = points[spot.x.toInt()];
                      final palette = _readinessPalette(point.readinessScore);
                      return LineTooltipItem(
                        '${_safeFormatDate(point.date, 'd MMM')}\n',
                        const TextStyle(
                          color: _textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: '${point.readinessScore} ${palette.label}',
                            style: TextStyle(
                              color: palette.accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      );
                    }).toList();
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (value, _) => Text(
                      value.toInt().toString(),
                      style: const TextStyle(
                        color: _textTertiary,
                        fontSize: 10.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: _xInterval(points.length),
                    getTitlesWidget: (value, _) => _bottomLabel(
                      points,
                      value,
                      format: widget.visibleDays >= 30 ? 'd/M' : 'd',
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  isCurved: true,
                  barWidth: 2.5,
                  color: _colorSky,
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        _colorSky.withValues(alpha: 0.18),
                        _colorSky.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                  dotData: FlDotData(
                    show: points.length <= 14,
                    getDotPainter: (spot, bar, data, index) =>
                        FlDotCirclePainter(
                          radius: 3,
                          color: _colorSky,
                          strokeColor: Colors.black,
                          strokeWidth: 1.5,
                        ),
                  ),
                  spots: points
                      .asMap()
                      .entries
                      .map(
                        (entry) => FlSpot(
                          entry.key.toDouble(),
                          entry.value.readinessScore.toDouble(),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSleepChart(List<WellnessDailySummary> points) {
    final bars = points
        .asMap()
        .entries
        .map(
          (entry) => BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value.sleepMinutes / 60,
                width: widget.visibleDays >= 30 ? 6 : 10,
                borderRadius: BorderRadius.circular(4),
                color: _colorPurple,
              ),
            ],
          ),
        )
        .toList();

    return _chartCard(
      title: 'Sleep Duration and Regularity'.tr(),
      subtitle:
          'Bars keep short nights obvious. Tap one to see the exact duration for that sleep window.'
              .tr(),
      child: SizedBox(
        height: 210,
        child: AccessibleChartScope(
          label: 'Sleep duration bar chart, ${points.length} nights',
          itemCount: points.length,
          showActiveReadout: true,
          valueBuilder: (index) {
            final p = points[index];
            final h = (p.sleepMinutes / 60).toStringAsFixed(1);
            return '${_safeFormatDate(p.date, 'E d MMM')}: $h h';
          },
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: 10,
              barGroups: bars,
              alignment: BarChartAlignment.spaceBetween,
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => _cardElevated,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final point = points[group.x.toInt()];
                    final sleepHours = rod.toY;
                    return BarTooltipItem(
                      '${_safeFormatDate(point.date, 'E d MMM')}\n',
                      const TextStyle(
                        color: _textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                      children: [
                        TextSpan(
                          text:
                              '${sleepHours.toStringAsFixed(1)} h sleep\n${point.readinessScore} readiness',
                          style: const TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 2,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.white.withValues(alpha: 0.06),
                  strokeWidth: 0.5,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (value, _) => Text(
                      '${value.toInt()}h',
                      style: const TextStyle(
                        color: _textTertiary,
                        fontSize: 10.5,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: _xInterval(points.length),
                    getTitlesWidget: (value, _) => _bottomLabel(
                      points,
                      value,
                      format: widget.visibleDays >= 30 ? 'd/M' : 'd',
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignalsChart(List<WellnessDailySummary> points) {
    final hrvValues = points
        .map((point) => point.hrv)
        .whereType<double>()
        .toList();
    final hrValues = points
        .map((point) => point.restingHr)
        .whereType<double>()
        .toList();
    final hrvMax = hrvValues.isEmpty ? 100 : hrvValues.reduce(math.max);
    final hrMin = hrValues.isEmpty ? 45 : hrValues.reduce(math.min);
    final hrMax = hrValues.isEmpty ? 65 : hrValues.reduce(math.max);

    final hrvSpots = <FlSpot>[];
    final hrSpots = <FlSpot>[];
    for (int index = 0; index < points.length; index++) {
      if (points[index].hrv != null) {
        hrvSpots.add(
          FlSpot(index.toDouble(), (points[index].hrv! / hrvMax) * 100),
        );
      }
      if (points[index].restingHr != null) {
        final normalized =
            ((points[index].restingHr! - hrMin) / math.max(1, hrMax - hrMin)) *
            100;
        hrSpots.add(FlSpot(index.toDouble(), normalized));
      }
    }

    return _chartCard(
      title: 'Autonomic Signals'.tr(),
      subtitle:
          'HRV and resting HR are normalized into one frame so their direction is instantly comparable. Tap the lines for exact values.'
              .tr(),
      trailing: AccessibleMultiSeriesLegend(
        swatchMode: AccessibleLegendSwatchMode.stroke,
        spacing: 10,
        swatchWidth: 18,
        textStyle: const TextStyle(
          color: _textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
        ),
        entries: [
          AccessibleLegendEntry(
            label: 'HRV',
            style: AccessibleChartSeriesStyle.forIndex(0, color: _colorPurple),
          ),
          AccessibleLegendEntry(
            label: 'Resting HR'.tr(),
            style: AccessibleChartSeriesStyle.forIndex(1, color: _colorLow),
          ),
        ],
      ),
      child: SizedBox(
        height: 210,
        child: AccessibleChartScope(
          label:
              'Normalized HRV and resting heart rate chart, ${points.length} days',
          itemCount: points.length,
          showActiveReadout: true,
          valueBuilder: (index) {
            final p = points[index];
            return '${_safeFormatDate(p.date, 'E d MMM')}: HRV ${p.hrv?.round() ?? '--'} ms, RHR ${p.restingHr?.round() ?? '--'} bpm';
          },
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: 100,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 25,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.white.withValues(alpha: 0.06),
                  strokeWidth: 0.5,
                ),
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => _cardElevated,
                  getTooltipItems: (spots) {
                    return spots.map((spot) {
                      final point = points[spot.x.toInt()];
                      final isHrv = spot.barIndex == 0;
                      return LineTooltipItem(
                        '${_safeFormatDate(point.date, 'E d MMM')}\n',
                        const TextStyle(
                          color: _textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: isHrv
                                ? '${point.hrv?.round() ?? '--'} ms HRV'
                                : '${point.restingHr?.round() ?? '--'} bpm RHR',
                            style: TextStyle(
                              color: isHrv ? _colorPurple : _colorLow,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      );
                    }).toList();
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: _xInterval(points.length),
                    getTitlesWidget: (value, _) => _bottomLabel(
                      points,
                      value,
                      format: widget.visibleDays >= 30 ? 'd/M' : 'd',
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: hrvSpots,
                  isCurved: true,
                  barWidth: 2.5,
                  color: _colorPurple,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: hrSpots,
                  isCurved: true,
                  barWidth: 2.5,
                  color: _colorLow,
                  dashArray: AccessibleChartSeriesStyle.forIndex(
                    1,
                    color: _colorLow,
                  ).dashArray,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadChart(List<WellnessDailySummary> points) {
    final stepSpots = points
        .asMap()
        .entries
        .map(
          (entry) => FlSpot(
            entry.key.toDouble(),
            (entry.value.steps / 1000).toDouble(),
          ),
        )
        .toList();
    final exerciseSpots = points
        .asMap()
        .entries
        .map(
          (entry) =>
              FlSpot(entry.key.toDouble(), entry.value.exerciseMinutes / 10),
        )
        .toList();

    return _chartCard(
      title: 'Movement Load'.tr(),
      subtitle:
          'Steps and exercise minutes share the same stage here so hidden total load is easier to spot. Tap a day for exact numbers.'
              .tr(),
      trailing: AccessibleMultiSeriesLegend(
        swatchMode: AccessibleLegendSwatchMode.stroke,
        spacing: 10,
        swatchWidth: 18,
        textStyle: const TextStyle(
          color: _textSecondary,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
        ),
        entries: [
          AccessibleLegendEntry(
            label: 'Steps (x1k)'.tr(),
            style: AccessibleChartSeriesStyle.forIndex(0, color: _colorReady),
          ),
          AccessibleLegendEntry(
            label: 'Exercise (x10m)'.tr(),
            style: AccessibleChartSeriesStyle.forIndex(1, color: _colorCaution),
          ),
        ],
      ),
      child: SizedBox(
        height: 210,
        child: AccessibleChartScope(
          label:
              'Daily steps and exercise minutes chart, ${points.length} days',
          itemCount: points.length,
          showActiveReadout: true,
          valueBuilder: (index) {
            final p = points[index];
            return '${_safeFormatDate(p.date, 'E d MMM')}: ${p.steps} steps, ${p.exerciseMinutes} min';
          },
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: math.max(
                16,
                points
                    .map(
                      (point) => math.max(
                        point.steps / 1000,
                        point.exerciseMinutes / 10,
                      ),
                    )
                    .fold<double>(0, math.max),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: 4,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: Colors.white.withValues(alpha: 0.06),
                  strokeWidth: 0.5,
                ),
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => _cardElevated,
                  getTooltipItems: (spots) {
                    return spots.map((spot) {
                      final point = points[spot.x.toInt()];
                      final isSteps = spot.barIndex == 0;
                      return LineTooltipItem(
                        '${_safeFormatDate(point.date, 'E d MMM')}\n',
                        const TextStyle(
                          color: _textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: isSteps
                                ? '${point.steps} steps'
                                : '${point.exerciseMinutes.toStringAsFixed(0)} min exercise',
                            style: TextStyle(
                              color: isSteps ? _colorReady : _colorCaution,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      );
                    }).toList();
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: _xInterval(points.length),
                    getTitlesWidget: (value, _) => _bottomLabel(
                      points,
                      value,
                      format: widget.visibleDays >= 30 ? 'd/M' : 'd',
                    ),
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: stepSpots,
                  isCurved: true,
                  barWidth: 2.5,
                  color: _colorReady,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: exerciseSpots,
                  isCurved: true,
                  barWidth: 2.5,
                  color: _colorCaution,
                  dashArray: AccessibleChartSeriesStyle.forIndex(
                    1,
                    color: _colorCaution,
                  ).dashArray,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chartCard({
    required String title,
    required String subtitle,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      decoration: _panelDecoration(borderRadius: 20),
      padding: const EdgeInsets.all(18),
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
                      title,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _textSecondary,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing],
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _bottomLabel(
    List<WellnessDailySummary> points,
    double value, {
    required String format,
  }) {
    final index = value.toInt();
    if (index < 0 || index >= points.length) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        _safeFormatDate(points[index].date, format),
        style: const TextStyle(
          color: _textTertiary,
          fontSize: 10.5,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  double _xInterval(int length) {
    if (length >= 28) {
      return 4;
    }
    if (length >= 14) {
      return 2;
    }
    return 1;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatHours(double minutes) {
    if (minutes <= 0) {
      return 'No data'.tr();
    }
    final hours = minutes / 60;
    return '${hours.toStringAsFixed(1)} h';
  }

  String _formatSteps(int steps) {
    if (steps >= 1000) {
      return '${(steps / 1000).toStringAsFixed(1)}k';
    }
    return '$steps';
  }

  Widget _buildInsightCard(WellnessInsight insight) {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: _colorSky,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    insight.title,
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              insight.body,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourcePreviewCard() {
    return Container(
      decoration: _panelDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Active Source Layer'.tr(),
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                CyraFocusableTap(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onOpenSources();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _cardElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor, width: 0.5),
                    ),
                    child: Text(
                      'Open'.tr(),
                      style: const TextStyle(
                        color: _colorSky,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.sources
                  .map(
                    (source) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _sourceColor(source).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _sourceColor(source).withValues(alpha: 0.25),
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        source.name,
                        style: TextStyle(
                          color: _sourceColor(source),
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            Text(
              'Apple Watch can flow in cleanly through Apple Health. Garmin and COROS can feed the same dashboard too when they sync into Apple Health or Health Connect.'
                  .tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMetricDetailSheet({
    required String title,
    required String value,
    required Color accent,
    required String detail,
    required String body,
    required double progress,
  }) async {
    await showCyraModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return AccessibleDraggableSheet(
          initialChildSize: 0.60,
          minChildSize: 0.38,
          maxChildSize: 0.88,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: _cardElevated,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: _textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                      ),
                      _ringGauge(
                        percent: progress,
                        accent: accent,
                        size: 72,
                        center: Text(
                          '${(progress.clamp(0.0, 1.0) * 100).round()}%',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    value,
                    style: TextStyle(
                      color: accent,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.25),
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.tips_and_updates_rounded,
                          color: accent,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'This ring is meant to make the trend readable in one glance first, then explain the number on tap.'
                                .tr(),
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _ringGauge({
    required double percent,
    required Color accent,
    required double size,
    required Widget center,
    double strokeWidth = 6.0,
  }) {
    final clamped = percent.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clamped),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: size,
                height: size,
                child: ExcludeSemantics(
                  child: CircularProgressIndicator(
                    value: 1.0,
                    strokeWidth: strokeWidth,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      accent.withValues(alpha: 0.14),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: size,
                height: size,
                child: CircularProgressIndicator(
                  value: value,
                  strokeWidth: strokeWidth,
                  strokeCap: StrokeCap.round,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                  semanticsLabel: 'Metric score',
                ),
              ),
              Center(child: center),
            ],
          ),
        );
      },
    );
  }

  BoxDecoration _panelDecoration({double borderRadius = 20}) {
    return BoxDecoration(
      color: _cardBg,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: _borderColor, width: 0.5),
    );
  }

  IconData _trendIcon(WellnessTrend trend) {
    switch (trend) {
      case WellnessTrend.rising:
        return Icons.north_east_rounded;
      case WellnessTrend.steady:
        return Icons.east_rounded;
      case WellnessTrend.falling:
        return Icons.south_east_rounded;
    }
  }

  Color _accent(int index) {
    final colors = <Color>[
      _colorReady,
      _colorSky,
      _colorPurple,
      _colorCaution,
      _colorLow,
      _colorBlue,
    ];
    return colors[index % colors.length];
  }

  Color _sourceColor(WellnessSourceInfo source) {
    if (source.isConnected) {
      return _colorReady;
    }
    switch (source.status) {
      case WellnessSourceStatus.available:
        return _colorReady;
      case WellnessSourceStatus.partial:
        return _colorCaution;
      case WellnessSourceStatus.planned:
        return _textTertiary;
    }
  }
}

class _ReadinessPalette {
  const _ReadinessPalette({
    required this.label,
    required this.accent,
    required this.soft,
    required this.icon,
  });

  final String label;
  final Color accent;
  final Color soft;
  final IconData icon;
}

_ReadinessPalette _readinessPalette(int score) {
  if (score >= 75) {
    return const _ReadinessPalette(
      label: 'Ready',
      accent: _colorReady,
      soft: Color(0x2230D158),
      icon: Icons.bolt_rounded,
    );
  }
  if (score >= 55) {
    return const _ReadinessPalette(
      label: 'Caution',
      accent: _colorCaution,
      soft: Color(0x22FF9F0A),
      icon: Icons.tune_rounded,
    );
  }
  return const _ReadinessPalette(
    label: 'Low',
    accent: _colorLow,
    soft: Color(0x22FF453A),
    icon: Icons.bedtime_rounded,
  );
}
