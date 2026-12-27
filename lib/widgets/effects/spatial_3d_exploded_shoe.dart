import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Spike pin style for the 3D outsole plate.
enum SpikePinType {
  ceramicPyramid('Ceramic Pyramid (6mm)', 6.0, Color(0xFF00D1FA)),
  steelNeedle('Steel Needle (9mm)', 9.0, Color(0xFFE2E8F0)),
  titaniumShark('Titanium OmniShark (7mm)', 7.0, Color(0xFFFFD700)),
  crossCountry('Cross Country (12mm)', 12.0, Color(0xFFFF6B35));

  const SpikePinType(this.label, this.lengthMm, this.accentColor);

  final String label;
  final double lengthMm;
  final Color accentColor;
}

/// 3D Interactive Sprint Spike Shoe with Exploded Layer Teardown.
///
/// Features:
/// - 5 Anatomical Vertical Layers:
///   1. Upper Breathable AtomKnit Shell
///   2. Contoured Biomechanical Insole
///   3. Full-length S-Curved Carbon Fiber Plate (Flyplate)
///   4. High-Rebound PEBA Foam Midsole Cushion
///   5. Rigid Spike Outsole Plate with 6 directional 3D spikes
/// - Smooth vertical explosion animation separating the shoe into floating 3D layers
/// - Holographic laser measurement callouts (Stack height, Plate stiffness, Energy return)
/// - Real-time rigidity flex deformation and spike pin geometric switching
/// - 3D Orbit touch camera controls (pitch, yaw, zoom)
class Spatial3DExplodedShoe extends StatefulWidget {
  const Spatial3DExplodedShoe({
    super.key,
    this.initialExplosion = 0.65, // 0.0 = fully assembled, 1.0 = fully exploded
    this.carbonRigidity = 0.85,
    this.pinType = SpikePinType.ceramicPyramid,
    this.height = 400.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
    this.onExplosionChanged,
  });

  final double initialExplosion;
  final double carbonRigidity;
  final SpikePinType pinType;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;
  final ValueChanged<double>? onExplosionChanged;

  @override
  State<Spatial3DExplodedShoe> createState() => _Spatial3DExplodedShoeState();
}

