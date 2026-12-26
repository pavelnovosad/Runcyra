import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/gene_locus.dart';

/// Animated vector crest for one gene locus.
///
/// Same reasoning as the talent constellation's glyphs: painted emblems respect
/// the palette, scale cleanly and can breathe, which emoji and static icons
/// cannot.
class GeneGlyph extends StatelessWidget {
  const GeneGlyph({
    super.key,
    required this.locus,
    required this.level,
    required this.ambient,
    required this.size,
  });

  final GeneLocus locus;
  final int level;
  final Animation<double> ambient;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: ambient,
            builder: (BuildContext context, Widget? child) => CustomPaint(
              painter: GeneGlyphPainter(
                locus: locus,
                level: level,
                t: ambient.value,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GeneGlyphPainter extends CustomPainter {
  GeneGlyphPainter({required this.locus, required this.level, required this.t});

  final GeneLocus locus;
  final int level;
  final double t;

  /// Expression drives how alive the crest looks: a level-1 locus is dormant,
  /// a maxed one is fully lit.
  double get _expression => locus.completion(level);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2;
    final double pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    _paintCapsule(canvas, c, r * 0.80, pulse);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    _paintEmblem(canvas, r * 0.44, pulse);
    canvas.restore();
    _paintLevelRing(canvas, c, r * 0.93);
  }

  void _paintCapsule(Canvas canvas, Offset c, double r, double pulse) {
    final Rect box = Rect.fromCircle(center: c, radius: r);
    final RRect capsule = RRect.fromRectAndRadius(
      box,
      Radius.circular(r * 0.36),
    );

    final RRect glowCapsule = RRect.fromRectAndRadius(
      box.inflate(2.0 + 2.0 * _expression),
      Radius.circular(r * 0.42),
    );
    canvas.drawRRect(
      glowCapsule,
      Paint()
        ..color = locus.color.withValues(
          alpha: 0.08 + 0.14 * _expression * pulse,
        ),
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color.lerp(
              const Color(0xFF0B1220),
              locus.color,
              0.18 + 0.30 * _expression,
            )!,
            const Color(0xFF04070E),
          ],
        ).createShader(box),
    );
    canvas.drawRRect(
      capsule,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = locus.color.withValues(alpha: 0.35 + 0.5 * _expression),
    );
  }

  void _paintEmblem(Canvas canvas, double s, double pulse) {
    final Color ink = Color.lerp(
      Colors.white.withValues(alpha: 0.45),
      Colors.white,
      _expression,
    )!;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, s * 0.15)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    final Paint accent = Paint()..color = locus.color;

    switch (locus.emblem) {
      case GeneEmblem.fastTwitch:
        // Two muscle fibres firing out of phase.
        for (final double side in <double>[-1, 1]) {
          final double phase = side > 0 ? pulse : 1 - pulse;
          final Path fibre = Path()..moveTo(side * s * 0.55, -s);
          for (int i = 0; i <= 8; i++) {
            final double y = -s + 2 * s * i / 8;
            final double wobble =
                math.sin(i / 8 * math.pi * 2 + phase * math.pi * 2) * s * 0.16;
            fibre.lineTo(side * s * 0.55 + wobble, y);
          }
          canvas.drawPath(fibre, stroke);
        }
        canvas.drawCircle(Offset(0, -s + 2 * s * pulse), s * 0.20, accent);
        break;

      case GeneEmblem.mitochondrion:
        final Rect body = Rect.fromCenter(
          center: Offset.zero,
          width: s * 2,
          height: s * 1.25,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(body, Radius.circular(s * 0.62)),
          stroke,
        );
        // Cristae folding inward, drifting with the ambient loop.
        for (int i = 0; i < 4; i++) {
          final double x = -s * 0.62 + i * s * 0.42;
          final double dir = i.isEven ? 1 : -1;
          canvas.drawPath(
            Path()
              ..moveTo(x, dir * s * 0.60)
              ..quadraticBezierTo(
                x + s * 0.22,
                dir * s * 0.10 * (0.6 + pulse),
                x,
                -dir * s * 0.35,
              ),
            stroke..color = ink.withValues(alpha: 0.8),
          );
        }
        break;

      case GeneEmblem.lactatePump:
        // Membrane with a pump moving a molecule across it.
        canvas.drawLine(Offset(-s, -s * 0.15), Offset(s, -s * 0.15), stroke);
        canvas.drawLine(Offset(-s, s * 0.35), Offset(s, s * 0.35), stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(0, s * 0.10),
              width: s * 0.72,
              height: s * 1.0,
            ),
            Radius.circular(s * 0.18),
          ),
          stroke,
        );
        canvas.drawCircle(
          Offset(0, s * 0.55 - s * 1.35 * pulse),
          s * 0.20,
          accent,
        );
        break;

      case GeneEmblem.heart:
        final double beat = 1 + 0.12 * math.sin(t * 4 * math.pi);
        canvas.save();
        canvas.scale(beat, beat);
        canvas.drawPath(
          Path()
            ..moveTo(0, s * 0.85)
            ..cubicTo(-s * 1.3, -s * 0.1, -s * 0.5, -s, 0, -s * 0.32)
            ..cubicTo(s * 0.5, -s, s * 1.3, -s * 0.1, 0, s * 0.85)
            ..close(),
          Paint()..color = ink,
        );
        canvas.restore();
        // ECG trace running across the chamber.
        final Path ecg = Path()..moveTo(-s, 0);
        ecg.lineTo(-s * 0.35, 0);
        ecg.lineTo(-s * 0.18, -s * 0.42);
        ecg.lineTo(0, s * 0.34);
        ecg.lineTo(s * 0.2, 0);
        ecg.lineTo(s, 0);
        canvas.drawPath(
          ecg,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, s * 0.12)
            ..color = locus.color,
        );
        break;

      case GeneEmblem.myofibril:
        // Sarcomere contracting between two Z-discs.
        final double contract = 0.82 + 0.18 * pulse;
        canvas.drawLine(
          Offset(-s * contract, -s * 0.8),
          Offset(-s * contract, s * 0.8),
          stroke,
        );
        canvas.drawLine(
          Offset(s * contract, -s * 0.8),
          Offset(s * contract, s * 0.8),
          stroke,
        );
        for (int i = 0; i < 3; i++) {
          final double y = -s * 0.45 + i * s * 0.45;
          canvas.drawLine(
            Offset(-s * contract, y),
            Offset(s * contract, y),
            stroke,
          );
        }
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: s * 0.7 * contract,
            height: s * 1.5,
          ),
          accent..color = locus.color.withValues(alpha: 0.65),
        );
        break;
    }
  }

  /// Expression level as a segmented ring — one segment per possible level.
  void _paintLevelRing(Canvas canvas, Offset c, double r) {
    const double gap = 0.16;
    final double arc = (2 * math.pi - gap * locus.maxLevel) / locus.maxLevel;
    for (int i = 0; i < locus.maxLevel; i++) {
      final bool filled = i < level;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2 + i * (arc + gap),
        arc,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = filled ? 2.6 : 1.5
          ..strokeCap = StrokeCap.round
          ..color = filled
              ? locus.color.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: 0.12),
      );
    }
  }

  @override
  bool shouldRepaint(covariant GeneGlyphPainter old) =>
      old.t != t || old.level != level || old.locus.id != locus.id;
}
