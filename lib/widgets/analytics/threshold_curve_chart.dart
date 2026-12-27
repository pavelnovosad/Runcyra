import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/analytics/ventilatory_threshold_engine_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../common/accessible_visual_encoding.dart';

/// Minimalist Apple/OLED vector chart visualizing Minute Ventilation (VE), Heart Rate (HR),
/// and Substrate Combustion across speeds with interactive touch scrubbing and vertical threshold guides.
class ThresholdCurveChart extends StatefulWidget {
  final VentilatoryThresholdProfile profile;
  final double height;
  final ValueChanged<MetabolicDataPoint>? onScrubUpdate;

  const ThresholdCurveChart({
    super.key,
    required this.profile,
    this.height = 280,
    this.onScrubUpdate,
  });

  @override
  State<ThresholdCurveChart> createState() => _ThresholdCurveChartState();
}

class _ThresholdCurveChartState extends State<ThresholdCurveChart> {
  MetabolicDataPoint? _activePoint;
  double? _scrubFraction; // 0.0 to 1.0 along x-axis
  bool _isInteracting = false;
  bool _chartFocused = false;

  static const Color _vt1Cyan = Color(0xFF00D2FF);
  static const Color _vt2Coral = Color(0xFFFF3B30);
  static const Color _fatGold = Color(0xFFFFB800);
  static const Color _choRuby = Color(0xFFFF453A);
  static const Color _bgCard = Color(0xFF10131B);

  @override
  void initState() {
    super.initState();
    // Default scrubber on VT1
    _selectPointClosestToSpeed(widget.profile.vt1.speedKmh);
  }

  void _selectPointClosestToSpeed(double speedKmh) {
    final points = widget.profile.fittedCurve;
    if (points.isEmpty) return;

    MetabolicDataPoint closest = points.first;
    double minDiff = double.infinity;
    for (final p in points) {
      final diff = (p.speedKmh - speedKmh).abs();
      if (diff < minDiff) {
        minDiff = diff;
        closest = p;
      }
    }

    final speedMin = points.first.speedKmh;
    final speedMax = points.last.speedKmh;
    final fraction = (speedMax - speedMin) > 0.01
        ? ((closest.speedKmh - speedMin) / (speedMax - speedMin)).clamp(
            0.0,
            1.0,
          )
        : 0.5;

    setState(() {
      _activePoint = closest;
      _scrubFraction = fraction;
    });
    widget.onScrubUpdate?.call(closest);
  }

  void _handleTouch(Offset localPosition, double chartWidth) {
    if (chartWidth <= 0 || widget.profile.fittedCurve.isEmpty) return;
    const leftMargin = 38.0;
    const rightMargin = 20.0;
    final plotWidth = chartWidth - leftMargin - rightMargin;
    if (plotWidth <= 0) return;

    final xRelative = (localPosition.dx - leftMargin).clamp(0.0, plotWidth);
    final fraction = xRelative / plotWidth;

    final points = widget.profile.fittedCurve;
    final speedMin = points.first.speedKmh;
    final speedMax = points.last.speedKmh;
    final targetSpeed = speedMin + (fraction * (speedMax - speedMin));

    _selectPointClosestToSpeed(targetSpeed);
  }

