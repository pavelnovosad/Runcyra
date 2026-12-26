import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:athletics_app/services/training/vo2max_estimation_service.dart';

class ProfileVo2TrendChart extends StatefulWidget {
  const ProfileVo2TrendChart({
    super.key,
    required this.points,
    required this.lineColor,
  });

  final List<Vo2TrendPoint> points;
  final Color lineColor;

  @override
  State<ProfileVo2TrendChart> createState() => _ProfileVo2TrendChartState();
}

class _ProfileVo2TrendChartState extends State<ProfileVo2TrendChart> {
  int? _selectedIndex;
  bool _chartFocused = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.points.isEmpty ? null : widget.points.length - 1;
  }

  @override
  void didUpdateWidget(covariant ProfileVo2TrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points != oldWidget.points) {
      _selectedIndex = widget.points.isEmpty ? null : widget.points.length - 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) return const SizedBox.shrink();

    final minValue = points.map((point) => point.vo2max).reduce(math.min);
    final maxValue = points.map((point) => point.vo2max).reduce(math.max);
    final selectedIndex = (_selectedIndex ?? (points.length - 1)).clamp(
      0,
      points.length - 1,
    );
    final selectedPoint = points[selectedIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _ProfileVo2InfoChip(
                  label: 'Selected',
                  value: DateFormat('d MMM').format(selectedPoint.date),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ProfileVo2InfoChip(
                  label: 'VO2max',
                  value: selectedPoint.vo2max.toStringAsFixed(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ProfileVo2InfoChip(
                  label: 'Runs',
                  value: '${selectedPoint.contributingActivities}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return FocusableActionDetector(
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
                  SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
                },
                actions: <Type, Action<Intent>>{
                  DirectionalFocusIntent:
                      CallbackAction<DirectionalFocusIntent>(
                        onInvoke: (intent) {
                          final step =
                              intent.direction == TraversalDirection.right
                              ? 1
                              : -1;
                          setState(() {
                            _selectedIndex = (selectedIndex + step).clamp(
                              0,
                              points.length - 1,
                            );
                          });
                          return null;
                        },
                      ),
                  ActivateIntent: CallbackAction<ActivateIntent>(
                    onInvoke: (_) {
                      setState(() {
                        _selectedIndex = (selectedIndex + 1) % points.length;
                      });
                      return null;
                    },
                  ),
                },
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: _chartFocused
                        ? Border.all(color: const Color(0xFF0055CC), width: 2.5)
                        : null,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      if (points.length == 1) {
                        setState(() => _selectedIndex = 0);
                        return;
                      }
                      final localX = details.localPosition.dx.clamp(
                        0.0,
                        constraints.maxWidth,
                      );
                      final ratio = constraints.maxWidth <= 0
                          ? 0.0
                          : localX / constraints.maxWidth;
                      final index = (ratio * (points.length - 1)).round().clamp(
                        0,
                        points.length - 1,
                      );
                      setState(() => _selectedIndex = index);
                    },
                    child: Semantics(
                      image: true,
                      label:
                          'VO2 max trend chart, ${points.length} readings, '
                          'range ${minValue.toStringAsFixed(1)} to ${maxValue.toStringAsFixed(1)}, '
                          'selected ${points[selectedIndex].vo2max.toStringAsFixed(1)}',
                      child: CustomPaint(
                        size: const Size(double.infinity, 140),
                        painter: _ProfileVo2TrendPainter(
                          points: points,
                          minValue: (minValue - 1.5)
                              .clamp(0, double.infinity)
                              .toDouble(),
                          maxValue: maxValue + 1.5,
                          lineColor: widget.lineColor,
                          selectedIndex: selectedIndex,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat('d MMM').format(points.first.date),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              DateFormat('d MMM').format(points.last.date),
              style: const TextStyle(
                color: Color(0xFF6C6C70),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProfileVo2TrendPainter extends CustomPainter {
  const _ProfileVo2TrendPainter({
    required this.points,
    required this.minValue,
    required this.maxValue,
    required this.lineColor,
    this.selectedIndex,
  });

  final List<Vo2TrendPoint> points;
  final double minValue;
  final double maxValue;
  final Color lineColor;
  final int? selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final range = math.max(0.1, maxValue - minValue);
    final stepX = points.length == 1 ? 0.0 : size.width / (points.length - 1);
    final path = Path();
    final fillPath = Path();
    final pointOffsets = <Offset>[];

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final normalizedY = (point.vo2max - minValue) / range;
      final dx = stepX * i;
      final dy = size.height - (normalizedY * size.height);
      final offset = Offset(dx, dy);
      pointOffsets.add(offset);

      if (i == 0) {
        path.moveTo(dx, dy);
        fillPath.moveTo(dx, size.height);
        fillPath.lineTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
        fillPath.lineTo(dx, dy);
      }
    }

    if (pointOffsets.isNotEmpty) {
      fillPath.lineTo(pointOffsets.last.dx, size.height);
      fillPath.close();
    }

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = Colors.white;
    final ringPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < pointOffsets.length; i++) {
      final offset = pointOffsets[i];
      if (selectedIndex == i) {
        final glowPaint = Paint()
          ..color = lineColor.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(offset, 10, glowPaint);
      }
      canvas.drawCircle(offset, 4.5, pointPaint);
      canvas.drawCircle(offset, selectedIndex == i ? 6 : 4.5, ringPaint);
    }

    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < pointOffsets.length) {
      final selectedOffset = pointOffsets[selectedIndex!];
      final selectionPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..strokeWidth = 1.5;
      canvas.drawLine(
        Offset(selectedOffset.dx, 0),
        Offset(selectedOffset.dx, size.height),
        selectionPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProfileVo2TrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.minValue != minValue ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}

class _ProfileVo2InfoChip extends StatelessWidget {
  const _ProfileVo2InfoChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
