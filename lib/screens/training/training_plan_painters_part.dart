// ignore_for_file: unused_element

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
    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    for (final point in <Offset>[
      Offset(size.width * 0.16, size.height * 0.22),
      Offset(size.width * 0.48, size.height * 0.14),
      Offset(size.width * 0.88, size.height * 0.46),
    ]) {
      canvas.drawCircle(point, 14, glowPaint);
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

class _CoachStageBackdrop extends StatelessWidget {
  const _CoachStageBackdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF040713),
            Color(0xFF07172B),
            Color(0xFF10203A),
            Color(0xFF2A123B),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(painter: _CoachStagePainter()),
    );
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

class _CoachCommandStripPainter extends CustomPainter {
  const _CoachCommandStripPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final scanPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0x00FFFFFF),
          accent.withValues(alpha: 0.22),
          const Color(0x00FFFFFF),
        ],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(rect)
      ..strokeWidth = 2;

    canvas.drawLine(
      Offset(size.width * 0.03, size.height * 0.20),
      Offset(size.width * 0.96, size.height * 0.05),
      scanPaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.05, size.height * 0.86),
      Offset(size.width * 0.98, size.height * 0.72),
      scanPaint,
    );

    final nodePaint = Paint()..color = accent.withValues(alpha: 0.18);
    final glowPaint = Paint()
      ..color = accent.withValues(alpha: 0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    for (final offset in <Offset>[
      Offset(size.width * 0.10, size.height * 0.18),
      Offset(size.width * 0.42, size.height * 0.08),
      Offset(size.width * 0.72, size.height * 0.88),
      Offset(size.width * 0.92, size.height * 0.26),
    ]) {
      canvas.drawCircle(offset, 12, glowPaint);
      canvas.drawCircle(offset, 3.5, nodePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CoachCommandStripPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class _CoachStagePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final horizon = size.height * 0.24;
    final floorTop = horizon + 38;
    final floorPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x2238BDF8), Color(0x1134D399), Color(0x22FB7185)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, floorTop, size.width, size.height));
    final floor = Path()
      ..moveTo(0, floorTop)
      ..lineTo(size.width, horizon)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(floor, floorPaint);

    final gridPaint = Paint()
      ..color = const Color(0xFF67E8F9).withValues(alpha: 0.13)
      ..strokeWidth = 1;
    for (var i = 0; i < 15; i++) {
      final t = i / 14;
      final y = floorTop + (t * t) * (size.height - floorTop);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (var i = -8; i <= 8; i++) {
      final startX = size.width * 0.5 + (i * 22);
      final endX = size.width * 0.5 + (i * size.width * 0.12);
      canvas.drawLine(
        Offset(startX, floorTop),
        Offset(endX, size.height),
        gridPaint,
      );
    }

    final beamPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x004ADE80), Color(0x3338BDF8), Color(0x00FB7185)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    final beam = Path()
      ..moveTo(size.width * 0.10, 0)
      ..lineTo(size.width * 0.22, 0)
      ..lineTo(size.width * 0.72, size.height)
      ..lineTo(size.width * 0.54, size.height)
      ..close();
    canvas.drawPath(beam, beamPaint);

    final panelPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x18FBBF24), Color(0x0038BDF8)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    final panel = Path()
      ..moveTo(size.width * 0.70, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.46)
      ..lineTo(size.width * 0.82, size.height * 0.38)
      ..close();
    canvas.drawPath(panel, panelPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
