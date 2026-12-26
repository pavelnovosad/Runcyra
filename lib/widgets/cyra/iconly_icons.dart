import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';

/// Supported Iconly Pro flat visual styles.
///
/// Matches the Iconly Pro hierarchy:
/// - [light]: Clean uniform `1.5px–1.65px` rounded stroke outline.
/// - [broken]: Stroke outline with deliberate Iconly breaks on secondary arcs.
/// - [bold]: Solid 100% glyph with knocked-out negative details.
/// - [bulk]: No outlines — ~36% base silhouette layered with 100% focal fill.
/// - [twoTone]: Stroked only — 100% primary stroke paired with ~40% secondary stroke.
enum IconlyStyle { light, broken, bold, bulk, twoTone }

/// Core 24×24 optical glyph catalog modeled on Iconly Pro (`Regular` geometry).
enum IconlyGlyph {
  home,
  activity,
  flame,
  trophy,
  user,
  search,
  heart,
  moon,
  bolt,
  spark,
  calendar,
  chart,
  compass,
  headphones,
  flask,
  pen,
  arrowUpRight,
  sliders,
  layers,
  shoe,
  watch,
  stopwatch,
  route,
  droplet,
  dumbbell,
}

/// Crisp vector icon rendered directly on Iconly Pro's 24×24 optical canvas
/// (20×20 balanced inner safe zone, rounded linecaps & joins).
class IconlyIcon extends StatelessWidget {
  const IconlyIcon({
    super.key,
    required this.glyph,
    this.style = IconlyStyle.light,
    this.size = 24,
    this.color = Colors.white,
    this.secondaryColor,
    this.strokeWidth = 1.65,
  });

  final IconlyGlyph glyph;
  final IconlyStyle style;
  final double size;
  final Color color;
  final Color? secondaryColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _IconlyPainter(
            glyph: glyph,
            style: style,
            color: color,
            secondaryColor: secondaryColor ?? color,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

/// Smoothly transitions an [IconlyIcon] between inactive (`light`/`broken`)
/// and active (`bold`/`bulk`) states using scale + fade cross-morphing.
class IconlyStatefulIcon extends StatelessWidget {
  const IconlyStatefulIcon({
    super.key,
    required this.glyph,
    required this.active,
    this.inactiveStyle = IconlyStyle.light,
    this.activeStyle = IconlyStyle.bulk,
    this.size = 24,
    required this.color,
    this.inactiveColor,
    this.strokeWidth = 1.65,
  });

  final IconlyGlyph glyph;
  final bool active;
  final IconlyStyle inactiveStyle;
  final IconlyStyle activeStyle;
  final double size;
  final Color color;
  final Color? inactiveColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = active
        ? color
        : (inactiveColor ?? const Color(0xFF9A9AA0));
    final resolvedStyle = active ? activeStyle : inactiveStyle;
    final duration = AppMotion.adapt(
      context,
      const Duration(milliseconds: 180),
    );

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.standard,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.84, end: 1.0).animate(animation),
            child: child,
          ),
        );
      },
      child: IconlyIcon(
        key: ValueKey<String>('${glyph.name}_${resolvedStyle.name}_$active'),
        glyph: glyph,
        style: resolvedStyle,
        size: size,
        color: resolvedColor,
        strokeWidth: strokeWidth,
      ),
    );
  }
}

/// Restrained frosted squircle badge housing an [IconlyIcon], matching
/// Juice Lab's overhead-lit inner bento icon tiles.
class IconlySquircleBadge extends StatelessWidget {
  const IconlySquircleBadge({
    super.key,
    required this.glyph,
    this.style = IconlyStyle.bulk,
    required this.color,
    this.size = 34,
    this.iconSize = 18,
    this.radius = 11,
  });

  final IconlyGlyph glyph;
  final IconlyStyle style;
  final Color color;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 0.6),
      ),
      child: Center(
        child: IconlyIcon(
          glyph: glyph,
          style: style,
          size: iconSize,
          color: color,
        ),
      ),
    );
  }
}

class _IconlyPainter extends CustomPainter {
  const _IconlyPainter({
    required this.glyph,
    required this.style,
    required this.color,
    required this.secondaryColor,
    required this.strokeWidth,
  });

  final IconlyGlyph glyph;
  final IconlyStyle style;
  final Color color;
  final Color secondaryColor;
  final double strokeWidth;

