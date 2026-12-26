import 'package:flutter/material.dart';

/// Pixel-perfect, offline vector Google "G" logo compliant with Google Brand Guidelines.
class GoogleBrandIcon extends StatelessWidget {
  const GoogleBrandIcon({super.key, this.size = 20.0});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: CustomPaint(painter: _GoogleGLogoPainter()),
      ),
    );
  }
}

class _GoogleGLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Google Colors:
    // Red: #EA4335, Yellow: #FBBC05, Green: #34A853, Blue: #4285F4
    final bluePaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final redPaint = Paint()
      ..color = const Color(0xFFEA4335)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final yellowPaint = Paint()
      ..color = const Color(0xFFFBBC05)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final greenPaint = Paint()
      ..color = const Color(0xFF34A853)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Scale from standard Google 24x24 viewBox to target size
    final matrix = Matrix4.identity()
      ..scaleByDouble(w / 24.0, h / 24.0, 1.0, 1.0);

    // 1. Blue horizontal bar and right arc
    final bluePath = Path()
      ..moveTo(23.745, 12.27)
      ..cubicTo(23.745, 11.48, 23.675, 10.73, 23.555, 10.0)
      ..lineTo(12.0, 10.0)
      ..lineTo(12.0, 14.51)
      ..lineTo(18.59, 14.51)
      ..cubicTo(18.3, 16.03, 17.42, 17.32, 16.1, 18.2)
      ..lineTo(16.1, 21.3)
      ..lineTo(19.95, 21.3)
      ..cubicTo(22.2, 19.22, 23.745, 16.03, 23.745, 12.27)
      ..close();

    // 2. Green bottom arc
    final greenPath = Path()
      ..moveTo(12.0, 24.0)
      ..cubicTo(15.24, 24.0, 17.96, 22.92, 19.95, 21.3)
      ..lineTo(16.1, 18.2)
      ..cubicTo(15.03, 18.92, 13.63, 19.36, 12.0, 19.36)
      ..cubicTo(8.87, 19.36, 6.22, 17.24, 5.27, 14.39)
      ..lineTo(1.29, 14.39)
      ..lineTo(1.29, 17.48)
      ..cubicTo(3.26, 21.39, 7.31, 24.0, 12.0, 24.0)
      ..close();

    // 3. Yellow left arc
    final yellowPath = Path()
      ..moveTo(5.27, 14.39)
      ..cubicTo(5.03, 13.67, 4.9, 12.9, 4.9, 12.0)
      ..cubicTo(4.9, 11.1, 5.03, 10.33, 5.27, 9.61)
      ..lineTo(5.27, 6.52)
      ..lineTo(1.29, 6.52)
      ..cubicTo(0.47, 8.15, 0.0, 9.99, 0.0, 12.0)
      ..cubicTo(0.0, 14.01, 0.47, 15.85, 1.29, 17.48)
      ..lineTo(5.27, 14.39)
      ..close();

    // 4. Red top arc
    final redPath = Path()
      ..moveTo(12.0, 4.64)
      ..cubicTo(13.76, 4.64, 15.34, 5.24, 16.58, 6.43)
      ..lineTo(19.99, 3.02)
      ..cubicTo(17.96, 1.13, 15.24, 0.0, 12.0, 0.0)
      ..cubicTo(7.31, 0.0, 3.26, 2.61, 1.29, 6.52)
      ..lineTo(5.27, 9.61)
      ..cubicTo(6.22, 6.76, 8.87, 4.64, 12.0, 4.64)
      ..close();

    canvas.drawPath(bluePath.transform(matrix.storage), bluePaint);
    canvas.drawPath(greenPath.transform(matrix.storage), greenPaint);
    canvas.drawPath(yellowPath.transform(matrix.storage), yellowPaint);
    canvas.drawPath(redPath.transform(matrix.storage), redPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
