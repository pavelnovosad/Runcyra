import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/segment_models.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../cyra/cyra_focusable_tap.dart';

class LiveSegmentDuelHud extends StatelessWidget {
  final LiveSegmentDuelState duelState;
  final VoidCallback? onDismiss;
  final VoidCallback? onSwitchGhost;
  final VoidCallback? onToggleStarred;

  const LiveSegmentDuelHud({
    super.key,
    required this.duelState,
    this.onDismiss,
    this.onSwitchGhost,
    this.onToggleStarred,
  });

  static const Color _bgCard = Color(0xEE0B111D);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonGreen = Color(0xFF10B981);
  static const Color _neonRed = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    final segment = duelState.segment;
    final ghost = duelState.ghostTarget;
    final isAhead = duelState.isUserAhead;
    final deltaSecAbs = duelState.leadDeltaSeconds.abs();
    final deltaMAbs = duelState.leadDeltaMeters.abs();
    final deltaColor = isAhead ? _neonGreen : _neonRed;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: deltaColor.withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: deltaColor.withValues(alpha: 0.2),
            blurRadius: 18,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Segment Title & Actions
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: segment.category.color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  segment.category.icon,
                  color: segment.category.color,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'STRAVA LIVE SEGMENT'.tr(),
                          style: TextStyle(
                            color: segment.category.color,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: ValueListenableBuilder<bool>(
                            valueListenable: UnitPreferencesService
                                .instance
                                .isImperialNotifier,
                            builder: (context, _, _) => Text(
                              UnitPreferencesService.instance.formatDistance(
                                segment.distanceMeters / 1000,
                                decimals: 2,
                              ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      segment.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Semantics(
                toggled: segment.isStarred,
                child: IconButton(
                  tooltip: segment.isStarred
                      ? 'Unstar segment'
                      : 'Star segment',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: Icon(
                    segment.isStarred
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: segment.isStarred ? _neonGold : Colors.white38,
                    size: 20,
                  ),
                  onPressed: () {
                    HapticService.selection();
                    onToggleStarred?.call();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Close',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white54,
                  size: 20,
                ),
                onPressed: () {
                  HapticService.selection();
                  onDismiss?.call();
                },
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Real-time Lead/Lag Delta Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: deltaColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: deltaColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isAhead
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      color: deltaColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isAhead
                          ? '+${deltaSecAbs.toStringAsFixed(1)} s  (+${deltaMAbs.round()} m)'
                          : '-${deltaSecAbs.toStringAsFixed(1)} s  (-${deltaMAbs.round()} m)',
                      style: TextStyle(
                        color: deltaColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isAhead
                        ? 'LEADING THE RACE'.tr(context)
                        : 'PUSH FOR PR'.tr(context),
                    style: TextStyle(
                      color: deltaColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Dual Avatar Race Track (Runner vs. Ghost)
          _buildDualAvatarTrack(isAhead),

          const SizedBox(height: 12),

          // Ghost Target Info & Metrics Strip
          Row(
            children: [
              Expanded(
                child: CyraFocusableTap(
                  onTap: () {
                    HapticService.selection();
                    onSwitchGhost?.call();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ghost.type.color.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            '👻 ',
                            style: TextStyle(
                              fontSize: 12,
                              color: ghost.type.color,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            ghost.displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(
                          Icons.swap_horiz_rounded,
                          color: Colors.white54,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.flag_outlined, color: _neonCyan, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '{dist} m to finish'
                          .tr(context)
                          .replaceAll(
                            '{dist}',
                            '${duelState.remainingDistanceM.round()}',
                          ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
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

  Widget _buildDualAvatarTrack(bool isAhead) {
    final userPct = (duelState.progressRatio.clamp(0.0, 1.0) * 100).round();
    final ghostPct = (duelState.ghostProgressRatio.clamp(0.0, 1.0) * 100)
        .round();
    final duelLabel = isAhead
        ? 'Segment duel: you {userPct}%, ghost {ghostPct}%, ahead'.trWith({
            'userPct': '$userPct',
            'ghostPct': '$ghostPct',
          })
        : 'Segment duel: you {userPct}%, ghost {ghostPct}%, behind'.trWith({
            'userPct': '$userPct',
            'ghostPct': '$ghostPct',
          });
    return Semantics(
      label: duelLabel,
      excludeSemantics: true,
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final trackWidth = constraints.maxWidth - 28;
              final userX = (duelState.progressRatio * trackWidth).clamp(
                0.0,
                trackWidth,
              );
              final ghostX = (duelState.ghostProgressRatio * trackWidth).clamp(
                0.0,
                trackWidth,
              );

              return SizedBox(
                height: 48,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Base track line
                    Positioned(
                      left: 14,
                      right: 14,
                      top: 22,
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),

                    // User completed progress trail
                    Positioned(
                      left: 14,
                      width: userX,
                      top: 22,
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: _neonCyan.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: [
                            BoxShadow(
                              color: _neonCyan.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Start point pin
                    Positioned(
                      left: 6,
                      top: 18,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: Colors.white38,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),

                    // Finish checkered pin
                    Positioned(
                      right: 6,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: _neonGold.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                          border: Border.all(color: _neonGold, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.sports_score_rounded,
                          color: _neonGold,
                          size: 14,
                        ),
                      ),
                    ),

                    // Ghost Avatar Icon
                    Positioned(
                      left: ghostX + 2,
                      top: 2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: duelState.ghostTarget.type.color.withValues(
                            alpha: 0.3,
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: duelState.ghostTarget.type.color,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: duelState.ghostTarget.type.color
                                  .withValues(alpha: 0.5),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Text('👻', style: TextStyle(fontSize: 10)),
                      ),
                    ),

                    // User Avatar Icon
                    Positioned(
                      left: userX + 2,
                      top: 24,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _neonCyan,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: _neonCyan.withValues(alpha: 0.8),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.directions_run_rounded,
                          color: Colors.black,
                          size: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
