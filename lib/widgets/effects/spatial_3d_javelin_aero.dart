import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import 'vector_3d.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/cyra_selector_group.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import 'spatial_3d_camera_mixin.dart';
import '../../theme/app_theme.dart';

/// Implement types for field event throwing aerodynamics.
enum ThrowImplementType {
  javelin('Javelin (800g)', 0.800, 2.60, Color(0xFF00D1FA)),
  discus('Discus (2.0kg)', 2.000, 0.22, Color(0xFFFFD700)),
  shotPut('Shot put (7.26kg)', 7.260, 0.125, Color(0xFFFF6B35));

  const ThrowImplementType(
    this.label,
    this.massKg,
    this.dimensionM,
    this.accentColor,
  );

  final String label;
  final double massKg;
  final double dimensionM;
  final Color accentColor;
}

/// 3D Interactive Aerodynamic Wind Tunnel & Throw Implement Flight Simulator.
///
/// Features:
/// - World Athletics TR 38 throwing aerodynamics:
///   * Javelin: Center of Gravity (CG) vs Center of Pressure (CP) stability margin,
///     pitch angle θ, angle of attack α = θ - γ, negative pitching moment (nose-down recovery).
///   * Discus: Lenticular aerofoil profile, high gyroscopic spin stabilization (ω = 40-55 rad/s),
///     headwind lift amplification (Bernoulli effect).
///   * Shot Put: Bluff body ballistic trajectory with quadratic aerodynamic drag.
/// - 3D Perspective Canvas projection with user orbit camera (pitch, yaw, zoom).
/// - 3D Streamline Wind Tunnel with animated smoke flow particles and turbulent wake separation eddies.
/// - 3D Force Vector HUD:
///   * Aerodynamic Lift L (Green)
///   * Aerodynamic Drag D (Orange/Red)
///   * Relative Velocity v_rel (Cyan)
///   * Gravity W = mg (Gold)
/// - Real-time flight distance prediction, L/D ratio, and aerodynamic stall warnings.
class Spatial3DJavelinAero extends StatefulWidget {
  const Spatial3DJavelinAero({
    super.key,
    this.initialType = ThrowImplementType.javelin,
    this.height = 420.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
  });

  final ThrowImplementType initialType;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;

  @override
  State<Spatial3DJavelinAero> createState() => _Spatial3DJavelinAeroState();
}

