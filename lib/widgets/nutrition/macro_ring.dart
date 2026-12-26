import 'package:flutter/material.dart';
import 'dart:math' as math;

import '../../theme/app_motion.dart';

class MacroRing extends StatefulWidget {
  final double progress; // 0.0 to 1.0
  final double size;
  final Color color;
  final String label;
  final String value;
  final double strokeWidth;
  final Color textColor;
  final Color? labelColor;

  const MacroRing({
    super.key,
    required this.progress,
    required this.size,
    required this.color,
    required this.label,
    required this.value,
    this.strokeWidth = 10.0,
    this.textColor = Colors.white,
    this.labelColor,
  });

  @override
  State<MacroRing> createState() => _MacroRingState();
}

class _MacroRingState extends State<MacroRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _didInitMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    _animation = Tween<double>(
      begin: 0,
      end: widget.progress,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitMotion) {
      _didInitMotion = true;
      if (AppMotion.reduced(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void didUpdateWidget(MacroRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _animation = Tween<double>(begin: _animation.value, end: widget.progress)
          .animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
          );
      _controller.reset();
      if (AppMotion.reduced(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Semantics(
                  image: true,
                  label: widget.label.isNotEmpty
                      ? '${widget.label}: ${widget.value}'
                      : 'Macro ring: ${widget.value}',
                  child: CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _RingPainter(
                      progress: _animation.value,
                      color: widget.color,
                      strokeWidth: widget.strokeWidth,
                    ),
                  ),
                );
              },
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.value,
                style: TextStyle(
                  fontSize: widget.size * 0.18,
                  fontWeight: FontWeight.bold,
                  color: widget.textColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (widget.label.isNotEmpty)
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: widget.size * 0.1,
                    fontWeight: FontWeight.w500,
                    color:
                        widget.labelColor ??
                        Colors.white.withValues(alpha: 0.65),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _RingPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  static final Paint _paintTrack = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final Paint _paintProgress = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    // Background track
    _paintTrack.color = color.withValues(alpha: 0.1);
    _paintTrack.strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, _paintTrack);

    // Progress arc
    _paintProgress.color = color;
    _paintProgress.strokeWidth = strokeWidth;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * math.min(progress, 1.0);

    canvas.drawArc(rect, startAngle, sweepAngle, false, _paintProgress);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
