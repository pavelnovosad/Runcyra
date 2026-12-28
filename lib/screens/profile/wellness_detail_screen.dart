import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/wellness_functional_age.dart';
import '../../models/wellness_snapshot.dart';
import '../../services/wellness/wellness_service.dart';
import '../../widgets/wellness/wellness_dashboard_section.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';

/// Minimalist modern Apple-style Recovery Dashboard.
/// Clean athletic telemetry standard — zero AI sci-fi clichés, zero glow clutter.
class WellnessDetailScreen extends StatefulWidget {
  const WellnessDetailScreen({
    super.key,
    required this.snapshot,
    required this.sources,
    required this.functionalAgeInsight,
    required this.onOpenSources,
  });

  final WellnessSnapshot snapshot;
  final List<WellnessSourceInfo> sources;
  final WellnessFunctionalAgeInsight? functionalAgeInsight;
  final VoidCallback onOpenSources;

  @override
  State<WellnessDetailScreen> createState() => _WellnessDetailScreenState();
}

class _WellnessDetailScreenState extends State<WellnessDetailScreen> {
  static const Color _bgOLED = Color(0xFFF2F2F7);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _cardElevated = Color(0xFFF2F2F7);
  static const Color _borderColor = Color(0x0F000000); // 0.06 alpha hairline
  static const Color _textPrimary = Color(0xFF1C1C1E);
  static const Color _textSecondary = Color(0xFF6C6C70);
  static const Color _textTertiary = Color(0xFF8E8E93);

  int _visibleDays = 14;
  final TextEditingController _noteController = TextEditingController();
  final Set<String> _selectedTags = <String>{};
  late final DateTime _annotationDate;
  bool _annotationLoaded = false;
  bool _savingAnnotation = false;

