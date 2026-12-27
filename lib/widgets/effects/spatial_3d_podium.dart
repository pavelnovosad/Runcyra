import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'spatial_3d_animation_pause_mixin.dart';

/// Represents a competitor or place on the 3D podium.
class PodiumPlace {
  final int rank; // 1 (Gold), 2 (Silver), 3 (Bronze)
  final String athleteName;
  final String performanceTime;
  final String avatarInitials;

  const PodiumPlace({
    required this.rank,
    required this.athleteName,
    required this.performanceTime,
    required this.avatarInitials,
  });
}

/// A 3D celebratory winner podium with stepped isometric pedestals,
/// levitating 3D medals, upward light shafts, and a 3D volumetric confetti particle fountain.
class Spatial3DPodium extends StatefulWidget {
  const Spatial3DPodium({
    super.key,
    required this.first,
    required this.second,
    required this.third,
    this.height = 360.0,
    this.enableConfetti = true,
    this.onPlaceTap,
  });

  final PodiumPlace first;
  final PodiumPlace second;
  final PodiumPlace third;
  final double height;
  final bool enableConfetti;
  final ValueChanged<PodiumPlace>? onPlaceTap;

  @override
  State<Spatial3DPodium> createState() => _Spatial3DPodiumState();
}

class _Spatial3DPodiumState extends State<Spatial3DPodium>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late final AnimationController _ticker;
  final math.Random _random = math.Random(999);
  final List<_ConfettiParticle3D> _confetti = [];
  double _timePhase = 0.0;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );

    if (widget.enableConfetti) {
      _initConfetti();
    }
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_ticker);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_ticker);
  }

  void _initConfetti() {
    _confetti.clear();
    const List<Color> colors = [
      Color(0xFFFFD700), // Gold
      Color(0xFFE2E8F0), // Silver
      Color(0xFFCD7F32), // Bronze
      Color(0xFF00D1FA), // Cyan
      Color(0xFFFF2A85), // Neon Pink
    ];

    for (int i = 0; i < 90; i++) {
      _confetti.add(
        _ConfettiParticle3D(
          x: (_random.nextDouble() - 0.5) * 220.0,
          y: -120.0 + _random.nextDouble() * 220.0,
          z: (_random.nextDouble() - 0.5) * 160.0,
          vy: 0.8 + _random.nextDouble() * 1.8,
          rotSpeed: 0.05 + _random.nextDouble() * 0.15,
          color: colors[_random.nextInt(colors.length)],
          size: 3.5 + _random.nextDouble() * 4.5,
        ),
      );
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _triggerCelebration() {
    HapticService.heavy();
    setState(() {
      for (final p in _confetti) {
        p.y = 80.0 + (_random.nextDouble() - 0.5) * 40.0;
        p.vy = 2.5 + _random.nextDouble() * 3.5;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ticker,
      builder: (context, _) {
        _timePhase = _ticker.value * math.pi * 2;

        return CyraFocusableTap(
          onTap: _triggerCelebration,
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: const Color(0xFF0C0C0E),
              borderRadius: BorderRadius.circular(24.0),
              border: Border.all(
                color: const Color(0xFFFFD700).withValues(alpha: 0.25),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 3D Canvas rendering pedestals, light beams, medals, and confetti
                Positioned.fill(
                  child: Semantics(
                    image: true,
                    label: '3D victory podium celebration scene',
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          isComplex: true,
                          willChange: true,
                          painter: _Podium3DPainter(
                            first: widget.first,
                            second: widget.second,
                            third: widget.third,
                            confetti: _confetti,
                            timePhase: _timePhase,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  bottom: 8.0,
                  right: 8.0,
                  child: Spatial3DPauseToggleButton(
                    isPaused: isSpatialAnimationPaused,
                    onToggle: toggleSpatialAnimationPause,
                  ),
                ),

                // Top Celebratory Header
                Positioned(
                  top: 14.0,
                  left: 16.0,
                  right: 16.0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFFFD700,
                          ).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(
                            color: const Color(
                              0xFFFFD700,
                            ).withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.emoji_events,
                              size: 14.0,
                              color: Color(0xFFFFD700),
                            ),
                            SizedBox(width: 6.0),
                            Text(
                              'PODIUM CEREMONY',
                              style: TextStyle(
                                color: Color(0xFFFFD700),
                                fontSize: 10.0,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        'TAP TO CELEBRATE',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 9.0,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ConfettiParticle3D {
  double x;
  double y;
  double z;
  double vy;
  double rotSpeed;
  Color color;
  double size;

  _ConfettiParticle3D({
    required this.x,
    required this.y,
    required this.z,
    required this.vy,
    required this.rotSpeed,
    required this.color,
    required this.size,
  });
}

class _Podium3DPainter extends CustomPainter {
  static const int _maxTextCacheEntries = 64;
  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  static TextPainter _cachedText(
    String key,
    TextSpan span, {
    TextAlign align = TextAlign.start,
  }) {
    final cached = _textCache[key];
    if (cached != null) return cached;
    if (_textCache.length >= _maxTextCacheEntries) {
      _textCache.remove(_textCache.keys.first);
    }
    final tp = TextPainter(
      text: span,
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout();
    _textCache[key] = tp;
    return tp;
  }

  final PodiumPlace first;
  final PodiumPlace second;
  final PodiumPlace third;
  final List<_ConfettiParticle3D> confetti;
  final double timePhase;

  _Podium3DPainter({
    required this.first,
    required this.second,
    required this.third,
    required this.confetti,
    required this.timePhase,
  });

  static final Path _shaftPath = Path();
  static final Paint _shaftPaint = Paint();
  static final Path _frontPath = Path();
  static final Paint _frontPaint = Paint();
  static final Path _topPath = Path();
  static final Paint _topPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _edgePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.4)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  static final Paint _medalGlow = Paint();
  static final Paint _medalCore = Paint();
  static final Paint _confettiPaint = Paint()..isAntiAlias = true;
  static final List<Offset> _proj = List.filled(8, Offset.zero);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2 + 35.0);
    const double cameraDistance = 460.0;
    const double focalLength = 390.0;

    // Fixed isometric celebratory camera angle
    const double rotX = 0.38;
    const double rotY = 0.0;

    // 1. Draw Pedestals in 3D (Rank 2 on Left, Rank 1 in Center, Rank 3 on Right)
    _drawPedestalBlock(
      canvas: canvas,
      center: center,
      xOffset: -82.0,
      heightElevation: 65.0, // Silver
      color: const Color(0xFF94A3B8),
      accentColor: const Color(0xFFE2E8F0),
      rank: 2,
      place: second,
      rotX: rotX,
      rotY: rotY,
      cameraDistance: cameraDistance,
      focalLength: focalLength,
    );

    _drawPedestalBlock(
      canvas: canvas,
      center: center,
      xOffset: 0.0,
      heightElevation: 95.0, // Gold (tallest)
      color: const Color(0xFFD97706),
      accentColor: const Color(0xFFFFD700),
      rank: 1,
      place: first,
      rotX: rotX,
      rotY: rotY,
      cameraDistance: cameraDistance,
      focalLength: focalLength,
    );

    _drawPedestalBlock(
      canvas: canvas,
      center: center,
      xOffset: 82.0,
      heightElevation: 45.0, // Bronze
      color: const Color(0xFFB45309),
      accentColor: const Color(0xFFCD7F32),
      rank: 3,
      place: third,
      rotX: rotX,
      rotY: rotY,
      cameraDistance: cameraDistance,
      focalLength: focalLength,
    );

    // 2. Render 3D Confetti Particles
    _draw3DConfetti(
      canvas,
      size,
      center,
      rotX,
      rotY,
      cameraDistance,
      focalLength,
    );
  }

  void _drawPedestalBlock({
    required Canvas canvas,
    required Offset center,
    required double xOffset,
    required double heightElevation,
    required Color color,
    required Color accentColor,
    required int rank,
    required PodiumPlace place,
    required double rotX,
    required double rotY,
    required double cameraDistance,
    required double focalLength,
  }) {
    const double blockWidth = 62.0;
    const double blockDepth = 62.0;
    const double baseY = 65.0;
    final double topY = baseY - heightElevation;

    // 3D coordinates of the 8 corners of the box
    final List<Vector3D> corners = [
      // Top face (0..3)
      Vector3D(xOffset - blockWidth / 2, topY, -blockDepth / 2),
      Vector3D(xOffset + blockWidth / 2, topY, -blockDepth / 2),
      Vector3D(xOffset + blockWidth / 2, topY, blockDepth / 2),
      Vector3D(xOffset - blockWidth / 2, topY, blockDepth / 2),
      // Bottom face (4..7)
      Vector3D(xOffset - blockWidth / 2, baseY, -blockDepth / 2),
      Vector3D(xOffset + blockWidth / 2, baseY, -blockDepth / 2),
      Vector3D(xOffset + blockWidth / 2, baseY, blockDepth / 2),
      Vector3D(xOffset - blockWidth / 2, baseY, blockDepth / 2),
    ];

    // Project corners into reusable buffer
    for (int i = 0; i < 8; i++) {
      final Vector3D r = corners[i].rotateY(rotY).rotateX(rotX);
      final double z = cameraDistance + r.z;
      final double f = focalLength / z;
      _proj[i] = Offset(center.dx + r.x * f, center.dy + r.y * f);
    }

    // 1. Draw Upward Holographic Light Shaft from Top Face
    _shaftPath
      ..reset()
      ..moveTo(_proj[0].dx, _proj[0].dy)
      ..lineTo(_proj[1].dx, _proj[1].dy)
      ..lineTo(_proj[1].dx * 0.9 + center.dx * 0.1, _proj[1].dy - 110.0)
      ..lineTo(_proj[0].dx * 0.9 + center.dx * 0.1, _proj[0].dy - 110.0)
      ..close();

    _shaftPaint.shader =
        LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            accentColor.withValues(alpha: 0.35),
            accentColor.withValues(alpha: 0.05),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromLTWH(_proj[0].dx, _proj[0].dy - 110.0, blockWidth, 120.0),
        );
    canvas.drawPath(_shaftPath, _shaftPaint);

    // 2. Draw Front Face
    _frontPath
      ..reset()
      ..moveTo(_proj[3].dx, _proj[3].dy)
      ..lineTo(_proj[2].dx, _proj[2].dy)
      ..lineTo(_proj[6].dx, _proj[6].dy)
      ..lineTo(_proj[7].dx, _proj[7].dy)
      ..close();

    _frontPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [color.withValues(alpha: 0.8), const Color(0xFF161618)],
    ).createShader(Rect.fromPoints(_proj[3], _proj[6]));
    canvas.drawPath(_frontPath, _frontPaint);

    // 3. Draw Top Face
    _topPath
      ..reset()
      ..moveTo(_proj[0].dx, _proj[0].dy)
      ..lineTo(_proj[1].dx, _proj[1].dy)
      ..lineTo(_proj[2].dx, _proj[2].dy)
      ..lineTo(_proj[3].dx, _proj[3].dy)
      ..close();

    _topPaint.color = accentColor.withValues(alpha: 0.75);
    canvas.drawPath(_topPath, _topPaint);

    // Edges
    canvas.drawPath(_frontPath, _edgePaint);
    canvas.drawPath(_topPath, _edgePaint);

    // 4. Draw Rank Number on Front Face
    final Offset frontCenter = Offset(
      (_proj[3].dx + _proj[6].dx) / 2,
      (_proj[3].dy + _proj[6].dy) / 2 - 4.0,
    );

    final TextPainter textPainter = _cachedText(
      'rank|$rank|${accentColor.toARGB32()}',
      TextSpan(
        text: '$rank',
        style: TextStyle(
          color: Colors.white,
          fontSize: 22.0,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: accentColor, blurRadius: 12.0)],
        ),
      ),
    );
    textPainter.paint(
      canvas,
      frontCenter - Offset(textPainter.width / 2, textPainter.height / 2),
    );

    // 5. Draw Floating Levitating 3D Medal above podium
    final double bobY = topY - 32.0 + math.sin(timePhase + rank * 1.5) * 5.0;
    final Vector3D medalCenter = Vector3D(xOffset, bobY, 0.0);
    final Vector3D rotMedal = medalCenter
        .rotateY(timePhase * 1.2)
        .rotateX(rotX);
    final double zM = cameraDistance + rotMedal.z;
    final double fM = focalLength / zM;
    final Offset medalPt = Offset(
      center.dx + rotMedal.x * fM,
      center.dy + rotMedal.y * fM,
    );

    _medalGlow.color = accentColor.withValues(alpha: 0.6);
    canvas.drawCircle(medalPt, 14.0 * fM, _medalGlow);

    _medalCore.color = accentColor;
    canvas.drawCircle(medalPt, 10.0 * fM, _medalCore);

    // Draw Athlete Name & Time below pedestal
    final Offset labelPt = Offset(
      (_proj[7].dx + _proj[6].dx) / 2,
      _proj[7].dy + 8.0,
    );

    final labelText = '${place.athleteName}\n${place.performanceTime}';
    final TextPainter namePainter = _cachedText(
      'name|$labelText',
      TextSpan(
        text: labelText,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 9.0,
          fontWeight: FontWeight.bold,
          height: 1.2,
        ),
      ),
      align: TextAlign.center,
    );
    namePainter.paint(canvas, labelPt - Offset(namePainter.width / 2, 0));
  }

  void _draw3DConfetti(
    Canvas canvas,
    Size size,
    Offset center,
    double rotX,
    double rotY,
    double cameraDistance,
    double focalLength,
  ) {
    for (final p in confetti) {
      // Animate downward falling with slight sinusoidal drift
      p.y += p.vy;
      p.x += math.sin(timePhase + p.z) * 0.4;
      if (p.y > 140.0) {
        p.y = -130.0;
      }

      final Vector3D r = Vector3D(p.x, p.y, p.z).rotateY(rotY).rotateX(rotX);
      final double z = cameraDistance + r.z;
      if (z <= 10.0) continue;

      final double f = focalLength / z;
      final Offset pt = Offset(center.dx + r.x * f, center.dy + r.y * f);

      _confettiPaint.color = p.color.withValues(
        alpha: (0.4 + f * 0.6).clamp(0.1, 0.95),
      );
      final double s = (p.size * f).clamp(1.2, 8.0);

      canvas.save();
      canvas.translate(pt.dx, pt.dy);
      canvas.rotate(timePhase * p.rotSpeed * 10);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: s, height: s * 1.6),
        _confettiPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _Podium3DPainter oldDelegate) => true;
}
