import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/gene_locus.dart';
import '../../localization/app_strings.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Radial overview of the whole genome: one arc per locus, filled by level,
/// with total expression in the middle.
///
/// The lab previously showed five separate progress bars and no sense of the
/// genome as a whole; this is the one glance that answers "how far am I?".
class GenomeRing extends StatelessWidget {
  const GenomeRing({
    super.key,
    required this.loci,
    required this.levels,
    required this.ambient,
    this.selectedId,
    this.onSelect,
  });

  final List<GeneLocus> loci;
  final Map<String, int> levels;
  final Animation<double> ambient;
  final String? selectedId;
  final ValueChanged<GeneLocus>? onSelect;

  int get _totalLevels =>
      loci.fold(0, (int sum, GeneLocus l) => sum + (levels[l.id] ?? 1));

  int get _maxLevels =>
      loci.fold(0, (int sum, GeneLocus l) => sum + l.maxLevel);

  double get _expression => _maxLevels == 0 ? 0 : _totalLevels / _maxLevels;

  @override
  Widget build(BuildContext context) {
    // The ring is one figure, not a pile of labels: its painted text is hidden
    // from assistive tech and replaced by a single spoken summary.
    final VoidCallback? activate = onSelect == null || loci.isEmpty
        ? null
        : () {
            final idx = loci.indexWhere((GeneLocus l) => l.id == selectedId);
            final next = loci[(idx + 1) % loci.length];
            onSelect!(next);
          };
    return Semantics(
      container: true,
      button: activate != null,
      image: activate == null,
      label: _semanticLabel(),
      onTap: activate,
      child: ExcludeSemantics(child: _buildRing(context)),
    );
  }

