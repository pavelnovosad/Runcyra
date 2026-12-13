import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../localization/app_strings.dart';

/// Interactive elevation profile chart with real data support
class ElevationChart extends StatefulWidget {
  final double? elevationGain;
  final double? minElevation;
  final double? maxElevation;
  final double? distance;
  final List<double>? elevationBySecond;
  final List<DateTime>? timestamps;
  final bool isInverted; // Useful for pace (higher value = lower in graph)
  final VoidCallback? onFullscreen;
  final double? syncedScrubProgress;
  final ValueChanged<double?>? onScrubProgressChanged;

  const ElevationChart({
    super.key,
    this.elevationGain,
    this.minElevation,
    this.maxElevation,
    this.distance,
    this.elevationBySecond,
    this.timestamps,
    this.isInverted = false,
    this.onFullscreen,
    this.syncedScrubProgress,
    this.onScrubProgressChanged,
  });

  @override
  State<ElevationChart> createState() => _ElevationChartState();
}

class _ElevationChartState extends State<ElevationChart> {
  double? _touchX;
  double? _touchedElevation;
  DateTime? _touchedTime;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.terrain, color: Colors.green[700], size: 20),
            const SizedBox(width: 8),
            Text(
              'Performance Chart'.tr(),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            if (widget.onFullscreen != null)
              IconButton(
                tooltip: 'Enter fullscreen'.tr(),
                icon: const Icon(Icons.fullscreen, size: 20),
                onPressed: widget.onFullscreen,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
          ],
        ),
        const SizedBox(height: 16),

        // Stats row
        if (widget.elevationBySecond != null &&
            widget.elevationBySecond!.isNotEmpty)
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (widget.minElevation != null)
                _buildStat(
                  'MIN',
                  '${widget.minElevation!.toInt()} m',
                  Colors.blue,
                ),
              if (widget.maxElevation != null)
                _buildStat(
                  'MAX',
                  '${widget.maxElevation!.toInt()} m',
                  Colors.red,
                ),
              if (widget.elevationGain != null)
                _buildStat(
                  'GAIN',
                  '${widget.elevationGain!.toInt()} m',
                  Colors.green,
                ),
            ],
          )
        else if (widget.elevationGain != null && widget.distance != null)
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildStat(
                'GAIN',
                '${widget.elevationGain!.toInt()} m',
                Colors.green,
              ),
              _buildStat(
                'DISTANCE',
                '${widget.distance!.toStringAsFixed(1)} km',
                Colors.blue,
              ),
              _buildStat(
                'AVG GRADE',
                '${(widget.elevationGain! / 1000 / widget.distance! * 100).toStringAsFixed(1)}%',
                Colors.orange,
              ),
            ],
          ),

        const SizedBox(height: 16),

        // Interactive elevation graph
        Container(
          height: 120,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double chartWidth = constraints.maxWidth;
              final externalProgress = widget.syncedScrubProgress?.clamp(
                0.0,
                1.0,
              );
              final effectiveTouchX =
                  _touchX ??
                  (externalProgress != null && chartWidth > 0
                      ? externalProgress * chartWidth
                      : null);
              double? displayElevation = _touchedElevation;
              DateTime? displayTime = _touchedTime;
              if (displayElevation == null &&
                  externalProgress != null &&
                  widget.elevationBySecond != null &&
                  widget.elevationBySecond!.isNotEmpty) {
                final data = widget.elevationBySecond!;
                final idx = ((data.length - 1) * externalProgress)
                    .round()
                    .clamp(0, data.length - 1);
                displayElevation = data[idx];
                if (widget.timestamps != null &&
                    idx < widget.timestamps!.length) {
                  displayTime = widget.timestamps![idx];
                }
              }

              return GestureDetector(
                onPanStart: (details) =>
                    _handleTouch(details.localPosition, chartWidth),
                onPanUpdate: (details) =>
                    _handleTouch(details.localPosition, chartWidth),
                onPanEnd: (_) => _clearTouch(),
                onLongPressStart: (details) =>
                    _handleTouch(details.localPosition, chartWidth),
                onLongPressMoveUpdate: (details) =>
                    _handleTouch(details.localPosition, chartWidth),
                onLongPressEnd: (_) => _clearTouch(),
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: Size(chartWidth, 120),
                        painter: _ElevationPainter(
                          elevationBySecond: widget.elevationBySecond,
                          timestamps: widget.timestamps,
                          minElevation: widget.minElevation,
                          maxElevation: widget.maxElevation,
                          touchX: effectiveTouchX,
                          isInverted: widget.isInverted,
                        ),
                      ),
                    ),
                    if (displayElevation != null)
                      Positioned(
                        left: ((effectiveTouchX ?? 0) - 45).clamp(
                          0.0,
                          math.max(0.0, chartWidth - 90),
                        ),
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (displayTime != null)
                                Text(
                                  '${displayTime.hour.toString().padLeft(2, '0')}:${displayTime.minute.toString().padLeft(2, '0')}:${displayTime.second.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                  ),
                                ),
                              Text(
                                '${displayElevation.toStringAsFixed(0)} m',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: TextStyle(fontSize: 10, color: color)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  void _handleTouch(Offset localPosition, double chartWidth) {
    if (widget.elevationBySecond == null ||
        widget.elevationBySecond!.isEmpty ||
        chartWidth <= 0) {
      return;
    }

    final data = widget.elevationBySecond!;
    final timestamps = widget.timestamps;

    final touchX = localPosition.dx.clamp(0.0, chartWidth);
    final divisor = math.max(1, data.length - 1);
    final index = ((touchX / chartWidth) * divisor).round().clamp(
      0,
      data.length - 1,
    );

    final nextElevation = data[index];
    final nextTime = timestamps != null && index < timestamps.length
        ? timestamps[index]
        : null;
    if (_touchedElevation == nextElevation &&
        _touchedTime == nextTime &&
        _touchX != null &&
        (_touchX! - touchX).abs() < 8) {
      return;
    }

    setState(() {
      _touchX = touchX.toDouble();
      _touchedElevation = nextElevation;
      _touchedTime = nextTime;
    });
    widget.onScrubProgressChanged?.call((touchX / chartWidth).clamp(0.0, 1.0));
  }

  void _clearTouch() {
    if (_touchX == null && _touchedElevation == null && _touchedTime == null) {
      return;
    }
    setState(() {
      _touchX = null;
      _touchedElevation = null;
      _touchedTime = null;
    });
    widget.onScrubProgressChanged?.call(null);
  }
}

class _ElevationPainter extends CustomPainter {
  final List<double>? elevationBySecond;
  final List<DateTime>? timestamps;
  final double? minElevation;
  final double? maxElevation;
  final double? touchX;
  final bool isInverted;

  _ElevationPainter({
    this.elevationBySecond,
    this.timestamps,
    this.minElevation,
    this.maxElevation,
    this.touchX,
    this.isInverted = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (elevationBySecond == null || elevationBySecond!.isEmpty) {
      _drawEmptyState(canvas, size);
      return;
    }

    final data = elevationBySecond!;
    final dataMin = minElevation ?? data.reduce(math.min);
    final dataMax = maxElevation ?? data.reduce(math.max);
    final dataRange = dataMax - dataMin;
    final yScale = dataRange > 0 ? size.height / dataRange : 1.0;

    final primaryColor = isInverted ? Colors.blue[700]! : Colors.green[700]!;

    final paint = Paint()
      ..color = primaryColor.withValues(alpha: 0.8)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          primaryColor.withValues(alpha: 0.3),
          primaryColor.withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final path = Path();
    final fillPath = Path();

    // Sample data to avoid too many points
    final numPoints = math.min(data.length, 200);
    final step = (data.length / numPoints).ceil();

    bool first = true;
    double prevX = 0;

    fillPath.moveTo(0, size.height);

    for (int i = 0; i < data.length; i += step) {
      final x = (i / math.max(1, data.length - 1)) * size.width;
      final elevation = data[i];
      double y;
      if (isInverted) {
        y = (elevation - dataMin) * yScale;
      } else {
        y = size.height - (elevation - dataMin) * yScale;
      }

      if (first) {
        path.moveTo(x, y);
        fillPath.lineTo(x, y);
        first = false;
      } else {
        // Smooth curve with bezier
        final midX = (prevX + x) / 2;
        path.quadraticBezierTo(
          prevX,
          y,
          midX,
          (y +
                  size.height -
                  (data[(i - step).clamp(0, data.length - 1)] - dataMin) *
                      yScale) /
              2,
        );
        path.quadraticBezierTo(midX, y, x, y);
        fillPath.quadraticBezierTo(prevX, y, midX, y);
        fillPath.lineTo(x, y);
      }
      prevX = x;
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, paint);

    // Draw touch indicator
    if (touchX != null) {
      final touchPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(touchX!, 0),
        Offset(touchX!, size.height),
        touchPaint,
      );

      // Find elevation at touch point
      if (data.isNotEmpty) {
        final index = ((touchX! / size.width) * (data.length - 1))
            .round()
            .clamp(0, data.length - 1);
        final elevation = data[index];
        final y = size.height - (elevation - dataMin) * yScale;

        final dotPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(touchX!, y), 7, dotPaint);

        final innerPaint = Paint()
          ..color = Colors.green[700]!
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(touchX!, y), 5, innerPaint);
      }
    }
  }

  void _drawEmptyState(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[300]!
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    final dashPath = Path();
    const dashWidth = 5.0;
    const dashSpace = 5.0;

    double startX = 0;
    while (startX < size.width) {
      dashPath.moveTo(startX, size.height / 2);
      dashPath.lineTo(startX + dashWidth, size.height / 2);
      startX += dashWidth + dashSpace;
    }

    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant _ElevationPainter oldDelegate) {
    return oldDelegate.elevationBySecond != elevationBySecond ||
        oldDelegate.touchX != touchX ||
        oldDelegate.minElevation != minElevation ||
        oldDelegate.maxElevation != maxElevation ||
        oldDelegate.isInverted != isInverted;
  }
}
