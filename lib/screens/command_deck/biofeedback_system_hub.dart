import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../models/command_deck_models.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';

/// Professional Minimalist Telemetry Signals Hub.
/// Apple Health / Oura Ring style high-precision biometric signals grid.
class BiofeedbackSystemHub extends StatelessWidget {
  final CommandDeckSnapshot snapshot;

  const BiofeedbackSystemHub({super.key, required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final metrics = snapshot.metrics.isNotEmpty
        ? snapshot.metrics
        : CommandDeckSnapshot.fallback().metrics;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Biometric telemetry & signals'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF1C1C1E),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Sensor data, heart rate variability, and metabolic balance'.tr(
                  context,
                ),
                style: const TextStyle(
                  color: Color(0xFF6E6E73),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760
                ? 3
                : constraints.maxWidth >= 460
                ? 2
                : 1;
            final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: metrics
                  .map((metric) {
                    return SizedBox(
                      width: width,
                      child: _BiofeedbackMetricCard(metric: metric),
                    );
                  })
                  .toList(growable: false),
            );
          },
        ),
      ],
    );
  }
}

/// Tactile High-Precision Biometric Signal Card
class _BiofeedbackMetricCard extends StatefulWidget {
  final CommandDeckMetric metric;

  const _BiofeedbackMetricCard({required this.metric});

  @override
  State<_BiofeedbackMetricCard> createState() => _BiofeedbackMetricCardState();
}

class _BiofeedbackMetricCardState extends State<_BiofeedbackMetricCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final progress = metric.progress.clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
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
                      color: metric.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.auto_graph_rounded,
                      color: AppTheme.resolveLightForeground(
                        metric.accent,
                        AppTheme.shellSurface,
                        tintAlpha: 0.12,
                        minRatio: 3.0,
                      ),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      metric.label.tr(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: metric.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: metric.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4.5),
                        Text(
                          metric.status.tr(context),
                          style: TextStyle(
                            color: AppTheme.resolveLightForeground(
                              metric.accent,
                              AppTheme.shellSurface,
                              tintAlpha: 0.12,
                              minRatio: 4.5,
                            ),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 5,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      metric.value,
                      style: const TextStyle(
                        color: Color(0xFF1C1C1E),
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                        letterSpacing: -0.6,
                      ),
                    ),
                    if (metric.unit.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          metric.unit,
                          style: const TextStyle(
                            color: Color(0xFF6E6E73),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // High-precision Progress Track
              Semantics(
                label: metric.label.tr(context),
                value: '${(progress.clamp(0.0, 1.0) * 100).round()}%',
                child: Stack(
                  children: [
                    Container(
                      height: 4,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppTheme.progressTrackColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.resolveLightForeground(
                            metric.accent,
                            AppTheme.shellSurface,
                            minRatio: 3.0,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
