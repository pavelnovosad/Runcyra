import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'talent_tree_theme.dart';

/// One-shot celebration played on top of the constellation when a talent is
/// unlocked: shockwave rings, a radial spark shower and a rising stat readout.
class TalentUnlockBurst extends StatelessWidget {
  const TalentUnlockBurst({
    super.key,
    required this.origin,
    required this.palette,
    required this.progress,
    required this.label,
  });

  /// Burst centre in local (overlay) coordinates.
  final Offset origin;
  final TalentPalette palette;

  /// 0..1 lifetime of the burst.
  final double progress;

  /// Short readout that rises out of the burst, e.g. `+8 Rychlost`.
  final String label;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _BurstPainter(
              origin: origin,
              palette: palette,
              t: progress,
              label: label,
            ),
          ),
        ),
      ),
    );
  }
}

class _Spark {
  const _Spark(this.angle, this.speed, this.size, this.spin);
  final double angle;
  final double speed;
  final double size;
  final double spin;
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.origin,
    required this.palette,
    required this.t,
    required this.label,
  });

  final Offset origin;
  final TalentPalette palette;
  final double t;
  final String label;

  static final List<_Spark> _sparks = _buildSparks();

  static List<_Spark> _buildSparks() {
    final math.Random rng = math.Random(7);
    return List<_Spark>.generate(34, (int i) {
      final double base = i / 34 * 2 * math.pi;
      return _Spark(
        base + rng.nextDouble() * 0.22,
        120 + rng.nextDouble() * 230,
        1.4 + rng.nextDouble() * 2.6,
        rng.nextDouble() * 2 - 1,
      );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double fade = 1 - Curves.easeInQuad.transform(t);

    _paintFlash(canvas, size, fade);
    _paintRings(canvas);
    _paintSparks(canvas);
    _paintShards(canvas);
    _paintLabel(canvas);
  }

  void _paintFlash(Canvas canvas, Size size, double fade) {
    final double flash = (1 - (t / 0.22)).clamp(0.0, 1.0);
    if (flash <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                Colors.white.withValues(alpha: 0.35 * flash),
                palette.glow.withValues(alpha: 0.16 * flash),
                Colors.transparent,
              ],
              stops: const <double>[0.0, 0.25, 0.75],
            ).createShader(
              Rect.fromCircle(center: origin, radius: size.longestSide * 0.7),
            ),
    );
  }

  void _paintRings(Canvas canvas) {
    for (int i = 0; i < 3; i++) {
      final double local = ((t - i * 0.11) / 0.72).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final double eased = Curves.easeOutQuart.transform(local);
      final double radius = 12 + eased * (150 + i * 46);
      final double alpha = (1 - local) * (i == 0 ? 0.85 : 0.45);
      final double strokeW = (i == 0 ? 3.4 : 2.0) * (1 - local * 0.7);
      final Color ringColor = i == 0 ? Colors.white : palette.spark;
      // Layered halo stroke avoids per-frame MaskFilter.blur shader churn.
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW + 2 + 5 * local
          ..color = ringColor.withValues(alpha: alpha * 0.28),
      );
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..color = ringColor.withValues(alpha: alpha),
      );
    }
  }

  void _paintSparks(Canvas canvas) {
    final double eased = Curves.easeOutCubic.transform(t);
    final double fade = (1 - t).clamp(0.0, 1.0);
    for (final _Spark s in _sparks) {
      final double d = s.speed * eased;
      final double angle = s.angle + s.spin * eased * 0.4;
      final Offset pos =
          origin +
          Offset(math.cos(angle) * d, math.sin(angle) * d + 60 * eased * eased);
      final Offset tail =
          origin +
          Offset(
            math.cos(angle) * d * 0.86,
            math.sin(angle) * d * 0.86 + 44 * eased * eased,
          );
      canvas.drawLine(
        tail,
        pos,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s.size * fade
          ..color = Color.lerp(
            Colors.white,
            palette.spark,
            eased,
          )!.withValues(alpha: 0.9 * fade),
      );
    }
  }

  /// Crystalline shards that fly out slower than the sparks and tumble.
  void _paintShards(Canvas canvas) {
    final double eased = Curves.easeOutQuint.transform(t);
    final double fade = (1 - t * 1.15).clamp(0.0, 1.0);
    for (int i = 0; i < 7; i++) {
      final double angle = i / 7 * 2 * math.pi + t * 0.6;
      final double d = 24 + eased * 118;
      final Offset pos =
          origin + Offset(math.cos(angle) * d, math.sin(angle) * d);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + t * 4);
      final double s = 7 * fade;
      final Path shard = Path()
        ..moveTo(0, -s)
        ..lineTo(s * 0.55, 0)
        ..lineTo(0, s)
        ..lineTo(-s * 0.55, 0)
        ..close();
      canvas.drawPath(
        shard,
        Paint()..color = palette.glow.withValues(alpha: 0.75 * fade),
      );
      canvas.drawPath(
        shard,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.8 * fade),
      );
      canvas.restore();
    }
  }

  void _paintLabel(Canvas canvas) {
    if (label.isEmpty) return;
    final double appear = ((t - 0.08) / 0.35).clamp(0.0, 1.0);
    final double fade = t < 0.62
        ? appear
        : (1 - (t - 0.62) / 0.38).clamp(0.0, 1.0);
    if (fade <= 0) return;
    final double rise = 26 + Curves.easeOutCubic.transform(t) * 54;

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: fade),
          fontSize: 17,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.2,
          shadows: <Shadow>[
            Shadow(
              color: palette.glow.withValues(alpha: 0.9 * fade),
              blurRadius: 14,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    tp.paint(
      canvas,
      Offset(origin.dx - tp.width / 2, origin.dy - rise - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) =>
      old.t != t || old.origin != origin || old.label != label;
}
