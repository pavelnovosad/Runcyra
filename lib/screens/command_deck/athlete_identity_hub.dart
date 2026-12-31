import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../models/command_deck_models.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';

/// Professional Minimalist Athletic Telemetry Cockpit for Command Deck.
/// Apple Watch Activity & Whoop 4.0 grade high-precision biometric dashboard.
class AthleteIdentityHub extends StatelessWidget {
  final CommandDeckSnapshot snapshot;
  final Color accent;

  const AthleteIdentityHub({
    super.key,
    required this.snapshot,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final score = snapshot.deckScore.clamp(0, 100);
    final metrics = snapshot.metrics.isNotEmpty
        ? snapshot.metrics.take(4).toList(growable: false)
        : CommandDeckSnapshot.fallback().metrics;

    final Color scoreColor = score >= 80
        ? const Color(0xFF30D158) // Apple Emerald
        : (score >= 60
              ? const Color(0xFFFF9F0A) // Apple Amber
              : const Color(0xFFFF453A)); // Apple Red

    final String statusLabel = score >= 80
        ? 'Optimální adaptace • Připraven na plnou zátěž'
        : (score >= 60
              ? 'Stabilní kondice • Udržuj standardní tempo'
              : 'Aktivní regenerace • Doporučen odpočinek');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: scoreColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'TELEMETRIE PŘIPRAVENOSTI',
                    style: TextStyle(
                      color: Color(0xFF6E6E73),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF30D158).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sensors_rounded,
                      color: AppTheme.resolveLightStatusTone(
                        const Color(0xFF30D158),
                        surface: AppTheme.shellSurface,
                        tintAlpha: 0.12,
                        isNonText: true,
                      ),
                      size: 11,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Senzory aktivní',
                      style: TextStyle(
                        color: AppTheme.resolveLightStatusTone(
                          const Color(0xFF30D158),
                          surface: AppTheme.shellSurface,
                          tintAlpha: 0.12,
                        ),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Hero Score Row
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
            ),
            child: Row(
              children: [
                // Custom Apple Watch Style Arc Dial
                SizedBox(
                  width: 70,
                  height: 70,
                  child: Semantics(
                    excludeSemantics: true,
                    label: 'Readiness score $score out of 100',
                    child: CustomPaint(
                      painter: _ReadinessArcPainter(
                        progress: score / 100.0,
                        color: scoreColor,
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$score',
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                                letterSpacing: -0.6,
                                height: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'INDEX',
                              style: TextStyle(
                                color: Color(0xFF6E6E73),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Index připravenosti',
                            style: TextStyle(
                              color: Color(0xFF1C1C1E),
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7.5,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scoreColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: scoreColor.withValues(alpha: 0.28),
                                width: 0.5,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: scoreColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '$score %',
                                  style: TextStyle(
                                    color: AppTheme.resolveLightForeground(
                                      scoreColor,
                                      AppTheme.shellBackground,
                                      tintAlpha: 0.14,
                                      minRatio: 4.5,
                                    ),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        statusLabel,
                        style: const TextStyle(
                          color: Color(0xFF6E6E73),
                          fontSize: 12,
                          height: 1.35,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2x2 Biometric Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final isTwoColumn = constraints.maxWidth >= 360;
              final itemWidth = isTwoColumn
                  ? (constraints.maxWidth - 8) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: metrics.map((m) {
                  return SizedBox(
                    width: itemWidth,
                    child: _MinimalMetricTile(metric: m),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Custom Precision Arc Dial Painter with Head Dot
class _ReadinessArcPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _ReadinessArcPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 9) / 2;
    const strokeWidth = 5.5;

    // Background track
    final trackPaint = Paint()
      ..color = AppTheme.progressTrackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    // Active progress arc
    if (progress > 0) {
      final sweepAngle = 2 * math.pi * progress.clamp(0.01, 1.0);
      final activePaint = Paint()
        ..color = AppTheme.resolveLightForeground(
          color,
          AppTheme.shellBackground,
          minRatio: 3.0,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        activePaint,
      );

      // Glowing indicator pip at the leading tip of the arc
      final endAngle = -math.pi / 2 + sweepAngle;
      final tipX = center.dx + radius * math.cos(endAngle);
      final tipY = center.dy + radius * math.sin(endAngle);
      final tipCenter = Offset(tipX, tipY);

      final pipGlowPaint = Paint()
        ..color = color.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(tipCenter, 4.5, pipGlowPaint);

      final pipPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(tipCenter, 2.0, pipPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ReadinessArcPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Tactile Biometric Telemetry Tile with Micro-physics & Precision Track
class _MinimalMetricTile extends StatefulWidget {
  final CommandDeckMetric metric;

  const _MinimalMetricTile({required this.metric});

  @override
  State<_MinimalMetricTile> createState() => _MinimalMetricTileState();
}

class _MinimalMetricTileState extends State<_MinimalMetricTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final numericValue =
        double.tryParse(metric.value.replaceAll(RegExp(r'[^0-9.]'), '')) ??
        (metric.progress * 100);
    final pct = (numericValue / 100.0).clamp(0.04, 1.0);

    final lowerLabel = metric.label.toLowerCase();
    final IconData icon;
    final Color barColor;

    if (lowerLabel.contains('recovery') || lowerLabel.contains('regenerace')) {
      icon = Icons.battery_charging_full_rounded;
      barColor = numericValue >= 75
          ? const Color(0xFF30D158)
          : (numericValue >= 45
                ? const Color(0xFFFF9F0A)
                : const Color(0xFFFF453A));
    } else if (lowerLabel.contains('fuel') ||
        lowerLabel.contains('palivo') ||
        lowerLabel.contains('glykogen')) {
      icon = Icons.bolt_rounded;
      barColor = const Color(0xFFFF9F0A);
    } else if (lowerLabel.contains('cns') || lowerLabel.contains('nerv')) {
      icon = Icons.psychology_rounded;
      barColor = const Color(0xFF0A84FF);
    } else {
      icon = Icons.favorite_rounded;
      barColor = const Color(0xFFBF5AF2);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.selection();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: barColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Center(
                      child: Icon(
                        icon,
                        color: AppTheme.resolveLightForeground(
                          barColor,
                          AppTheme.shellBackground,
                          tintAlpha: 0.12,
                          minRatio: 3.0,
                        ),
                        size: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      metric.label.tr().toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF6E6E73),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Text(
                    '${numericValue.toInt()}%',
                    style: const TextStyle(
                      color: Color(0xFF1C1C1E),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // High-precision progress track
              Semantics(
                label: metric.label.tr(),
                value: '${(pct.clamp(0.0, 1.0) * 100).round()}%',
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
                      widthFactor: pct,
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.resolveLightForeground(
                            barColor,
                            AppTheme.shellBackground,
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
