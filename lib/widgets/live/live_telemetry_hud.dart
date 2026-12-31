import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/live/live_runner_state.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_typography.dart';
import '../../utils/formatters.dart';
import 'live_cheer_bar.dart';

/// Floating minimalist Apple Fitness / Strava Pro telemetry HUD.
///
/// Sits at the bottom of the map, featuring:
/// 1. Structured training plan segment progress bar (`[ ✓ Rozklus ] [ ▶ 2. ÚSEK: zbývá 420m ] [ 3. ]`)
/// 2. Three prominent high-contrast tabular metrics (Pace, Heart Rate, Distance)
/// 3. Tactile quick cheer reaction bar
class LiveTelemetryHud extends StatelessWidget {
  final LiveRunnerState state;
  final ValueChanged<LiveCheerType>? onCheerSent;

  const LiveTelemetryHud({super.key, required this.state, this.onCheerSent});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Structured Workout Step Progress Bar
          if (state.planSteps.isNotEmpty) ...[
            _buildPlanStepsProgress(context),
            const SizedBox(height: 14),
          ],

          // 2. Three Prominent Metrics (Pace, Heart Rate, Distance)
          _buildMetricsRow(context),

          const SizedBox(height: 14),

          // 3. Quick Cheer Bar (👏 Tlesknout, 🔥 Plyn!, ⚡ Finišuj!)
          LiveCheerBar(
            runnerId: state.userId,
            runnerName: state.userName,
            onCheerSent: onCheerSent,
          ),

          const SizedBox(height: 8),

