import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/talent_node.dart';
import 'talent_tree_theme.dart';

/// The emblem families a talent can wear.
///
/// Every talent gets a hand-drawn vector crest instead of an emoji: emoji look
/// different on every platform, do not respect the branch palette and cannot
/// animate. These are painted, themed and alive.
enum TalentEmblem {
  bolt,
  stride,
  spring,
  arc,
  synapse,
  lungs,
  heart,
  flame,
  shield,
  eye,
  wave,
  crystal,
  orbit,
  crown,
}

/// Maps a talent onto its emblem using the vocabulary already present in the
/// node ids, with the stat as a fallback so new talents still get a crest.
TalentEmblem emblemFor(TalentNode node) {
  final String id = node.id;
  bool has(String fragment) => id.contains(fragment);

  if (node.isActiveSkill) {
    if (has('adrenaline') || has('hyperdrive') || has('kinetic')) {
      return TalentEmblem.crown;
    }
    if (has('matrix') || has('oxygenation') || has('wind')) {
      return TalentEmblem.orbit;
    }
    return TalentEmblem.crystal;
  }
  if (has('block') || has('thrust') || has('release')) return TalentEmblem.bolt;
  if (has('freq') || has('cadence') || has('stridelen')) {
    return TalentEmblem.stride;
  }
  if (has('lift') || has('hipflex') || has('stiffness')) {
    return TalentEmblem.spring;
  }
  if (has('aerodynamic') || has('glide')) return TalentEmblem.arc;
  if (has('synapse') || has('myelin') || has('neuro') || has('reflex')) {
    return TalentEmblem.synapse;
  }
  if (has('oxygen') || has('vo2') || has('capillar') || has('lung')) {
    return TalentEmblem.lungs;
  }
  if (has('mitochondria') ||
      has('glycogen') ||
      has('gluco') ||
      has('lactate')) {
    return TalentEmblem.heart;
  }
  if (has('recovery') || has('resilience') || has('grit')) {
    return TalentEmblem.shield;
  }
  if (has('focus') || has('visual') || has('tactics') || has('telepathy')) {
    return TalentEmblem.eye;
  }
  if (has('flow') || has('zen') || has('composure')) return TalentEmblem.wave;
  if (has('pain') || has('willpower')) return TalentEmblem.flame;

  switch (node.statKey) {
    case 'speed':
      return TalentEmblem.stride;
    case 'power':
      return TalentEmblem.bolt;
    case 'technique':
      return TalentEmblem.arc;
    case 'endurance':
      return TalentEmblem.lungs;
    case 'reaction':
      return TalentEmblem.synapse;
    default:
      return TalentEmblem.wave;
  }
}

/// An animated crest for one talent: layered crystal plate, emblem and, for
/// ranked talents, an orbiting rank ring.
class TalentGlyph extends StatelessWidget {
  const TalentGlyph({
    super.key,
    required this.node,
    required this.palette,
    required this.ambient,
    required this.size,
    this.showRankRing = true,
  });

