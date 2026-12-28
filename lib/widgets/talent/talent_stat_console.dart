import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'talent_tree_theme.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

/// Immutable snapshot of the six athlete attributes.
@immutable
class TalentStats {
  const TalentStats({
    required this.speed,
    required this.power,
    required this.technique,
    required this.endurance,
    required this.reaction,
    required this.mental,
  });

  final double speed;
  final double power;
  final double technique;
  final double endurance;
  final double reaction;
  final double mental;

  static const List<String> keys = <String>[
    'speed',
    'power',
    'technique',
    'endurance',
    'reaction',
    'mental',
  ];

  List<double> get values => <double>[
    speed,
    power,
    technique,
    endurance,
    reaction,
    mental,
  ];

  double get overall =>
      values.reduce((double a, double b) => a + b) / values.length;

  TalentStats bumped(String key, double amount) {
    return TalentStats(
      speed: key == 'speed' ? speed + amount : speed,
      power: key == 'power' ? power + amount : power,
      technique: key == 'technique' ? technique + amount : technique,
      endurance: key == 'endurance' ? endurance + amount : endurance,
      reaction: key == 'reaction' ? reaction + amount : reaction,
      mental: key == 'mental' ? mental + amount : mental,
    );
  }

  static TalentStats lerp(TalentStats a, TalentStats b, double t) =>
      TalentStats(
        speed: a.speed + (b.speed - a.speed) * t,
        power: a.power + (b.power - a.power) * t,
        technique: a.technique + (b.technique - a.technique) * t,
        endurance: a.endurance + (b.endurance - a.endurance) * t,
        reaction: a.reaction + (b.reaction - a.reaction) * t,
        mental: a.mental + (b.mental - a.mental) * t,
      );
}

class TalentStatsTween extends Tween<TalentStats> {
  TalentStatsTween({super.begin, super.end});

  @override
  TalentStats lerp(double t) => TalentStats.lerp(begin ?? end!, end!, t);
}

/// Biometric radar with an optional ghost polygon previewing the currently
/// selected talent, so the athlete sees the shape change before spending.
class TalentStatRadar extends StatelessWidget {
  const TalentStatRadar({
    super.key,
    required this.stats,
    required this.palette,
    required this.ambient,
    this.preview,
  });

