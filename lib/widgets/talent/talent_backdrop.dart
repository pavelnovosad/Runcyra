import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'talent_tree_theme.dart';

/// Deep-space backdrop behind the constellation: drifting nebulae, a two-layer
/// parallax starfield, a faint survey grid and a vignette.
///
/// It is intentionally a single [CustomPaint] inside a [RepaintBoundary]: the
/// whole atmosphere costs one layer instead of dozens of blurred widgets.
class TalentBackdrop extends StatelessWidget {
  const TalentBackdrop({
    super.key,
    required this.palette,
    required this.animation,
    this.parallax = Offset.zero,
    this.parallaxListenable,
    this.resonance = 0,
    this.reducedMotion = false,
  });

  final TalentPalette palette;
  final Animation<double> animation;

  /// Viewport translation of the constellation, used to shift the star layers.
  final Offset parallax;
  final ValueListenable<Offset>? parallaxListenable;

  /// 0..1 share of the branch's resonance ladder that is active. Drives the
  /// halo rings, so a resonating branch visibly changes the sky it lives in.
  final double resonance;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final Listenable listenable = parallaxListenable == null
        ? animation
        : Listenable.merge(<Listenable>[animation, parallaxListenable!]);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: listenable,
          builder: (BuildContext context, Widget? child) {
            return CustomPaint(
              size: Size.infinite,
              painter: _TalentBackdropPainter(
                palette: palette,
                t: reducedMotion ? 0.2 : animation.value,
                parallax: parallaxListenable?.value ?? parallax,
                resonance: resonance,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Star {
  const _Star(this.x, this.y, this.radius, this.phase, this.layer);
  final double x;
  final double y;
  final double radius;
  final double phase;
  final int layer;
}

class _TalentBackdropPainter extends CustomPainter {
  _TalentBackdropPainter({
    required this.palette,
    required this.t,
    required this.parallax,
    required this.resonance,
  });

  final TalentPalette palette;
  final double t;
  final Offset parallax;
  final double resonance;

  /// Deterministic star field, generated once for the whole app session.
  static final List<_Star> _stars = _generateStars();

  static List<_Star> _generateStars() {
    final math.Random rng = math.Random(20260820);
    return List<_Star>.generate(160, (int i) {
      final int layer = i % 3;
      return _Star(
        rng.nextDouble(),
        rng.nextDouble(),
        0.5 + rng.nextDouble() * (layer == 2 ? 1.6 : 0.9),
        rng.nextDouble(),
        layer,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.55),
          radius: 1.25,
          colors: <Color>[
            Color.lerp(palette.deep, palette.nebulaB, 0.28)!,
            palette.deep,
            const Color(0xFF01040B),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    _paintNebulae(canvas, size);
    _paintGrid(canvas, size);
    _paintStars(canvas, size);
    if (resonance > 0) _paintResonanceHalo(canvas, size);
    _paintVignette(canvas, rect);
  }

  void _paintNebulae(Canvas canvas, Size size) {
    final List<(Color, double, double, double)> blobs =
        <(Color, double, double, double)>[
          (palette.nebulaA, 0.24, 0.22, 0.42),
          (palette.nebulaB, 0.78, 0.36, 0.34),
          (palette.spark, 0.52, 0.82, 0.30),
        ];

    for (int i = 0; i < blobs.length; i++) {
      final (Color color, double cx, double cy, double scale) = blobs[i];
      final double phase = t * 2 * math.pi + i * 2.1;
      final Offset centre = Offset(
        size.width * cx + math.sin(phase) * 26,
        size.height * cy + math.cos(phase * 0.7) * 20,
      );
      final double radius =
          size.shortestSide * scale * (0.94 + 0.06 * math.sin(phase * 1.3));
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              color.withValues(alpha: 0.20),
              color.withValues(alpha: 0.06),
              Colors.transparent,
            ],
            stops: const <double>[0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: centre, radius: radius))
          ..blendMode = BlendMode.plus,
      );
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    final Paint grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.028)
      ..strokeWidth = 1;
    const double step = 74;
    final double ox = (parallax.dx * 0.12) % step;
    final double oy = (parallax.dy * 0.12) % step;
    for (double x = ox - step; x < size.width + step; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = oy - step; y < size.height + step; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  void _paintStars(Canvas canvas, Size size) {
    for (final _Star star in _stars) {
      final double depth = 0.06 + star.layer * 0.07;
      final double x = (star.x * size.width + parallax.dx * depth) % size.width;
      final double y =
          (star.y * size.height + parallax.dy * depth) % size.height;
      final double twinkle =
          0.35 + 0.65 * (0.5 + 0.5 * math.sin((t + star.phase) * 2 * math.pi));
      final Color color = star.layer == 2 ? palette.spark : Colors.white;
      canvas.drawCircle(
        Offset(x, y),
        star.radius,
        Paint()
          ..color = color.withValues(
            alpha: 0.14 + 0.4 * twinkle * (star.layer + 1) / 3,
          ),
      );
      if (star.layer == 2) {
        canvas.drawCircle(
          Offset(x, y),
          star.radius * 3.0,
          Paint()..color = color.withValues(alpha: 0.09 * twinkle),
        );
        canvas.drawCircle(
          Offset(x, y),
          star.radius * 1.9,
          Paint()..color = color.withValues(alpha: 0.14 * twinkle),
        );
      }
    }
  }

  /// Concentric rotating arcs whose count tracks the branch's resonance tier.
  void _paintResonanceHalo(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height * 0.46);
    final int rings = (resonance * 4).ceil().clamp(1, 4);
    for (int i = 0; i < rings; i++) {
      final double radius = size.shortestSide * (0.30 + i * 0.11);
      final double dir = i.isEven ? 1 : -1;
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.rotate(t * 2 * math.pi * 0.25 * dir + i);
      final Paint arcHalo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..color = palette.spark.withValues(alpha: 0.04 + 0.02 * resonance);
      final Paint arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = palette.spark.withValues(alpha: 0.10 + 0.05 * resonance);
      for (int seg = 0; seg < 5; seg++) {
        final Rect arcRect = Rect.fromCircle(
          center: Offset.zero,
          radius: radius,
        );
        final double start = seg * 2 * math.pi / 5;
        canvas.drawArc(arcRect, start, 0.62, false, arcHalo);
        canvas.drawArc(arcRect, start, 0.62, false, arc);
      }
      canvas.restore();
    }
  }

  void _paintVignette(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 0.95,
          colors: <Color>[
            Colors.transparent,
            Colors.black.withValues(alpha: 0.55),
          ],
          stops: const <double>[0.55, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _TalentBackdropPainter old) =>
      old.t != t ||
      old.parallax != parallax ||
      old.resonance != resonance ||
      old.palette.core != palette.core;
}