  @override
  Widget build(BuildContext context) {
    final active = _activePoint ?? widget.profile.fittedCurve.first;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              children: [
                _buildTopScrubberTooltip(active),
                Expanded(
                  child: FocusableActionDetector(
                    onShowFocusHighlight: (focused) {
                      if (_chartFocused != focused && mounted) {
                        setState(() => _chartFocused = focused);
                      }
                    },
                    shortcuts: const <ShortcutActivator, Intent>{
                      SingleActivator(LogicalKeyboardKey.arrowLeft):
                          DirectionalFocusIntent(TraversalDirection.left),
                      SingleActivator(LogicalKeyboardKey.arrowRight):
                          DirectionalFocusIntent(TraversalDirection.right),
                    },
                    actions: <Type, Action<Intent>>{
                      DirectionalFocusIntent:
                          CallbackAction<DirectionalFocusIntent>(
                            onInvoke: (intent) {
                              final cur = _scrubFraction ?? 0.5;
                              final step =
                                  intent.direction == TraversalDirection.right
                                  ? 0.05
                                  : -0.05;
                              final next = (cur + step).clamp(0.0, 1.0);
                              final plotWidth =
                                  constraints.maxWidth - 38.0 - 20.0;
                              _handleTouch(
                                Offset(38.0 + next * plotWidth, 0),
                                constraints.maxWidth,
                              );
                              return null;
                            },
                          ),
                    },
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: _chartFocused
                            ? Border.all(
                                color: const Color(0xFF4DA3FF),
                                width: 2.5,
                              )
                            : null,
                      ),
                      child: GestureDetector(
                        onHorizontalDragStart: (details) {
                          setState(() => _isInteracting = true);
                          _handleTouch(
                            details.localPosition,
                            constraints.maxWidth,
                          );
                        },
                        onHorizontalDragUpdate: (details) {
                          _handleTouch(
                            details.localPosition,
                            constraints.maxWidth,
                          );
                        },
                        onHorizontalDragEnd: (_) {
                          setState(() => _isInteracting = false);
                        },
                        onTapUp: (details) {
                          _handleTouch(
                            details.localPosition,
                            constraints.maxWidth,
                          );
                          setState(() => _isInteracting = false);
                        },
                        onTapCancel: () {
                          setState(() => _isInteracting = false);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label: 'Lactate threshold curve chart',
                            child: CustomPaint(
                              size: Size(constraints.maxWidth, double.infinity),
                              painter: _ThresholdCurveChartPainter(
                                profile: widget.profile,
                                activePoint: active,
                                scrubFraction: _scrubFraction ?? 0.5,
                                isInteracting: _isInteracting,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _buildLegendBar(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopScrubberTooltip(MetabolicDataPoint point) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Pace and Speed
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    point.paceMinPerKm,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '(${UnitPreferencesService.instance.formatSpeed(point.speedKmh, decimals: 1)})',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Tep: ${point.heartRateBpm.round()} bpm • VE: ${point.minuteVentilationLmin.toStringAsFixed(1)} L/min',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 10.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          // Substrate oxidation dynamic readout
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 7, color: _fatGold),
                    const SizedBox(width: 4),
                    Text(
                      'Tuky: ${point.fatOxidationGramsPerHour.toStringAsFixed(0)} g/h (${point.fatPercent.round()}%)',
                      style: const TextStyle(
                        color: _fatGold,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 7, color: _choRuby),
                    const SizedBox(width: 4),
                    Text(
                      'Sacharidy: ${point.choOxidationGramsPerHour.toStringAsFixed(0)} g/h (${point.choPercent.round()}%)',
                      style: const TextStyle(
                        color: _choRuby,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AccessibleMultiSeriesLegend(
            swatchMode: AccessibleLegendSwatchMode.stroke,
            spacing: 12,
            swatchWidth: 16,
            textStyle: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 10,
            ),
            entries: [
              AccessibleLegendEntry(
                label: 'Ventilace VE',
                style: AccessibleChartSeriesStyle.forIndex(
                  0,
                  color: Colors.white,
                  strokeWidth: 1.5,
                ),
              ),
              AccessibleLegendEntry(
                label: 'Srdeční tep',
                style: AccessibleChartSeriesStyle.forIndex(
                  1,
                  color: const Color(0xFFFF9500),
                  strokeWidth: 1.5,
                ),
              ),
            ],
          ),
          Row(
            children: [
              _buildThresholdLegendPill(
                'VT1: ${widget.profile.vt1.paceMinPerKm}',
                _vt1Cyan,
              ),
              const SizedBox(width: 8),
              _buildThresholdLegendPill(
                'VT2: ${widget.profile.vt2.paceMinPerKm}',
                _vt2Coral,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThresholdLegendPill(String title, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ThresholdCurveChartPainter extends CustomPainter {
  final VentilatoryThresholdProfile profile;
  final MetabolicDataPoint activePoint;
  final double scrubFraction;
  final bool isInteracting;

  _ThresholdCurveChartPainter({
    required this.profile,
    required this.activePoint,
    required this.scrubFraction,
    required this.isInteracting,
  });

  static const Color _vt1Cyan = Color(0xFF00D2FF);
  static const Color _vt2Coral = Color(0xFFFF3B30);
  static const Color _hrOrange = Color(0xFFFF9500);

  @override
  void paint(Canvas canvas, Size size) {
    final points = profile.fittedCurve;
    if (points.length < 2) return;

    const leftMargin = 38.0;
    const rightMargin = 20.0;
    const topMargin = 16.0;
    const bottomMargin = 24.0;

    final plotWidth = size.width - leftMargin - rightMargin;
    final plotHeight = size.height - topMargin - bottomMargin;

    if (plotWidth <= 0 || plotHeight <= 0) return;

    final minSpeed = points.first.speedKmh;
    final maxSpeed = points.last.speedKmh;

    double maxVe = 10.0;
    double maxHr = 120.0;
    double minHr = 80.0;
    for (final p in points) {
      if (p.minuteVentilationLmin > maxVe) maxVe = p.minuteVentilationLmin;
      if (p.heartRateBpm > maxHr) maxHr = p.heartRateBpm;
      if (p.heartRateBpm < minHr) minHr = p.heartRateBpm;
    }
    maxVe = (maxVe * 1.15).ceilToDouble();
    maxHr = (maxHr * 1.05).ceilToDouble();
    minHr = (minHr * 0.95).floorToDouble();

    double mapX(double speed) {
      return leftMargin +
          ((speed - minSpeed) / (maxSpeed - minSpeed)) * plotWidth;
    }

    double mapYVe(double ve) {
      return topMargin + plotHeight - (ve / maxVe) * plotHeight;
    }

    double mapYHr(double hr) {
      final range = math.max(10.0, maxHr - minHr);
      return topMargin + plotHeight - ((hr - minHr) / range) * plotHeight;
    }

    // 1. Draw subtle horizontal grid lines (VE axis)
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1.0;

    final axisLabelStyle = TextStyle(
      color: Colors.white.withValues(alpha: 0.3),
      fontSize: 9,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    for (int step = 0; step <= 3; step++) {
      final veVal = (maxVe * (step / 3.0)).round();
      final y = mapYVe(veVal.toDouble());
      canvas.drawLine(
        Offset(leftMargin, y),
        Offset(size.width - rightMargin, y),
        gridPaint,
      );

      // Label on left Y-axis (cached)
      final textPainter = _cachedTextPainter('$veVal', axisLabelStyle);
      textPainter.paint(
        canvas,
        Offset(
          leftMargin - textPainter.width - 6,
          y - (textPainter.height / 2),
        ),
      );
    }

    // 2. Build paths for Ventilation (VE) and Heart Rate (HR)
    final vePath = Path();
    final veAreaPath = Path();
    final hrPath = Path();

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final x = mapX(p.speedKmh);
      final yVe = mapYVe(p.minuteVentilationLmin);
      final yHr = mapYHr(p.heartRateBpm);

      if (i == 0) {
        vePath.moveTo(x, yVe);
        veAreaPath.moveTo(x, topMargin + plotHeight);
        veAreaPath.lineTo(x, yVe);
        hrPath.moveTo(x, yHr);
      } else {
        vePath.lineTo(x, yVe);
        veAreaPath.lineTo(x, yVe);
        hrPath.lineTo(x, yHr);
      }
    }

    veAreaPath.lineTo(mapX(points.last.speedKmh), topMargin + plotHeight);
    veAreaPath.close();

    // Fill under VE with cached soft cyan/white gradient
    final areaPaint = Paint()
      ..shader = _areaShaderFor(
        Rect.fromLTWH(leftMargin, topMargin, plotWidth, plotHeight),
      )
      ..style = PaintingStyle.fill;
    canvas.drawPath(veAreaPath, areaPaint);

    final veStyle = AccessibleChartSeriesStyle.forIndex(
      0,
      color: Colors.white,
      strokeWidth: 1.5,
    );
    final hrStyle = AccessibleChartSeriesStyle.forIndex(
      1,
      color: _hrOrange.withValues(alpha: 0.85),
      strokeWidth: 1.5,
    );

    // Draw Heart Rate line (dashed orange, WCAG 2.2 SC 1.4.1)
    final hrPaint = Paint()
      ..color = hrStyle.color
      ..strokeWidth = hrStyle.strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    hrStyle.drawPath(canvas, hrPath, hrPaint);

    // Draw Minute Ventilation line (solid white, WCAG 2.2 SC 1.4.1)
    final vePaint = Paint()
      ..color = veStyle.color
      ..strokeWidth = veStyle.strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    veStyle.drawPath(canvas, vePath, vePaint);

    // 3. Draw Vertical Threshold Guide Lines (VT1 Cyan & VT2 Coral)
    _drawVerticalThresholdGuide(
      canvas: canvas,
      x: mapX(profile.vt1.speedKmh),
      topY: topMargin,
      bottomY: topMargin + plotHeight,
      color: _vt1Cyan,
      label: 'VT1',
    );

    _drawVerticalThresholdGuide(
      canvas: canvas,
      x: mapX(profile.vt2.speedKmh),
      topY: topMargin,
      bottomY: topMargin + plotHeight,
      color: _vt2Coral,
      label: 'VT2',
    );

    // 4. Draw Interactive Scrubber Cursor Line & Glowing Landmark Dot
    final scrubX = leftMargin + (scrubFraction * plotWidth);
    final scrubYVe = mapYVe(activePoint.minuteVentilationLmin);

    // Vertical cursor line
    final cursorPaint = Paint()
      ..color = Colors.white.withValues(alpha: isInteracting ? 0.9 : 0.4)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(scrubX, topMargin),
      Offset(scrubX, topMargin + plotHeight),
      cursorPaint,
    );

    // Outer glow halo (layered translucent circles, zero MaskFilter.blur)
    canvas.drawCircle(
      Offset(scrubX, scrubYVe),
      10.5,
      Paint()..color = _vt1Cyan.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      Offset(scrubX, scrubYVe),
      7.0,
      Paint()..color = _vt1Cyan.withValues(alpha: 0.24),
    );

    // Inner bright cursor point
    canvas.drawCircle(
      Offset(scrubX, scrubYVe),
      3.5,
      Paint()..color = Colors.white,
    );
  }

  void _drawVerticalThresholdGuide({
    required Canvas canvas,
    required double x,
    required double topY,
    required double bottomY,
    required Color color,
    required String label,
  }) {
    final dashPaint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.5;

    // Draw dashed vertical line
    const dashHeight = 4.0;
    const dashSpace = 3.0;
    double currentY = topY;
    while (currentY < bottomY) {
      canvas.drawLine(
        Offset(x, currentY),
        Offset(x, math.min(currentY + dashHeight, bottomY)),
        dashPaint,
      );
      currentY += dashHeight + dashSpace;
    }

    // Top guide pill
    final pillRect = Rect.fromCenter(
      center: Offset(x, topY + 6),
      width: 24,
      height: 12,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(4)),
      Paint()..color = color,
    );

    final tp = _cachedTextPainter(
      label,
      const TextStyle(
        color: Colors.black,
        fontSize: 8.5,
        fontWeight: FontWeight.w900,
      ),
    );
    tp.paint(canvas, Offset(x - (tp.width / 2), topY + 6 - (tp.height / 2)));
  }

  static final Map<String, TextPainter> _textPainterCache =
      <String, TextPainter>{};
  static Rect? _cachedAreaRect;
  static Shader? _cachedAreaShader;

  static TextPainter _cachedTextPainter(String text, TextStyle style) {
    final key =
        '$text|${style.color?.toARGB32()}|${style.fontSize}|${style.fontWeight?.value}';
    final existing = _textPainterCache[key];
    if (existing != null) return existing;
    if (_textPainterCache.length > 96) {
      _textPainterCache.clear();
    }
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    _textPainterCache[key] = tp;
    return tp;
  }

  static Shader _areaShaderFor(Rect rect) {
    if (_cachedAreaShader == null || _cachedAreaRect != rect) {
      _cachedAreaRect = rect;
      _cachedAreaShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _vt1Cyan.withValues(alpha: 0.16),
          _vt1Cyan.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    }
    return _cachedAreaShader!;
  }

  @override
  bool shouldRepaint(covariant _ThresholdCurveChartPainter oldDelegate) {
    return oldDelegate.scrubFraction != scrubFraction ||
        oldDelegate.isInteracting != isInteracting ||
        oldDelegate.activePoint != activePoint ||
        oldDelegate.profile != profile;
  }
}