  final TalentNode node;
  final TalentPalette palette;
  final Animation<double> ambient;
  final double size;
  final bool showRankRing;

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
              painter: TalentGlyphPainter(
                emblem: emblemFor(node),
                palette: palette,
                t: ambient.value,
                rank: node.rank,
                maxRank: node.maxRank,
                ultimate: node.isActiveSkill,
                showRankRing: showRankRing,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints a talent crest into the given box.
///
/// Kept public so the detail panel can render an oversized hero version of the
/// exact same artwork the node card shows.
class TalentGlyphPainter extends CustomPainter {
  TalentGlyphPainter({
    required this.emblem,
    required this.palette,
    required this.t,
    required this.rank,
    required this.maxRank,
    required this.ultimate,
    this.showRankRing = true,
  });

  final TalentEmblem emblem;
  final TalentPalette palette;
  final double t;
  final int rank;
  final int maxRank;
  final bool ultimate;
  final bool showRankRing;

  bool get _lit => rank > 0;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2;
    final double pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

    _paintPlate(canvas, c, r * 0.78, pulse);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    _paintEmblem(canvas, r * 0.46, pulse);
    canvas.restore();
    if (showRankRing) _paintRankRing(canvas, c, r * 0.92);
  }

  // ── Crystal plate ────────────────────────────────────────────────────────
  void _paintPlate(Canvas canvas, Offset c, double r, double pulse) {
    final Path plate = Path();
    const int sides = 6;
    for (int i = 0; i < sides; i++) {
      final double a = i * 2 * math.pi / sides - math.pi / 2;
      final Offset p = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? plate.moveTo(p.dx, p.dy) : plate.lineTo(p.dx, p.dy);
    }
    plate.close();

    if (_lit) {
      canvas.drawPath(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 + 3 * pulse
          ..color = palette.glow.withValues(alpha: 0.14 + 0.08 * pulse),
      );
      canvas.drawPath(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 + 1.5 * pulse
          ..color = palette.glow.withValues(alpha: 0.22 + 0.10 * pulse),
      );
    }

    canvas.drawPath(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _lit
              ? <Color>[
                  Color.lerp(
                    palette.core,
                    Colors.white,
                    0.32,
                  )!.withValues(alpha: 0.55),
                  palette.deep.withValues(alpha: 0.85),
                ]
              : <Color>[
                  Colors.white.withValues(alpha: 0.07),
                  Colors.white.withValues(alpha: 0.015),
                ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Facet highlight — a single diagonal sliver reads as polished crystal.
    canvas.save();
    canvas.clipPath(plate);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r, c.dy - r * 0.25)
        ..lineTo(c.dx + r, c.dy - r)
        ..lineTo(c.dx + r, c.dy - r * 0.55)
        ..lineTo(c.dx - r, c.dy + r * 0.15)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: _lit ? 0.16 : 0.05),
    );
    canvas.restore();

    canvas.drawPath(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _lit ? 1.4 : 1.0
        ..color = _lit
            ? palette.spark.withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.16),
    );
  }

  // ── Emblem ───────────────────────────────────────────────────────────────
  void _paintEmblem(Canvas canvas, double s, double pulse) {
    final Color ink = _lit
        ? Colors.white
        : Colors.white.withValues(alpha: 0.45);
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, s * 0.16)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink;
    final Paint fill = Paint()..color = ink;
    final Paint accent = Paint()
      ..color = (_lit ? palette.spark : Colors.white).withValues(
        alpha: _lit ? 0.95 : 0.35,
      )
      ..style = PaintingStyle.fill;

    switch (emblem) {
      case TalentEmblem.bolt:
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.25, -s)
            ..lineTo(-s * 0.45, s * 0.12)
            ..lineTo(s * 0.02, s * 0.12)
            ..lineTo(-s * 0.2, s)
            ..lineTo(s * 0.5, -s * 0.16)
            ..lineTo(s * 0.02, -s * 0.16)
            ..close(),
          fill,
        );
        break;

      case TalentEmblem.stride:
        // Three chevrons, the leading one drifting with the ambient loop.
        for (int i = 0; i < 3; i++) {
          final double dx =
              -s * 0.55 + i * s * 0.5 + (i == 2 ? pulse * s * 0.12 : 0);
          canvas.drawPath(
            Path()
              ..moveTo(dx - s * 0.2, -s * 0.7)
              ..lineTo(dx + s * 0.22, 0)
              ..lineTo(dx - s * 0.2, s * 0.7),
            stroke
              ..color = ink.withValues(alpha: (0.4 + i * 0.3).clamp(0.0, 1.0)),
          );
        }
        break;

      case TalentEmblem.spring:
        final Path coil = Path()..moveTo(-s * 0.6, s);
        for (int i = 0; i < 4; i++) {
          final double y = s - i * s * 0.5;
          coil.lineTo(s * 0.6, y - s * 0.25);
          coil.lineTo(-s * 0.6, y - s * 0.5);
        }
        canvas.drawPath(coil, stroke);
        canvas.drawCircle(
          Offset(0, -s - s * 0.05 + pulse * s * 0.18),
          s * 0.22,
          accent,
        );
        break;

      case TalentEmblem.arc:
        canvas.drawArc(
          Rect.fromCircle(center: Offset(0, s * 0.4), radius: s),
          math.pi,
          math.pi,
          false,
          stroke,
        );
        canvas.drawCircle(
          Offset(
            math.cos(math.pi + t * math.pi * 2 % math.pi) * s,
            s * 0.4 - math.sin(t * math.pi * 2 % math.pi) * s,
          ),
          s * 0.17,
          accent,
        );
        break;

      case TalentEmblem.synapse:
        canvas.drawCircle(Offset.zero, s * 0.30, fill);
        for (int i = 0; i < 5; i++) {
          final double a = i * 2 * math.pi / 5 + t * 0.6;
          final Offset end = Offset(math.cos(a) * s, math.sin(a) * s);
          canvas.drawLine(
            Offset(math.cos(a) * s * 0.34, math.sin(a) * s * 0.34),
            end,
            stroke,
          );
          canvas.drawCircle(end, s * 0.15 * (0.7 + 0.5 * pulse), accent);
        }
        break;

      case TalentEmblem.lungs:
        for (final double side in <double>[-1, 1]) {
          final double breathe = 0.9 + 0.12 * pulse;
          canvas.drawPath(
            Path()
              ..moveTo(side * s * 0.18, -s * 0.55)
              ..quadraticBezierTo(
                side * s * 1.05 * breathe,
                -s * 0.1,
                side * s * 0.72 * breathe,
                s * 0.85,
              )
              ..quadraticBezierTo(
                side * s * 0.28,
                s * 0.95,
                side * s * 0.18,
                s * 0.1,
              )
              ..close(),
            stroke,
          );
        }
        canvas.drawLine(Offset(0, -s), Offset(0, s * 0.1), stroke);
        break;

      case TalentEmblem.heart:
        final double beat = 1 + 0.10 * math.sin(t * 4 * math.pi);
        canvas.save();
        canvas.scale(beat, beat);
        canvas.drawPath(
          Path()
            ..moveTo(0, s * 0.9)
            ..cubicTo(-s * 1.35, -s * 0.1, -s * 0.55, -s * 1.05, 0, -s * 0.34)
            ..cubicTo(s * 0.55, -s * 1.05, s * 1.35, -s * 0.1, 0, s * 0.9)
            ..close(),
          fill,
        );
        canvas.restore();
        break;

      case TalentEmblem.flame:
        canvas.drawPath(
          Path()
            ..moveTo(0, -s * (1 + 0.1 * pulse))
            ..cubicTo(s * 0.95, -s * 0.15, s * 0.42, s, 0, s)
            ..cubicTo(
              -s * 0.42,
              s,
              -s * 0.95,
              -s * 0.15,
              0,
              -s * (1 + 0.1 * pulse),
            )
            ..close(),
          fill,
        );
        canvas.drawPath(
          Path()
            ..moveTo(0, -s * 0.15)
            ..cubicTo(s * 0.42, s * 0.25, s * 0.2, s * 0.85, 0, s * 0.85)
            ..cubicTo(-s * 0.2, s * 0.85, -s * 0.42, s * 0.25, 0, -s * 0.15)
            ..close(),
          accent,
        );
        break;

      case TalentEmblem.shield:
        canvas.drawPath(
          Path()
            ..moveTo(0, -s)
            ..lineTo(s * 0.82, -s * 0.55)
            ..lineTo(s * 0.82, s * 0.25)
            ..quadraticBezierTo(s * 0.5, s, 0, s)
            ..quadraticBezierTo(-s * 0.5, s, -s * 0.82, s * 0.25)
            ..lineTo(-s * 0.82, -s * 0.55)
            ..close(),
          stroke,
        );
        canvas.drawCircle(Offset.zero, s * 0.22 * (0.85 + 0.3 * pulse), accent);
        break;

      case TalentEmblem.eye:
        final Path lid = Path()
          ..moveTo(-s, 0)
          ..quadraticBezierTo(0, -s * 0.95, s, 0)
          ..quadraticBezierTo(0, s * 0.95, -s, 0)
          ..close();
        canvas.drawPath(lid, stroke);
        canvas.drawCircle(
          Offset(math.sin(t * 2 * math.pi) * s * 0.22, 0),
          s * 0.30,
          fill,
        );
        canvas.drawCircle(
          Offset(math.sin(t * 2 * math.pi) * s * 0.22, 0),
          s * 0.13,
          accent,
        );
        break;

      case TalentEmblem.wave:
        for (int i = 0; i < 3; i++) {
          final double off = -s * 0.55 + i * s * 0.55;
          final Path wave = Path()..moveTo(-s, off);
          for (int k = 0; k <= 12; k++) {
            final double x = -s + 2 * s * k / 12;
            final double y =
                off +
                math.sin(k / 12 * math.pi * 2 + t * 2 * math.pi + i) * s * 0.20;
            wave.lineTo(x, y);
          }
          canvas.drawPath(
            wave,
            stroke
              ..color = ink.withValues(
                alpha: (0.35 + i * 0.25).clamp(0.0, 1.0),
              ),
          );
        }
        break;

      case TalentEmblem.crystal:
        canvas.drawPath(
          Path()
            ..moveTo(0, -s)
            ..lineTo(s * 0.62, -s * 0.28)
            ..lineTo(s * 0.38, s * 0.9)
            ..lineTo(-s * 0.38, s * 0.9)
            ..lineTo(-s * 0.62, -s * 0.28)
            ..close(),
          fill,
        );
        canvas.drawLine(
          Offset(0, -s),
          Offset(0, s * 0.9),
          Paint()
            ..color = palette.deep.withValues(alpha: 0.55)
            ..strokeWidth = math.max(1, s * 0.12),
        );
        break;

      case TalentEmblem.orbit:
        canvas.drawCircle(Offset.zero, s * 0.30, accent);
        for (int i = 0; i < 2; i++) {
          canvas.save();
          canvas.rotate(
            t * 2 * math.pi * (i.isEven ? 1 : -1) + i * math.pi / 3,
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: s * 2,
              height: s * 0.86,
            ),
            stroke..color = ink.withValues(alpha: 0.75),
          );
          canvas.drawCircle(Offset(s, 0), s * 0.16, fill);
          canvas.restore();
        }
        break;

      case TalentEmblem.crown:
        canvas.drawPath(
          Path()
            ..moveTo(-s, s * 0.65)
            ..lineTo(-s * 0.78, -s * 0.72)
            ..lineTo(-s * 0.3, s * 0.02)
            ..lineTo(0, -s)
            ..lineTo(s * 0.3, s * 0.02)
            ..lineTo(s * 0.78, -s * 0.72)
            ..lineTo(s, s * 0.65)
            ..close(),
          fill,
        );
        canvas.drawCircle(
          Offset(0, -s * 0.42 - pulse * s * 0.1),
          s * 0.16,
          accent,
        );
        break;
    }
  }

  // ── Rank ring ────────────────────────────────────────────────────────────
  void _paintRankRing(Canvas canvas, Offset c, double r) {
    if (maxRank <= 1) {
      if (!ultimate) return;
      // Ultimates get a rotating rune ring instead of rank segments.
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(t * 2 * math.pi);
      final Paint rune = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = (_lit ? palette.spark : Colors.white).withValues(
          alpha: _lit ? 0.9 : 0.25,
        );
      for (int i = 0; i < 8; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          i * math.pi / 4,
          0.30,
          false,
          rune,
        );
      }
      canvas.restore();
      return;
    }

    final double gap = 0.22;
    final double arc = (2 * math.pi - gap * maxRank) / maxRank;
    for (int i = 0; i < maxRank; i++) {
      final bool filled = i < rank;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2 + i * (arc + gap),
        arc,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = filled ? 2.6 : 1.6
          ..strokeCap = StrokeCap.round
          ..color = filled
              ? palette.spark.withValues(alpha: 0.95)
              : Colors.white.withValues(alpha: 0.14),
      );
    }
  }

  @override
  bool shouldRepaint(covariant TalentGlyphPainter old) =>
      old.t != t ||
      old.rank != rank ||
      old.emblem != emblem ||
      old.palette.core != palette.core;
}
