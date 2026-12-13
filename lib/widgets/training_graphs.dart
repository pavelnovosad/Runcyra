import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../localization/app_strings.dart';
import '../theme/app_typography.dart';
import '../theme/app_theme.dart';

List<GraphDataPoint> downsampleGraphPoints(
  List<GraphDataPoint> data, {
  int maxPoints = 600,
}) {
  if (data.length <= maxPoints || maxPoints < 3) {
    return data;
  }

  final sampled = <GraphDataPoint>[data.first];
  final lastIndex = data.length - 1;
  final step = lastIndex / (maxPoints - 1);
  var previousIndex = 0;

  for (var i = 1; i < maxPoints - 1; i++) {
    final index = (i * step).round().clamp(1, lastIndex - 1);
    if (index == previousIndex) {
      continue;
    }
    sampled.add(data[index]);
    previousIndex = index;
  }

  if (!identical(sampled.last, data.last)) {
    sampled.add(data.last);
  }

  return sampled;
}

/// Graph data point for time-series visualization
class GraphDataPoint {
  final double x; // distance in km (or seconds if useTimeXAxis)
  final double y; // value (heart rate, pace, speed, etc.)
  final double? elevation;
  final DateTime? timestamp; // optional timestamp for scrubbing
  final int? zone; // optional zone number 1-5

  const GraphDataPoint({
    required this.x,
    required this.y,
    this.elevation,
    this.timestamp,
    this.zone,
  });
}

/// Interactive heart rate, pace, speed, or elevation graph
class TrainingGraph extends StatefulWidget {
  final List<GraphDataPoint> data;
  final String type; // 'hr', 'pace', 'speed', 'elevation'
  final double? avgValue;
  final double? maxValue;
  final double? minValue;
  final List<ZoneThreshold>? zones; // for zone coloring
  final bool isCycling; // if true, show speed (km/h) instead of pace
  final String? metricUnit;
  final int metricDecimals;
  final Color? lineColor;
  final bool
  useTimeXAxis; // NEW: use time-based X-axis when timestamps available
  final double? syncedScrubProgress;
  final ValueChanged<double?>? onScrubProgressChanged;

  const TrainingGraph({
    super.key,
    required this.data,
    required this.type,
    this.avgValue,
    this.maxValue,
    this.minValue,
    this.zones,
    this.isCycling = false,
    this.metricUnit,
    this.metricDecimals = 1,
    this.lineColor,
    this.useTimeXAxis = true,
    this.syncedScrubProgress,
    this.onScrubProgressChanged,
  });

  @override
  State<TrainingGraph> createState() => _TrainingGraphState();
}

class _TrainingGraphState extends State<TrainingGraph> {
  double? _touchX;
  GraphDataPoint? _touchedPoint;
  final TransformationController _transformController =
      TransformationController();
  late List<GraphDataPoint> _cachedDisplayData;

  @override
  void initState() {
    super.initState();
    _cachedDisplayData = downsampleGraphPoints(widget.data);
  }

  @override
  void didUpdateWidget(covariant TrainingGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _cachedDisplayData = downsampleGraphPoints(widget.data);
    }
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final displayData = _cachedDisplayData;
    if (displayData.isEmpty) {
      return const SizedBox.shrink();
    }

    final isHR = widget.type == 'hr';
    final isSpeed = widget.type == 'speed';
    final isElevation = widget.type == 'elevation';
    final isPower = widget.type == 'power';
    Color baseColor;
    if (widget.lineColor != null) {
      baseColor = widget.lineColor!;
    } else if (isElevation) {
      baseColor = Colors.green;
    } else if (isSpeed) {
      baseColor = Colors.orange;
    } else if (isHR) {
      baseColor = Colors.red;
    } else if (isPower) {
      baseColor = Colors.purple;
    } else {
      baseColor = Colors.blue;
    }

    // Calculate min/max
    double minY = displayData.map((p) => p.y).reduce(math.min);
    double maxY = displayData.map((p) => p.y).reduce(math.max);
    double minX = displayData.first.x;
    double maxX = displayData.last.x;

