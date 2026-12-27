import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../localization/app_strings.dart';
import '../services/preferences/unit_preferences_service.dart';
import '../theme/app_typography.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'common/accessible_chart_scope.dart';
import 'common/single_pointer_zoom_controls.dart';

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
  int? _keyboardIndex;
  final TransformationController _transformController =
      TransformationController();
  late List<GraphDataPoint> _cachedDisplayData;
  double _cachedMinY = 0.0;
  double _cachedMaxY = 1.0;
  double _cachedMinX = 0.0;
  double _cachedMaxX = 1.0;

  void _recomputeDisplayData() {
    _cachedDisplayData = downsampleGraphPoints(widget.data);
    if (_cachedDisplayData.isEmpty) {
      _cachedMinY = 0.0;
      _cachedMaxY = 1.0;
      _cachedMinX = 0.0;
      _cachedMaxX = 1.0;
      return;
    }
    double minY = _cachedDisplayData.first.y;
    double maxY = _cachedDisplayData.first.y;
    for (final p in _cachedDisplayData) {
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    final yRange = maxY - minY;
    if (yRange == 0) {
      _cachedMinY = minY * 0.9;
      _cachedMaxY = maxY * 1.1;
    } else {
      _cachedMinY = minY - yRange * 0.1;
      _cachedMaxY = maxY + yRange * 0.1;
    }
    _cachedMinX = _cachedDisplayData.first.x;
    _cachedMaxX = _cachedDisplayData.last.x;
  }

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _recomputeDisplayData();
  }

  @override
  void didUpdateWidget(covariant TrainingGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) {
      _recomputeDisplayData();
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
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

    final minY = _cachedMinY;
    final maxY = _cachedMaxY;
    final minX = _cachedMinX;
    final maxX = _cachedMaxX;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Interactive graph with zoom/pan controls and keyboard scrubbing
        LayoutBuilder(
          builder: (context, outerConstraints) {
            final chartWidth = outerConstraints.maxWidth;
            const chartHeight = 120.0;
            final viewportSize = Size(chartWidth, chartHeight);
            final panStepX = math.max(24.0, chartWidth * 0.2);
            const panStepY = 30.0;
            final scrub = widget.syncedScrubProgress;
            final effectiveTouchX =
                _touchX ??
                (scrub != null ? scrub.clamp(0.0, 1.0) * chartWidth : null);
            final effectiveTouchedPoint =
                _touchedPoint ??
                (scrub != null ? _pointForNormalizedProgress(scrub) : null);
            final unitStr = _formatMetricUnit(isSpeed, isElevation, isPower);
            String describeSample(int idx) {
              final pt = displayData[idx.clamp(0, displayData.length - 1)];
              final valStr = _formatMetricValue(
                pt.y,
                isSpeed,
                isElevation,
                isPower,
              );
              final xStr = pt.timestamp != null
                  ? '${pt.timestamp!.hour.toString().padLeft(2, '0')}:${pt.timestamp!.minute.toString().padLeft(2, '0')}:${pt.timestamp!.second.toString().padLeft(2, '0')}'
                  : UnitPreferencesService.instance.formatDistance(
                      pt.x,
                      decimals: 2,
                    );
              return '$xStr: $valStr${unitStr.isNotEmpty ? ' $unitStr' : ''}';
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Single-pointer zoom & pan controls (WCAG 2.2 SC 2.5.1 / 2.5.7)
                Align(
                  alignment: Alignment.centerRight,
                  child: ValueListenableBuilder<Matrix4>(
                    valueListenable: _transformController,
                    builder: (context, matrix, _) {
                      final isZoomed = matrix.getMaxScaleOnAxis() > 1.01;
                      return SinglePointerZoomControls(
                        axis: Axis.horizontal,
                        visualSize: 28,
                        showPanControls: isZoomed,
                        onZoomIn: () =>
                            SinglePointerZoomControls.zoomTransformBy(
                              _transformController,
                              1.4,
                              minScale: 1.0,
                              maxScale: 5.0,
                            ),
                        onZoomOut: () =>
                            SinglePointerZoomControls.zoomTransformBy(
                              _transformController,
                              1 / 1.4,
                              minScale: 1.0,
                              maxScale: 5.0,
                            ),
                        onPanLeft: () =>
                            SinglePointerZoomControls.panTransformBy(
                              _transformController,
                              dx: panStepX,
                              dy: 0,
                              viewportSize: viewportSize,
                            ),
                        onPanRight: () =>
                            SinglePointerZoomControls.panTransformBy(
                              _transformController,
                              dx: -panStepX,
                              dy: 0,
                              viewportSize: viewportSize,
                            ),
                        onPanUp: () => SinglePointerZoomControls.panTransformBy(
                          _transformController,
                          dx: 0,
                          dy: panStepY,
                          viewportSize: viewportSize,
                        ),
                        onPanDown: () =>
                            SinglePointerZoomControls.panTransformBy(
                              _transformController,
                              dx: 0,
                              dy: -panStepY,
                              viewportSize: viewportSize,
                            ),
                        onReset: () =>
                            _transformController.value = Matrix4.identity(),
                      );
                    },
                  ),
                ),
                AccessibleChartScope(
                  label:
                      '${widget.type.toUpperCase()} graph, ${displayData.length} samples, '
                      'range ${minY.toStringAsFixed(widget.metricDecimals)} to ${maxY.toStringAsFixed(widget.metricDecimals)}'
                      '${widget.metricUnit != null ? ' ${widget.metricUnit}' : ''}',
                  itemCount: displayData.length,
                  activeIndex: _keyboardIndex,
                  valueBuilder: describeSample,
                  borderRadius: 8,
                  onIndexChanged: (idx) {
                    final clamped = idx.clamp(0, displayData.length - 1);
                    final progress = displayData.length <= 1
                        ? 0.0
                        : (clamped / (displayData.length - 1)).clamp(0.0, 1.0);
                    setState(() {
                      _keyboardIndex = clamped;
                      _touchX = progress * chartWidth;
                      _touchedPoint = displayData[clamped];
                    });
                    widget.onScrubProgressChanged?.call(progress);
                  },
                  onClear: _clearTouch,
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    minScale: 1.0,
                    maxScale: 5.0,
                    boundaryMargin: const EdgeInsets.all(10),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) =>
                          _handleTouch(details.localPosition, context),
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
                        child: Stack(
                          children: [
                            RepaintBoundary(
                              child: ExcludeSemantics(
                                child: CustomPaint(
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
                                    type: widget.type,
                                    isCycling: widget.isCycling,
                                    useTimeXAxis: widget.useTimeXAxis,
                                  ),
                                ),
                              ),
                            ),
                            if (effectiveTouchX != null)
                              IgnorePointer(
                                child: ExcludeSemantics(
                                  child: CustomPaint(
                                    size: const Size(double.infinity, 120),
                                    painter: _GraphScrubOverlayPainter(
                                      data: displayData,
                                      minX: minX,
                                      maxX: maxX,
                                      minY: minY,
                                      maxY: maxY,
                                      color: baseColor,
                                      touchX: effectiveTouchX,
                                      type: widget.type,
                                    ),
                                  ),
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
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

        // X-axis labels
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                UnitPreferencesService.instance.isImperial
                    ? '0 mi'
                    : '0 km'.tr(),
                style: TextStyle(fontSize: 9, color: Colors.grey[500]),
              ),
              Text(
                UnitPreferencesService.instance.formatDistance(
                  maxX,
                  decimals: 1,
                ),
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
    if (isSpeed || widget.isCycling) {
      return UnitPreferencesService.instance
          .speedInPreferredUnit(value)
          .toStringAsFixed(1);
    }
    if (isElevation) return value.toStringAsFixed(0);
    if (widget.metricUnit != null) {
      return value.toStringAsFixed(widget.metricDecimals);
    }
    return _formatPace(value);
  }

  String _formatMetricUnit(bool isSpeed, bool isElevation, bool isPower) {
    if (isPower) return 'W';
    if (widget.type == 'hr') return 'bpm';
    if (isSpeed || widget.isCycling) {
      return UnitPreferencesService.instance.speedUnit;
    }
    if (isElevation) return 'm';
    if (widget.metricUnit != null) return widget.metricUnit!;
    return '/${UnitPreferencesService.instance.distanceUnit}';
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
      _keyboardIndex = closest == null ? null : displayData.indexOf(closest);
      _touchX = touchX.toDouble();
      _touchedPoint = closest;
    });
    widget.onScrubProgressChanged?.call(normalizedX);
  }

  void _clearTouch() {
    if (_touchX == null && _touchedPoint == null && _keyboardIndex == null) {
      widget.onScrubProgressChanged?.call(null);
      return;
    }
    setState(() {
      _keyboardIndex = null;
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
      final units = UnitPreferencesService.instance;
      valueStr =
          '${units.speedInPreferredUnit(point.y).toStringAsFixed(1)} ${units.speedUnit}';
    } else if (widget.metricUnit != null) {
      valueStr =
          '${point.y.toStringAsFixed(widget.metricDecimals)} ${widget.metricUnit!}';
    } else {
      valueStr =
          '${_formatPace(point.y)} /${UnitPreferencesService.instance.distanceUnit}';
    }

    String xLabel = widget.useTimeXAxis && point.timestamp != null
        ? '${point.timestamp!.hour.toString().padLeft(2, '0')}:${point.timestamp!.minute.toString().padLeft(2, '0')}:${point.timestamp!.second.toString().padLeft(2, '0')}'
        : UnitPreferencesService.instance.formatDistance(point.x, decimals: 2);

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
    return RunCyraFormatters.formatPaceSeconds(secondsPerKm, fallback: '0:00');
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
    return !identical(oldDelegate.data, data) ||
        oldDelegate.avgY != avgY ||
        !identical(oldDelegate.zones, zones) ||
        oldDelegate.minX != minX ||
        oldDelegate.maxX != maxX ||
        oldDelegate.minY != minY ||
        oldDelegate.maxY != maxY ||
        oldDelegate.color != color ||
        oldDelegate.type != type;
  }
}

class _GraphScrubOverlayPainter extends CustomPainter {
  final List<GraphDataPoint> data;
  final double minX;
  final double maxX;
  final double minY;
  final double maxY;
  final Color color;
  final double touchX;
  final String type;

  const _GraphScrubOverlayPainter({
    required this.data,
    required this.minX,
    required this.maxX,
    required this.minY,
    required this.maxY,
    required this.color,
    required this.touchX,
    required this.type,
  });

  GraphDataPoint? _findClosest(double targetX) {
    if (data.isEmpty) return null;
    if (data.length == 1) return data.first;
    int low = 0;
    int high = data.length - 1;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (data[mid].x < targetX) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low == 0) return data.first;
    final prev = data[low - 1];
    final curr = data[low];
    return (prev.x - targetX).abs() <= (curr.x - targetX).abs() ? prev : curr;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty || size.width <= 0) return;
    final xRange = maxX - minX;
    final yRange = maxY - minY;
    final xScale = xRange > 0 ? size.width / xRange : 1.0;
    final yScale = yRange > 0 ? size.height / yRange : 1.0;

    final touchPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(touchX, 0), Offset(touchX, size.height), touchPaint);

    final dataX = minX + xRange * (touchX / size.width);
    final closest = _findClosest(dataX);
    if (closest == null) return;

    final dotX = (closest.x - minX) * xScale;
    final dotY = type == 'pace'
        ? size.height - (maxY - closest.y) * yScale
        : size.height - (closest.y - minY) * yScale;

    canvas.drawCircle(
      Offset(dotX, dotY),
      12.0,
      Paint()
        ..color = color.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(dotX, dotY),
      7.0,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      Offset(dotX, dotY),
      4.0,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _GraphScrubOverlayPainter oldDelegate) {
    return oldDelegate.touchX != touchX ||
        !identical(oldDelegate.data, data) ||
        oldDelegate.minX != minX ||
        oldDelegate.maxX != maxX ||
        oldDelegate.minY != minY ||
        oldDelegate.maxY != maxY ||
        oldDelegate.color != color ||
        oldDelegate.type != type;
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