class _Spatial3DJavelinAeroState extends State<Spatial3DJavelinAero>
    with
        SingleTickerProviderStateMixin,
        Spatial3DAnimationPauseMixin,
        Spatial3DCameraMixin {
  late AnimationController _flowController;
  late ThrowImplementType _selectedType;

  // Aerodynamic & Flight Parameters
  double _angleOfAttackDeg = 8.0; // Angle of attack (-10° to +35°)
  double _releaseVelocityMs = 28.0; // Release velocity (12 to 34 m/s)
  double _windVelocityMs = -3.0; // -8 m/s (headwind) to +8 m/s (tailwind)
  double _spinRpm = 240.0; // Gyroscopic spin (0 to 450 RPM)

  @override
  double get defaultCameraPitch => 0.25;
  @override
  double get defaultCameraYaw => -0.55;
  @override
  double get minCameraPitch => -math.pi / 3;
  @override
  double get maxCameraPitch => math.pi / 3;
  @override
  double get minCameraZoom => 0.65;
  @override
  double get maxCameraZoom => 2.2;
  @override
  double get cameraInertiaDamping => 0.945;

  @override
  void initState() {
    super.initState();
    cameraPitch = defaultCameraPitch;
    cameraYaw = defaultCameraYaw;
    _selectedType = widget.initialType;
    _flowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_flowController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_flowController);
  }

  void _applyPhysicsDecay() {
    if (mounted && stepCameraInertia()) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _flowController.dispose();
    super.dispose();
  }

  void _switchType(ThrowImplementType type) {
    if (_selectedType == type) return;
    HapticService.selection();
    setState(() {
      _selectedType = type;
      if (type == ThrowImplementType.javelin) {
        _angleOfAttackDeg = 8.0;
        _releaseVelocityMs = 28.5;
        _spinRpm = 260.0;
      } else if (type == ThrowImplementType.discus) {
        _angleOfAttackDeg = 14.0;
        _releaseVelocityMs = 24.5;
        _spinRpm = 420.0;
      } else {
        _angleOfAttackDeg = 0.0;
        _releaseVelocityMs = 13.8;
        _spinRpm = 40.0;
      }
    });
  }

  // Aerodynamic Calculations
  double get _relativeAirspeed => _releaseVelocityMs - _windVelocityMs;

  double get _liftCoefficient {
    if (_selectedType == ThrowImplementType.shotPut) return 0.0;
    final rad = _angleOfAttackDeg * math.pi / 180.0;
    if (_selectedType == ThrowImplementType.javelin) {
      // Javelin stalls around 22°
      if (_angleOfAttackDeg.abs() > 22.0) {
        return math.sin(rad * 2) * 0.45;
      }
      return 1.45 * math.sin(rad) * math.cos(rad);
    } else {
      // Discus aerofoil lift
      if (_angleOfAttackDeg > 26.0) return 0.55;
      return 0.15 + (1.95 * math.sin(rad));
    }
  }

  double get _dragCoefficient {
    final rad = _angleOfAttackDeg * math.pi / 180.0;
    if (_selectedType == ThrowImplementType.shotPut) {
      return 0.47; // Sphere drag
    } else if (_selectedType == ThrowImplementType.javelin) {
      return 0.08 + (1.25 * math.sin(rad) * math.sin(rad));
    } else {
      return 0.06 + (1.65 * math.sin(rad) * math.sin(rad));
    }
  }

  double get _frontalArea {
    if (_selectedType == ThrowImplementType.javelin) return 0.012;
    if (_selectedType == ThrowImplementType.discus) return 0.038;
    return 0.0123;
  }

  double get _liftForceN {
    const rho = 1.225; // Air density kg/m³
    final v = _relativeAirspeed;
    return 0.5 * rho * v * v * _frontalArea * _liftCoefficient;
  }

  double get _dragForceN {
    const rho = 1.225;
    final v = _relativeAirspeed;
    return 0.5 * rho * v * v * _frontalArea * _dragCoefficient;
  }

  double get _liftToDragRatio {
    if (_dragForceN <= 0.001) return 0.0;
    return _liftForceN / _dragForceN;
  }

  bool get _isStalled =>
      _selectedType != ThrowImplementType.shotPut &&
      _angleOfAttackDeg >
          (_selectedType == ThrowImplementType.javelin ? 22.0 : 26.0);

  double get _predictedDistanceMeters {
    // Ballistic range formula with aerodynamic lift modification
    const g = 9.80665;
    final v0 = _releaseVelocityMs;
    final thetaRad = 36.0 * math.pi / 180.0; // 36° optimum release angle
    final vacuumDist = (v0 * v0 * math.sin(2 * thetaRad)) / g;

    if (_selectedType == ThrowImplementType.shotPut) {
      // Retarded by drag
      return vacuumDist * 0.94;
    }

    if (_isStalled) {
      return vacuumDist * 0.72; // Severe drag stall penalty
    }

    // Aerodynamic glide factor: headwind helps discus (+ lift), tailwind helps heavy throw
    final aeroGain = (_liftForceN / (_selectedType.massKg * g)) * 0.42;
    final headwindBonus =
        (_selectedType == ThrowImplementType.discus && _windVelocityMs < 0)
        ? (_windVelocityMs.abs() * 0.85)
        : 0.0;

    return (vacuumDist * (1.0 + aeroGain) + headwindBonus).clamp(5.0, 105.0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: const Color(0xFF070B12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _selectedType.accentColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _selectedType.accentColor.withValues(alpha: 0.12),
            blurRadius: 28,
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // 3D Canvas
            GestureDetector(
              onScaleStart: widget.isInteractive ? handleOrbitScaleStart : null,
              onScaleUpdate: widget.isInteractive
                  ? (details) => handleOrbitScaleUpdate(
                      details,
                      sensitivity: 0.01,
                      pitchSign: -1.0,
                      velocityFactor: 0.3,
                    )
                  : null,
              onScaleEnd: widget.isInteractive
                  ? (details) => handleOrbitScaleEnd(
                      details,
                      pitchSign: -1.0,
                      speedThreshold: 40,
                      velocityScale: 0.00003,
                      maxYawVelocity: 0.05,
                      maxPitchVelocity: 0.035,
                    )
                  : null,
              child: AnimatedBuilder(
                animation: _flowController,
                builder: (context, _) {
                  return Semantics(
                    image: true,
                    label:
                        '3D javelin aerodynamics model, angle of attack ${_angleOfAttackDeg.toStringAsFixed(1)} degrees',
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          isComplex: true,
                          willChange: true,
                          painter: _Spatial3DJavelinAeroPainter(
                            implementType: _selectedType,
                            angleOfAttackDeg: _angleOfAttackDeg,
                            relativeAirspeed: _relativeAirspeed,
                            spinRpm: _spinRpm,
                            flowProgress: _flowController.value,
                            liftForceN: _liftForceN,
                            dragForceN: _dragForceN,
                            isStalled: _isStalled,
                            yaw: cameraYaw,
                            pitch: cameraPitch,
                            zoom: cameraZoom,
                            accentColor: _selectedType.accentColor,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Top Telemetry Header
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedType.accentColor.withValues(
                            alpha: 0.2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _selectedType.accentColor.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.air,
                              color: _selectedType.accentColor,
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _selectedType.label.tr(context).toUpperCase(),
                              style: TextStyle(
                                color: _selectedType.accentColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_isStalled)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.redAccent),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.redAccent,
                                size: 12,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'AERO STALL!',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  // Predicted Distance HUD
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101725).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'DOLET (PREDIKCE)',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${_predictedDistanceMeters.toStringAsFixed(2)} m',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Left Force HUD Box
            Positioned(
              left: 14,
              top: 72,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1522).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTelemetryRow(
                      'VZTLAK (L)',
                      '${_liftForceN.toStringAsFixed(1)} N',
                      const Color(0xFF2ECC71),
                    ),
                    const SizedBox(height: 4),
                    _buildTelemetryRow(
                      'ODPOR (D)',
                      '${_dragForceN.toStringAsFixed(1)} N',
                      const Color(0xFFFF5252),
                    ),
                    const SizedBox(height: 4),
                    _buildTelemetryRow(
                      'L/D RATIO'.tr(context),
                      _liftToDragRatio.toStringAsFixed(2),
                      const Color(0xFF00D1FA),
                    ),
                    const SizedBox(height: 4),
                    _buildTelemetryRow(
                      'RYCHLOST',
                      '${_relativeAirspeed.toStringAsFixed(1)} m/s',
                      Colors.white70,
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Floating Controls
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D121D).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Implement Selector Chips
                    CyraSelectorGroup.radio(
                      semanticLabel: 'Throw implement'.tr(context),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: ThrowImplementType.values.map((type) {
                          final isSel = _selectedType == type;
                          return CyraFocusableTap(
                            selected: isSel,
                            onTap: () => _switchType(type),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? type.accentColor.withValues(alpha: 0.25)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSel
                                      ? type.accentColor
                                      : Colors.white12,
                                ),
                              ),
                              child: Text(
                                type.label.tr(context).split(' ')[0],
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isSel
                                      ? type.accentColor
                                      : Colors.white60,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Sliders Row: Angle of attack & Wind
                    Row(
                      children: [
                        Text(
                          'ANGLE OF ATTACK (α):'.tr(context),
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_angleOfAttackDeg.toStringAsFixed(1)}°',
                          style: TextStyle(
                            color: _selectedType.accentColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2.5,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                              activeTrackColor: _selectedType.accentColor,
                              inactiveTrackColor: Colors.white12,
                              thumbColor: _selectedType.accentColor,
                            ),
                            child: Semantics(
                              label: 'Javelin angle of attack',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${v.toStringAsFixed(1)}°',
                                value: _angleOfAttackDeg,
                                min: -10.0,
                                max: 35.0,
                                onChanged: (v) =>
                                    setState(() => _angleOfAttackDeg = v),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          'WIND (HEAD/TAIL):'.tr(context),
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_windVelocityMs > 0 ? '+' : ''}${_windVelocityMs.toStringAsFixed(1)} m/s',
                          style: TextStyle(
                            color: _windVelocityMs < 0
                                ? const Color(0xFF00D1FA)
                                : const Color(0xFFFFD700),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2.5,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                              activeTrackColor: _windVelocityMs < 0
                                  ? const Color(0xFF00D1FA)
                                  : const Color(0xFFFFD700),
                              inactiveTrackColor: Colors.white12,
                              thumbColor: _windVelocityMs < 0
                                  ? const Color(0xFF00D1FA)
                                  : const Color(0xFFFFD700),
                            ),
                            child: Semantics(
                              label: 'Wind velocity',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v == v.roundToDouble()
                                    ? '${v.round()}'
                                    : v.toStringAsFixed(1),
                                value: _windVelocityMs,
                                min: -8.0,
                                max: 8.0,
                                onChanged: (v) =>
                                    setState(() => _windVelocityMs = v),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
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
                child: buildSpatialOrbitControls(
                  yawStep: 0.28,
                  pitchStep: 0.20,
                  zoomStep: 0.2,
                  visualSize: 28,
                  minTargetSize: 44,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryRow(String label, String value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textTertiary,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// CustomPainter rendering the 3D implement, streamlines, wake vortex, and force vectors.
class _Spatial3DJavelinAeroPainter extends CustomPainter {
  _Spatial3DJavelinAeroPainter({
    required this.implementType,
    required this.angleOfAttackDeg,
    required this.relativeAirspeed,
    required this.spinRpm,
    required this.flowProgress,
    required this.liftForceN,
    required this.dragForceN,
    required this.isStalled,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.accentColor,
  });

  final ThrowImplementType implementType;
  final double angleOfAttackDeg;
  final double relativeAirspeed;
  final double spinRpm;
  final double flowProgress;
  final double liftForceN;
  final double dragForceN;
  final bool isStalled;
  final double yaw;
  final double pitch;
  final double zoom;
  final Color accentColor;

  static const double _fov = 600.0;
  static const double _camDist = 720.0;

  // Cached, zero-allocation static paints & reusable paths
  static final Paint _gridPaint = Paint()
    ..color = const Color(0x0AFFFFFF)
    ..strokeWidth = 1.0;

  static final Paint _streamlinePaint = Paint()
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;

  static final Paint _particlePaint = Paint();

  static final Path _streamPath = Path();

  static final Paint _shaftPaint = Paint()
    ..color = const Color(0xFFCFD8DC)
    ..strokeWidth = 4.5
    ..strokeCap = StrokeCap.round;

  static final Paint _gripPaint = Paint()
    ..color = const Color(0xFF37474F)
    ..strokeWidth = 7.0
    ..strokeCap = StrokeCap.butt;

  static final Paint _spearPaint = Paint()
    ..color = const Color(0xFF00D1FA)
    ..strokeWidth = 6.0
    ..strokeCap = StrokeCap.round;

  static final Paint _cgPaint = Paint()..color = const Color(0xFFFFD700);
  static final Paint _cpPaint = Paint()..color = const Color(0xFF5AC8FA);

  static final Paint _rimPaint = Paint()
    ..color = const Color(0xFFFFD700)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 6.0;

  static final Paint _carbonDiscPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.9)
    ..style = PaintingStyle.fill;

  static final Paint _hubPaint = Paint()..color = Colors.white70;

  static final Paint _liftPaint = Paint()
    ..color = const Color(0xFF2ECC71)
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  static final Paint _dragPaint = Paint()
    ..color = const Color(0xFFFF5252)
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  static final Paint _gravPaint = Paint()
    ..color = const Color(0xFFFFD700)
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round;

  static final Paint _arrowPaint = Paint()..style = PaintingStyle.fill;
  static final Path _arrowPath = Path();

  Vector3D _project(Vector3D p, Size size) {
    final projector = Spatial3DProjector(
      pitch: pitch,
      yaw: yaw,
      zoom: zoom,
      center: Offset(size.width / 2, size.height / 2),
      focalLength: _fov,
      cameraDistance: _camDist,
      minDepth: 100.0,
    );
    final res = projector.projectPitchFirst(p);
    return Vector3D(res.offset.dx, res.offset.dy, res.depth);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _drawWindTunnelGrid(canvas, size);
    _drawStreamlines(canvas, size);
    _draw3DImplement(canvas, size);
    _drawForceVectors(canvas, size);
  }

  void _drawWindTunnelGrid(Canvas canvas, Size size) {
    // Subdued background wind tunnel bounding planes
    const planeZ = -140.0;
    for (double x = -280; x <= 280; x += 70) {
      final pTop = _project(Vector3D(x, 150, planeZ), size);
      final pBtm = _project(Vector3D(x, -150, planeZ), size);
      canvas.drawLine(
        Offset(pTop.x, pTop.y),
        Offset(pBtm.x, pBtm.y),
        _gridPaint,
      );
    }
    for (double y = -150; y <= 150; y += 50) {
      final pL = _project(Vector3D(-280, y, planeZ), size);
      final pR = _project(Vector3D(280, y, planeZ), size);
      canvas.drawLine(Offset(pL.x, pL.y), Offset(pR.x, pR.y), _gridPaint);
    }
  }

  void _drawStreamlines(Canvas canvas, Size size) {
    final alphaRad = angleOfAttackDeg * math.pi / 180.0;

    // 12 horizontal streamlines passing across implement
    for (int i = 0; i < 12; i++) {
      final streamY = -120.0 + (i * 22.0);
      final isTopStream = streamY > 0;

      // Color coding: low pressure on top (cyan), high pressure bottom (amber)
      final streamColor = isTopStream
          ? const Color(0xFF00D1FA).withValues(alpha: 0.35)
          : const Color(0xFFFFB300).withValues(alpha: 0.28);

      _streamlinePaint.color = streamColor;
      _streamPath.reset();
      bool first = true;

      for (double x = -260; x <= 260; x += 20) {
        // Deflection due to implement thickness & angle of attack
        final distToCenter = x.abs();
        final deflectionIntensity = math.exp(
          -distToCenter * distToCenter / (80.0 * 80.0),
        );
        final dy =
            (isTopStream ? 26.0 : -20.0) *
                deflectionIntensity *
                math.cos(alphaRad) +
            (x > 0 ? math.sin(alphaRad) * 16.0 : 0.0);

        // Add turbulent oscillation if stalled
        final stallFlutter = (isStalled && x > 20)
            ? math.sin(flowProgress * 2 * math.pi * 3 + x * 0.1) * 14.0
            : 0.0;

        final pt = _project(Vector3D(x, streamY + dy + stallFlutter, 0), size);
        if (first) {
          _streamPath.moveTo(pt.x, pt.y);
          first = false;
        } else {
          _streamPath.lineTo(pt.x, pt.y);
        }
      }
      canvas.drawPath(_streamPath, _streamlinePaint);

      // Smoke flow particle tracer
      final particleT = (flowProgress + (i * 0.08)) % 1.0;
      final partX = -260 + (particleT * 520.0);
      final partDist = partX.abs();
      final partDefl =
          math.exp(-partDist * partDist / (80.0 * 80.0)) *
          (isTopStream ? 26.0 : -20.0) *
          math.cos(alphaRad);
      final ptParticle = _project(Vector3D(partX, streamY + partDefl, 0), size);

      _particlePaint.color = isTopStream
          ? const Color(0xFF5AC8FA)
          : const Color(0xFFFFD54F);
      canvas.drawCircle(
        Offset(ptParticle.x, ptParticle.y),
        2.2,
        _particlePaint,
      );
    }
  }

  void _draw3DImplement(Canvas canvas, Size size) {
    final alphaRad = angleOfAttackDeg * math.pi / 180.0;
    final spinAngle = (spinRpm / 60.0) * flowProgress * 2 * math.pi;

    if (implementType == ThrowImplementType.javelin) {
      _draw3DJavelin(canvas, size, alphaRad, spinAngle);
    } else if (implementType == ThrowImplementType.discus) {
      _draw3DDiscus(canvas, size, alphaRad, spinAngle);
    } else {
      _draw3DShotPut(canvas, size, alphaRad);
    }
  }

  void _draw3DJavelin(
    Canvas canvas,
    Size size,
    double alphaRad,
    double spinAngle,
  ) {
    const halfLen = 130.0;
    final cosA = math.cos(alphaRad);
    final sinA = math.sin(alphaRad);

    // Spearhead Tip (Right/Front)
    final tipLocal = Vector3D(halfLen * cosA, halfLen * sinA, 0);
    final tipProj = _project(tipLocal, size);

    // Tail Fin End (Left/Back)
    final tailLocal = Vector3D(-halfLen * cosA, -halfLen * sinA, 0);
    final tailProj = _project(tailLocal, size);

    // Center of Gravity (CG) - 40mm forward of center
    final cgLocal = Vector3D(20.0 * cosA, 20.0 * sinA, 0);
    final cgProj = _project(cgLocal, size);

    // Center of Pressure (CP) - behind CG creating nose-down moment
    final cpLocal = Vector3D(2.0 * cosA, 2.0 * sinA, 0);
    final cpProj = _project(cpLocal, size);

    // Draw Shaft Segments
    canvas.drawLine(
      Offset(tailProj.x, tailProj.y),
      Offset(tipProj.x, tipProj.y),
      _shaftPaint,
    );

    // Cord Grip (Center section wrapped in textured cord)
    final gripStart = Vector3D(-24 * cosA, -24 * sinA, 0);
    final gripEnd = Vector3D(16 * cosA, 16 * sinA, 0);
    final pGrip1 = _project(gripStart, size);
    final pGrip2 = _project(gripEnd, size);
    canvas.drawLine(
      Offset(pGrip1.x, pGrip1.y),
      Offset(pGrip2.x, pGrip2.y),
      _gripPaint,
    );

    // Hardened Steel Spear Tip
    final spearConeStart = Vector3D(
      (halfLen - 26) * cosA,
      (halfLen - 26) * sinA,
      0,
    );
    final pCone = _project(spearConeStart, size);
    canvas.drawLine(
      Offset(pCone.x, pCone.y),
      Offset(tipProj.x, tipProj.y),
      _spearPaint,
    );

    // Draw CG Marker (World Athletics Technical Center of Gravity)
    canvas.drawCircle(Offset(cgProj.x, cgProj.y), 4.5, _cgPaint);

    // Draw CP Marker (Center of Pressure)
    canvas.drawCircle(Offset(cpProj.x, cpProj.y), 3.5, _cpPaint);
  }

  void _draw3DDiscus(
    Canvas canvas,
    Size size,
    double alphaRad,
    double spinAngle,
  ) {
    final cosA = math.cos(alphaRad);
    final sinA = math.sin(alphaRad);

    // Draw Concentric Elliptical Rings of Discus in 3D
    const radius = 64.0;
    _streamPath.reset();
    bool first = true;
    for (int deg = 0; deg <= 360; deg += 15) {
      final rad = deg * math.pi / 180.0 + spinAngle;
      final localX = radius * math.cos(rad);
      final localZ = radius * math.sin(rad);

      // Rotate by angle of attack
      final xA = localX * cosA;
      final yA = localX * sinA;

      final pt = _project(Vector3D(xA, yA, localZ), size);
      if (first) {
        _streamPath.moveTo(pt.x, pt.y);
        first = false;
      } else {
        _streamPath.lineTo(pt.x, pt.y);
      }
    }
    canvas.drawPath(_streamPath, _rimPaint);
    canvas.drawPath(_streamPath, _carbonDiscPaint);

    // Center Metal Hub
    final hubProj = _project(Vector3D(0, 0, 0), size);
    canvas.drawCircle(Offset(hubProj.x, hubProj.y), 7.0, _hubPaint);
  }

  void _draw3DShotPut(Canvas canvas, Size size, double alphaRad) {
    const radius = 38.0;
    final centerProj = _project(Vector3D(0, 0, 0), size);

    // Metallic Gradient Sphere
    final spherePaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFCFD8DC),
              const Color(0xFF78909C),
              const Color(0xFF263238),
            ],
            stops: const [0.0, 0.6, 1.0],
            center: const Alignment(-0.3, -0.3),
          ).createShader(
            Rect.fromCircle(
              center: Offset(centerProj.x, centerProj.y),
              radius: radius * zoom,
            ),
          );

    canvas.drawCircle(
      Offset(centerProj.x, centerProj.y),
      radius * zoom,
      spherePaint,
    );
  }

  void _drawForceVectors(Canvas canvas, Size size) {
    final centerProj = _project(Vector3D(0, 0, 0), size);
    final ox = centerProj.x;
    final oy = centerProj.y;

    // 1. Lift Vector L (Green, pointing up perpendicular to flow)
    if (liftForceN > 0.5) {
      final liftLen = (liftForceN * 4.5).clamp(12.0, 75.0);
      canvas.drawLine(Offset(ox, oy), Offset(ox, oy - liftLen), _liftPaint);
      _drawArrowTip(
        canvas,
        Offset(ox, oy - liftLen),
        -math.pi / 2,
        const Color(0xFF2ECC71),
      );
    }

    // 2. Drag Vector D (Red/Orange, pointing backward with flow)
    final dragLen = (dragForceN * 4.0).clamp(10.0, 65.0);
    canvas.drawLine(Offset(ox, oy), Offset(ox - dragLen, oy), _dragPaint);
    _drawArrowTip(
      canvas,
      Offset(ox - dragLen, oy),
      math.pi,
      const Color(0xFFFF5252),
    );

    // 3. Gravity Vector W = mg (Gold, pointing down)
    const gravLen = 28.0;
    canvas.drawLine(Offset(ox, oy), Offset(ox, oy + gravLen), _gravPaint);
    _drawArrowTip(
      canvas,
      Offset(ox, oy + gravLen),
      math.pi / 2,
      const Color(0xFFFFD700),
    );
  }

  void _drawArrowTip(Canvas canvas, Offset tip, double angle, Color color) {
    _arrowPaint.color = color;
    final p1 = Offset(
      tip.dx - 8 * math.cos(angle - 0.4),
      tip.dy - 8 * math.sin(angle - 0.4),
    );
    final p2 = Offset(
      tip.dx - 8 * math.cos(angle + 0.4),
      tip.dy - 8 * math.sin(angle + 0.4),
    );
    _arrowPath.reset();
    _arrowPath.moveTo(tip.dx, tip.dy);
    _arrowPath.lineTo(p1.dx, p1.dy);
    _arrowPath.lineTo(p2.dx, p2.dy);
    _arrowPath.close();
    canvas.drawPath(_arrowPath, _arrowPaint);
  }

  @override
  bool shouldRepaint(covariant _Spatial3DJavelinAeroPainter oldDelegate) =>
      true;
}