  Paint _stroke(Color c, {double alphaFactor = 1.0, double? width}) {
    return Paint()
      ..color = c.withValues(alpha: (c.a * alphaFactor).clamp(0.0, 1.0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = width ?? strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }

  Paint _fill(Color c, {double alphaFactor = 1.0}) {
    return Paint()
      ..color = c.withValues(alpha: (c.a * alphaFactor).clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;
  }

  bool get _isBulk => style == IconlyStyle.bulk;
  bool get _isBold => style == IconlyStyle.bold;
  bool get _isBroken => style == IconlyStyle.broken;
  bool get _isTwoTone => style == IconlyStyle.twoTone;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    switch (glyph) {
      case IconlyGlyph.home:
        _drawHome(canvas);
        break;
      case IconlyGlyph.activity:
        _drawActivity(canvas);
        break;
      case IconlyGlyph.flame:
        _drawFlame(canvas);
        break;
      case IconlyGlyph.trophy:
        _drawTrophy(canvas);
        break;
      case IconlyGlyph.user:
        _drawUser(canvas);
        break;
      case IconlyGlyph.search:
        _drawSearch(canvas);
        break;
      case IconlyGlyph.heart:
        _drawHeart(canvas);
        break;
      case IconlyGlyph.moon:
        _drawMoon(canvas);
        break;
      case IconlyGlyph.bolt:
        _drawBolt(canvas);
        break;
      case IconlyGlyph.spark:
        _drawSpark(canvas);
        break;
      case IconlyGlyph.calendar:
        _drawCalendar(canvas);
        break;
      case IconlyGlyph.chart:
        _drawChart(canvas);
        break;
      case IconlyGlyph.compass:
        _drawCompass(canvas);
        break;
      case IconlyGlyph.headphones:
        _drawHeadphones(canvas);
        break;
      case IconlyGlyph.flask:
        _drawFlask(canvas);
        break;
      case IconlyGlyph.pen:
        _drawPen(canvas);
        break;
      case IconlyGlyph.arrowUpRight:
        _drawArrowUpRight(canvas);
        break;
      case IconlyGlyph.sliders:
        _drawSliders(canvas);
        break;
      case IconlyGlyph.layers:
        _drawLayers(canvas);
        break;
      case IconlyGlyph.shoe:
        _drawShoe(canvas);
        break;
      case IconlyGlyph.watch:
        _drawWatch(canvas);
        break;
      case IconlyGlyph.stopwatch:
        _drawStopwatch(canvas);
        break;
      case IconlyGlyph.route:
        _drawRoute(canvas);
        break;
      case IconlyGlyph.droplet:
        _drawDroplet(canvas);
        break;
      case IconlyGlyph.dumbbell:
        _drawDumbbell(canvas);
        break;
    }

    canvas.restore();
  }

  Path _homeOuterPath() {
    return Path()
      ..moveTo(3.2, 11.1)
      ..quadraticBezierTo(3.2, 9.7, 4.3, 8.8)
      ..lineTo(10.7, 3.8)
      ..quadraticBezierTo(12.0, 2.8, 13.3, 3.8)
      ..lineTo(19.7, 8.8)
      ..quadraticBezierTo(20.8, 9.7, 20.8, 11.1)
      ..lineTo(20.8, 17.5)
      ..quadraticBezierTo(20.8, 20.8, 17.5, 20.8)
      ..lineTo(6.5, 20.8)
      ..quadraticBezierTo(3.2, 20.8, 3.2, 17.5)
      ..close();
  }

  void _drawHome(Canvas canvas) {
    final doorRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(10.8, 14.3, 2.4, 3.8),
      const Radius.circular(1.2),
    );
    if (_isBold) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(_homeOuterPath(), Offset.zero)
        ..addRRect(doorRect);
      canvas.drawPath(path, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_homeOuterPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(doorRect, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final brokenPath = Path()
        ..moveTo(3.2, 13.2)
        ..lineTo(3.2, 11.1)
        ..quadraticBezierTo(3.2, 9.7, 4.3, 8.8)
        ..lineTo(10.7, 3.8)
        ..quadraticBezierTo(12.0, 2.8, 13.3, 3.8)
        ..lineTo(19.7, 8.8)
        ..quadraticBezierTo(20.8, 9.7, 20.8, 11.1)
        ..lineTo(20.8, 17.5)
        ..quadraticBezierTo(20.8, 20.8, 17.5, 20.8)
        ..lineTo(6.5, 20.8)
        ..quadraticBezierTo(3.2, 20.8, 3.2, 17.5);
      canvas.drawPath(brokenPath, _stroke(color));
    } else {
      canvas.drawPath(_homeOuterPath(), _stroke(color));
    }
    canvas.drawLine(
      const Offset(12.0, 15.0),
      const Offset(12.0, 17.6),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawActivity(Canvas canvas) {
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.0, 3.0, 18.0, 18.0),
      const Radius.circular(5.5),
    );
    final pulse = Path()
      ..moveTo(6.6, 14.3)
      ..lineTo(9.8, 10.3)
      ..lineTo(13.2, 13.2)
      ..lineTo(16.6, 8.9);

    if (_isBold) {
      canvas.drawRRect(box, _fill(color));
      canvas.drawPath(pulse, _stroke(const Color(0xFF0E0E10), width: 1.9));
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(box, _fill(color, alphaFactor: 0.36));
      canvas.drawPath(pulse, _stroke(secondaryColor, width: 2.0));
      canvas.drawCircle(const Offset(18.0, 6.0), 1.4, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(14.0, 3.0)
        ..lineTo(8.5, 3.0)
        ..quadraticBezierTo(3.0, 3.0, 3.0, 8.5)
        ..lineTo(3.0, 15.5)
        ..quadraticBezierTo(3.0, 21.0, 8.5, 21.0)
        ..lineTo(15.5, 21.0)
        ..quadraticBezierTo(21.0, 21.0, 21.0, 15.5)
        ..lineTo(21.0, 10.5);
      canvas.drawPath(path, _stroke(color));
      canvas.drawCircle(const Offset(18.6, 5.4), 1.3, _stroke(color));
    } else {
      canvas.drawRRect(box, _stroke(color));
    }
    canvas.drawPath(
      pulse,
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  Path _flameOuterPath() {
    return Path()
      ..moveTo(12.4, 2.8)
      ..cubicTo(12.8, 5.9, 15.2, 7.6, 16.9, 9.7)
      ..cubicTo(18.5, 11.6, 19.0, 14.3, 18.0, 16.8)
      ..cubicTo(16.9, 19.5, 14.6, 21.0, 12.0, 21.0)
      ..cubicTo(8.2, 21.0, 5.3, 18.0, 5.3, 14.2)
      ..cubicTo(5.3, 11.4, 7.1, 8.8, 8.9, 7.0)
      ..cubicTo(8.9, 9.0, 9.8, 10.0, 10.7, 10.0)
      ..cubicTo(10.0, 7.6, 10.7, 5.0, 12.4, 2.8)
      ..close();
  }

  Path _flameCorePath() {
    return Path()
      ..moveTo(12.1, 13.0)
      ..cubicTo(13.6, 14.2, 14.4, 15.6, 14.2, 17.1)
      ..cubicTo(14.0, 18.6, 13.0, 19.4, 11.9, 19.4)
      ..cubicTo(10.6, 19.4, 9.6, 18.3, 9.7, 16.9)
      ..cubicTo(9.8, 15.3, 10.8, 14.1, 12.1, 13.0)
      ..close();
  }

  void _drawFlame(Canvas canvas) {
    if (_isBold) {
      final p = Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(_flameOuterPath(), Offset.zero)
        ..addPath(_flameCorePath(), Offset.zero);
      canvas.drawPath(p, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_flameOuterPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawPath(_flameCorePath(), _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(12.4, 2.8)
        ..cubicTo(12.8, 5.9, 15.2, 7.6, 16.9, 9.7)
        ..cubicTo(18.5, 11.6, 19.0, 14.3, 18.0, 16.8)
        ..cubicTo(16.9, 19.5, 14.6, 21.0, 12.0, 21.0)
        ..cubicTo(8.2, 21.0, 5.3, 18.0, 5.3, 14.2);
      canvas.drawPath(path, _stroke(color));
      canvas.drawPath(_flameCorePath(), _stroke(secondaryColor));
      return;
    }
    canvas.drawPath(_flameOuterPath(), _stroke(color));
    canvas.drawPath(
      _flameCorePath(),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawTrophy(Canvas canvas) {
    final cup = Path()
      ..moveTo(7.4, 4.2)
      ..lineTo(16.6, 4.2)
      ..lineTo(16.6, 10.3)
      ..cubicTo(16.6, 13.3, 14.6, 15.4, 12.0, 15.4)
      ..cubicTo(9.4, 15.4, 7.4, 13.3, 7.4, 10.3)
      ..close();
    final leftHandle = Path()
      ..moveTo(7.4, 5.8)
      ..lineTo(5.2, 5.8)
      ..quadraticBezierTo(4.0, 5.8, 4.0, 7.4)
      ..quadraticBezierTo(4.0, 10.2, 7.2, 10.6);
    final rightHandle = Path()
      ..moveTo(16.6, 5.8)
      ..lineTo(18.8, 5.8)
      ..quadraticBezierTo(20.0, 5.8, 20.0, 7.4)
      ..quadraticBezierTo(20.0, 10.2, 16.8, 10.6);

    if (_isBold) {
      canvas.drawPath(cup, _fill(color));
      canvas.drawPath(leftHandle, _stroke(color, width: 1.8));
      canvas.drawPath(rightHandle, _stroke(color, width: 1.8));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(10.8, 15.0, 2.4, 4.2),
          const Radius.circular(1.0),
        ),
        _fill(color),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(8.0, 18.6, 8.0, 2.2),
          const Radius.circular(1.1),
        ),
        _fill(color),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawPath(cup, _fill(color, alphaFactor: 0.36));
      canvas.drawPath(
        leftHandle,
        _stroke(color, alphaFactor: 0.42, width: 1.8),
      );
      canvas.drawPath(
        rightHandle,
        _stroke(color, alphaFactor: 0.42, width: 1.8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(8.0, 18.6, 8.0, 2.2),
          const Radius.circular(1.1),
        ),
        _fill(secondaryColor),
      );
      canvas.drawCircle(const Offset(12.0, 9.2), 1.7, _fill(secondaryColor));
      return;
    }

    if (_isBroken) {
      final brokenCup = Path()
        ..moveTo(10.2, 4.2)
        ..lineTo(16.6, 4.2)
        ..lineTo(16.6, 10.3)
        ..cubicTo(16.6, 13.3, 14.6, 15.4, 12.0, 15.4)
        ..cubicTo(9.4, 15.4, 7.4, 13.3, 7.4, 10.3)
        ..lineTo(7.4, 5.5);
      canvas.drawPath(brokenCup, _stroke(color));
    } else {
      canvas.drawPath(cup, _stroke(color));
    }
    final secondaryPaint = _stroke(
      secondaryColor,
      alphaFactor: _isTwoTone ? 0.42 : 1.0,
    );
    canvas.drawPath(leftHandle, secondaryPaint);
    canvas.drawPath(rightHandle, secondaryPaint);
    canvas.drawLine(
      const Offset(12.0, 15.4),
      const Offset(12.0, 19.6),
      secondaryPaint,
    );
    canvas.drawLine(
      const Offset(8.6, 19.8),
      const Offset(15.4, 19.8),
      secondaryPaint,
    );
  }

  void _drawUser(Canvas canvas) {
    final shoulder = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5.2, 14.2, 13.6, 6.2),
      const Radius.circular(3.1),
    );
    if (_isBold) {
      canvas.drawCircle(const Offset(12.0, 7.6), 3.7, _fill(color));
      canvas.drawRRect(shoulder, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(shoulder, _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(12.0, 7.6), 3.7, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(12.0, 7.6), radius: 3.6),
        0.5,
        5.0,
        false,
        _stroke(color),
      );
      canvas.drawRRect(shoulder, _stroke(secondaryColor));
      return;
    }
    canvas.drawCircle(const Offset(12.0, 7.6), 3.6, _stroke(color));
    canvas.drawRRect(
      shoulder,
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawSearch(Canvas canvas) {
    const center = Offset(11.1, 11.1);
    const radius = 6.9;
    if (_isBold) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: center, radius: 7.4))
        ..addOval(Rect.fromCircle(center: center, radius: 3.6));
      canvas.drawPath(path, _fill(color));
      canvas.drawLine(
        const Offset(16.6, 16.6),
        const Offset(20.6, 20.6),
        _stroke(color, width: 2.4),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawCircle(center, 7.2, _fill(color, alphaFactor: 0.36));
      canvas.drawLine(
        const Offset(16.6, 16.6),
        const Offset(20.6, 20.6),
        _stroke(secondaryColor, width: 2.4),
      );
      return;
    }
    if (_isBroken) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        0.9,
        4.7,
        false,
        _stroke(color),
      );
    } else {
      canvas.drawCircle(center, radius, _stroke(color));
    }
    canvas.drawLine(
      const Offset(16.4, 16.4),
      const Offset(20.5, 20.5),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  Path _heartPath() {
    return Path()
      ..moveTo(12.0, 20.3)
      ..cubicTo(11.7, 20.3, 3.2, 15.1, 3.2, 9.2)
      ..cubicTo(3.2, 5.9, 5.7, 3.7, 8.6, 3.7)
      ..cubicTo(10.4, 3.7, 11.5, 4.7, 12.0, 5.8)
      ..cubicTo(12.5, 4.7, 13.6, 3.7, 15.4, 3.7)
      ..cubicTo(18.3, 3.7, 20.8, 5.9, 20.8, 9.2)
      ..cubicTo(20.8, 15.1, 12.3, 20.3, 12.0, 20.3)
      ..close();
  }

  void _drawHeart(Canvas canvas) {
    final gleam = Path()
      ..moveTo(6.4, 9.3)
      ..quadraticBezierTo(6.6, 7.1, 8.6, 6.7);
    if (_isBold) {
      canvas.drawPath(_heartPath(), _fill(color));
      canvas.drawPath(gleam, _stroke(const Color(0xFF0E0E10), width: 1.6));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_heartPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(16.5, 8.2), 1.8, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(15.4, 3.7)
        ..cubicTo(18.3, 3.7, 20.8, 5.9, 20.8, 9.2)
        ..cubicTo(20.8, 15.1, 12.3, 20.3, 12.0, 20.3)
        ..cubicTo(11.7, 20.3, 3.2, 15.1, 3.2, 9.2)
        ..cubicTo(3.2, 5.9, 5.7, 3.7, 8.6, 3.7);
      canvas.drawPath(path, _stroke(color));
      return;
    }
    canvas.drawPath(_heartPath(), _stroke(color));
    if (_isTwoTone) {
      canvas.drawPath(gleam, _stroke(secondaryColor, alphaFactor: 0.45));
    }
  }

  Path _moonPath() {
    return Path()
      ..moveTo(18.7, 14.8)
      ..cubicTo(17.5, 15.3, 16.2, 15.5, 14.8, 15.3)
      ..cubicTo(11.1, 14.8, 8.4, 11.5, 8.8, 7.8)
      ..cubicTo(9.0, 6.1, 9.8, 4.6, 11.0, 3.6)
      ..cubicTo(6.9, 4.1, 3.7, 7.6, 3.7, 11.9)
      ..cubicTo(3.7, 16.5, 7.5, 20.3, 12.1, 20.3)
      ..cubicTo(15.2, 20.3, 17.8, 18.6, 19.2, 16.1)
      ..cubicTo(19.4, 15.6, 19.1, 14.6, 18.7, 14.8)
      ..close();
  }

  void _drawMoon(Canvas canvas) {
    if (_isBold) {
      canvas.drawPath(_moonPath(), _fill(color));
      canvas.drawCircle(const Offset(17.6, 6.4), 1.4, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_moonPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(17.6, 6.4), 1.8, _fill(secondaryColor));
      return;
    }
    canvas.drawPath(_moonPath(), _stroke(color));
    canvas.drawCircle(
      const Offset(17.6, 6.4),
      1.2,
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  Path _boltPath() {
    return Path()
      ..moveTo(13.2, 3.0)
      ..lineTo(5.8, 12.8)
      ..quadraticBezierTo(5.4, 13.4, 6.1, 13.4)
      ..lineTo(11.5, 13.4)
      ..lineTo(10.5, 21.0)
      ..lineTo(18.2, 11.0)
      ..quadraticBezierTo(18.6, 10.4, 17.9, 10.4)
      ..lineTo(12.4, 10.4)
      ..close();
  }

  void _drawBolt(Canvas canvas) {
    if (_isBold) {
      canvas.drawPath(_boltPath(), _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_boltPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(12.0, 12.0), 2.2, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(13.2, 3.0)
        ..lineTo(5.8, 12.8)
        ..lineTo(11.5, 13.4)
        ..lineTo(10.5, 21.0)
        ..lineTo(18.2, 11.0);
      canvas.drawPath(path, _stroke(color));
      return;
    }
    canvas.drawPath(_boltPath(), _stroke(color));
  }

  Path _fourPointStar(Offset center, double r) {
    final inner = r * 0.24;
    return Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy - inner,
        center.dx + r,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner,
        center.dy + inner,
        center.dx,
        center.dy + r,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy + inner,
        center.dx - r,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner,
        center.dy - inner,
        center.dx,
        center.dy - r,
      )
      ..close();
  }

  void _drawSpark(Canvas canvas) {
    final big = _fourPointStar(const Offset(10.6, 13.2), 7.2);
    final small = _fourPointStar(const Offset(18.2, 6.0), 3.0);
    if (_isBold) {
      canvas.drawPath(big, _fill(color));
      canvas.drawPath(small, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(big, _fill(color, alphaFactor: 0.36));
      canvas.drawPath(small, _fill(secondaryColor));
      return;
    }
    canvas.drawPath(big, _stroke(color));
    canvas.drawPath(
      small,
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawCalendar(Canvas canvas) {
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.2, 4.6, 17.6, 16.2),
      const Radius.circular(4.4),
    );
    if (_isBold) {
      canvas.drawRRect(box, _fill(color));
      canvas.drawLine(
        const Offset(8.2, 3.0),
        const Offset(8.2, 5.8),
        _stroke(color),
      );
      canvas.drawLine(
        const Offset(15.8, 3.0),
        const Offset(15.8, 5.8),
        _stroke(color),
      );
      canvas.drawLine(
        const Offset(6.5, 9.8),
        const Offset(17.5, 9.8),
        _stroke(const Color(0xFF0E0E10), width: 1.6),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(box, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.2, 4.6, 17.6, 4.8),
          const Radius.circular(4.2),
        ),
        _fill(secondaryColor),
      );
      return;
    }
    canvas.drawRRect(box, _stroke(color));
    final sec = _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0);
    canvas.drawLine(const Offset(3.4, 9.6), const Offset(20.6, 9.6), sec);
    canvas.drawLine(const Offset(8.2, 3.0), const Offset(8.2, 5.8), sec);
    canvas.drawLine(const Offset(15.8, 3.0), const Offset(15.8, 5.8), sec);
  }

  void _drawChart(Canvas canvas) {
    final frame = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.0, 3.0, 18.0, 18.0),
      const Radius.circular(5.5),
    );
    if (_isBold) {
      canvas.drawRRect(frame, _fill(color));
      final dark = _stroke(const Color(0xFF0E0E10), width: 2.0);
      canvas.drawLine(const Offset(8.0, 16.5), const Offset(8.0, 12.8), dark);
      canvas.drawLine(const Offset(12.0, 16.5), const Offset(12.0, 8.2), dark);
      canvas.drawLine(const Offset(16.0, 16.5), const Offset(16.0, 10.8), dark);
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(frame, _fill(color, alphaFactor: 0.36));
      final solid = _stroke(secondaryColor, width: 2.2);
      canvas.drawLine(const Offset(8.0, 16.5), const Offset(8.0, 12.8), solid);
      canvas.drawLine(const Offset(12.0, 16.5), const Offset(12.0, 8.2), solid);
      canvas.drawLine(
        const Offset(16.0, 16.5),
        const Offset(16.0, 10.8),
        solid,
      );
      return;
    }
    canvas.drawRRect(frame, _stroke(color));
    final bars = _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.45 : 1.0);
    canvas.drawLine(const Offset(8.0, 16.5), const Offset(8.0, 12.8), bars);
    canvas.drawLine(const Offset(12.0, 16.5), const Offset(12.0, 8.2), bars);
    canvas.drawLine(const Offset(16.0, 16.5), const Offset(16.0, 10.8), bars);
  }

  Path _compassNeedle() {
    return Path()
      ..moveTo(15.2, 8.8)
      ..lineTo(13.4, 13.4)
      ..lineTo(8.8, 15.2)
      ..lineTo(10.6, 10.6)
      ..close();
  }

  void _drawCompass(Canvas canvas) {
    if (_isBold) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(
          Rect.fromCircle(center: const Offset(12.0, 12.0), radius: 9.0),
        )
        ..addPath(_compassNeedle(), Offset.zero);
      canvas.drawPath(path, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawCircle(
        const Offset(12.0, 12.0),
        9.0,
        _fill(color, alphaFactor: 0.36),
      );
      canvas.drawPath(_compassNeedle(), _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(12.0, 12.0), radius: 8.8),
        0.5,
        5.1,
        false,
        _stroke(color),
      );
    } else {
      canvas.drawCircle(const Offset(12.0, 12.0), 8.8, _stroke(color));
    }
    canvas.drawPath(
      _compassNeedle(),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawHeadphones(Canvas canvas) {
    final band = Path()
      ..moveTo(4.4, 14.5)
      ..lineTo(4.4, 11.8)
      ..cubicTo(4.4, 7.1, 7.8, 3.8, 12.0, 3.8)
      ..cubicTo(16.2, 3.8, 19.6, 7.1, 19.6, 11.8)
      ..lineTo(19.6, 14.5);
    final leftCup = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.4, 13.4, 3.8, 6.4),
      const Radius.circular(1.8),
    );
    final rightCup = RRect.fromRectAndRadius(
      const Rect.fromLTWH(16.8, 13.4, 3.8, 6.4),
      const Radius.circular(1.8),
    );

    if (_isBold) {
      canvas.drawPath(band, _stroke(color, width: 2.0));
      canvas.drawRRect(leftCup, _fill(color));
      canvas.drawRRect(rightCup, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(band, _stroke(color, alphaFactor: 0.42, width: 2.0));
      canvas.drawRRect(leftCup, _fill(secondaryColor));
      canvas.drawRRect(rightCup, _fill(secondaryColor));
      return;
    }
    canvas.drawPath(band, _stroke(color));
    final sec = _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0);
    canvas.drawRRect(leftCup, sec);
    canvas.drawRRect(rightCup, sec);
  }

  Path _flaskBody() {
    return Path()
      ..moveTo(9.4, 3.6)
      ..lineTo(14.6, 3.6)
      ..moveTo(10.1, 3.6)
      ..lineTo(10.1, 9.0)
      ..lineTo(5.2, 17.6)
      ..quadraticBezierTo(4.3, 19.8, 6.7, 20.4)
      ..lineTo(17.3, 20.4)
      ..quadraticBezierTo(19.7, 19.8, 18.8, 17.6)
      ..lineTo(13.9, 9.0)
      ..lineTo(13.9, 3.6);
  }

  Path _flaskLiquid() {
    return Path()
      ..moveTo(7.4, 14.6)
      ..lineTo(16.6, 14.6)
      ..lineTo(18.6, 18.0)
      ..quadraticBezierTo(19.2, 19.8, 17.2, 20.3)
      ..lineTo(6.8, 20.3)
      ..quadraticBezierTo(4.8, 19.8, 5.4, 18.0)
      ..close();
  }

  void _drawFlask(Canvas canvas) {
    if (_isBold) {
      final silhouette = Path()
        ..moveTo(10.1, 3.6)
        ..lineTo(13.9, 3.6)
        ..lineTo(13.9, 9.0)
        ..lineTo(18.8, 17.6)
        ..quadraticBezierTo(19.7, 19.8, 17.3, 20.4)
        ..lineTo(6.7, 20.4)
        ..quadraticBezierTo(4.3, 19.8, 5.2, 17.6)
        ..lineTo(10.1, 9.0)
        ..close();
      canvas.drawPath(silhouette, _fill(color));
      canvas.drawLine(
        const Offset(8.6, 14.4),
        const Offset(15.4, 14.4),
        _stroke(const Color(0xFF0E0E10), width: 1.7),
      );
      return;
    }
    if (_isBulk) {
      final silhouette = Path()
        ..moveTo(10.1, 3.6)
        ..lineTo(13.9, 3.6)
        ..lineTo(13.9, 9.0)
        ..lineTo(18.8, 17.6)
        ..quadraticBezierTo(19.7, 19.8, 17.3, 20.4)
        ..lineTo(6.7, 20.4)
        ..quadraticBezierTo(4.3, 19.8, 5.2, 17.6)
        ..lineTo(10.1, 9.0)
        ..close();
      canvas.drawPath(silhouette, _fill(color, alphaFactor: 0.36));
      canvas.drawPath(_flaskLiquid(), _fill(secondaryColor));
      return;
    }
    canvas.drawPath(_flaskBody(), _stroke(color));
    canvas.drawLine(
      const Offset(7.8, 14.6),
      const Offset(16.2, 14.6),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawPen(Canvas canvas) {
    final nib = Path()
      ..moveTo(15.6, 4.4)
      ..lineTo(19.6, 8.4)
      ..lineTo(9.8, 18.2)
      ..lineTo(5.0, 19.0)
      ..lineTo(5.8, 14.2)
      ..close();
    if (_isBold) {
      canvas.drawPath(nib, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4.0, 17.8, 16.0, 2.4),
          const Radius.circular(1.2),
        ),
        _fill(color, alphaFactor: 0.36),
      );
      canvas.drawPath(nib, _fill(secondaryColor));
      return;
    }
    canvas.drawPath(nib, _stroke(color));
    canvas.drawLine(
      const Offset(13.2, 6.8),
      const Offset(17.2, 10.8),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawArrowUpRight(Canvas canvas) {
    final paint = _stroke(color);
    canvas.drawLine(const Offset(6.5, 17.5), const Offset(17.5, 6.5), paint);
    final head = Path()
      ..moveTo(9.2, 6.5)
      ..lineTo(17.5, 6.5)
      ..lineTo(17.5, 14.8);
    canvas.drawPath(
      head,
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.45 : 1.0),
    );
  }

  void _drawSliders(Canvas canvas) {
    final linePaint = _stroke(
      color,
      alphaFactor: _isTwoTone || _isBulk ? 0.45 : 1.0,
    );
    canvas.drawLine(const Offset(4.0, 7.6), const Offset(20.0, 7.6), linePaint);
    canvas.drawLine(
      const Offset(4.0, 16.4),
      const Offset(20.0, 16.4),
      linePaint,
    );

    final knobPaint = (_isBold || _isBulk)
        ? _fill(secondaryColor)
        : _fill(const Color(0xFF141416));
    canvas.drawCircle(const Offset(9.0, 7.6), 2.3, knobPaint);
    canvas.drawCircle(const Offset(15.0, 16.4), 2.3, knobPaint);
    if (!_isBold && !_isBulk) {
      canvas.drawCircle(const Offset(9.0, 7.6), 2.3, _stroke(color));
      canvas.drawCircle(const Offset(15.0, 16.4), 2.3, _stroke(color));
    }
  }

  void _drawLayers(Canvas canvas) {
    final rects = <RRect>[
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 3.8, 7.2, 7.2),
        const Radius.circular(2.4),
      ),
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(13.0, 3.8, 7.2, 7.2),
        const Radius.circular(2.4),
      ),
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(3.8, 13.0, 7.2, 7.2),
        const Radius.circular(2.4),
      ),
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(13.0, 13.0, 7.2, 7.2),
        const Radius.circular(2.4),
      ),
    ];
    for (var i = 0; i < rects.length; i++) {
      final isAccent = i == 1;
      if (_isBold) {
        canvas.drawRRect(rects[i], _fill(color));
      } else if (_isBulk) {
        canvas.drawRRect(
          rects[i],
          _fill(
            isAccent ? secondaryColor : color,
            alphaFactor: isAccent ? 1.0 : 0.36,
          ),
        );
      } else {
        canvas.drawRRect(
          rects[i],
          _stroke(
            isAccent ? secondaryColor : color,
            alphaFactor: (_isTwoTone && !isAccent) ? 0.42 : 1.0,
          ),
        );
      }
    }
  }

  Path _shoeUpperPath() {
    return Path()
      ..moveTo(4.0, 14.5)
      ..lineTo(4.5, 9.2)
      ..quadraticBezierTo(4.7, 8.2, 5.8, 8.4)
      ..cubicTo(7.3, 8.8, 8.6, 8.0, 9.4, 6.8)
      ..lineTo(13.2, 10.6)
      ..cubicTo(14.8, 12.1, 17.0, 12.7, 19.2, 13.0)
      ..quadraticBezierTo(20.6, 13.2, 20.6, 14.8)
      ..lineTo(20.6, 16.5)
      ..quadraticBezierTo(20.6, 17.5, 19.3, 17.5)
      ..lineTo(4.8, 17.5)
      ..quadraticBezierTo(3.8, 17.5, 4.0, 14.5)
      ..close();
  }

  void _drawShoe(Canvas canvas) {
    final sole = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.8, 15.2, 16.8, 2.5),
      const Radius.circular(1.25),
    );
    if (_isBold) {
      canvas.drawPath(_shoeUpperPath(), _fill(color));
      canvas.drawLine(
        const Offset(5.2, 14.8),
        const Offset(19.4, 14.8),
        _stroke(const Color(0xFF0E0E10), width: 1.4),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_shoeUpperPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(sole, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(4.2, 11.4)
        ..lineTo(4.5, 9.2)
        ..quadraticBezierTo(4.7, 8.2, 5.8, 8.4)
        ..cubicTo(7.3, 8.8, 8.6, 8.0, 9.4, 6.8)
        ..lineTo(13.2, 10.6)
        ..cubicTo(14.8, 12.1, 17.0, 12.7, 19.2, 13.0)
        ..quadraticBezierTo(20.6, 13.2, 20.6, 14.8)
        ..lineTo(20.6, 16.5)
        ..quadraticBezierTo(20.6, 17.5, 19.3, 17.5)
        ..lineTo(4.8, 17.5);
      canvas.drawPath(path, _stroke(color));
    } else {
      canvas.drawPath(_shoeUpperPath(), _stroke(color));
    }
    canvas.drawLine(
      const Offset(4.4, 14.9),
      const Offset(20.1, 14.9),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
  }

  void _drawWatch(Canvas canvas) {
    final face = RRect.fromRectAndRadius(
      const Rect.fromLTWH(6.5, 6.5, 11.0, 11.0),
      const Radius.circular(3.5),
    );
    final topStrap = RRect.fromRectAndRadius(
      const Rect.fromLTWH(8.6, 2.8, 6.8, 3.8),
      const Radius.circular(1.5),
    );
    final bottomStrap = RRect.fromRectAndRadius(
      const Rect.fromLTWH(8.6, 17.4, 6.8, 3.8),
      const Radius.circular(1.5),
    );
    if (_isBold) {
      canvas.drawRRect(topStrap, _fill(color));
      canvas.drawRRect(bottomStrap, _fill(color));
      canvas.drawRRect(face, _fill(color));
      canvas.drawLine(
        const Offset(12.0, 9.2),
        const Offset(12.0, 12.2),
        _stroke(const Color(0xFF0E0E10), width: 1.5),
      );
      canvas.drawLine(
        const Offset(12.0, 12.2),
        const Offset(14.2, 13.6),
        _stroke(const Color(0xFF0E0E10), width: 1.5),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawRRect(topStrap, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(bottomStrap, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(face, _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(12.0, 12.0), 2.4, _fill(secondaryColor));
      return;
    }
    canvas.drawRRect(face, _stroke(color));
    final sec = _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0);
    canvas.drawLine(const Offset(9.2, 3.0), const Offset(14.8, 3.0), sec);
    canvas.drawLine(const Offset(9.2, 21.0), const Offset(14.8, 21.0), sec);
    canvas.drawLine(const Offset(18.8, 10.6), const Offset(18.8, 13.4), sec);
    canvas.drawLine(const Offset(12.0, 9.4), const Offset(12.0, 12.2), sec);
    canvas.drawLine(const Offset(12.0, 12.2), const Offset(14.0, 13.4), sec);
  }

  void _drawStopwatch(Canvas canvas) {
    const center = Offset(12.0, 13.2);
    const radius = 7.4;
    if (_isBold) {
      canvas.drawCircle(center, radius, _fill(color));
      canvas.drawLine(
        const Offset(9.5, 3.0),
        const Offset(14.5, 3.0),
        _stroke(color, width: 2.0),
      );
      canvas.drawLine(
        center,
        const Offset(15.2, 10.0),
        _stroke(const Color(0xFF0E0E10), width: 1.8),
      );
      return;
    }
    if (_isBulk) {
      canvas.drawCircle(center, radius, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(9.4, 2.6, 5.2, 2.0),
          const Radius.circular(1.0),
        ),
        _fill(secondaryColor),
      );
      canvas.drawLine(
        center,
        const Offset(15.2, 10.0),
        _stroke(secondaryColor, width: 2.0),
      );
      return;
    }
    if (_isBroken) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        0.5,
        5.0,
        false,
        _stroke(color),
      );
    } else {
      canvas.drawCircle(center, radius, _stroke(color));
    }
    final sec = _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0);
    canvas.drawLine(const Offset(9.5, 3.2), const Offset(14.5, 3.2), sec);
    canvas.drawLine(const Offset(12.0, 3.2), const Offset(12.0, 5.6), sec);
    canvas.drawLine(center, const Offset(15.2, 10.0), sec);
  }

  void _drawRoute(Canvas canvas) {
    final path = Path()
      ..moveTo(6.4, 17.8)
      ..cubicTo(6.4, 13.0, 12.0, 14.5, 12.0, 11.2)
      ..cubicTo(12.0, 7.8, 17.6, 9.2, 17.6, 6.2);

    if (_isBold || _isBulk) {
      canvas.drawPath(
        path,
        _stroke(color, alphaFactor: _isBulk ? 0.40 : 1.0, width: 2.2),
      );
      canvas.drawCircle(const Offset(6.4, 17.8), 2.6, _fill(secondaryColor));
      canvas.drawCircle(const Offset(17.6, 6.2), 2.6, _fill(secondaryColor));
      return;
    }
    canvas.drawPath(path, _stroke(color, alphaFactor: _isTwoTone ? 0.42 : 1.0));
    canvas.drawCircle(const Offset(6.4, 17.8), 2.3, _stroke(secondaryColor));
    canvas.drawCircle(const Offset(17.6, 6.2), 2.3, _stroke(secondaryColor));
  }

  Path _dropletPath() {
    return Path()
      ..moveTo(12.0, 3.2)
      ..cubicTo(12.0, 3.2, 18.4, 10.2, 18.4, 14.6)
      ..cubicTo(18.4, 18.2, 15.6, 20.8, 12.0, 20.8)
      ..cubicTo(8.4, 20.8, 5.6, 18.2, 5.6, 14.6)
      ..cubicTo(5.6, 10.2, 12.0, 3.2, 12.0, 3.2)
      ..close();
  }

  void _drawDroplet(Canvas canvas) {
    final specular = Path()
      ..moveTo(9.2, 14.6)
      ..quadraticBezierTo(9.2, 17.1, 11.4, 17.6);
    if (_isBold) {
      canvas.drawPath(_dropletPath(), _fill(color));
      canvas.drawPath(specular, _stroke(const Color(0xFF0E0E10), width: 1.6));
      return;
    }
    if (_isBulk) {
      canvas.drawPath(_dropletPath(), _fill(color, alphaFactor: 0.36));
      canvas.drawCircle(const Offset(10.0, 15.2), 2.0, _fill(secondaryColor));
      return;
    }
    if (_isBroken) {
      final path = Path()
        ..moveTo(12.0, 3.2)
        ..cubicTo(12.0, 3.2, 18.4, 10.2, 18.4, 14.6)
        ..cubicTo(18.4, 18.2, 15.6, 20.8, 12.0, 20.8)
        ..cubicTo(8.4, 20.8, 5.6, 18.2, 5.6, 14.6);
      canvas.drawPath(path, _stroke(color));
      return;
    }
    canvas.drawPath(_dropletPath(), _stroke(color));
    if (_isTwoTone) {
      canvas.drawPath(specular, _stroke(secondaryColor, alphaFactor: 0.45));
    }
  }

  void _drawDumbbell(Canvas canvas) {
    final leftOuter = RRect.fromRectAndRadius(
      const Rect.fromLTWH(3.4, 9.0, 2.2, 6.0),
      const Radius.circular(1.0),
    );
    final leftInner = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5.8, 7.2, 2.6, 9.6),
      const Radius.circular(1.2),
    );
    final rightInner = RRect.fromRectAndRadius(
      const Rect.fromLTWH(15.6, 7.2, 2.6, 9.6),
      const Radius.circular(1.2),
    );
    final rightOuter = RRect.fromRectAndRadius(
      const Rect.fromLTWH(18.4, 9.0, 2.2, 6.0),
      const Radius.circular(1.0),
    );

    if (_isBold) {
      canvas.drawLine(
        const Offset(8.0, 12.0),
        const Offset(16.0, 12.0),
        _stroke(color, width: 2.4),
      );
      canvas.drawRRect(leftOuter, _fill(color));
      canvas.drawRRect(leftInner, _fill(color));
      canvas.drawRRect(rightInner, _fill(color));
      canvas.drawRRect(rightOuter, _fill(color));
      return;
    }
    if (_isBulk) {
      canvas.drawLine(
        const Offset(8.0, 12.0),
        const Offset(16.0, 12.0),
        _stroke(color, alphaFactor: 0.40, width: 2.4),
      );
      canvas.drawRRect(leftOuter, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(rightOuter, _fill(color, alphaFactor: 0.36));
      canvas.drawRRect(leftInner, _fill(secondaryColor));
      canvas.drawRRect(rightInner, _fill(secondaryColor));
      return;
    }
    canvas.drawLine(
      const Offset(8.4, 12.0),
      const Offset(15.6, 12.0),
      _stroke(secondaryColor, alphaFactor: _isTwoTone ? 0.42 : 1.0),
    );
    canvas.drawRRect(leftOuter, _stroke(color));
    canvas.drawRRect(leftInner, _stroke(color));
    canvas.drawRRect(rightInner, _stroke(color));
    canvas.drawRRect(rightOuter, _stroke(color));
  }

  @override
  bool shouldRepaint(covariant _IconlyPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.style != style ||
      oldDelegate.color != color ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
