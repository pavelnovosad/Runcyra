import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/training/exercise_models.dart';
import '../../services/nutrition/race_fueling_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Compact Apple HIG card showing combined 72-hour running + strength
/// lower-body muscle fatigue and daily post-run fueling adjustments.
class UnifiedMuscleReadinessCard extends StatefulWidget {
  final MuscleFatigueSnapshot? fatigue;
  final DailyFuelingAdjustment? fueling;
  final VoidCallback onTap;

  const UnifiedMuscleReadinessCard({
    super.key,
    required this.fatigue,
    required this.fueling,
    required this.onTap,
  });

  @override
  State<UnifiedMuscleReadinessCard> createState() =>
      _UnifiedMuscleReadinessCardState();
}

class _UnifiedMuscleReadinessCardState
    extends State<UnifiedMuscleReadinessCard> {
  int _lowerPct = 0;
  List<MapEntry<MuscleGroup, double>> _topMuscles = const [];

  @override
  void initState() {
    super.initState();
    _recomputeFatigue();
  }

  @override
  void didUpdateWidget(covariant UnifiedMuscleReadinessCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.fatigue, widget.fatigue)) {
      _recomputeFatigue();
    }
  }

  void _recomputeFatigue() {
    final fatigue = widget.fatigue;
    _lowerPct = ((fatigue?.lowerBodyFatigueIndex ?? 0.0) * 100).round();
    if (fatigue == null || fatigue.fatigueByMuscle.isEmpty) {
      _topMuscles = const [];
      return;
    }
    final entries = fatigue.fatigueByMuscle.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    _topMuscles = entries
        .where((e) => e.value >= 0.05)
        .take(3)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final lowerPct = _lowerPct;
    final topMuscles = _topMuscles;
    final fueling = widget.fueling;
    final fatigue = widget.fatigue;
    final onTap = widget.onTap;

    final Color statusColor;
    final IconData statusIcon;
    final String statusLabel;
    if (lowerPct >= 70) {
      statusColor = const Color(0xFFB91C1C);
      statusIcon = Icons.warning_amber_rounded;
      statusLabel = 'High'.tr(context);
    } else if (lowerPct >= 50) {
      statusColor = const Color(0xFF92400E);
      statusIcon = Icons.info_outline_rounded;
      statusLabel = 'Medium'.tr(context);
    } else {
      statusColor = const Color(0xFF166534);
      statusIcon = Icons.check_circle_outline_rounded;
      statusLabel = 'Low'.tr(context);
    }

    return CyraFocusableTap(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(18),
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
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(statusIcon, color: statusColor, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Muscle fatigue (Run + Gym)'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        'Unified 72h lower-body load atlas'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$statusLabel · $lowerPct %',
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.shellMuted,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (topMuscles.isEmpty)
              Text(
                'No accumulated fatigue over the last 72 h — legs are ready to go. Tap to open the 3D muscle atlas.'
                    .tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.38,
                ),
              )
            else ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: topMuscles.map((entry) {
                  final pct = (entry.value * 100).round();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${entry.key.shortLabel} $pct %',
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (fatigue != null) ...[
                const SizedBox(height: 8),
                Text(
                  fatigue.advisoryCzech,
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ],
            if (fueling != null && fueling.hasTrainingLoad) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF30D158).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFF248A3D),
                      size: 15,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '+{carbs} g carbs • +{fluid} ml fluids for today\'s recovery'
                            .tr(context)
                            .replaceAll(
                              '{carbs}',
                              '${fueling.extraCarbsGrams.toInt()}',
                            )
                            .replaceAll(
                              '{fluid}',
                              '${fueling.extraFluidMl.toInt()}',
                            ),
                        style: const TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
