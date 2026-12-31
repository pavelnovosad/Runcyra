import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'macro_ring.dart';

/// Editorial Athletic Nutrition Summary Card.
class NutritionSummaryCard extends StatelessWidget {
  final double currentCalories;
  final double targetCalories;
  final double currentProtein;
  final double targetProtein;
  final double currentCarbs;
  final double targetCarbs;
  final double currentFat;
  final double targetFat;
  final double burnedCalories;
  final bool includeExerciseCalories;
  final bool isDateOverrideActive;
  final ValueChanged<bool>? onToggleExerciseCalories;

  const NutritionSummaryCard({
    super.key,
    required this.currentCalories,
    required this.targetCalories,
    required this.currentProtein,
    required this.targetProtein,
    required this.currentCarbs,
    required this.targetCarbs,
    required this.currentFat,
    required this.targetFat,
    this.burnedCalories = 0,
    this.includeExerciseCalories = false,
    this.isDateOverrideActive = false,
    this.onToggleExerciseCalories,
  });

  @override
  Widget build(BuildContext context) {
    final bool creditsWorkout =
        includeExerciseCalories && !isDateOverrideActive && burnedCalories > 0;
    final double effectiveTargetCalories = creditsWorkout
        ? targetCalories + burnedCalories
        : targetCalories;
    final remainingCalories = (effectiveTargetCalories - currentCalories).clamp(
      0.0,
      effectiveTargetCalories,
    );
    final consumedRatio = effectiveTargetCalories <= 0
        ? 0.0
        : (currentCalories / effectiveTargetCalories).clamp(0.0, 1.2);
    final percentInt = (consumedRatio * 100).round();

    final carbsRatio = targetCarbs > 0 ? (currentCarbs / targetCarbs) : 0.0;
    final proteinRatio = targetProtein > 0
        ? (currentProtein / targetProtein)
        : 0.0;

    final String fuelingStatusText;
    if (consumedRatio >= 1.0) {
      fuelingStatusText = 'Daily energy budget met.'.tr(context);
    } else if (carbsRatio >= 0.8 && proteinRatio >= 0.8) {
      fuelingStatusText = 'Glycogen and protein are on track for training.'.tr(
        context,
      );
    } else if (carbsRatio < 0.5) {
      fuelingStatusText =
          'Low carb intake. Top up complex carbs for muscle glycogen.'.tr(
            context,
          );
    } else {
      fuelingStatusText = 'Training day requires adequate protein and energy.'
          .tr(context);
    }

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
                child: Text(
                  'Daily intake'.tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF111111),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Text(
                '$percentInt %',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF6C6C70),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    MacroRing(
                      progress: consumedRatio,
                      size: 102,
                      color: const Color(0xFFFF5E3A),
                      label: 'kcal',
                      value: currentCalories.toStringAsFixed(0),
                      strokeWidth: 8,
                      textColor: const Color(0xFF111111),
                      labelColor: const Color(0xFF6C6C70),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '{kcal} kcal left'
                          .tr(context)
                          .replaceAll(
                            '{kcal}',
                            remainingCalories.toStringAsFixed(0),
                          ),
                      style: const TextStyle(
                        color: Color(0xFF6C6C70),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'of {kcal} kcal'
                          .tr(context)
                          .replaceAll(
                            '{kcal}',
                            effectiveTargetCalories.toStringAsFixed(0),
                          ),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (isDateOverrideActive) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Training day targets'.tr(context),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.accessibleGreen,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ] else if (burnedCalories > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        creditsWorkout
                            ? '+${burnedCalories.toStringAsFixed(0)} kcal ${'workout'.tr(context)}'
                            : '${burnedCalories.toStringAsFixed(0)} kcal ${'paused'.tr(context)}',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: creditsWorkout
                              ? AppTheme.accessibleBlue
                              : AppTheme.shellMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 7,
                child: Column(
                  children: [
                    _buildMacroRow(
                      label: 'Protein'.tr(context),
                      current: currentProtein,
                      target: targetProtein,
                      color: const Color(0xFF111111),
                    ),
                    const SizedBox(height: 14),
                    _buildMacroRow(
                      label: 'Carbs'.tr(context),
                      current: currentCarbs,
                      target: targetCarbs,
                      color: const Color(0xFFFF5E3A),
                    ),
                    const SizedBox(height: 14),
                    _buildMacroRow(
                      label: 'Fat'.tr(context),
                      current: currentFat,
                      target: targetFat,
                      color: const Color(0xFF8E8E93),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
          const SizedBox(height: 12),
          Text(
            fuelingStatusText,
            style: const TextStyle(
              color: Color(0xFF6C6C70),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
          if (onToggleExerciseCalories != null && !isDateOverrideActive) ...[
            const SizedBox(height: 10),
            CyraFocusableTap(
              useMaterialInk: true,
              onTap: () => onToggleExerciseCalories!(!includeExerciseCalories),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      includeExerciseCalories
                          ? Icons.local_fire_department_rounded
                          : Icons.local_fire_department_outlined,
                      size: 16,
                      color: includeExerciseCalories
                          ? AppTheme.accessibleBlue
                          : AppTheme.shellMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Credit workout calories'.tr(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF111111),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Semantics(
                      label: 'Credit workout calories'.tr(context),
                      child: Switch.adaptive(
                        value: includeExerciseCalories,
                        activeTrackColor: AppTheme.accessibleBlue,
                        onChanged: onToggleExerciseCalories,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMacroRow({
    required String label,
    required double current,
    required double target,
    required Color color,
  }) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF111111),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${current.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} g',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  color: Color(0xFF6C6C70),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 4,
            backgroundColor: AppTheme.progressTrackColor,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            semanticsLabel:
                '$label: ${current.toStringAsFixed(0)}/${target.toStringAsFixed(0)} g',
          ),
        ),
      ],
    );
  }
}
