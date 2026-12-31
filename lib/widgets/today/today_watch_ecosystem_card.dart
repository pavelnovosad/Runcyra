import 'dart:async';

import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../models/training_plan.dart';
import '../../services/garmin/garmin_auth_service.dart';
import '../../services/haptic_service.dart';
import '../../services/native/watch_connectivity_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/sync/wearable_workout_sync_service.dart';
import '../cyra/cyra.dart';
import '../training/send_workout_to_watch_sheet.dart';

/// Flagship Apple HIG / Figma UI3 Watch Ecosystem Bento Card.
/// Displays live watch connection status (Apple Watch & Garmin) and enables
/// structured workout export/sync to wrist wearables.
class TodayWatchEcosystemCard extends StatefulWidget {
  final PlannedWorkout? todayWorkout;
  final VoidCallback? onSettingsTap;

  const TodayWatchEcosystemCard({
    super.key,
    this.todayWorkout,
    this.onSettingsTap,
  });

  @override
  State<TodayWatchEcosystemCard> createState() =>
      _TodayWatchEcosystemCardState();
}

class _TodayWatchEcosystemCardState extends State<TodayWatchEcosystemCard> {
  WatchConnectionStatus _watchStatus =
      const WatchConnectionStatus.unavailable();
  bool _isGarminConnected = false;

  @override
  void initState() {
    super.initState();
    _isGarminConnected = GarminAuthService.instance.isConnected;
    unawaited(_refreshConnectionStatus());
  }

  Future<void> _refreshConnectionStatus() async {
    final status = await WatchConnectivityService.instance.getStatus();
    if (!mounted) return;
    setState(() {
      _watchStatus = status;
      _isGarminConnected = GarminAuthService.instance.isConnected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final workout = widget.todayWorkout;
    final bool isAppleWatchConnected =
        _watchStatus.isPaired && _watchStatus.isReachable;
    final bool anyConnected = _watchStatus.isPaired || _isGarminConnected;
    final Color statusColor = anyConnected
        ? const Color(0xFF15803D)
        : const Color(0xFF52525B);
    final Color statusBg = anyConnected
        ? const Color(0xFF30D158).withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.05);
    final Color statusBorder = anyConnected
        ? const Color(0xFF30D158).withValues(alpha: 0.3)
        : Colors.black.withValues(alpha: 0.10);

    final String appleWatchStatus = isAppleWatchConnected
        ? 'Connected'.tr(context)
        : (_watchStatus.isPaired
              ? 'Paired'.tr(context)
              : 'Not paired'.tr(context));
    final String garminStatus = _isGarminConnected
        ? 'Connected'.tr(context)
        : 'Export .FIT'.tr(context);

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
                  IconlySquircleBadge(
                    glyph: IconlyGlyph.watch,
                    style: IconlyStyle.bulk,
                    color: anyConnected
                        ? const Color(0xFF30D158)
                        : const Color(0xFF8E8E93),
                    size: 32,
                    iconSize: 16,
                    radius: 10,
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'WATCHES & WEARABLES'.tr(context),
                        style: const TextStyle(
                          color: Color(0xFF52525B),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const Text(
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
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusBorder, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      anyConnected
                          ? Icons.check_circle_rounded
                          : Icons.watch_off_outlined,
                      size: 11,
                      color: statusColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      anyConnected
                          ? 'CONNECTED'.tr(context)
                          : 'NOT CONNECTED'.tr(context),
                      style: TextStyle(
                        color: statusColor,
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
                  status: appleWatchStatus,
                  icon: Icons.apple_rounded,
                  accentColor: const Color(0xFF5AC8FA),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDeviceTile(
                  name: 'Garmin FIT',
                  badge: 'FIT v2',
                  status: garminStatus,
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
                            : "Today's open run".tr(context),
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
                            ? '${UnitPreferencesService.instance.formatDistance(workout.plannedDistance ?? 5.0, decimals: 1)} • ${workout.targetPaceSeconds != null ? UnitPreferencesService.instance.formatPaceSecondsPerKm(workout.targetPaceSeconds!.toDouble()) : "pacing"}'
                            : 'Export pace and zones to watch'.tr(context),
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
                  ).withDualContrastFocus(),
                  onPressed: () {
                    HapticService.selection();
                    final wearable = _buildWearableWorkout(workout);
                    SendWorkoutToWatchSheet.show(
                      context: context,
                      workout: wearable,
                    );
                  },
                  icon: const Icon(Icons.arrow_upward_rounded, size: 14),
                  label: Text(
                    'Send'.tr(context),
                    style: const TextStyle(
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
            name: 'Warm-up'.tr(),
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
            name: 'Cool-down'.tr(),
            distanceMeters: 1000.0,
            targetType: TargetType.open,
          ),
        ],
      );
    }

    return WearableStructuredWorkout(
      id: 'open_run_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Daily Z2 endurance run'.tr(),
      description: 'Base aerobic development driven by morning HRV.'.tr(),
      sportType: TrainingType.easyRun,
      scheduledDate: DateTime.now(),
      steps: [
        StructuredWorkoutStep(
          id: 'step_open',
          stepType: WorkoutStepType.interval,
          name: 'Zone 2 run (Aerobic base)'.tr(),
          distanceMeters: 8000.0,
          targetType: TargetType.heartRateZone,
          targetLow: 130.0,
          targetHigh: 150.0,
        ),
      ],
    );
  }
}
