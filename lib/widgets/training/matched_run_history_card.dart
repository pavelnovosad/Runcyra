import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/matched_route_cluster.dart';
import '../../services/haptic_service.dart';
import 'matched_run_ghost_slider.dart';
import '../cyra/cyra_disclosure_toggle.dart';
import '../../theme/app_theme.dart';

/// Full history & interactive duel card for workouts matched to a route cluster or 400m stadium track.
class MatchedRunHistoryCard extends StatefulWidget {
  final MatchedRouteCluster cluster;
  final MatchedRunEffort? currentSessionEffort;

  const MatchedRunHistoryCard({
    super.key,
    required this.cluster,
    this.currentSessionEffort,
  });

  @override
  State<MatchedRunHistoryCard> createState() => _MatchedRunHistoryCardState();
}

class _MatchedRunHistoryCardState extends State<MatchedRunHistoryCard> {
  bool _isDuelExpanded = true;

  @override
  Widget build(BuildContext context) {
    final todayEffort =
        widget.currentSessionEffort ??
        widget.cluster.latestEffort ??
        (widget.cluster.effortsList.isNotEmpty
            ? widget.cluster.effortsList.last
            : null);

    final ghostEffort = widget.cluster.bestEffort;

    if (todayEffort == null || ghostEffort == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Interactive Ghost Slider Card
        if (_isDuelExpanded)
          MatchedRunGhostSlider(
            cluster: widget.cluster,
            todayEffort: todayEffort,
            ghostEffort: ghostEffort,
          ),
        const SizedBox(height: 14),

        // Historical Attempts Summary Table
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0C0D10).withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          widget.cluster.isTrackWorkout
                              ? Icons.stadium_rounded
                              : Icons.route_rounded,
                          color: const Color(0xFF007AFF),
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.cluster.isTrackWorkout
                              ? 'Stadium track run history'.tr(context)
                              : 'History of this route ({count}×)'
                                    .tr(context)
                                    .replaceAll(
                                      '{count}',
                                      '${widget.cluster.runCount}',
                                    ),
                          style: const TextStyle(
                            fontFamily: 'SF Pro Display',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                    CyraDisclosureToggle.focusable(
                      isExpanded: _isDuelExpanded,
                      onTap: () {
                        HapticService.selection();
                        setState(() => _isDuelExpanded = !_isDuelExpanded);
                      },
                      child: Text(
                        _isDuelExpanded
                            ? 'Hide duel'.tr(context)
                            : 'Show duel'.tr(context),
                        style: const TextStyle(
                          fontFamily: 'SF Pro Text',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF007AFF),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Table of attempts
                ...widget.cluster.effortsList.take(4).map((effort) {
                  final isBest = effort.activityId == ghostEffort.activityId;
                  final isToday = effort.activityId == todayEffort.activityId;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isToday
                          ? const Color(0xFF007AFF).withValues(alpha: 0.12)
                          : Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isToday
                            ? const Color(0xFF007AFF).withValues(alpha: 0.3)
                            : Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (isBest)
                          const ExcludeSemantics(
                            child: Text('👑', style: TextStyle(fontSize: 14)),
                          )
                        else if (isToday)
                          const ExcludeSemantics(
                            child: Text('📍', style: TextStyle(fontSize: 14)),
                          )
                        else
                          Icon(
                            Icons.history_rounded,
                            size: 16,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    isToday
                                        ? 'Today\'s run'.tr(context)
                                        : '${effort.date.day}. ${effort.date.month}. ${effort.date.year}',
                                    style: TextStyle(
                                      fontFamily: 'SF Pro Text',
                                      fontSize: 13,
                                      fontWeight: isToday || isBest
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isToday
                                          ? const Color(0xFF007AFF)
                                          : Colors.white,
                                    ),
                                  ),
                                  if (isBest) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFFFD60A,
                                        ).withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'Best time'.tr(context),
                                        style: const TextStyle(
                                          fontFamily: 'SF Pro Text',
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFFFD60A),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                effort.weatherSummary,
                                style: TextStyle(
                                  fontFamily: 'SF Pro Text',
                                  fontSize: 11,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              effort.formattedDuration,
                              style: const TextStyle(
                                fontFamily: 'SF Pro Display',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              effort.formattedPace,
                              style: TextStyle(
                                fontFamily: 'SF Pro Text',
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.5),
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
