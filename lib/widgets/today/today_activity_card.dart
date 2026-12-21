import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../cyra/cyra.dart';
import '../effects/effects.dart';

class TodayActivityCard extends StatelessWidget {
  const TodayActivityCard({
    super.key,
    required this.activityName,
    required this.activityType,
    required this.distanceKm,
    required this.durationMinutes,
    required this.trainingLoad,
    required this.avgHeartRate,
    this.enable3DTilt = false,
    this.onTap,
  });

  final String activityName;
  final String activityType;
  final double distanceKm;
  final int durationMinutes;
  final double trainingLoad;
  final int avgHeartRate;
  final bool enable3DTilt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (iconData, iconColor) = switch (activityType.toLowerCase()) {
      'run' => (Icons.directions_run, AppTheme.cyanAccent),
      'ride' => (Icons.directions_bike, AppTheme.greenAccent),
      'swim' => (Icons.pool, AppTheme.cyanAccent),
      _ => (Icons.fitness_center, AppTheme.goldAccent),
    };

    final card = CyraCard(
      elevation: CyraElevation.e1,
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: iconColor.withValues(alpha: 0.28),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(iconData, color: iconColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    activityName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.shellText,
                    ),
                  ),
                ],
              ),
              CyraBadge(
                label: 'LOAD ${trainingLoad.toStringAsFixed(0)}',
                accent: iconColor,
                variant: CyraBadgeVariant.solid,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildMetric(
                    context,
                    'Distance'.tr(),
                    UnitPreferencesService.instance.formatDistance(
                      distanceKm,
                      decimals: 2,
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                Expanded(
                  child: _buildMetric(
                    context,
                    'Duration'.tr(),
                    '$durationMinutes mins',
                  ),
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                Expanded(
                  child: _buildMetric(
                    context,
                    'Avg HR'.tr(),
                    '$avgHeartRate bpm',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (enable3DTilt) {
      return Spatial3DTiltCard(
        maxPitch: 0.15,
        maxYaw: 0.15,
        enableGlare: true,
        enableHolographicShine: false,
        child: card,
      );
    }
    return card;
  }

  Widget _buildMetric(BuildContext context, String label, String value) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: AppType.eyebrow(color: AppTheme.shellMuted),
        ),
        const SizedBox(height: 4),
        Text(value, style: AppType.metricMedium(color: AppTheme.shellText)),
      ],
    );
  }
}
