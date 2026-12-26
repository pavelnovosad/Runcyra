import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';

class HoloWireframeSkeleton extends StatefulWidget {
  const HoloWireframeSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 160.0,
    this.borderRadius = 20.0,
    this.laserColor = const Color(0xFF00D1FA),
    this.gridSpacing = 16.0,
  });

  final double width;
  final double height;
  final double borderRadius;
  final Color laserColor;
  final double gridSpacing;

  @override
  State<HoloWireframeSkeleton> createState() => _HoloWireframeSkeletonState();
}

class _HoloWireframeSkeletonState extends State<HoloWireframeSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scanController;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _scanController.stop();
    } else if (!_scanController.isAnimating) {
      _scanController.repeat();
    }
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scanController,
      builder: (context, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: const Color(0xFF070E18),
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: widget.laserColor.withValues(alpha: 0.18),
                width: 1.2,
              ),
            ),
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  willChange: true,
                  painter: _HoloSkeletonPainter(
                    scanPhase: _scanController.value,
                    laserColor: widget.laserColor,
                    gridSpacing: widget.gridSpacing,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HoloSkeletonPainter extends CustomPainter {
  final double scanPhase;
  final Color laserColor;
  final double gridSpacing;

  static final Paint _gridPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.035)
    ..strokeWidth = 1.0;
  static final Paint _laserPaint = Paint();
  static final Paint _linePaint = Paint()..strokeWidth = 1.8;

  _HoloSkeletonPainter({
    required this.scanPhase,
    required this.laserColor,
    required this.gridSpacing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Cyber Wireframe Grid
    for (double x = 0; x <= w; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), _gridPaint);
    }
    for (double y = 0; y <= h; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(w, y), _gridPaint);
    }

    // 2. Sweeping Holographic Laser Scanner
    final scanY = h * scanPhase;
    _laserPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        laserColor.withValues(alpha: 0.0),
        laserColor.withValues(alpha: 0.25),
        laserColor.withValues(alpha: 0.6),
        laserColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.45, 0.5, 1.0],
    ).createShader(Rect.fromLTWH(0, scanY - 30, w, 60));

    canvas.drawRect(Rect.fromLTWH(0, scanY - 30, w, 60), _laserPaint);

    // 3. Crisp Laser Line
    _linePaint.color = laserColor.withValues(alpha: 0.8);
    canvas.drawLine(Offset(0, scanY), Offset(w, scanY), _linePaint);
  }

  @override
  bool shouldRepaint(covariant _HoloSkeletonPainter oldDelegate) {
    return oldDelegate.scanPhase != scanPhase ||
        oldDelegate.laserColor != laserColor;
  }
}