    // Add padding to range
    final yRange = maxY - minY;
    if (yRange == 0) {
      minY = minY * 0.9;
      maxY = maxY * 1.1;
    } else {
      minY = minY - yRange * 0.1;
      maxY = maxY + yRange * 0.1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Interactive graph with zoom/pan
        InteractiveViewer(
          transformationController: _transformController,
          minScale: 1.0,
          maxScale: 5.0,
          boundaryMargin: const EdgeInsets.all(10),
          child: GestureDetector(
            onPanStart: (details) =>
                _handleTouch(details.localPosition, context),
            onPanUpdate: (details) =>
                _handleTouch(details.localPosition, context),
            onPanEnd: (_) => _clearTouch(),
            onLongPressStart: (details) =>
                _handleTouch(details.localPosition, context),
            onLongPressMoveUpdate: (details) =>
                _handleTouch(details.localPosition, context),
            onLongPressEnd: (_) => _clearTouch(),
            child: SizedBox(
              height: 120,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scrub = widget.syncedScrubProgress;
                  final effectiveTouchX =
                      _touchX ??
                      (scrub != null
                          ? scrub.clamp(0.0, 1.0) * constraints.maxWidth
                          : null);
                  final effectiveTouchedPoint =
                      _touchedPoint ??
                      (scrub != null
                          ? _pointForNormalizedProgress(scrub)
                          : null);
                  return Stack(
                    children: [
                      CustomPaint(
                        size: const Size(double.infinity, 120),
                        painter: _GraphPainter(
                          data: displayData,
                          minX: minX,
                          maxX: maxX,
                          minY: minY,
                          maxY: maxY,
                          color: baseColor,
                          avgY: widget.avgValue,
                          zones: widget.zones,
                          touchX: effectiveTouchX,
                          type: widget.type,
                          isCycling: widget.isCycling,
                          useTimeXAxis: widget.useTimeXAxis,
                        ),
                      ),
                      // Tooltip overlay
                      if (effectiveTouchedPoint != null &&
                          effectiveTouchX != null)
                        Positioned(
                          left: (effectiveTouchX - 60).clamp(
                            0,
                            double.infinity,
                          ),
                          top: 0,
                          child: _buildTooltip(
                            baseColor,
                            isElevation,
                            isSpeed,
                            isHR,
                            effectiveTouchedPoint,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),

        // X-axis labels
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0 km'.tr(),
                style: TextStyle(fontSize: 9, color: Colors.grey[500]),
              ),
              Text(
                '${maxX.toStringAsFixed(1)} km',
                style: TextStyle(fontSize: 9, color: Colors.grey[500]),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Stats row BELOW graph
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.avgValue != null) ...[
              _buildMetricStat(
                'Avg',
                _formatMetricValue(
                  widget.avgValue!,
                  isSpeed,
                  isElevation,
                  widget.type == 'power',
                ),
                _formatMetricUnit(isSpeed, isElevation, widget.type == 'power'),
              ),
              const SizedBox(width: 24),
            ],
            if (widget.maxValue != null)
              _buildMetricStat(
                'Max',
                _formatMetricValue(
                  widget.maxValue!,
                  isSpeed,
                  isElevation,
                  widget.type == 'power',
                ),
                _formatMetricUnit(isSpeed, isElevation, widget.type == 'power'),
              ),
            if (widget.minValue != null && (isElevation)) ...[
              const SizedBox(width: 24),
              _buildMetricStat('Min', '${widget.minValue!.toInt()}', 'm'),
            ],
          ],
        ),
      ],
    );
  }

  String _formatMetricValue(
    double value,
    bool isSpeed,
    bool isElevation,
    bool isPower,
  ) {
    if (isPower) return value.toInt().toString();
    if (widget.type == 'hr') return value.toInt().toString();
    if (isSpeed || widget.isCycling) return value.toStringAsFixed(1);
    if (isElevation) return value.toStringAsFixed(0);
    if (widget.metricUnit != null) {
      return value.toStringAsFixed(widget.metricDecimals);
    }
    return _formatPace(value);
  }

  String _formatMetricUnit(bool isSpeed, bool isElevation, bool isPower) {
    if (isPower) return 'W';
    if (widget.type == 'hr') return 'bpm';
    if (isSpeed || widget.isCycling) return 'km/h';
    if (isElevation) return 'm';
    if (widget.metricUnit != null) return widget.metricUnit!;
    return '/km';
  }

  Widget _buildMetricStat(String label, String value, String unit) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: AppType.eyebrow(color: AppTheme.shellMuted),
        ),
        const SizedBox(height: 3),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: AppType.metricMedium(color: Colors.white),
              ),
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit'.tr(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.shellMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  GraphDataPoint? _pointForNormalizedProgress(double progress) {
    final displayData = _cachedDisplayData;
    if (displayData.isEmpty) return null;
    final clamped = progress.clamp(0.0, 1.0);
    final minX = displayData.first.x;
    final maxX = displayData.last.x;
    final dataX = minX + (maxX - minX) * clamped;
    GraphDataPoint? closest;
    double minDist = double.infinity;
    for (final point in displayData) {
      final dist = (point.x - dataX).abs();
      if (dist < minDist) {
        minDist = dist;
        closest = point;
      }
    }
    return closest;
  }

  void _handleTouch(Offset localPosition, BuildContext context) {
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null || box.size.width <= 0) return;

    final width = box.size.width;
    final touchX = localPosition.dx.clamp(0.0, width);

    final displayData = _cachedDisplayData;
    if (displayData.isEmpty) return;

    final normalizedX = (touchX / width).clamp(0.0, 1.0).toDouble();
    final closest = _pointForNormalizedProgress(normalizedX);

    final previousTouchX = _touchX;
    if (closest == _touchedPoint &&
        previousTouchX != null &&
        (previousTouchX - touchX).abs() < 8) {
      return;
    }

    setState(() {
      _touchX = touchX.toDouble();
      _touchedPoint = closest;
    });
    widget.onScrubProgressChanged?.call(normalizedX);
  }

  void _clearTouch() {
    if (_touchX == null && _touchedPoint == null) {
      widget.onScrubProgressChanged?.call(null);
      return;
    }
    setState(() {
      _touchX = null;
      _touchedPoint = null;
    });
    widget.onScrubProgressChanged?.call(null);
  }

  Widget _buildTooltip(
    Color color,
    bool isElevation,
    bool isSpeed,
    bool isHR,
    GraphDataPoint? point,
  ) {
    if (point == null) return const SizedBox.shrink();

    String valueStr;
    if (isElevation) {
      valueStr = '${point.y.toStringAsFixed(0)}m';
    } else if (isHR) {
      valueStr = '${point.y.toInt()} bpm';
    } else if (widget.type == 'power') {
      valueStr = '${point.y.toInt()} W';
    } else if (isSpeed || widget.isCycling) {
      valueStr = '${point.y.toStringAsFixed(1)} km/h';
    } else if (widget.metricUnit != null) {
      valueStr =
          '${point.y.toStringAsFixed(widget.metricDecimals)} ${widget.metricUnit!}';
    } else {
      valueStr = '${_formatPace(point.y)} /km';
    }

    String xLabel = widget.useTimeXAxis && point.timestamp != null
        ? '${point.timestamp!.hour.toString().padLeft(2, '0')}:${point.timestamp!.minute.toString().padLeft(2, '0')}:${point.timestamp!.second.toString().padLeft(2, '0')}'
        : '${point.x.toStringAsFixed(2)} km';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            xLabel,
            style: const TextStyle(color: Colors.white, fontSize: 10),
          ),
          const SizedBox(height: 2),
          Text(
            valueStr,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  String _formatPace(double secondsPerKm) {
    final mins = (secondsPerKm / 60).floor();
    final secs = (secondsPerKm % 60).round();
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}

class _GraphPainter extends CustomPainter {
  final List<GraphDataPoint> data;
  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final Color color;
  final double? avgY;
  final List<ZoneThreshold>? zones;
  final double? touchX;
  final String type;
  final bool isCycling;
  final bool useTimeXAxis;

  _GraphPainter({
    required this.data,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.color,
    this.avgY,
    this.zones,
    this.touchX,
    required this.type,
    required this.isCycling,
    required this.useTimeXAxis,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final xScale = size.width / (maxX - minX);
    final yScale = size.height / (maxY - minY);

    double getCalculatedY(double pointY) {
      if (type == 'pace') {
        return size.height - (maxY - pointY) * yScale;
      }
      return size.height - (pointY - minY) * yScale;
    }

    // Draw zone backgrounds if present
    if (zones != null && type == 'hr') {
      _drawZones(canvas, size, yScale);
    }

    // Draw average line
    if (avgY != null) {
      final avgYPos = getCalculatedY(avgY!);
      final avgPaint = Paint()
        ..color = color.withValues(alpha: 0.4)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;

      canvas.drawLine(
        Offset(0, avgYPos),
        Offset(size.width, avgYPos),
        avgPaint,
      );
    }

    // Draw gradient fill
    final fillPath = Path();
    fillPath.moveTo(0, size.height);

    for (int i = 0; i < data.length; i++) {
      final point = data[i];
      final x = (point.x - minX) * xScale;
      final y = getCalculatedY(point.y);

      if (i == 0) {
        fillPath.lineTo(x, y);
      } else {
        // Use quadratic bezier for smoother curve
        final prevPoint = data[i - 1];
        final prevX = (prevPoint.x - minX) * xScale;
        final prevY = getCalculatedY(prevPoint.y);
        final midX = (prevX + x) / 2;
        final midY = (prevY + y) / 2;
        fillPath.quadraticBezierTo(prevX, prevY, midX, midY);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0.05)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    // Draw line
    final linePath = Path();
    for (int i = 0; i < data.length; i++) {
      final point = data[i];
      final x = (point.x - minX) * xScale;
      final y = getCalculatedY(point.y);

      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        final prevPoint = data[i - 1];
        final prevX = (prevPoint.x - minX) * xScale;
        final prevY = getCalculatedY(prevPoint.y);
        final midX = (prevX + x) / 2;
        final midY = (prevY + y) / 2;
        linePath.quadraticBezierTo(prevX, prevY, midX, midY);
      }
    }

    // Layered glow paints for realistic laser glow
    final glowPaint1 = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..strokeWidth = 9.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final glowPaint2 = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..strokeWidth = 5.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(linePath, glowPaint1);
    canvas.drawPath(linePath, glowPaint2);
    canvas.drawPath(linePath, linePaint);

    // Draw touch indicator
    if (touchX != null) {
      final touchPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..strokeWidth = 1.2;

      canvas.drawLine(
        Offset(touchX!, 0),
        Offset(touchX!, size.height),
        touchPaint,
      );

      // Find the closest data point
      if (data.isNotEmpty) {
        double minX = data.first.x;
        double maxX = data.last.x;
        final normalizedX = touchX! / size.width;
        final dataX = minX + (maxX - minX) * normalizedX;

        GraphDataPoint? closest;
        double minDist = double.infinity;
        for (final point in data) {
          final dist = (point.x - dataX).abs();
          if (dist < minDist) {
            minDist = dist;
            closest = point;
          }
        }

        if (closest != null) {
          final dotX = (closest.x - minX) * xScale;
          final dotY = getCalculatedY(closest.y);

          // Glowing halo
          final haloPaint = Paint()
            ..color = color.withValues(alpha: 0.35)
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(dotX, dotY), 12.0, haloPaint);

          // Outer circle (white border)
          final outerPaint = Paint()
            ..color = Colors.white
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(dotX, dotY), 7.0, outerPaint);

          // Inner circle (colored)
          final innerPaint = Paint()
            ..color = color
            ..style = PaintingStyle.fill;
          canvas.drawCircle(Offset(dotX, dotY), 4.0, innerPaint);
        }
      }
    }
  }

  void _drawZones(Canvas canvas, Size size, double yScale) {
    if (zones == null) return;

    final reversedZones = zones!.reversed.toList();
    for (final zone in reversedZones) {
      // Invert zones visually if it's pace
      final topY = type == 'pace'
          ? size.height - (maxY - zone.minValue) * yScale
          : size.height - (zone.maxValue - minY) * yScale;
      final bottomY = type == 'pace'
          ? size.height - (maxY - zone.maxValue) * yScale
          : size.height - (zone.minValue - minY) * yScale;

      final zonePaint = Paint()
        ..color = zone.color.withValues(alpha: 0.1)
        ..style = PaintingStyle.fill;

      canvas.drawRect(
        Rect.fromLTRB(
          0,
          topY.clamp(0, size.height),
          size.width,
          bottomY.clamp(0, size.height),
        ),
        zonePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.avgY != avgY ||
        oldDelegate.touchX != touchX ||
        oldDelegate.zones != zones;
  }
}

class ZoneThreshold {
  final int zone;
  final double minValue;
  final double maxValue;
  final Color color;
  final String label;

  const ZoneThreshold({
    required this.zone,
    required this.minValue,
    required this.maxValue,
    required this.color,
    required this.label,
  });
}