  final TalentStats stats;
  final TalentStats? preview;
  final TalentPalette palette;
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: TweenAnimationBuilder<TalentStats>(
        tween: TalentStatsTween(end: stats),
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, TalentStats animated, Widget? child) {
          return AnimatedBuilder(
            animation: ambient,
            builder: (BuildContext context, Widget? _) {
              return Semantics(
                image: true,
                label: 'Athlete talent radar chart',
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _RadarPainter(
                    stats: animated,
                    preview: preview,
                    palette: palette,
                    sweep: ambient.value,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.stats,
    required this.preview,
    required this.palette,
    required this.sweep,
  });

  final TalentStats stats;
  final TalentStats? preview;
  final TalentPalette palette;
  final double sweep;

  static const List<String> _labels = <String>[
    'RYCHLOST',
    'SÍLA',
    'TECHNIKA',
    'VYTRVALOST',
    'REAKCE',
    'PSYCHIKA',
  ];

  Offset _vertex(Offset c, double radius, int i, double normalized) {
    final double angle = i * math.pi / 3 - math.pi / 2;
    return Offset(
      c.dx + radius * normalized * math.cos(angle),
      c.dy + radius * normalized * math.sin(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double maxR = math.min(size.width, size.height) * 0.36;

    _paintWeb(canvas, c, maxR);
    _paintSweep(canvas, c, maxR);

    final TalentStats? p = preview;
    if (p != null) {
      _paintPolygon(
        canvas,
        c,
        maxR,
        p.values,
        fill: palette.spark.withValues(alpha: 0.10),
        stroke: palette.spark.withValues(alpha: 0.75),
        strokeWidth: 1.6,
        dashed: true,
      );
    }

    _paintPolygon(
      canvas,
      c,
      maxR,
      stats.values,
      fill: palette.core.withValues(alpha: 0.18),
      stroke: palette.core,
      strokeWidth: 2.4,
      dashed: false,
    );

    _paintVertices(canvas, c, maxR);
    _paintLabels(canvas, c, maxR);
  }

  void _paintWeb(Canvas canvas, Offset c, double maxR) {
    for (int level = 1; level <= 4; level++) {
      final double r = maxR * level / 4;
      final Path path = Path();
      for (int i = 0; i < 6; i++) {
        final Offset v = _vertex(c, r, i, 1);
        i == 0 ? path.moveTo(v.dx, v.dy) : path.lineTo(v.dx, v.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(
            alpha: level.isEven ? 0.030 : 0.014,
          ),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = level == 4 ? 1.2 : 0.7
          ..color = Colors.white.withValues(alpha: level == 4 ? 0.18 : 0.08),
      );
    }
    for (int i = 0; i < 6; i++) {
      canvas.drawLine(
        c,
        _vertex(c, maxR, i, 1),
        Paint()
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.10),
      );
    }
  }

  void _paintSweep(Canvas canvas, Offset c, double maxR) {
    final double angle = sweep * 2 * math.pi - math.pi / 2;
    const int slices = 26;
    const double trail = 0.7;
    for (int j = 0; j < slices; j++) {
      final double ratio = j / slices;
      final double a = angle - (1 - ratio) * trail;
      canvas.drawLine(
        c,
        Offset(c.dx + maxR * math.cos(a), c.dy + maxR * math.sin(a)),
        Paint()
          ..strokeWidth = 1.4
          ..color = palette.core.withValues(alpha: 0.16 * ratio * ratio),
      );
    }
    canvas.drawLine(
      c,
      Offset(c.dx + maxR * math.cos(angle), c.dy + maxR * math.sin(angle)),
      Paint()
        ..strokeWidth = 1.6
        ..color = palette.spark.withValues(alpha: 0.4),
    );
  }

  void _paintPolygon(
    Canvas canvas,
    Offset c,
    double maxR,
    List<double> values, {
    required Color fill,
    required Color stroke,
    required double strokeWidth,
    required bool dashed,
  }) {
    final Path path = Path();
    for (int i = 0; i < 6; i++) {
      final double n = (values[i].clamp(6, 99)) / 100.0;
      final Offset v = _vertex(c, maxR, i, n);
      i == 0 ? path.moveTo(v.dx, v.dy) : path.lineTo(v.dx, v.dy);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = fill);

    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..color = stroke;

    if (!dashed) {
      // Layered soft strokes avoid GPU MaskFilter.blur during repaint.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 8
          ..strokeJoin = StrokeJoin.round
          ..color = stroke.withValues(alpha: 0.09),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 3.5
          ..strokeJoin = StrokeJoin.round
          ..color = stroke.withValues(alpha: 0.18),
      );
      canvas.drawPath(path, strokePaint);
      return;
    }

    for (final ui.PathMetric metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final double next = math.min(d + 6, metric.length);
        canvas.drawPath(metric.extractPath(d, next), strokePaint);
        d = next + 5;
      }
    }
  }

  void _paintVertices(Canvas canvas, Offset c, double maxR) {
    final List<double> values = stats.values;
    for (int i = 0; i < 6; i++) {
      final Color color = TalentStatPalette.color(TalentStats.keys[i]);
      final Offset v = _vertex(c, maxR, i, values[i].clamp(6, 99) / 100.0);
      canvas.drawCircle(v, 9.5, Paint()..color = color.withValues(alpha: 0.12));
      canvas.drawCircle(v, 6.5, Paint()..color = color.withValues(alpha: 0.24));
      canvas.drawCircle(v, 3.6, Paint()..color = color);
      canvas.drawCircle(v, 1.4, Paint()..color = Colors.white);
    }
  }

  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  void _paintLabels(Canvas canvas, Offset c, double maxR) {
    final List<double> values = stats.values;
    if (_labelCache.length > 96) {
      _labelCache.clear();
    }
    for (int i = 0; i < 6; i++) {
      final double angle = i * math.pi / 3 - math.pi / 2;
      final Offset anchor = Offset(
        c.dx + (maxR + 30) * math.cos(angle),
        c.dy + (maxR + 22) * math.sin(angle),
      );
      final Color color = TalentStatPalette.color(TalentStats.keys[i]);
      final String label = _labels[i];
      final String valueText = values[i].round().toString();
      final String key = '$label#$valueText#${color.toARGB32()}';
      final TextPainter tp = _labelCache.putIfAbsent(
        key,
        () => TextPainter(
          text: TextSpan(
            children: <InlineSpan>[
              TextSpan(
                text: '$label\n',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                  height: 1.3,
                ),
              ),
              TextSpan(
                text: valueText,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      tp.paint(
        canvas,
        Offset(anchor.dx - tp.width / 2, anchor.dy - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) {
    if (old.sweep != sweep ||
        old.preview != preview ||
        old.palette.core != palette.core) {
      return true;
    }
    final List<double> a = old.stats.values;
    final List<double> b = stats.values;
    for (int i = 0; i < 6; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }
}

/// Six attribute rails with inline spend buttons.
class TalentStatDeck extends StatelessWidget {
  const TalentStatDeck({
    super.key,
    required this.stats,
    required this.availablePoints,
    required this.onAllocate,
    required this.highlightKey,
    required this.palette,
  });

  final TalentStats stats;
  final int availablePoints;
  final ValueChanged<String> onAllocate;

  /// Stat touched by the currently selected talent — gets a preview accent.
  final String? highlightKey;
  final TalentPalette palette;

  @override
  Widget build(BuildContext context) {
    final List<double> values = stats.values;
    return Column(
      children: <Widget>[
        for (int i = 0; i < TalentStats.keys.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: _StatRail(
              statKey: TalentStats.keys[i],
              value: values[i],
              canSpend: availablePoints > 0 && values[i] < 99,
              highlighted: highlightKey == TalentStats.keys[i],
              onAllocate: () => onAllocate(TalentStats.keys[i]),
            ),
          ),
      ],
    );
  }
}

class _StatRail extends StatelessWidget {
  const _StatRail({
    required this.statKey,
    required this.value,
    required this.canSpend,
    required this.highlighted,
    required this.onAllocate,
  });

  final String statKey;
  final double value;
  final bool canSpend;
  final bool highlighted;
  final VoidCallback onAllocate;

  @override
  Widget build(BuildContext context) {
    final Color color = TalentStatPalette.color(statKey);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.fromLTRB(10, 7, 7, 7),
      decoration: BoxDecoration(
        color: highlighted
            ? color.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.028),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted
              ? color.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 66,
            child: Text(
              TalentStatPalette.label(statKey).toUpperCase(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: value / 99),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double v, Widget? _) =>
                    LinearProgressIndicator(
                      value: v.clamp(0.0, 1.0),
                      minHeight: 5,
                      backgroundColor: SovereignColors.progressTrack,
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                      semanticsLabel:
                          '${TalentStatPalette.label(statKey)}: ${value.round()}',
                    ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 24,
            child: Text(
              value.round().toString(),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 6),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: canSpend ? 1 : 0.18,
            child: Semantics(
              container: true,
              button: true,
              enabled: canSpend,
              label: 'Add'.tr(),
              child: InkWell(
                onTap: canSpend ? onAllocate : null,
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: color.withValues(alpha: 0.35)),
                  ),
                  child: Icon(Icons.add_rounded, size: 13, color: color),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
