import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../models/talent_node.dart';
import 'talent_tree_theme.dart';

/// Paints the energy rails between talent nodes.
///
/// Four states are drawn differently on purpose, so the tree can be read at a
/// glance without touching anything:
/// * **locked**      - thin dashed hairline
/// * **available**   - solid faint rail with a single probe running outwards
/// * **energised**   - bright gradient rail with comet packets and bloom
/// * **surging**     - one-shot charge wave right after an unlock
class TalentLinkPainter extends CustomPainter {
  TalentLinkPainter({
    required this.links,
    required this.palette,
    required this.flow,
    required this.reveal,
    this.highlightedIds = const <String>{},
    this.surgeChildId,
    this.surge = 0,
  });

  final List<TalentLink> links;
  final TalentPalette palette;

  /// Continuous 0..1 ambient loop.
  final double flow;

  /// Entrance reveal 0..1 — rails draw themselves on from parent to child.
  final double reveal;

  /// Nodes on the path from the root to the selected node.
  final Set<String> highlightedIds;

  /// Child id of the link currently playing the unlock surge.
  final String? surgeChildId;
  final double surge;

  static final Map<int, Path> _pathCache = <int, Path>{};

  Path _railPath(TalentLink link) {
    final int key = Object.hash(link.from, link.to);
    return _pathCache.putIfAbsent(key, () {
      final Offset a = link.from;
      final Offset b = link.to;
      final double midY = (a.dy + b.dy) / 2;
      // Sideways links get a wider S so they never overlap a node card.
      final double bend = (b.dx - a.dx).abs() > 40 ? 0.30 : 0.5;
      return Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(
          a.dx,
          ui.lerpDouble(a.dy, midY, 1 - bend)!,
          b.dx,
          ui.lerpDouble(b.dy, midY, 1 - bend)!,
          b.dx,
          b.dy,
        );
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final TalentLink link in links) {
      final Path path = _railPath(link);
      final ui.PathMetric metric = path.computeMetrics().first;
      final double length = metric.length;

      // Entrance: deeper rails draw slightly later.
      final double localReveal = reveal.clamp(0.0, 1.0);
      if (localReveal <= 0.01) continue;
      final Path drawn = localReveal >= 0.999
          ? path
          : metric.extractPath(0, length * localReveal);

      final bool highlighted =
          highlightedIds.contains(link.child.id) &&
          highlightedIds.contains(link.parent.id);

      if (link.isEnergised) {
        _paintEnergised(canvas, drawn, metric, length, highlighted);
      } else if (link.isCharging) {
        _paintCharging(canvas, drawn, metric, length, highlighted);
      } else {
        _paintDormant(canvas, drawn, highlighted);
      }

      if (surgeChildId == link.child.id && surge > 0 && surge < 1) {
        _paintSurge(canvas, metric, length);
      }
    }
  }

  void _paintEnergised(
    Canvas canvas,
    Path path,
    ui.PathMetric metric,
    double length,
    bool hot,
  ) {
    canvas.drawPath(
      path,
      Paint()
        ..color = palette.glow.withValues(alpha: hot ? 0.14 : 0.09)
        ..strokeWidth = hot ? 12 : 9
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = palette.glow.withValues(alpha: hot ? 0.24 : 0.15)
        ..strokeWidth = hot ? 6.5 : 5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          metric.getTangentForOffset(0)!.position,
          metric.getTangentForOffset(length)!.position,
          <Color>[palette.core, palette.spark],
        )
        ..strokeWidth = hot ? 3.4 : 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Comet packets carrying charge towards the child.
    for (int i = 0; i < 3; i++) {
      final double p = (flow * 1.0 + i / 3) % 1.0;
      final ui.Tangent? tan = metric.getTangentForOffset(length * p);
      if (tan == null) continue;
      final double fade = math.sin(p * math.pi).clamp(0.0, 1.0);
      _drawPacket(canvas, tan.position, fade, hot ? 1.25 : 1.0);

      // Short motion trail behind each packet.
      for (int s = 1; s <= 4; s++) {
        final double tp = p - s * 0.016;
        if (tp < 0) continue;
        final ui.Tangent? tt = metric.getTangentForOffset(length * tp);
        if (tt == null) continue;
        canvas.drawCircle(
          tt.position,
          (3.0 - s * 0.5).clamp(0.6, 3.0),
          Paint()
            ..color = palette.spark.withValues(
              alpha: 0.22 * fade * (1 - s / 5),
            ),
        );
      }
    }
  }

  void _paintCharging(
    Canvas canvas,
    Path path,
    ui.PathMetric metric,
    double length,
    bool hot,
  ) {
    canvas.drawPath(
      path,
      Paint()
        ..color = palette.core.withValues(alpha: hot ? 0.34 : 0.20)
        ..strokeWidth = 1.7
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    // A single probe crawling towards the locked child: "this one is next".
    final double p = (flow * 0.9) % 1.0;
    final ui.Tangent? tan = metric.getTangentForOffset(length * p);
    if (tan != null) {
      final double fade = math.sin(p * math.pi);
      canvas.drawCircle(
        tan.position,
        2.4,
        Paint()..color = palette.spark.withValues(alpha: 0.55 * fade),
      );
      canvas.drawCircle(
        tan.position,
        7.5,
        Paint()..color = palette.spark.withValues(alpha: 0.12 * fade),
      );
      canvas.drawCircle(
        tan.position,
        4.6,
        Paint()..color = palette.spark.withValues(alpha: 0.20 * fade),
      );
    }
  }

  void _paintDormant(Canvas canvas, Path path, bool hot) {
    final Paint paint = Paint()
      ..color = Colors.white.withValues(alpha: hot ? 0.18 : 0.075)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final ui.PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double next = math.min(distance + 7, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + 7;
      }
    }
  }

  void _paintSurge(Canvas canvas, ui.PathMetric metric, double length) {
    final double eased = Curves.easeOutCubic.transform(surge.clamp(0.0, 1.0));
    final ui.Tangent? tan = metric.getTangentForOffset(length * eased);
    if (tan == null) return;
    final double fade = 1 - surge;
    final double haloRadius = 10 + 14 * surge;
    canvas.drawCircle(
      tan.position,
      haloRadius,
      Paint()
        ..shader =
            RadialGradient(
              colors: <Color>[
                Colors.white.withValues(alpha: 0.72 * fade),
                Colors.white.withValues(alpha: 0.22 * fade),
                Colors.transparent,
              ],
              stops: const <double>[0.0, 0.45, 1.0],
            ).createShader(
              Rect.fromCircle(center: tan.position, radius: haloRadius),
            ),
    );
    canvas.drawPath(
      metric.extractPath(0, length * eased),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55 * fade)
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawPacket(Canvas canvas, Offset pos, double fade, double scale) {
    canvas.drawCircle(
      pos,
      8.0 * scale,
      Paint()..color = palette.glow.withValues(alpha: 0.16 * fade),
    );
    canvas.drawCircle(
      pos,
      4.8 * scale,
      Paint()..color = palette.glow.withValues(alpha: 0.34 * fade),
    );
    canvas.drawCircle(
      pos,
      2.6 * scale,
      Paint()..color = Colors.white.withValues(alpha: 0.92 * fade),
    );
  }

  @override
  bool shouldRepaint(covariant TalentLinkPainter old) =>
      old.flow != flow ||
      old.reveal != reveal ||
      old.surge != surge ||
      old.surgeChildId != surgeChildId ||
      old.highlightedIds != highlightedIds ||
      old.palette.core != palette.core ||
      old.links != links;
}
