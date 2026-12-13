import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../effects/glassmorphic_container.dart';

class CircadianRhythmWidget extends StatelessWidget {
  final DateTime? testTime; // for testing custom hours

  const CircadianRhythmWidget({super.key, this.testTime});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = testTime ?? DateTime.now();
    final currentHourDecimal = now.hour + (now.minute / 60.0);

    String currentPhaseName;
    String currentPhaseAdvice;
    Color phaseColor;

    if (currentHourDecimal >= 23.0 || currentHourDecimal < 7.0) {
      currentPhaseName = 'Sleep & Recharging'.tr();
      currentPhaseAdvice = 'Optimal melatonin. Focus on rest.'.tr();
      phaseColor = const Color(0xFF3B82F6);
    } else if (currentHourDecimal >= 16.0 && currentHourDecimal < 19.0) {
      currentPhaseName = 'Peak Performance Window'.tr();
      currentPhaseAdvice = 'High core temperature. Ideal for intensity.'.tr();
      phaseColor = const Color(0xFFFBBF24);
    } else if (currentHourDecimal >= 8.0 && currentHourDecimal < 11.0) {
      currentPhaseName = 'Aerobic / Base Window'.tr();
      currentPhaseAdvice = 'Optimal focus and fat adaptation.'.tr();
      phaseColor = const Color(0xFF10B981);
    } else {
      currentPhaseName = 'Active / Recovery Window'.tr();
      currentPhaseAdvice = 'Maintain rhythm. Light mobility.'.tr();
      phaseColor = const Color(0xFFA855F7);
    }

    return GlassmorphicContainer(
      glowColor: phaseColor,
      showGlow: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.access_time_filled_rounded,
                    color: phaseColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Circadian Optimizer'.tr(),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: phaseColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: phaseColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: phaseColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: CustomPaint(
                  painter: _CircadianClockPainter(
                    currentHour: currentHourDecimal,
                    phaseColor: phaseColor,
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentPhaseName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      currentPhaseAdvice,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white70,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildLegendItem(
                      context,
                      'Sleep Window (23-07)'.tr(),
                      const Color(0xFF3B82F6),
                    ),
                    const SizedBox(height: 4),
                    _buildLegendItem(
                      context,
                      'Peak Performance (16-19)'.tr(),
                      const Color(0xFFFBBF24),
                    ),
                    const SizedBox(height: 4),
                    _buildLegendItem(
                      context,
                      'Aerobic / Base (08-11)'.tr(),
                      const Color(0xFF10B981),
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

  Widget _buildLegendItem(BuildContext context, String label, Color color) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.4),
                blurRadius: 4,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white60,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}

class _CircadianClockPainter extends CustomPainter {
  final double currentHour;
  final Color phaseColor;

  _CircadianClockPainter({required this.currentHour, required this.phaseColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width / 2, size.height / 2) - 8;

    // Draw background clock dial
    final bgPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;
    canvas.drawCircle(center, radius, bgPaint);

    // Helper to draw arc from hour to hour
    void drawWindowArc(
      double startHour,
      double endHour,
      Color color,
      double width,
    ) {
      final double startAngle = (startHour * 15.0 - 90.0) * math.pi / 180.0;
      double sweepHour = endHour - startHour;
      if (sweepHour < 0) sweepHour += 24.0;
      final double sweepAngle = (sweepHour * 15.0) * math.pi / 180.0;

      final arcPaint = Paint()
        ..color = color.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        arcPaint,
      );

      // Add a slight glowing border
      final glowPaint = Paint()
        ..color = color.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        glowPaint,
      );
    }

    // Draw Sleep Window (23:00 - 07:00)
    drawWindowArc(23.0, 7.0, const Color(0xFF3B82F6), 8.0);

    // Draw Aerobic Window (08:00 - 11:00)
    drawWindowArc(8.0, 11.0, const Color(0xFF10B981), 8.0);

    // Draw Peak Performance Window (16:00 - 19:00)
    drawWindowArc(16.0, 19.0, const Color(0xFFFBBF24), 8.0);

    // Draw ticks
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (int i = 0; i < 24; i += 2) {
      final double angle = (i * 15.0 - 90.0) * math.pi / 180.0;
      final innerRadius = radius - (i % 6 == 0 ? 8.0 : 4.0);
      final p1 = Offset(
        center.dx + innerRadius * math.cos(angle),
        center.dy + innerRadius * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + (radius - 2) * math.cos(angle),
        center.dy + (radius - 2) * math.sin(angle),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Draw current hour hand (pointer)
    final double pointerAngle = (currentHour * 15.0 - 90.0) * math.pi / 180.0;

    // Draw pointer shadow/glow
    final pointerGlow = Paint()
      ..color = phaseColor.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);

    final pointerTip = Offset(
      center.dx + (radius + 2) * math.cos(pointerAngle),
      center.dy + (radius + 2) * math.sin(pointerAngle),
    );
    canvas.drawCircle(pointerTip, 8.0, pointerGlow);

    final pointerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pointerTip, 4.5, pointerPaint);

    final pointerAccentPaint = Paint()
      ..color = phaseColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pointerTip, 2.5, pointerAccentPaint);
  }

  @override
  bool shouldRepaint(covariant _CircadianClockPainter oldDelegate) {
    return oldDelegate.currentHour != currentHour ||
        oldDelegate.phaseColor != phaseColor;
  }
}
