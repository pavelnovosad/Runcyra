import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../models/best_estimated_effort.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../theme/app_theme.dart';

/// Minimalist Apple Frosted Glass Medal Grid displaying Best Estimated Efforts from a workout.
///
/// Features:
/// - 🥇 All-Time PR with gold metallic accent
/// - 🥈 2nd / 3rd Best Time with silver accent
/// - 🥉 Season Best with bronze accent
/// - ⚠️ Downhill-Aided warning tag when slope < -1.5%
/// - Segment selection callback to highlight the segment on the GPS map
class BestEffortsMedalGrid extends StatefulWidget {
  final List<BestEstimatedEffort> efforts;
  final BestEstimatedEffort? selectedEffort;
  final ValueChanged<BestEstimatedEffort>? onEffortSelected;

  const BestEffortsMedalGrid({
    super.key,
    required this.efforts,
    this.selectedEffort,
    this.onEffortSelected,
  });

  @override
  State<BestEffortsMedalGrid> createState() => _BestEffortsMedalGridState();
}

class _BestEffortsMedalGridState extends State<BestEffortsMedalGrid> {
  int _selectedFilterIndex = 0; // 0 = All, 1 = Track & Sprints, 2 = Endurance

  List<BestEstimatedEffort> get _filteredEfforts {
    if (_selectedFilterIndex == 1) {
      return widget.efforts
          .where((e) => e.distanceCategory.isTrackDiscipline)
          .toList();
    } else if (_selectedFilterIndex == 2) {
      return widget.efforts
          .where((e) => !e.distanceCategory.isTrackDiscipline)
          .toList();
    }
    return widget.efforts;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.efforts.isEmpty) {
      return const SizedBox.shrink();
    }

    final filtered = _filteredEfforts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Filter Tabs
        Semantics(
          role: SemanticsRole.tabBar,
          container: true,
          explicitChildNodes: true,
          child: Row(
            children: [
              _buildFilterChip('All efforts'.tr(context), 0),
              const SizedBox(width: 8),
              _buildFilterChip('Track & Sprints'.tr(context), 1),
              const SizedBox(width: 8),
              _buildFilterChip('Endurance'.tr(context), 2),
            ],
          ),
        ),
        Semantics(
          liveRegion: true,
          container: true,
          label: 'Filter {filter}: {count} shown'.trWith({
            'filter': [
              'All efforts'.tr(context),
              'Track & Sprints'.tr(context),
              'Endurance'.tr(context),
            ][_selectedFilterIndex],
            'count': '{n} effort|{n} efforts|{n} efforts'.trPlural(
              filtered.length,
              context,
            ),
          }, context),
          child: const SizedBox(width: double.infinity, height: 0),
        ),
        const SizedBox(height: 14),

        // Grid of efforts
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20),
            alignment: Alignment.center,
            child: Semantics(
              liveRegion: true,
              container: true,
              child: Text(
                'No efforts recorded in this category yet.'.tr(context),
                style: TextStyle(
                  fontFamily: 'SF Pro Text',
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          )
        else
          Semantics(
            role: SemanticsRole.radioGroup,
            container: true,
            explicitChildNodes: true,
            child: Column(
              children: [
                for (var i = 0; i < filtered.length; i += 2) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 1.38,
                          child: _buildEffortCard(
                            filtered[i],
                            widget.selectedEffort?.distanceCategory ==
                                filtered[i].distanceCategory,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < filtered.length
                            ? AspectRatio(
                                aspectRatio: 1.38,
                                child: _buildEffortCard(
                                  filtered[i + 1],
                                  widget.selectedEffort?.distanceCategory ==
                                      filtered[i + 1].distanceCategory,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int index) {
    final isSelected = _selectedFilterIndex == index;
    return CyraFocusableTap(
      semanticRole: SemanticsRole.tab,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() => _selectedFilterIndex = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFFFD60A).withValues(alpha: 0.6)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'SF Pro Text',
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            color: isSelected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }

  Widget _buildEffortCard(BestEstimatedEffort effort, bool isSelected) {
    // Medal Accent colors
    Color accentColor = const Color(0xFF64748B); // Slate neutral
    Color badgeColor = Colors.transparent;
    String? medalBadge;

    if (effort.isPr || effort.prRank == 1) {
      accentColor = const Color(0xFFFFD60A); // Gold PR
      badgeColor = const Color(0xFFFFD60A).withValues(alpha: 0.20);
      medalBadge = '🥇 All-Time PR';
    } else if (effort.prRank == 2) {
      accentColor = const Color(0xFFE2E8F0); // Silver 2nd
      badgeColor = Colors.white.withValues(alpha: 0.15);
      medalBadge = '🥈 2nd best'.tr(context);
    } else if (effort.prRank == 3) {
      accentColor = const Color(0xFFCBD5E1); // Silver 3rd
      badgeColor = Colors.white.withValues(alpha: 0.12);
      medalBadge = '🥉 3rd best'.tr(context);
    } else if (effort.isSeasonBest) {
      accentColor = const Color(0xFFFF9F0A); // Bronze Season Best
      badgeColor = const Color(0xFFFF9F0A).withValues(alpha: 0.20);
      medalBadge = '🥉 Season Best';
    }

    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.light();
        widget.onEffortSelected?.call(effort);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF161A22)
              : const Color(0xFF0C0D10).withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? accentColor
                : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? accentColor.withValues(alpha: 0.15)
                  : Colors.black.withValues(alpha: 0.3),
              blurRadius: isSelected ? 14 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Row: Distance label + Medal badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  effort.distanceCategory.label,
                  style: TextStyle(
                    fontFamily: 'SF Pro Display',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? accentColor : Colors.white,
                  ),
                ),
                if (medalBadge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      medalBadge,
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  )
                else if (effort.isDownhillAssisted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF453A).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Downhill ⚠️',
                      style: TextStyle(
                        fontFamily: 'SF Pro Text',
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF453A),
                      ),
                    ),
                  ),
              ],
            ),

            // Time with tabular figures
            Text(
              effort.formattedTime,
              style: TextStyle(
                fontFamily: 'SF Pro Display',
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),

            // Bottom Row: Pace + Grade
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  effort.formattedPace,
                  style: TextStyle(
                    fontFamily: 'SF Pro Text',
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.6),
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: effort.isDownhillAssisted
                        ? const Color(0xFFFF453A).withValues(alpha: 0.15)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    effort.formattedGrade,
                    style: TextStyle(
                      fontFamily: 'SF Pro Text',
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: effort.isDownhillAssisted
                          ? const Color(0xFFFF453A)
                          : Colors.white.withValues(alpha: 0.5),
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