  Widget _buildRing(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double side = math.min(
          constraints.maxWidth,
          constraints.maxHeight,
        );
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: Semantics(
              image: onSelect == null,
              label: onSelect == null ? _semanticLabel() : null,
              child: CyraFocusableTap(
                semanticLabel: _semanticLabel(),
                onTap: onSelect == null || loci.isEmpty
                    ? null
                    : () {
                        final idx = loci.indexWhere(
                          (GeneLocus l) => l.id == selectedId,
                        );
                        final next = loci[(idx + 1) % loci.length];
                        onSelect!(next);
                      },
                child: GestureDetector(
                  onTapUp: onSelect == null
                      ? null
                      : (TapUpDetails details) =>
                            _handleTap(details, Size(side, side)),
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: ambient,
                      builder: (BuildContext context, Widget? child) =>
                          CustomPaint(
                            painter: _GenomeRingPainter(
                              loci: loci,
                              levels: levels,
                              t: ambient.value,
                              selectedId: selectedId,
                            ),
                            child: child,
                          ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'EXPRESE'.tr(),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 8,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.8,
                              ),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(end: _expression * 100),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder:
                                  (BuildContext context, double v, Widget? _) =>
                                      Text(
                                        '${v.round()}%',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                          height: 1.05,
                                        ),
                                      ),
                            ),
                            Text(
                              '$_totalLevels / $_maxLevels úrovní',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The ring is pure painting; this is what a screen reader reads instead.
  String _semanticLabel() {
    final StringBuffer buffer = StringBuffer(
      'Mapa genomu. Celková exprese ${(_expression * 100).round()} procent, ',
    )..write('$_totalLevels z $_maxLevels úrovní. ');
    for (final GeneLocus locus in loci) {
      buffer.write(
        '${locus.symbol} úroveň ${levels[locus.id] ?? 1} '
        'z ${locus.maxLevel}. ',
      );
    }
    return buffer.toString();
  }

  /// Maps a tap to the locus whose arc it fell on.
  void _handleTap(TapUpDetails details, Size size) {
    final Offset centre = size.center(Offset.zero);
    final Offset local = details.localPosition - centre;
    if (local.distance < size.shortestSide * 0.30) return;
    double angle = math.atan2(local.dy, local.dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    final int index = (angle / (2 * math.pi) * loci.length).floor().clamp(
      0,
      loci.length - 1,
    );
    onSelect?.call(loci[index]);
  }
}

class _GenomeRingPainter extends CustomPainter {
  static const int _maxSymbolCacheEntries = 32;
  static final Map<String, TextPainter> _symbolCache = <String, TextPainter>{};

  static TextPainter _getCachedSymbol(String symbol, Color color) {
    final key = '$symbol|${color.toARGB32()}';
    final cached = _symbolCache[key];
    if (cached != null) return cached;
    if (_symbolCache.length >= _maxSymbolCacheEntries) {
      _symbolCache.remove(_symbolCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _symbolCache[key] = tp;
    return tp;
  }

  _GenomeRingPainter({
    required this.loci,
    required this.levels,
    required this.t,
    required this.selectedId,
  });

  final List<GeneLocus> loci;
  final Map<String, int> levels;
  final double t;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double outer = size.shortestSide / 2 - 6;
    final double inner = outer * 0.62;
    final double pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
    final double slice = 2 * math.pi / loci.length;
    const double gap = 0.055;

    for (int i = 0; i < loci.length; i++) {
      final GeneLocus locus = loci[i];
      final int level = levels[locus.id] ?? 1;
      final double start = -math.pi / 2 + i * slice + gap / 2;
      final double sweep = slice - gap;
      final bool selected = selectedId == locus.id;

      // Track.
      _arc(
        canvas,
        c,
        (outer + inner) / 2,
        outer - inner,
        start,
        sweep,
        Colors.white.withValues(alpha: 0.04),
      );

      // Expression fill.
      final double fill = locus.completion(level);
      if (fill > 0) {
        _arc(
          canvas,
          c,
          (outer + inner) / 2,
          outer - inner,
          start,
          sweep * fill,
          locus.color.withValues(alpha: selected ? 0.95 : 0.75),
          glow: locus.color.withValues(alpha: 0.35 + 0.25 * pulse),
        );
      }

      // Level ticks along the arc.
      for (int step = 1; step < locus.maxLevel; step++) {
        final double a = start + sweep * step / locus.maxLevel;
        canvas.drawLine(
          Offset(c.dx + inner * math.cos(a), c.dy + inner * math.sin(a)),
          Offset(c.dx + outer * math.cos(a), c.dy + outer * math.sin(a)),
          Paint()
            ..strokeWidth = 1
            ..color = const Color(0xFF04070E).withValues(alpha: 0.8),
        );
      }

      // Symbol label riding just outside its arc.
      final double mid = start + sweep / 2;
      final Color labelColor = selected
          ? Colors.white
          : locus.color.withValues(alpha: 0.8);
      final TextPainter tp = _getCachedSymbol(locus.symbol, labelColor);
      final Offset anchor = Offset(
        c.dx + (outer + 12) * math.cos(mid),
        c.dy + (outer + 12) * math.sin(mid),
      );
      tp.paint(canvas, anchor - Offset(tp.width / 2, tp.height / 2));
    }

    // Rotating scanner sweep — the lab is always reading the genome.
    final double scan = -math.pi / 2 + t * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: (outer + inner) / 2),
      scan,
      0.35,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - inner
        ..shader = SweepGradient(
          startAngle: scan,
          endAngle: scan + 0.35,
          colors: <Color>[
            Colors.white.withValues(alpha: 0.14),
            Colors.transparent,
          ],
          transform: GradientRotation(scan),
        ).createShader(Rect.fromCircle(center: c, radius: outer)),
    );

    canvas.drawCircle(
      c,
      inner - 6,
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      c,
      inner - 6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.08),
    );
  }

  void _arc(
    Canvas canvas,
    Offset c,
    double radius,
    double width,
    double start,
    double sweep,
    Color color, {
    Color? glow,
  }) {
    if (sweep <= 0) return;
    if (glow != null) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius),
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 6
          ..color = glow.withValues(alpha: glow.a * 0.45),
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius),
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 2.5
          ..color = glow.withValues(alpha: glow.a * 0.65),
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: radius),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _GenomeRingPainter old) =>
      old.t != t ||
      old.selectedId != selectedId ||
      !mapEquals(old.levels, levels);

  static bool mapEquals(Map<String, int> a, Map<String, int> b) {
    if (a.length != b.length) return false;
    for (final MapEntry<String, int> e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }
}
