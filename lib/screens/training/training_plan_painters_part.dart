part of 'training_plan_screen.dart';

enum _CoachDeckBucketType { easier, balanced, challenge, variety }

class _CoachDeckBucket {
  final _CoachDeckBucketType type;
  final String label;
  final String subtitle;
  final String message;
  final IconData icon;
  final Color accent;

  const _CoachDeckBucket({
    required this.type,
    required this.label,
    required this.subtitle,
    required this.message,
    required this.icon,
    required this.accent,
  });
}

class _CoachWorkoutDeckItem {
  final CoachDayPlan day;
  final CoachWorkoutSlot slot;
  final int dayIndex;
  final bool isFocusDay;

  const _CoachWorkoutDeckItem({
    required this.day,
    required this.slot,
    required this.dayIndex,
    required this.isFocusDay,
  });
}

class _CoachDeckStagePainter extends CustomPainter {
  const _CoachDeckStagePainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final wash = Paint()
      ..shader =
          RadialGradient(
            colors: [accent.withValues(alpha: 0.26), Colors.transparent],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.82, size.height * 0.10),
              radius: size.shortestSide * 0.72,
            ),
          );
    canvas.drawRect(rect, wash);

    final beamPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.00),
          Colors.white.withValues(alpha: 0.08),
          accent.withValues(alpha: 0.11),
          Colors.white.withValues(alpha: 0.00),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    final beam = Path()
      ..moveTo(size.width * 0.04, 0)
      ..lineTo(size.width * 0.26, 0)
      ..lineTo(size.width * 0.92, size.height)
      ..lineTo(size.width * 0.62, size.height)
      ..close();
    canvas.drawPath(beam, beamPaint);

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 0; i < 8; i++) {
      final y = size.height * (0.28 + i * 0.09);
      canvas.drawLine(
        Offset(-20, y),
        Offset(size.width + 20, y - 42),
        gridPaint,
      );
    }
    for (var i = 0; i < 6; i++) {
      final x = size.width * (0.10 + i * 0.18);
      canvas.drawLine(
        Offset(x, size.height * 0.24),
        Offset(x + size.width * 0.18, size.height),
        gridPaint,
      );
    }

    final sparklePaint = Paint()..color = accent.withValues(alpha: 0.22);
    // Layered radial glow replaces GPU MaskFilter.blur pass.
    for (final point in <Offset>[
      Offset(size.width * 0.16, size.height * 0.22),
      Offset(size.width * 0.48, size.height * 0.14),
      Offset(size.width * 0.88, size.height * 0.46),
    ]) {
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.12),
            accent.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: point, radius: 28));
      canvas.drawCircle(point, 28, glowPaint);
      canvas.drawCircle(point, 3.5, sparklePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CoachDeckStagePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _CoachDeckCardPainter extends CustomPainter {
  const _CoachDeckCardPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.02),
          Colors.black.withValues(alpha: 0.18),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRect(rect, sheenPaint);

    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.fill;
    final arcOne = Path()
      ..moveTo(size.width * 0.48, -30)
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.34,
        size.width * -0.12,
        size.height * 0.66,
      )
      ..lineTo(size.width * 0.12, size.height + 40)
      ..quadraticBezierTo(
        size.width * 0.52,
        size.height * 0.60,
        size.width * 0.58,
        -30,
      )
      ..close();
    canvas.drawPath(arcOne, arcPaint);

    final arcTwoPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final arcTwo = Path()
      ..moveTo(size.width * 0.82, -20)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.50,
        size.width * 0.22,
        size.height + 30,
      )
      ..lineTo(size.width * 0.55, size.height + 30)
      ..quadraticBezierTo(
        size.width * 0.86,
        size.height * 0.42,
        size.width * 1.10,
        -20,
      )
      ..close();
    canvas.drawPath(arcTwo, arcTwoPaint);

    final edgeGlow = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0.00),
          Colors.white.withValues(alpha: 0.22),
          accent.withValues(alpha: 0.34),
          Colors.white.withValues(alpha: 0.00),
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(rect)
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(size.width * 0.10, size.height * 0.06),
      Offset(size.width * 0.94, size.height * 0.28),
      edgeGlow,
    );
    canvas.drawLine(
      Offset(size.width * -0.02, size.height * 0.88),
      Offset(size.width * 0.80, size.height * 0.58),
      edgeGlow,
    );

    final bottomShade = Paint()
      ..shader = LinearGradient(
        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.26)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(rect);
    canvas.drawRect(rect, bottomShade);
  }

  @override
  bool shouldRepaint(covariant _CoachDeckCardPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _CoachSurfacePainter extends CustomPainter {
  const _CoachSurfacePainter({required this.accent, required this.isDark});

  final Color accent;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sheen = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.06 : 0.45),
          accent.withValues(alpha: isDark ? 0.12 : 0.18),
          Colors.transparent,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRect(rect, sheen);

    final linePaint = Paint()
      ..color = accent.withValues(alpha: isDark ? 0.11 : 0.16)
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final t = i / 4;
      final y = size.height * (0.22 + t * 0.68);
      canvas.drawLine(
        Offset(size.width * -0.08, y),
        Offset(size.width * (0.72 + t * 0.22), y - size.height * 0.16),
        linePaint,
      );
    }

    final cornerGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              accent.withValues(alpha: isDark ? 0.20 : 0.22),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.12, size.height * 0.10),
              radius: size.shortestSide * 0.72,
            ),
          );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height * 0.10),
      size.shortestSide * 0.72,
      cornerGlow,
    );

    final depthPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          const Color(0xFFFF7A45).withValues(alpha: isDark ? 0.08 : 0.10),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(rect);
    canvas.drawRect(rect, depthPaint);
  }

  @override
  bool shouldRepaint(covariant _CoachSurfacePainter oldDelegate) {
    return oldDelegate.accent != accent || oldDelegate.isDark != isDark;
  }
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
