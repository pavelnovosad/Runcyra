import 'package:flutter/material.dart';
import '../../models/training_plan.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/sync/wearable_workout_sync_service.dart';
import '../cyra/cyra.dart';
import '../training/send_workout_to_watch_sheet.dart';

/// Flagship Apple HIG / Figma UI3 Watch Ecosystem Bento Card.
/// Displays connected watch status (Apple Watch & Garmin) and enables
/// one-tap structured workout sync to wrist wearables.
class TodayWatchEcosystemCard extends StatelessWidget {
  final PlannedWorkout? todayWorkout;
  final VoidCallback? onSettingsTap;

  const TodayWatchEcosystemCard({
    super.key,
    this.todayWorkout,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final workout = todayWorkout;

    return TopLitSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const IconlySquircleBadge(
                    glyph: IconlyGlyph.watch,
                    style: IconlyStyle.bulk,
                    color: Color(0xFF30D158),
                    size: 32,
                    iconSize: 16,
                    radius: 10,
                  ),
                  const SizedBox(width: 8),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HODINKY & WEARABLES',
                        style: TextStyle(
                          color: Color(0xFF52525B),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Text(
                        'Apple Watch & Garmin Connect',
                        style: TextStyle(
                          color: Color(0xFF1C1C1E),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // Live Sync Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF30D158).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF30D158).withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 11,
                      color: Color(0xFF15803D),
                    ),
                    SizedBox(width: 4),
                    Text(
                      'PŘIPRAVENO',
                      style: TextStyle(
                        color: Color(0xFF15803D),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2 Watch Tiles: Apple Watch & Garmin Connect
          Row(
            children: [
              Expanded(
                child: _buildDeviceTile(
                  name: 'Apple Watch',
                  badge: 'WorkoutKit',
                  status: 'Zrcadleno & Live',
                  icon: Icons.apple_rounded,
                  accentColor: const Color(0xFF5AC8FA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDeviceTile(
                  name: 'Garmin FIT',
                  badge: 'FIT v2',
                  status: 'Plán synchronizován',
                  icon: Icons.watch_outlined,
                  accentColor: const Color(0xFF5AC8FA),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Workout Sync Action
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E22),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        workout != null
                            ? workout.title
                            : 'Dnešní volný běh (Open run)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        workout != null
                            ? '${UnitPreferencesService.instance.formatDistance(workout.plannedDistance ?? 5.0, decimals: 1)} • Cíl ${workout.targetPaceSeconds != null ? UnitPreferencesService.instance.formatPaceSecondsPerKm(workout.targetPaceSeconds!.toDouble()) : "pacing"}'
                            : 'Synchronizovat tempo a zóny do hodinek',
                        style: const TextStyle(
                          color: Color(0xFF8E8E93),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF30D158),
                    foregroundColor: Colors.black,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    HapticService.selection();
                    final wearable = _buildWearableWorkout(workout);
                    SendWorkoutToWatchSheet.show(
                      context: context,
                      workout: wearable,
                    );
                  },
                  icon: const Icon(Icons.arrow_upward_rounded, size: 14),
                  label: const Text(
                    'Odeslat',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceTile({
    required String name,
    required String badge,
    required String status,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 16, color: accentColor),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            status,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  WearableStructuredWorkout _buildWearableWorkout(PlannedWorkout? planned) {
    if (planned != null) {
      return WearableStructuredWorkout(
        id: planned.id,
        title: planned.title,
        description: planned.description ?? '',
        sportType: planned.type,
        scheduledDate: DateTime.now(),
        steps: [
          StructuredWorkoutStep(
            id: 'warmup',
            stepType: WorkoutStepType.warmup,
            name: 'Rozklusání',
            distanceMeters: 1000.0,
            targetType: TargetType.open,
          ),
          StructuredWorkoutStep(
            id: 'main_block',
            stepType: WorkoutStepType.interval,
            name: planned.title,
            distanceMeters: (planned.plannedDistance ?? 5.0) * 1000.0,
            targetType: planned.targetPaceSeconds != null
                ? TargetType.pace
                : TargetType.open,
            targetLow: planned.targetPaceSeconds != null
                ? (planned.targetPaceSeconds! - 10).toDouble()
                : null,
            targetHigh: planned.targetPaceSeconds != null
                ? (planned.targetPaceSeconds! + 10).toDouble()
                : null,
          ),
          StructuredWorkoutStep(
            id: 'cooldown',
            stepType: WorkoutStepType.cooldown,
            name: 'Výklus & zklidnění',
            distanceMeters: 1000.0,
            targetType: TargetType.open,
          ),
        ],
      );
    }

    return WearableStructuredWorkout(
      id: 'open_run_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Denní vytrvalostní běh Z2',
      description:
          'Základní aerobní rozvoj podle ranní variability srdeční frekvence.',
      sportType: TrainingType.easyRun,
      scheduledDate: DateTime.now(),
      steps: [
        StructuredWorkoutStep(
          id: 'step_open',
          stepType: WorkoutStepType.interval,
          name: 'Běh v zóně 2 (Aerobní báze)',
          distanceMeters: 8000.0,
          targetType: TargetType.heartRateZone,
          targetLow: 130.0,
          targetHigh: 150.0,
        ),
      ],
    );
  }
}
