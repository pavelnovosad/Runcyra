import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/training_session.dart';

/// Compact vector route thumbnail for session list cards.
class MiniRouteSilhouette extends StatelessWidget {
  const MiniRouteSilhouette({
    super.key,
    required this.route,
    required this.accentColor,
    this.width = 58,
    this.height = 40,
  });

  final List<LatLng> route;
  final Color accentColor;
  final double width;
  final double height;

  static const int _maxThumbnailPoints = 48;

  @override
  Widget build(BuildContext context) {
    if (route.length < 2) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.8,
          ),
        ),
        child: Semantics(
          image: true,
          label: 'Route map thumbnail',
          child: ExcludeSemantics(
            child: CustomPaint(
              painter: _MiniRoutePainter(
                route: route,
                accentColor: accentColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniRoutePainter extends CustomPainter {
  const _MiniRoutePainter({required this.route, required this.accentColor});

  final List<LatLng> route;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = route.length;
    if (total < 2) return;

    // Downsample to at most _maxThumbnailPoints for the 58x40 thumbnail.
    final step = total > MiniRouteSilhouette._maxThumbnailPoints
        ? (total - 1) / (MiniRouteSilhouette._maxThumbnailPoints - 1)
        : 1.0;
    final sampleCount = total > MiniRouteSilhouette._maxThumbnailPoints
        ? MiniRouteSilhouette._maxThumbnailPoints
        : total;
    final sampled = List<LatLng>.generate(sampleCount, (i) {
      if (i == sampleCount - 1) return route[total - 1];
      return route[(i * step).round()];
    }, growable: false);

    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;

    for (final pt in sampled) {
      if (pt.latitude < minLat) minLat = pt.latitude;
      if (pt.latitude > maxLat) maxLat = pt.latitude;
      if (pt.longitude < minLng) minLng = pt.longitude;
      if (pt.longitude > maxLng) maxLng = pt.longitude;
    }

    final midLat = (minLat + maxLat) / 2.0;
    final cosLat = math.cos(midLat * math.pi / 180.0).clamp(0.2, 1.0);
    final dLat = maxLat - minLat;
    final dLngScaled = (maxLng - minLng) * cosLat;
    if (dLat <= 0.0001 && dLngScaled <= 0.0001) return;

    const padding = 6.0;
    final availW = math.max(1.0, size.width - padding * 2);
    final availH = math.max(1.0, size.height - padding * 2);
    final scale = math.min(
      availW / (dLngScaled > 0 ? dLngScaled : 0.0001),
      availH / (dLat > 0 ? dLat : 0.0001),
    );
    final offsetX = padding + (availW - dLngScaled * scale) / 2;
    final offsetY = padding + (availH - dLat * scale) / 2;

    Offset toCanvas(LatLng pt) => Offset(
      offsetX + ((pt.longitude - minLng) * cosLat) * scale,
      offsetY + (maxLat - pt.latitude) * scale,
    );

    final path = Path();
    late Offset firstOffset;
    late Offset lastOffset;
    for (var i = 0; i < sampled.length; i++) {
      final p = toCanvas(sampled[i]);
      if (i == 0) {
        firstOffset = p;
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
      lastOffset = p;
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = accentColor.withValues(alpha: 0.28)
        ..strokeWidth = 4.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accentColor
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.drawCircle(
      firstOffset,
      2.2,
      Paint()..color = const Color(0xFF30D158),
    );
    canvas.drawCircle(lastOffset, 2.4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _MiniRoutePainter oldDelegate) {
    return oldDelegate.route != route || oldDelegate.accentColor != accentColor;
  }
}