          // Secondary Telemetry Bar (Cadence, Battery, Speed)
          _buildSecondaryStatusBar(context),
        ],
      ),
    );
  }

  /// Horizontal scrolling progress strip representing workout segments
  Widget _buildPlanStepsProgress(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (var index = 0; index < state.planSteps.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              Builder(
                builder: (context) {
                  final step = state.planSteps[index];
                  final isCompleted = index < state.currentStepIndex;
                  final isCurrent = index == state.currentStepIndex;

                  if (isCurrent) {
                    // Active Step Highlight: [ ▶ 2. ÚSEK: zbývá 420m ]
                    final remainingText = state.formattedStepRemaining;
                    final fullLabel = remainingText.isNotEmpty
                        ? '${step.shortLabel}: $remainingText'
                        : step.name;

                    final stepTint = step.isWork
                        ? const Color(0xFFFF5A36)
                        : const Color(0xFF007AFF);
                    final stepFg = AppTheme.ensureContrastOnTint(
                      step.isWork
                          ? const Color(0xFFD9381E)
                          : const Color(0xFF0055B3),
                      stepTint,
                      Colors.white,
                      alpha: 0.12,
                      minRatio: 4.5,
                    );
                    final stepBorder = AppTheme.ensureContrast(
                      stepTint,
                      Colors.white,
                      minRatio: 3.0,
                    );
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: stepTint.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: stepBorder, width: 1.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            size: 14,
                            color: stepFg,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            fullLabel,
                            style: TextStyle(
                              color: stepFg,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  } else if (isCompleted) {
                    // Completed Step: [ ✓ Rozklus ]
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(
                            0xFF34C759,
                          ).withValues(alpha: 0.40),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Color(0xFF248A3D),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            step.shortLabel,
                            style: const TextStyle(
                              color: Color(0xFF3C3C43),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    // Future Queued Step: [ 3. ]
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFE5E5EA),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        step.shortLabel,
                        style: const TextStyle(
                          color: Color(0xFF6E6E73),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Three dominant tabular metric numbers (Pace, Heart Rate, Distance)
  Widget _buildMetricsRow(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: UnitPreferencesService.instance.isImperialNotifier,
      builder: (context, isImperial, _) {
        final units = UnitPreferencesService.instance;
        final paceText = RunCyraFormatters.formatPaceSeconds(
          state.paceSecondsPerKm > 0 ? state.paceSecondsPerKm : null,
        );
        final distanceKm = state.totalDistanceMeters / 1000.0;
        final distanceText = units
            .distanceInPreferredUnit(distanceKm)
            .toStringAsFixed(2);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // 1. Current Pace
            Expanded(
              child: _MetricColumn(
                label: state.isFastInterval
                    ? 'PACE • SPLIT'.tr(context)
                    : 'PACE'.tr(context),
                value: paceText,
                unit: isImperial ? '/mi' : '/km',
                icon: state.isFastInterval
                    ? const Icon(
                        Icons.bolt_rounded,
                        size: 13,
                        color: Color(0xFFD9381E),
                      )
                    : null,
                valueColor: state.isFastInterval
                    ? const Color(0xFFD9381E)
                    : const Color(0xFF1C1C1E),
              ),
            ),

            // Divider
            Container(width: 1, height: 38, color: const Color(0xFFE5E5EA)),

            // 2. Heart Rate
            Expanded(
              child: _MetricColumn(
                label: 'HR'.tr(context),
                value: state.heartRate != null ? '${state.heartRate}' : '--',
                unit: 'bpm',
                subValue: _getHeartRateZoneLabel(state.heartRate),
                icon: const Icon(
                  Icons.favorite_rounded,
                  size: 13,
                  color: Color(0xFFFF3B30),
                ),
                valueColor: _getHeartRateColor(state.heartRate),
              ),
            ),

            // Divider
            Container(width: 1, height: 38, color: const Color(0xFFE5E5EA)),

            // 3. Distance / Time
            Expanded(
              child: _MetricColumn(
                label: 'DISTANCE'.tr(context),
                value: distanceText,
                unit: units.distanceUnit,
                subValue: state.formattedElapsed,
                valueColor: const Color(0xFF1C1C1E),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSecondaryStatusBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Cadence
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.directions_run_rounded,
              size: 12,
              color: Color(0xFF6E6E73),
            ),
            const SizedBox(width: 4),
            Text(
              state.cadence != null ? '${state.cadence} spm' : '-- spm',
              style: const TextStyle(
                color: Color(0xFF6E6E73),
                fontSize: 11,
                fontWeight: FontWeight.w500,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),

        // Plan / Interval status
        Flexible(
          child: Text(
            state.currentStepName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: state.isFastInterval
                  ? const Color(0xFFD9381E)
                  : const Color(0xFF6E6E73),
              fontSize: 11,
              fontWeight: state.isFastInterval
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ),

        // Battery level
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              state.batteryLevel > 20
                  ? Icons.battery_charging_full_rounded
                  : Icons.battery_alert_rounded,
              size: 12,
              color: state.batteryLevel > 20
                  ? const Color(0xFF248A3D)
                  : const Color(0xFFD70015),
            ),
            const SizedBox(width: 3),
            Text(
              '${state.batteryLevel}%',
              style: const TextStyle(
                color: Color(0xFF6E6E73),
                fontSize: 11,
                fontWeight: FontWeight.w500,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Color _getHeartRateColor(int? hr) {
    if (hr == null) return const Color(0xFF1C1C1E);
    if (hr >= 170) return const Color(0xFFD70015); // Red / Max effort
    if (hr >= 155) return const Color(0xFFD97706); // Orange / Threshold
    if (hr >= 140) return const Color(0xFF248A3D); // Green / Aerobic
    return const Color(0xFF1C1C1E);
  }

  String? _getHeartRateZoneLabel(int? hr) {
    if (hr == null) return null;
    if (hr >= 170) return 'Z5 MAX';
    if (hr >= 155) return 'Z4 THRESHOLD'.tr();
    if (hr >= 140) return 'Z3 AERO';
    return 'Z1–Z2';
  }
}

class _MetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final String? subValue;
  final Widget? icon;
  final Color valueColor;

  const _MetricColumn({
    required this.label,
    required this.value,
    required this.unit,
    this.subValue,
    this.icon,
    this.valueColor = const Color(0xFF1C1C1E),
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Eyebrow label
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 3)],
            Text(label, style: AppType.eyebrow(color: const Color(0xFF6E6E73))),
          ],
        ),
        const SizedBox(height: 2),

        // Value + Unit with tabular figures
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: valueColor,
                letterSpacing: -0.5,
                height: 1.05,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 3),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF6E6E73),
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),

        if (subValue != null) ...[
          const SizedBox(height: 1),
          Text(
            subValue!,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF6E6E73),
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}