  @override
  void initState() {
    super.initState();
    _annotationDate = _resolveAnnotationDate();
    _loadAnnotation();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _readinessPalette(widget.snapshot.readinessScore);
    final latestDay = _latestMeaningfulDay();
    final pinnedExtent = MediaQuery.sizeOf(context).width < 420 ? 128.0 : 88.0;

    return Scaffold(
      backgroundColor: _bgOLED,
      appBar: AppBar(
        backgroundColor: _bgOLED,
        surfaceTintColor: Colors.transparent,
        foregroundColor: _textPrimary,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Zpět',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).pop();
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'TELEMETRIE REGENERACE'.tr(),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 2),
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Recovery Dashboard'.tr(),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: CyraFocusVisibilityScope(
          topObscuredHeight: pinnedExtent,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(child: _buildIntroCard(palette)),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedHeaderDelegate(
                  minExtent: pinnedExtent,
                  maxExtent: pinnedExtent,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: _buildPinnedOverview(palette, latestDay),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      final offset = Tween<Offset>(
                        begin: const Offset(0.02, 0),
                        end: Offset.zero,
                      ).animate(animation);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(position: offset, child: child),
                      );
                    },
                    child: WellnessDashboardSection(
                      key: ValueKey<int>(_visibleDays),
                      snapshot: widget.snapshot,
                      sources: widget.sources,
                      functionalAgeInsight: widget.functionalAgeInsight,
                      onOpenSources: widget.onOpenSources,
                      visibleDays: _visibleDays,
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverToBoxAdapter(
                  child: _buildAnnotationCard(palette),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntroCard(_DetailReadinessPalette palette) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'A deeper read of your last {n} day.|A deeper read of your last {n} days.|A deeper read of your last {n} days.'
                    .trPlural(_visibleDays),
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'This screen turns raw health-store samples into recovery context, hidden load, and trend structure instead of isolated numbers.'
                .tr(),
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _stateBadge(palette.label, palette.accent, palette.soft),
              _stateChip('Live', widget.snapshot.isLive),
              _stateChip(
                'Updated',
                true,
                detail:
                    '${widget.snapshot.refreshedAt.hour.toString().padLeft(2, '0')}:${widget.snapshot.refreshedAt.minute.toString().padLeft(2, '0')}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedOverview(
    _DetailReadinessPalette palette,
    WellnessDailySummary? latestDay,
  ) {
    final title =
        latestDay != null && _isSameDay(latestDay.date, DateTime.now())
        ? 'Today'.tr()
        : 'Latest synced'.tr();
    final subtitle = latestDay == null
        ? 'Waiting for Apple Health data'.tr()
        : '${latestDay.readinessScore} ${palette.label}';

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _borderColor, width: 0.8),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 420;
          if (compact) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: palette.soft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          latestDay?.readinessScore.toString() ?? '--',
                          style: TextStyle(
                            color: palette.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildRangeSelector(compact: true),
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.soft,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    latestDay?.readinessScore.toString() ?? '--',
                    style: TextStyle(
                      color: palette.accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: _buildRangeSelector()),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRangeSelector({bool compact = false}) {
    const options = <int>[7, 14, 30];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _cardElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: options.map((days) {
            final isSelected = _visibleDays == days;
            return Expanded(
              child: CyraFocusableTap(
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                onTap: () {
                  if (!isSelected) {
                    HapticFeedback.lightImpact();
                    setState(() => _visibleDays = days);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFFFFFF)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: isSelected
                        ? const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x12000000),
                              blurRadius: 4,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '{n} day|{n} days|{n} days'.trPlural(days),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isSelected ? _textPrimary : _textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      fontSize: compact ? 11 : 12,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _stateBadge(String label, Color accent, Color background) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.25), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stateChip(String label, bool active, {String? detail}) {
    final text = detail == null ? label : '$label: $detail';
    return Semantics(
      excludeSemantics: true,
      label: detail == null
          ? '$label: ${active ? 'Active'.tr() : 'Disconnected'.tr()}'
          : text,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _cardElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _borderColor, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (detail == null) ...[
              Icon(
                active ? Icons.sensors_rounded : Icons.sensors_off_rounded,
                size: 13,
                color: active ? _textPrimary : _textSecondary,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              detail == null ? (active ? '$label • ON' : '$label • OFF') : text,
              style: TextStyle(
                color: active ? _textPrimary : _textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnotationCard(_DetailReadinessPalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _borderColor, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.edit_note_rounded,
                  color: _textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                SemanticHeading(
                  level: 2,
                  child: Text(
                    'Daily Tags And Notes'.tr(),
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Add your own context for {day}.{month}.{year} so score changes make more sense later.'
                  .trWith({
                    'day': _annotationDate.day,
                    'month': _annotationDate.month,
                    'year': _annotationDate.year,
                  }),
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            if (!_annotationLoaded)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Loading'.tr(),
                      ),
                    ),
                  ),
                ),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: WellnessService.availableTags.map((tag) {
                  final selected = _selectedTags.contains(tag);
                  return CyraFocusableTap(
                    selected: selected,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (selected) {
                          _selectedTags.remove(tag);
                        } else {
                          _selectedTags.add(tag);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? palette.accent.withValues(alpha: 0.16)
                            : _cardElevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected
                              ? palette.accent.withValues(alpha: 0.40)
                              : _borderColor,
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          color: selected ? palette.accent : _textSecondary,
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _noteController,
                minLines: 3,
                maxLines: 5,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  labelText: 'Wellness note',
                  hintText:
                      'Example: late dinner, tough work day, felt sore, slept in, easy run felt harder than usual...'
                          .tr(),
                  filled: true,
                  fillColor: _cardElevated,
                  hintStyle: const TextStyle(
                    color: _textTertiary,
                    fontSize: 13,
                  ),
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: AppTheme.inputBorderColor,
                      width: 1.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: AppTheme.inputBorderColor,
                      width: 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: palette.accent.withValues(alpha: 0.60),
                      width: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _savingAnnotation ? null : _saveAnnotation,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: _savingAnnotation
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: Semantics(
                            liveRegion: true,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Loading'.tr(),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 17),
                  label: Text(
                    _savingAnnotation ? 'Saving...'.tr() : 'Save note'.tr(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  DateTime _resolveAnnotationDate() {
    for (final day in widget.snapshot.dailySummaries.reversed) {
      if (day.sleepMinutes > 0 ||
          day.steps > 0 ||
          day.exerciseMinutes > 0 ||
          day.hrv != null ||
          day.restingHr != null ||
          day.respiratoryRate != null) {
        return day.date;
      }
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  WellnessDailySummary? _latestMeaningfulDay() {
    for (final day in widget.snapshot.dailySummaries.reversed) {
      if (_hasMeaningfulData(day)) {
        return day;
      }
    }
    return null;
  }

  bool _hasMeaningfulData(WellnessDailySummary day) {
    return day.sleepMinutes > 0 ||
        day.steps > 0 ||
        day.exerciseMinutes > 0 ||
        day.hrv != null ||
        day.restingHr != null ||
        day.respiratoryRate != null;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  Future<void> _loadAnnotation() async {
    final annotation = await WellnessService.instance.loadDayAnnotation(
      _annotationDate,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedTags
        ..clear()
        ..addAll(annotation.tags);
      _noteController.text = annotation.note;
      _annotationLoaded = true;
    });
  }

  Future<void> _saveAnnotation() async {
    HapticFeedback.mediumImpact();
    setState(() => _savingAnnotation = true);
    await WellnessService.instance.saveDayAnnotation(
      WellnessDayAnnotation(
        date: _annotationDate,
        tags: _selectedTags.toList()..sort(),
        note: _noteController.text.trim(),
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() => _savingAnnotation = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Daily context saved'.tr())));
  }
}

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedHeaderDelegate({
    required this.minExtent,
    required this.maxExtent,
    required this.child,
  });

  @override
  final double minExtent;

  @override
  final double maxExtent;

  final Widget child;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7).withValues(alpha: 0.94),
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate oldDelegate) {
    return minExtent != oldDelegate.minExtent ||
        maxExtent != oldDelegate.maxExtent ||
        child != oldDelegate.child;
  }
}

class _DetailReadinessPalette {
  const _DetailReadinessPalette({
    required this.label,
    required this.accent,
    required this.soft,
  });

  final String label;
  final Color accent;
  final Color soft;
}

_DetailReadinessPalette _readinessPalette(int score) {
  if (score >= 75) {
    return const _DetailReadinessPalette(
      label: 'Připraven',
      accent: Color(0xFF248A3D), // Apple Light Accessible Green
      soft: Color(0x1F34C759),
    );
  }
  if (score >= 55) {
    return const _DetailReadinessPalette(
      label: 'Pozor',
      accent: Color(0xFFD97706), // Apple Light Amber
      soft: Color(0x1FFF9500),
    );
  }
  return const _DetailReadinessPalette(
    label: 'Nízká',
    accent: Color(0xFFD70015), // Apple Light Red
    soft: Color(0x1FFF3B30),
  );
}
