import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class CommandCoreGlyph extends StatelessWidget {
  const CommandCoreGlyph({super.key, required this.accent, required this.size});

  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: CommandCorePainter(accent: accent)),
    );
  }
}

class CommandDeckBackplatePainter extends CustomPainter {
  const CommandDeckBackplatePainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.82, size.height * 0.06),
        size.shortestSide * 0.48,
        <Color>[accent.withValues(alpha: 0.20), accent.withValues(alpha: 0.00)],
      );
    canvas.drawRect(Offset.zero & size, glowPaint);

    final deepGlowPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.16, size.height * 0.90),
        size.shortestSide * 0.56,
        <Color>[
          const Color(0xFF1D4ED8).withValues(alpha: 0.18),
          Colors.transparent,
        ],
      );
    canvas.drawRect(Offset.zero & size, deepGlowPaint);

    final horizonPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = accent.withValues(alpha: 0.14);
    for (var i = 0; i < 5; i++) {
      final rect = Rect.fromCenter(
        center: Offset(size.width * 0.50, size.height * (0.22 + i * 0.11)),
        width: size.width * (0.90 - i * 0.07),
        height: size.height * (0.18 + i * 0.015),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(48)),
        horizonPaint..color = accent.withValues(alpha: 0.14 - i * 0.018),
      );
    }

    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.45);
    final stars = <Offset>[
      Offset(size.width * 0.08, size.height * 0.10),
      Offset(size.width * 0.18, size.height * 0.16),
      Offset(size.width * 0.32, size.height * 0.08),
      Offset(size.width * 0.56, size.height * 0.12),
      Offset(size.width * 0.74, size.height * 0.18),
      Offset(size.width * 0.90, size.height * 0.12),
      Offset(size.width * 0.84, size.height * 0.42),
      Offset(size.width * 0.12, size.height * 0.68),
    ];
    for (final star in stars) {
      canvas.drawCircle(star, 1.2, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CommandDeckBackplatePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class DeckSurfacePainter extends CustomPainter {
  const DeckSurfacePainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final topGlowPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height * 0.44),
        <Color>[
          Colors.white.withValues(alpha: 0.16),
          Colors.white.withValues(alpha: 0.03),
          Colors.transparent,
        ],
        <double>[0.0, 0.5, 1.0],
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.30),
        const Radius.circular(34),
      ),
      topGlowPaint,
    );

    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 3; i++) {
      orbitPaint.color = accent.withValues(alpha: 0.12 - i * 0.02);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.54, size.height * 0.76),
          width: size.width * (0.74 - i * 0.12),
          height: size.height * (0.18 + i * 0.05),
        ),
        orbitPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DeckSurfacePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class CommandCorePainter extends CustomPainter {
  const CommandCorePainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.shortestSide * 0.40;
    final shellPaint = Paint()
      ..shader = ui.Gradient.radial(center, outerRadius, <Color>[
        Colors.white.withValues(alpha: 0.16),
        accent.withValues(alpha: 0.22),
        const Color(0xFF071018).withValues(alpha: 0.10),
      ]);
    canvas.drawCircle(center, outerRadius, shellPaint);

    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, outerRadius, stroke);

    final orbitPaint = Paint()
      ..color = accent.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.56,
        height: size.height * 0.26,
      ),
      orbitPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.26,
        height: size.height * 0.56,
      ),
      orbitPaint..color = Colors.white.withValues(alpha: 0.12),
    );

    final corePaint = Paint()
      ..shader = ui.Gradient.radial(center, size.width * 0.18, <Color>[
        Colors.white.withValues(alpha: 0.76),
        accent.withValues(alpha: 0.62),
        Colors.transparent,
      ]);
    canvas.drawCircle(center, size.width * 0.14, corePaint);
  }

  @override
  bool shouldRepaint(covariant CommandCorePainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

class MetricGridPainter extends CustomPainter {
  const MetricGridPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    for (var y = 28.0; y < size.height; y += 28) {
      canvas.drawLine(Offset(12, y), Offset(size.width - 12, y), linePaint);
    }
    final orbitPaint = Paint()
      ..color = accent.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.82, size.height * 0.20),
        width: size.width * 0.34,
        height: size.height * 0.18,
      ),
      orbitPaint,
    );
  }

  @override
  bool shouldRepaint(covariant MetricGridPainter oldDelegate) {
    return oldDelegate.accent != accent;
  }
}

BoxDecoration deckPanelDecoration(Color accent, {double radius = 28}) {
  return BoxDecoration(
    gradient: LinearGradient(
      colors: <Color>[
        Colors.white.withValues(alpha: 0.10),
        Color.lerp(const Color(0xFF161618), accent, 0.08)!,
        const Color(0xFF071018),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: accent.withValues(alpha: 0.24)),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: accent.withValues(alpha: 0.14),
        blurRadius: 30,
        offset: const Offset(0, 18),
      ),
      const BoxShadow(
        color: Color(0x66000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );
}

BoxDecoration deckChipDecoration(Color accent, {double radius = 999}) {
  return BoxDecoration(
    gradient: LinearGradient(
      colors: <Color>[
        Colors.white.withValues(alpha: 0.12),
        accent.withValues(alpha: 0.08),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
  );
}