class _Spatial3DExplodedShoeState extends State<Spatial3DExplodedShoe>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late double _explosion;
  late SpikePinType _selectedPin;
  late double _rigidity;

  // 3D Camera Angles
  double _pitch = 0.35;
  double _yaw = -0.65;
  double _zoom = 1.0;

  @override
  void initState() {
    super.initState();
    _explosion = widget.initialExplosion.clamp(0.0, 1.0);
    _selectedPin = widget.pinType;
    _rigidity = widget.carbonRigidity.clamp(0.4, 1.0);

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_animController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_animController);
  }

  // Kinetic momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch + _velPitch).clamp(-0.4, 0.8);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DExplodedShoe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.carbonRigidity != oldWidget.carbonRigidity) {
      _rigidity = widget.carbonRigidity.clamp(0.4, 1.0);
    }
    if (widget.pinType != oldWidget.pinType) {
      _selectedPin = widget.pinType;
    }
  }

  @override
  void dispose() {
    _animController.removeListener(_applyPhysicsDecay);
    _animController.dispose();
    super.dispose();
  }

  void _resetCamera() {
    HapticService.selection();
    setState(() {
      _pitch = 0.35;
      _yaw = -0.65;
      _zoom = 1.0;
      _velYaw = 0.0;
      _velPitch = 0.0;
    });
  }

  // Energy return based on rigidity and PEBA foam
  double get _energyReturnPct => (82.0 + _rigidity * 9.5);

  // Carbon plate bending stiffness (N/mm)
  double get _plateStiffnessK => (140.0 + _rigidity * 65.0);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF070B18),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // 3D Interactive Exploded Shoe Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(-0.4, 0.8);
                          _velYaw = details.focalPointDelta.dx * 0.003;
                          _velPitch = -details.focalPointDelta.dy * 0.003;
                          if (details.scale != 1.0) {
                            _zoom = (_zoom * details.scale).clamp(0.7, 1.9);
                          }
                        });
                      },
                      onScaleEnd: (details) {
                        final v = details.velocity.pixelsPerSecond;
                        if (v.dx.abs() > 40 || v.dy.abs() > 40) {
                          _velYaw = (v.dx * 0.00003).clamp(-0.05, 0.05);
                          _velPitch = (-v.dy * 0.00003).clamp(-0.035, 0.035);
                        }
                      },
                      child: _buildCanvas(),
                    )
                  : _buildCanvas(),
            ),

            // Top Telemetry Badges (Energy Return, Plate Stiffness, Pin Specs)
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge(
                    icon: Icons.bolt,
                    label: 'ENERGY RETURN',
                    value: '${_energyReturnPct.toStringAsFixed(1)}%',
                    color: const Color(0xFF00D1FA),
                  ),
                  _buildHudBadge(
                    icon: Icons.layers,
                    label: 'PLATE RIGIDITY',
                    value: '${_plateStiffnessK.toStringAsFixed(0)} N/mm',
                    color: const Color(0xFFFFD700),
                  ),
                  _buildHudBadge(
                    icon: Icons.pin_drop,
                    label: 'SPIKE PINS',
                    value:
                        '${_selectedPin.lengthMm.toStringAsFixed(0)}mm ${_selectedPin.name.split(' ').first}',
                    color: _selectedPin.accentColor,
                  ),
                  // Reset Orbit Button
                  Tooltip(
                    message: 'Reset orbit',
                    child: Semantics(
                      button: true,
                      label: 'Reset orbit',
                      child: InkWell(
                        onTap: _resetCamera,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF161618,
                            ).withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(
                                0xFF00D1FA,
                              ).withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Icon(
                            Icons.refresh,
                            size: 16,
                            color: Color(0xFF00D1FA),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Explosion Slider & Pin Selector Bar
            Positioned(
              bottom: 10,
              left: 12,
              right: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pin Options Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: SpikePinType.values.map((pin) {
                        final isSel = _selectedPin == pin;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: ChoiceChip(
                            label: Text(
                              pin.label,
                              style: TextStyle(
                                color: isSel ? Colors.white : Colors.white70,
                                fontSize: 9.5,
                                fontWeight: isSel
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            selected: isSel,
                            selectedColor: pin.accentColor.withValues(
                              alpha: 0.3,
                            ),
                            backgroundColor: const Color(0xFF1E293B),
                            side: BorderSide(
                              color: isSel
                                  ? pin.accentColor
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                            onSelected: (val) {
                              if (val) {
                                HapticService.selection();
                                setState(() => _selectedPin = pin);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 3D Explosion Scrubber Slider
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161618).withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF1E293B)),
                    ),
                    child: Row(
                      children: [
                        const Text(
                          '3D EXPLODED VIEW',
                          style: TextStyle(
                            color: Color(0xFF00D1FA),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3.0,
                              activeTrackColor: const Color(0xFF00D1FA),
                              inactiveTrackColor: Colors.white24,
                              thumbColor: Colors.white,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6.0,
                              ),
                            ),
                            child: Semantics(
                              label: '3D shoe exploded view',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v <= 1.0
                                    ? '${(v * 100).round()}%'
                                    : '${v.round()}%',
                                value: _explosion,
                                min: 0.0,
                                max: 1.0,
                                onChanged: (val) {
                                  setState(() => _explosion = val);
                                  widget.onExplosionChanged?.call(val);
                                },
                              ),
                            ),
                          ),
                        ),
                        Text(
                          '${(_explosion * 100).toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (!widget.isInteractive)
              Positioned(
                top: 8,
                right: 8,
                child: Spatial3DPauseToggleButton(
                  isPaused: isSpatialAnimationPaused,
                  onToggle: toggleSpatialAnimationPause,
                ),
              ),
            if (widget.isInteractive)
              Positioned(
                top: 48,
                right: 6,
                child: SinglePointerOrbitControls(
                  isPaused: isSpatialAnimationPaused,
                  onTogglePause: toggleSpatialAnimationPause,
                  visualSize: 28,
                  minTargetSize: 44,
                  onRotateLeft: () {
                    setState(() => _yaw -= 0.28);
                  },
                  onRotateRight: () {
                    setState(() => _yaw += 0.28);
                  },
                  onTiltUp: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch - 0.20).clamp(-0.4, 0.8);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.4, 0.8);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.7, 1.9));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.7, 1.9));
                  },
                  onReset: () {
                    setState(() {
                      _yaw = -0.65;
                      _pitch = 0.35;
                      _zoom = 1.0;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHudBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1527).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF8A9BB5),
                  fontSize: 7.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final double effectiveYaw = widget.autoRotate
            ? _yaw + _animController.value * math.pi * 2
            : _yaw;

        return Semantics(
          image: true,
          label:
              '3D exploded running shoe diagram, explosion ${(_explosion * 100).round()}%',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                isComplex: true,
                willChange: true,
                painter: _ExplodedShoePainter(
                  pitch: _pitch,
                  yaw: effectiveYaw,
                  zoom: _zoom,
                  explosion: _explosion,
                  rigidity: _rigidity,
                  pinType: _selectedPin,
                  ambientProgress: _animController.value,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 3D Geometry and Shader Painter for the Exploded Sprint Shoe.
class _ExplodedShoePainter extends CustomPainter {
  static const int _maxLabelCacheEntries = 64;
  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  static TextPainter _cachedLabel(String text, Color color) {
    final key = '$text|${color.toARGB32()}';
    final cached = _labelCache[key];
    if (cached != null) return cached;
    if (_labelCache.length >= _maxLabelCacheEntries) {
      _labelCache.remove(_labelCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _labelCache[key] = tp;
    return tp;
  }

  _ExplodedShoePainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.explosion,
    required this.rigidity,
    required this.pinType,
    required this.ambientProgress,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final double explosion;
  final double rigidity;
  final SpikePinType pinType;
  final double ambientProgress;

  // Zero-allocation cached static Paints & Paths
  static final Paint _guidePaint = Paint()
    ..strokeWidth = 1.0
    ..style = PaintingStyle.stroke;

  static final Paint _platePaint = Paint()
    ..color = const Color(0xFF161618)
    ..style = PaintingStyle.fill;

  static final Paint _borderPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.7)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;

  static final Paint _spikePaint = Paint()..style = PaintingStyle.fill;

  static final Paint _foamPaint = Paint()
    ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.85)
    ..style = PaintingStyle.fill;

  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF94A3B8).withValues(alpha: 0.6)
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;

  static final Paint _flyplatePaint = Paint()..style = PaintingStyle.fill;

  static final Paint _glowBorder = Paint()
    ..color = const Color(0xFF5AC8FA)
    ..style = PaintingStyle.stroke;

  static final Paint _ribPaint = Paint()
    ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.45)
    ..strokeWidth = 1.0
    ..style = PaintingStyle.stroke;

  static final Paint _insolePaint = Paint()
    ..color = const Color(0xFFFFB703).withValues(alpha: 0.8)
    ..style = PaintingStyle.fill;

  static final Paint _meshPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.45)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;

  static final Paint _fillPaint = Paint()
    ..color = const Color(0xFF0B192C).withValues(alpha: 0.65)
    ..style = PaintingStyle.fill;

  static final Paint _ridgePaint = Paint()
    ..color = const Color(0xFF00D1FA)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _calloutLinePaint = Paint()..strokeWidth = 1.0;
  static final Paint _calloutDotPaint = Paint()..style = PaintingStyle.fill;

  static final Path _outsolePath = Path();
  static final Path _spikePath = Path();
  static final Path _foamPath = Path();
  static final Path _flyplatePath = Path();
  static final Path _ribPath = Path();
  static final Path _insolePath = Path();
  static final Path _slicePath = Path();
  static final Path _ridgePath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0 - 10.0;
    const fov = 420.0;

    Vector3D project(double x, double y, double z) {
      // Rotation Y
      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final x1 = x * cosY + z * sinY;
      final z1 = -x * sinY + z * cosY;

      // Rotation X
      final cosX = math.cos(pitch);
      final sinX = math.sin(pitch);
      final y2 = y * cosX - z1 * sinX;
      final z2 = y * sinX + z1 * cosX;

      // Perspective projection
      final distance = 360.0;
      final pz = z2 + distance;
      final scale = (pz > 1.0 ? fov / pz : 1.0) * zoom;

      return Vector3D(cx + x1 * scale, cy + y2 * scale, z2);
    }

    // Vertical layer separation offsets (Y-axis separation)
    // 1. Upper: lifts up (-Y) by 60 * explosion
    final upperDy = -58.0 * explosion;
    // 2. Insole: lifts up (-Y) by 32 * explosion
    final insoleDy = -30.0 * explosion;
    // 3. Carbon Flyplate: centered at 0
    const plateDy = 0.0;
    // 4. Foam Midsole: drops (+Y) by 32 * explosion
    final foamDy = 32.0 * explosion;
    // 5. Outsole + Spikes: drops (+Y) by 62 * explosion
    final outsoleDy = 62.0 * explosion;

    // 1. Draw Holographic Vertical Laser Alignment Rays (when exploded)
    if (explosion > 0.05) {
      _drawExplodedLaserGuides(canvas, project, upperDy, outsoleDy);
    }

    // 2. Draw Layer 5: Rigid Spike Outsole Plate & Ceramic/Steel Pins
    _drawOutsolePlateAndSpikes(canvas, project, outsoleDy);

    // 3. Draw Layer 4: PEBA Foam Midsole Cushion
    _drawFoamMidsole(canvas, project, foamDy);

    // 4. Draw Layer 3: Full-length S-Curved Carbon Fiber Flyplate
    _drawCarbonFlyplate(canvas, project, plateDy);

    // 5. Draw Layer 2: Contoured Insole Bed
    _drawInsoleBed(canvas, project, insoleDy);

    // 6. Draw Layer 1: AtomKnit Breathable Upper Shell & Collar
    _drawUpperMesh(canvas, project, upperDy);

    // 7. Draw Holographic Annotation Labels (when exploded)
    if (explosion > 0.35) {
      _drawAnnotationBadges(canvas, project, upperDy, plateDy, outsoleDy);
    }
  }

  void _drawExplodedLaserGuides(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double upperDy,
    double outsoleDy,
  ) {
    _guidePaint.color = const Color(
      0xFF00D1FA,
    ).withValues(alpha: 0.25 * explosion);

    final keyPointsX = [-60.0, 0.0, 55.0];
    for (final x in keyPointsX) {
      final pTop = project(x, upperDy, 0.0);
      final pBottom = project(x, outsoleDy + 12.0, 0.0);
      canvas.drawLine(
        Offset(pTop.x, pTop.y),
        Offset(pBottom.x, pBottom.y),
        _guidePaint,
      );
    }
  }

  void _drawOutsolePlateAndSpikes(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double dy,
  ) {
    _outsolePath.reset();
    const steps = 18;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = -85.0 + t * 165.0;
      // Shoe bottom curvature
      final z = math.sin(t * math.pi) * (26.0 - t * 6.0);
      final y = dy + 10.0 + (t < 0.4 ? (0.4 - t) * 14.0 : 0.0);
      final p = project(x, y, z);
      if (i == 0) {
        _outsolePath.moveTo(p.x, p.y);
      } else {
        _outsolePath.lineTo(p.x, p.y);
      }
    }
    for (int i = steps; i >= 0; i--) {
      final t = i / steps;
      final x = -85.0 + t * 165.0;
      final z = -math.sin(t * math.pi) * (26.0 - t * 6.0);
      final y = dy + 10.0 + (t < 0.4 ? (0.4 - t) * 14.0 : 0.0);
      final p = project(x, y, z);
      _outsolePath.lineTo(p.x, p.y);
    }
    _outsolePath.close();

    canvas.drawPath(_outsolePath, _platePaint);
    canvas.drawPath(_outsolePath, _borderPaint);

    // 6 Directional 3D Spikes located under forefoot (x from 15 to 65)
    final spikePositions = [
      (22.0, -14.0),
      (22.0, 14.0),
      (42.0, -16.0),
      (42.0, 16.0),
      (62.0, -10.0),
      (62.0, 10.0),
    ];

    _spikePaint.color = pinType.accentColor;
    final spikeLength = pinType.lengthMm * 1.2;

    for (final sp in spikePositions) {
      final pBase = project(sp.$1, dy + 10.0, sp.$2);
      final pTip = project(sp.$1, dy + 10.0 + spikeLength, sp.$2);

      _spikePath.reset();
      _spikePath.moveTo(pBase.x - 2.5, pBase.y);
      _spikePath.lineTo(pTip.x, pTip.y);
      _spikePath.lineTo(pBase.x + 2.5, pBase.y);
      _spikePath.close();

      canvas.drawPath(_spikePath, _spikePaint);
    }
  }

  void _drawFoamMidsole(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double dy,
  ) {
    _foamPath.reset();
    const steps = 18;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = -80.0 + t * 155.0;
      final z = math.sin(t * math.pi) * (24.0 - t * 5.0);
      final y = dy + 4.0 - (1.0 - t) * 8.0;
      final p = project(x, y, z);
      if (i == 0) {
        _foamPath.moveTo(p.x, p.y);
      } else {
        _foamPath.lineTo(p.x, p.y);
      }
    }
    for (int i = steps; i >= 0; i--) {
      final t = i / steps;
      final x = -80.0 + t * 155.0;
      final z = -math.sin(t * math.pi) * (24.0 - t * 5.0);
      final y = dy + 4.0 - (1.0 - t) * 8.0;
      final p = project(x, y, z);
      _foamPath.lineTo(p.x, p.y);
    }
    _foamPath.close();

    canvas.drawPath(_foamPath, _foamPaint);
    canvas.drawPath(_foamPath, _outlinePaint);
  }

  void _drawCarbonFlyplate(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double dy,
  ) {
    final plateColor = Color.lerp(
      const Color(0xFF1E293B),
      const Color(0xFF5AC8FA),
      0.35 * rigidity,
    )!;

    _flyplatePaint.color = plateColor;
    _glowBorder.strokeWidth = 1.8 * rigidity;

    _flyplatePath.reset();
    const steps = 20;

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = -75.0 + t * 148.0;
      final z = math.sin(t * math.pi) * 20.0;
      final sFlex = math.sin(t * math.pi * 1.5) * 6.0;
      final y = dy + sFlex;
      final p = project(x, y, z);
      if (i == 0) {
        _flyplatePath.moveTo(p.x, p.y);
      } else {
        _flyplatePath.lineTo(p.x, p.y);
      }
    }
    for (int i = steps; i >= 0; i--) {
      final t = i / steps;
      final x = -75.0 + t * 148.0;
      final z = -math.sin(t * math.pi) * 20.0;
      final sFlex = math.sin(t * math.pi * 1.5) * 6.0;
      final y = dy + sFlex;
      final p = project(x, y, z);
      _flyplatePath.lineTo(p.x, p.y);
    }
    _flyplatePath.close();

    canvas.drawPath(_flyplatePath, _flyplatePaint);
    canvas.drawPath(_flyplatePath, _glowBorder);

    // Carbon weave longitudinal flex lines
    for (double f = -12.0; f <= 12.0; f += 8.0) {
      _ribPath.reset();
      for (int i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = -70.0 + t * 138.0;
        final z = f;
        final sFlex = math.sin(t * math.pi * 1.5) * 6.0;
        final y = dy + sFlex;
        final p = project(x, y, z);
        if (i == 0) {
          _ribPath.moveTo(p.x, p.y);
        } else {
          _ribPath.lineTo(p.x, p.y);
        }
      }
      canvas.drawPath(_ribPath, _ribPaint);
    }
  }

  void _drawInsoleBed(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double dy,
  ) {
    _insolePath.reset();
    const steps = 18;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = -72.0 + t * 140.0;
      final z = math.sin(t * math.pi) * 19.0;
      final y = dy;
      final p = project(x, y, z);
      if (i == 0) {
        _insolePath.moveTo(p.x, p.y);
      } else {
        _insolePath.lineTo(p.x, p.y);
      }
    }
    for (int i = steps; i >= 0; i--) {
      final t = i / steps;
      final x = -72.0 + t * 140.0;
      final z = -math.sin(t * math.pi) * 19.0;
      final y = dy;
      final p = project(x, y, z);
      _insolePath.lineTo(p.x, p.y);
    }
    _insolePath.close();

    canvas.drawPath(_insolePath, _insolePaint);
  }

  void _drawUpperMesh(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double dy,
  ) {
    final xSlices = [-70.0, -50.0, -25.0, 0.0, 25.0, 45.0, 65.0];

    for (final x in xSlices) {
      final t = (x + 70.0) / 135.0;
      final width = (1.0 - (t - 0.5) * (t - 0.5) * 1.5) * 22.0;
      final height = (1.0 - t * 0.6) * 32.0;

      final pBottomL = project(x, dy, -width);
      final pBottomR = project(x, dy, width);
      final pTopR = project(x, dy - height, width * 0.6);
      final pTopL = project(x, dy - height, -width * 0.6);

      _slicePath.reset();
      _slicePath.moveTo(pBottomL.x, pBottomL.y);
      _slicePath.lineTo(pBottomR.x, pBottomR.y);
      _slicePath.lineTo(pTopR.x, pTopR.y);
      _slicePath.lineTo(pTopL.x, pTopL.y);
      _slicePath.close();

      canvas.drawPath(_slicePath, _fillPaint);
      canvas.drawPath(_slicePath, _meshPaint);
    }

    _ridgePath.reset();
    for (int i = 0; i < xSlices.length; i++) {
      final x = xSlices[i];
      final t = (x + 70.0) / 135.0;
      final height = (1.0 - t * 0.6) * 32.0;
      final pRidge = project(x, dy - height, 0.0);
      if (i == 0) {
        _ridgePath.moveTo(pRidge.x, pRidge.y);
      } else {
        _ridgePath.lineTo(pRidge.x, pRidge.y);
      }
    }
    canvas.drawPath(_ridgePath, _ridgePaint);
  }

  void _drawAnnotationBadges(
    Canvas canvas,
    Vector3D Function(double, double, double) project,
    double upperDy,
    double plateDy,
    double outsoleDy,
  ) {
    _drawCallout(
      canvas: canvas,
      target: project(0, upperDy - 20, 18),
      text: 'ATOMKNIT 2.0 UPPER',
      color: const Color(0xFF00D1FA),
      dxOffset: 45.0,
      dyOffset: -12.0,
    );

    _drawCallout(
      canvas: canvas,
      target: project(0, plateDy, 22),
      text:
          'CARBON FLYPLATE (k=${(140 + rigidity * 65).toStringAsFixed(0)} N/mm)',
      color: const Color(0xFF5AC8FA),
      dxOffset: 55.0,
      dyOffset: 0.0,
    );

    _drawCallout(
      canvas: canvas,
      target: project(35, outsoleDy + 12, 16),
      text: '6-PIN SPIKE MATRIX (${pinType.lengthMm.toStringAsFixed(0)}mm)',
      color: pinType.accentColor,
      dxOffset: 50.0,
      dyOffset: 16.0,
    );
  }

  void _drawCallout({
    required Canvas canvas,
    required Vector3D target,
    required String text,
    required Color color,
    required double dxOffset,
    required double dyOffset,
  }) {
    final start = Offset(target.x, target.y);
    final end = Offset(target.x + dxOffset, target.y + dyOffset);

    _calloutLinePaint.color = color.withValues(alpha: 0.8);
    _calloutDotPaint.color = color;

    canvas.drawLine(start, end, _calloutLinePaint);
    canvas.drawCircle(start, 2.5, _calloutDotPaint);

    final textPainter = _cachedLabel(text, color);

    textPainter.paint(canvas, Offset(end.dx + 4, end.dy - 5));
  }

  @override
  bool shouldRepaint(covariant _ExplodedShoePainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.explosion != explosion ||
        oldDelegate.rigidity != rigidity ||
        oldDelegate.pinType != pinType ||
        oldDelegate.ambientProgress != ambientProgress;
  }
}
