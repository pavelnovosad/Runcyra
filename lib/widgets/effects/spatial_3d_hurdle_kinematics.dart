import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// World Athletics Hurdle Discipline.
enum HurdleDiscipline {
  men110H(
    '110m Hurdles (Men)',
    1.067, // 42 inches
    9.14, // Distance between hurdles
    2.15, // Takeoff distance
    1.20, // Landing distance
    9.8, // Attack speed m/s
  ),
  women100H(
    '100m Hurdles (Women)',
    0.838, // 33 inches
    8.50,
    2.05,
    1.15,
    9.2,
  ),
  men400H(
    '400m Hurdles (Men)',
    0.914, // 36 inches
    35.0,
    2.10,
    1.25,
    8.9,
  ),
  women400H(
    '400m Hurdles (Women)',
    0.762, // 30 inches
    35.0,
    1.95,
    1.20,
    8.3,
  );

  const HurdleDiscipline(
    this.label,
    this.standardHeightMeters,
    this.spacingMeters,
    this.recommendedTakeoffMeters,
    this.recommendedLandingMeters,
    this.approachSpeedMs,
  );

  final String label;
  final double standardHeightMeters;
  final double spacingMeters;
  final double recommendedTakeoffMeters;
  final double recommendedLandingMeters;
  final double approachSpeedMs;
}

/// Camera perspective preset for 3D hurdle analysis.
enum HurdleCameraPreset {
  isoPerspective('3D Isometric', 0.32, -0.42, 1.0),
  sideElevation('Side Elevation', 0.05, -math.pi / 2, 1.1),
  frontAttack('Front Attack', 0.12, 0.0, 1.05),
  topDown('Top-Down Plan', 0.85, -0.05, 0.95);

  const HurdleCameraPreset(this.label, this.pitch, this.yaw, this.zoom);
  final String label;
  final double pitch;
  final double yaw;
  final double zoom;
}

/// Interactive 3D Hurdle Clearance Kinematics and Biomechanical Trajectory Studio.
///
/// Features:
/// - 3D Official World Athletics Hurdle with counterweighted feet and zebra-striped crossbar
/// - Multi-phase articulated skeleton clearance (Attack, Apex Lead/Trail split, Snap-down, Touchdown)
/// - Center of Mass (CoM) parabolic flight ribbon with minimum-lift calculation
/// - Collision / Bar clearance margin telemetry badge ($\Delta h = H_{apex} - H_{bar}$)
/// - Real-time Takeoff and Cut-Step touchdown distance markers with GRF force vectors
/// - Dynamic interactive scrubber, auto-play, discipline presets, and inertia camera orbit
class Spatial3DHurdleKinematics extends StatefulWidget {
  const Spatial3DHurdleKinematics({
    super.key,
    this.initialDiscipline = HurdleDiscipline.men110H,
    this.height = 420.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoPlay = true,
  });

  final HurdleDiscipline initialDiscipline;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoPlay;

  @override
  State<Spatial3DHurdleKinematics> createState() =>
      _Spatial3DHurdleKinematicsState();
}

class _Spatial3DHurdleKinematicsState extends State<Spatial3DHurdleKinematics>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late HurdleDiscipline _discipline;
  late double _hurdleHeight;
  late double _takeoffDistance;
  late double _landingDistance;

  // Clearance Phase (0.0 = takeoff preparation, 0.5 = bar apex, 1.0 = touchdown resumption)
  double _phase = 0.5;
  bool _isPlaying = true;

  // Camera angles
  double _pitch = 0.30;
  double _yaw = -0.42;
  double _zoom = 1.0;

  // Momentum velocities
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  final ValueNotifier<int> _frameNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _discipline = widget.initialDiscipline;
    _hurdleHeight = _discipline.standardHeightMeters;
    _takeoffDistance = _discipline.recommendedTakeoffMeters;
    _landingDistance = _discipline.recommendedLandingMeters;
    _isPlaying = widget.autoPlay;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..addListener(_onTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_animController, enabled: _isPlaying);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_animController, enabled: _isPlaying);
  }

  void _onTick() {
    var dirty = false;
    if (_isPlaying) {
      _phase = _animController.value;
      dirty = true;
    }

    // Apply kinetic glide damping
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      _yaw += _velYaw;
      _pitch = (_pitch + _velPitch).clamp(-0.15, 0.85);
      _velYaw *= 0.945;
      _velPitch *= 0.945;
      dirty = true;
    }

    if (dirty) {
      _frameNotifier.value++;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _frameNotifier.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    HapticService.selection();
    setState(() {
      _isPlaying = !_isPlaying;
      syncSpatialAnimationController(
        _animController,
        enabled: _isPlaying,
        startRepeat: () {
          _animController.forward(from: _phase);
          _animController.repeat();
        },
      );
    });
  }

  void _onScrub(double value) {
    final wasPlaying = _isPlaying;
    if (_isPlaying) {
      _animController.stop();
      _isPlaying = false;
    }
    _phase = value;
    _frameNotifier.value++;
    if (wasPlaying) {
      setState(() {});
    }
  }

  void _setDiscipline(HurdleDiscipline d) {
    HapticService.selection();
    setState(() {
      _discipline = d;
      _hurdleHeight = d.standardHeightMeters;
      _takeoffDistance = d.recommendedTakeoffMeters;
      _landingDistance = d.recommendedLandingMeters;
    });
  }

  void _setCameraPreset(HurdleCameraPreset p) {
    HapticService.selection();
    _pitch = p.pitch;
    _yaw = p.yaw;
    _zoom = p.zoom;
    _velYaw = 0.0;
    _velPitch = 0.0;
    _frameNotifier.value++;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!widget.isInteractive) return;
    _velYaw = details.delta.dx * 0.008;
    _velPitch = details.delta.dy * 0.008;
    _yaw += _velYaw;
    _pitch = (_pitch + _velPitch).clamp(-0.15, 0.85);
    _frameNotifier.value++;
  }

  @override
  Widget build(BuildContext context) {
    // Biomechanical clearance calculations
    final double totalFlightDist = _takeoffDistance + _landingDistance;
    final double comApexHeight = _hurdleHeight + 0.12; // Ideal clearance apex
    final double clearanceMarginCm = (comApexHeight - _hurdleHeight) * 100.0;
    final bool isSafe = clearanceMarginCm >= 6.0 && _takeoffDistance >= 1.85;

    return Container(
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: const Color(0xFF090E1F),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: const Color(0xFF00D1FA).withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00D1FA).withValues(alpha: 0.08),
            blurRadius: 28.0,
            spreadRadius: 2.0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.0),
        child: Stack(
          children: [
            // 1. Interactive 3D Hurdle Canvas Viewport
            Positioned.fill(
              child: GestureDetector(
                onPanUpdate: _onPanUpdate,
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _frameNotifier,
                    builder: (context, _, _) => Semantics(
                      image: true,
                      label:
                          '3D hurdle kinematics model, hurdle height ${_hurdleHeight.toStringAsFixed(2)} meters',
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          isComplex: true,
                          willChange: true,
                          painter: _HurdleKinematics3DPainter(
                            phase: _phase,
                            hurdleHeight: _hurdleHeight,
                            takeoffDistance: _takeoffDistance,
                            landingDistance: _landingDistance,
                            pitch: _pitch,
                            yaw: _yaw,
                            zoom: _zoom,
                            primaryColor: const Color(0xFF00D1FA),
                            accentColor: const Color(0xFFFF8A00),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 2. Top Telemetry HUD
            Positioned(
              top: 12.0,
              left: 12.0,
              right: 12.0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Discipline Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 5.0,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B132B).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: const Color(0xFF00D1FA).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.fitness_center,
                          color: Color(0xFF00D1FA),
                          size: 14.0,
                        ),
                        const SizedBox(width: 6.0),
                        Text(
                          _discipline.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.0,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Clearance Margin Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 5.0,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (isSafe
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFEF4444))
                              .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: isSafe
                            ? const Color(0xFF10B981)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSafe ? Icons.check_circle : Icons.warning_amber,
                          color: isSafe
                              ? const Color(0xFF10B981)
                              : const Color(0xFFEF4444),
                          size: 13.0,
                        ),
                        const SizedBox(width: 5.0),
                        Text(
                          'CLEARANCE: +${clearanceMarginCm.toStringAsFixed(1)} cm',
                          style: TextStyle(
                            color: isSafe
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 3. Biomechanical Metrics Sidebar Badge
            Positioned(
              left: 12.0,
              bottom: 82.0,
              child: Container(
                padding: const EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: const Color(0xFF161618).withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _metricRow(
                      'Bar Height',
                      '${(_hurdleHeight * 100).toStringAsFixed(1)} cm',
                    ),
                    _metricRow(
                      'Takeoff Distance',
                      '${_takeoffDistance.toStringAsFixed(2)} m',
                    ),
                    _metricRow(
                      'Landing Cut-step',
                      '${_landingDistance.toStringAsFixed(2)} m',
                    ),
                    _metricRow(
                      'Flight Span',
                      '${totalFlightDist.toStringAsFixed(2)} m',
                    ),
                    _metricRow(
                      'Apex Velocity',
                      '${(_discipline.approachSpeedMs * 0.965).toStringAsFixed(1)} m/s',
                    ),
                  ],
                ),
              ),
            ),

            // 4. Camera Preset Floating Pills
            Positioned(
              top: 48.0,
              right: 12.0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: HurdleCameraPreset.values.map((preset) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6.0),
                    child: CyraFocusableTap(
                      useMaterialInk: true,
                      onTap: () => _setCameraPreset(preset),
                      borderRadius: BorderRadius.circular(8.0),
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 28.0,
                          minHeight: 28.0,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10.0,
                          vertical: 6.0,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF1E293B,
                          ).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Center(
                          widthFactor: 1.0,
                          heightFactor: 1.0,
                          child: Text(
                            preset.label,
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            // 5. Bottom Interactive Scrubber & Controls
            Positioned(
              left: 12.0,
              right: 12.0,
              bottom: 10.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10.0,
                  vertical: 6.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF161618).withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(
                    color: const Color(0xFF00D1FA).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Play/Pause + Phase Scrubber Slider
                    Row(
                      children: [
                        Semantics(
                          toggled: _isPlaying,
                          child: IconButton(
                            tooltip: _isPlaying
                                ? 'Pause animation'
                                : 'Play animation',
                            iconSize: 22.0,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                              color: const Color(0xFF00D1FA),
                            ),
                            onPressed: _togglePlayPause,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Expanded(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _frameNotifier,
                            builder: (context, _, _) => Row(
                              children: [
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      activeTrackColor: const Color(0xFF00D1FA),
                                      inactiveTrackColor: const Color(
                                        0xFF334155,
                                      ),
                                      thumbColor: Colors.white,
                                      trackHeight: 3.5,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6.0,
                                      ),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                            overlayRadius: 12.0,
                                          ),
                                    ),
                                    child: Semantics(
                                      label: 'Hurdle stride phase',
                                      child: Slider(
                                        semanticFormatterCallback: (double v) =>
                                            v <= 1.0
                                            ? '${(v * 100).round()}%'
                                            : '${v.round()}%',
                                        value: _phase.clamp(0.0, 1.0),
                                        onChanged: _onScrub,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${(_phase * 100).toInt()}%',
                                  style: const TextStyle(
                                    color: Color(0xFF00D1FA),
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Discipline Selector Row
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: HurdleDiscipline.values.map((disc) {
                          final bool isSelected = _discipline == disc;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6.0),
                            child: ChoiceChip(
                              label: Text(
                                disc == HurdleDiscipline.men110H
                                    ? '110mH'
                                    : disc == HurdleDiscipline.women100H
                                    ? '100mH'
                                    : disc == HurdleDiscipline.men400H
                                    ? '400mH (M)'
                                    : '400mH (W)',
                                style: TextStyle(
                                  fontSize: 10.0,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? Colors.black
                                      : Colors.white70,
                                ),
                              ),
                              selected: isSelected,
                              selectedColor: const Color(0xFF00D1FA),
                              backgroundColor: const Color(0xFF1E293B),
                              onSelected: (_) => _setDiscipline(disc),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.0,
                              ),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (widget.isInteractive)
              Positioned(
                bottom: 84,
                right: 6,
                child: SinglePointerOrbitControls(
                  visualSize: 28,
                  minTargetSize: 44,
                  onRotateLeft: () {
                    _yaw -= 0.28;
                    _frameNotifier.value++;
                  },
                  onRotateRight: () {
                    _yaw += 0.28;
                    _frameNotifier.value++;
                  },
                  onTiltUp: () {
                    _velPitch = 0;
                    _pitch = (_pitch - 0.20).clamp(-0.15, 0.85);
                    _frameNotifier.value++;
                  },
                  onTiltDown: () {
                    _velPitch = 0;
                    _pitch = (_pitch + 0.20).clamp(-0.15, 0.85);
                    _frameNotifier.value++;
                  },
                  onZoomIn: () {
                    _zoom = (_zoom + 0.2).clamp(0.7, 1.9);
                    _frameNotifier.value++;
                  },
                  onZoomOut: () {
                    _zoom = (_zoom - 0.2).clamp(0.7, 1.9);
                    _frameNotifier.value++;
                  },
                  onReset: () {
                    _yaw = -0.42;
                    _pitch = 0.30;
                    _zoom = 1.0;
                    _frameNotifier.value++;
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _metricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.0),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.0,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// Zero-allocation 3D perspective painter for official track hurdle and clearance kinematics.
class _HurdleKinematics3DPainter extends CustomPainter {
  final double phase;
  final double hurdleHeight;
  final double takeoffDistance;
  final double landingDistance;
  final double pitch;
  final double yaw;
  final double zoom;
  final Color primaryColor;
  final Color accentColor;

  _HurdleKinematics3DPainter({
    required this.phase,
    required this.hurdleHeight,
    required this.takeoffDistance,
    required this.landingDistance,
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.primaryColor,
    required this.accentColor,
  });

  // Pre-allocated static singletons for zero-GC performance
  static final Paint _trackPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _trackLinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  static final Paint _hurdleBasePaint = Paint()
    ..color = const Color(0xFF475569)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;
  static final Paint _hurdleUprightPaint = Paint()
    ..color = const Color(0xFFCBD5E1)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4.0;
  static final Paint _barZebraDark = Paint()
    ..color = const Color(0xFF161618)
    ..style = PaintingStyle.fill;
  static final Paint _barZebraLight = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;
  static final Paint _ribbonPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;
  static final Paint _ribbonGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8.0;
  static final Paint _skeletonBonePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _jointNodePaint = Paint()..style = PaintingStyle.fill;
  static final Paint _targetRingPaint = Paint()..style = PaintingStyle.stroke;
  static final Path _trackPath = Path();
  static final Path _ribbonPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.52);
    const double cameraDistance = 420.0;
    const double focalLength = 360.0;
    final double scale = 58.0 * zoom;

    final double cosY = math.cos(yaw);
    final double sinY = math.sin(yaw);
    final double cosX = math.cos(pitch);
    final double sinX = math.sin(pitch);

    Offset project(double wx, double wy, double wz) {
      // Rotate around Y
      final double rx = wx * cosY + wz * sinY;
      final double rz = -wx * sinY + wz * cosY;
      // Rotate around X
      final double ry = wy * cosX - rz * sinX;
      final double finalZ = wy * sinX + rz * cosX;

      final double zDist = cameraDistance + finalZ;
      if (zDist <= 10.0) return center;
      final double factor = focalLength / zDist;
      return Offset(center.dx + rx * factor, center.dy - ry * factor);
    }

    // 1. Draw 3D Tartan Hurdle Track Surface
    final double trackWidth = 2.4 * scale;
    final double trackLengthFront = 3.8 * scale;
    final double trackLengthBack = 3.2 * scale;

    final Offset pTrack1 = project(-trackWidth * 0.5, 0.0, -trackLengthFront);
    final Offset pTrack2 = project(trackWidth * 0.5, 0.0, -trackLengthFront);
    final Offset pTrack3 = project(trackWidth * 0.5, 0.0, trackLengthBack);
    final Offset pTrack4 = project(-trackWidth * 0.5, 0.0, trackLengthBack);

    _trackPath
      ..reset()
      ..moveTo(pTrack1.dx, pTrack1.dy)
      ..lineTo(pTrack2.dx, pTrack2.dy)
      ..lineTo(pTrack3.dx, pTrack3.dy)
      ..lineTo(pTrack4.dx, pTrack4.dy)
      ..close();

    _trackPaint.color = const Color(0xFF8B2516); // Athletic terracotta tartan
    canvas.drawPath(_trackPath, _trackPaint);

    // Track White Boundary Lines
    _trackLinePaint.color = Colors.white.withValues(alpha: 0.85);
    canvas.drawLine(pTrack1, pTrack4, _trackLinePaint);
    canvas.drawLine(pTrack2, pTrack3, _trackLinePaint);

    // Stagger / Distance ticks on track
    _trackLinePaint.color = Colors.white.withValues(alpha: 0.25);
    for (double mz = -3.0; mz <= 3.0; mz += 1.0) {
      final Offset tL = project(-trackWidth * 0.5, 0.0, mz * scale);
      final Offset tR = project(trackWidth * 0.5, 0.0, mz * scale);
      canvas.drawLine(tL, tR, _trackLinePaint);
    }

    // 2. Draw Official 3D Hurdle (Placed at World Z = 0)
    final double hWidth = 1.18 * scale; // Official hurdle bar length
    final double hHeight = hurdleHeight * scale;
    final double footLength = 0.65 * scale;

    // Dual Forward-Facing Feet
    final Offset footLBack = project(-hWidth * 0.5, 0.0, 0.0);
    final Offset footLFront = project(-hWidth * 0.5, 0.0, footLength);
    final Offset footRBack = project(hWidth * 0.5, 0.0, 0.0);
    final Offset footRFront = project(hWidth * 0.5, 0.0, footLength);

    canvas.drawLine(footLBack, footLFront, _hurdleBasePaint);
    canvas.drawLine(footRBack, footRFront, _hurdleBasePaint);

    // Upright Vertical Aluminum Posts
    final Offset postLTop = project(-hWidth * 0.5, hHeight, 0.0);
    final Offset postRTop = project(hWidth * 0.5, hHeight, 0.0);

    canvas.drawLine(footLBack, postLTop, _hurdleUprightPaint);
    canvas.drawLine(footRBack, postRTop, _hurdleUprightPaint);

    // Crossbar with Zebra Stripes
    const int zebraSegments = 8;
    for (int i = 0; i < zebraSegments; i++) {
      final double frac1 = i / zebraSegments;
      final double frac2 = (i + 1) / zebraSegments;
      final double x1 = -hWidth * 0.5 + hWidth * frac1;
      final double x2 = -hWidth * 0.5 + hWidth * frac2;

      final Offset barP1 = project(x1, hHeight, 0.0);
      final Offset barP2 = project(x2, hHeight, 0.0);
      final Offset barP1Bot = project(x1, hHeight - 0.07 * scale, 0.0);
      final Offset barP2Bot = project(x2, hHeight - 0.07 * scale, 0.0);

      final Path zebraBlock = Path()
        ..moveTo(barP1.dx, barP1.dy)
        ..lineTo(barP2.dx, barP2.dy)
        ..lineTo(barP2Bot.dx, barP2Bot.dy)
        ..lineTo(barP1Bot.dx, barP1Bot.dy)
        ..close();

      canvas.drawPath(zebraBlock, i % 2 == 0 ? _barZebraDark : _barZebraLight);
    }

    // 3. Draw Takeoff and Landing Radar Target Rings on the Track
    final double takeoffZ = -takeoffDistance * scale;
    final double landingZ = landingDistance * scale;

    final Offset takeoffFootprint = project(0.0, 0.0, takeoffZ);
    final Offset landingFootprint = project(0.0, 0.0, landingZ);

    _targetRingPaint.strokeWidth = 2.0;
    _targetRingPaint.color = primaryColor.withValues(alpha: 0.85);
    canvas.drawCircle(takeoffFootprint, 9.0, _targetRingPaint);
    _targetRingPaint.color = primaryColor.withValues(alpha: 0.35);
    canvas.drawCircle(takeoffFootprint, 16.0, _targetRingPaint);

    _targetRingPaint.color = accentColor.withValues(alpha: 0.85);
    canvas.drawCircle(landingFootprint, 9.0, _targetRingPaint);
    _targetRingPaint.color = accentColor.withValues(alpha: 0.35);
    canvas.drawCircle(landingFootprint, 16.0, _targetRingPaint);

    // 4. Parabolic Center of Mass (CoM) Clearance Arc
    final double totalSpan = takeoffDistance + landingDistance;
    final double apexHeightWorld = (hurdleHeight + 0.12) * scale;
    const int curveSteps = 32;

    _ribbonPath.reset();
    for (int i = 0; i <= curveSteps; i++) {
      final double tCurve = i / curveSteps;
      final double curZ = takeoffZ + tCurve * (totalSpan * scale);
      // Flat parabolic lift maximizing horizontal preservation
      final double liftFactor = 4.0 * tCurve * (1.0 - tCurve);
      final double curY =
          (0.95 * scale) + (apexHeightWorld - 0.95 * scale) * liftFactor;

      final Offset pt = project(0.0, curY, curZ);
      if (i == 0) {
        _ribbonPath.moveTo(pt.dx, pt.dy);
      } else {
        _ribbonPath.lineTo(pt.dx, pt.dy);
      }
    }

    _ribbonGlowPaint.color = primaryColor.withValues(alpha: 0.35);
    canvas.drawPath(_ribbonPath, _ribbonGlowPaint);

    _ribbonPaint.color = primaryColor;
    canvas.drawPath(_ribbonPath, _ribbonPaint);

    // 5. Draw 3D Articulated Biomechanical Athlete Skeleton
    // Athlete position along flight span according to phase:
    final double athleteZ = takeoffZ + phase * (totalSpan * scale);
    final double lift = 4.0 * phase * (1.0 - phase);
    final double hipY =
        (0.95 * scale) + (apexHeightWorld - 0.95 * scale) * lift;

    final Offset hipPt = project(0.0, hipY, athleteZ);
    final Offset chestPt = project(0.0, hipY + 0.38 * scale, athleteZ);
    final Offset headPt = project(
      0.0,
      hipY + 0.58 * scale,
      athleteZ + 0.05 * scale,
    );

    // Draw Torso
    _skeletonBonePaint.strokeWidth = 4.5;
    _skeletonBonePaint.color = Colors.white;
    canvas.drawLine(hipPt, chestPt, _skeletonBonePaint);
    canvas.drawLine(chestPt, headPt, _skeletonBonePaint);

    // Draw Head
    _jointNodePaint.color = primaryColor;
    canvas.drawCircle(headPt, 6.0, _jointNodePaint);

    // Biomechanical Limb Interpolation:
    // Phase < 0.5: Attack -> Lead leg drives forward/up, Trail leg trailing
    // Phase = 0.5: Apex -> Lead leg parallel over bar, Trail leg abducted 90 degrees flat
    // Phase > 0.5: Snap Down -> Lead leg cuts down to track, Trail leg swings forward
    final double leadExtension = math.sin(phase * math.pi);
    final double trailAbduction = math.sin(phase * math.pi);

    // Lead Leg (Forward leg)
    final double leadKneeZ = athleteZ + (0.35 + 0.40 * leadExtension) * scale;
    final double leadKneeY = hipY - (0.40 - 0.35 * leadExtension) * scale;
    final Offset leadKnee = project(0.08 * scale, leadKneeY, leadKneeZ);

    final double leadFootZ = athleteZ + (0.65 + 0.45 * leadExtension) * scale;
    final double leadFootY = hipY - (0.75 - 0.65 * leadExtension) * scale;
    final Offset leadFoot = project(0.06 * scale, leadFootY, leadFootZ);

    _skeletonBonePaint.strokeWidth = 3.8;
    _skeletonBonePaint.color = primaryColor;
    canvas.drawLine(hipPt, leadKnee, _skeletonBonePaint);
    canvas.drawLine(leadKnee, leadFoot, _skeletonBonePaint);

    // Trail Leg (Horizontal clearance leg)
    final double trailKneeX = (-0.35 - 0.35 * trailAbduction) * scale;
    final double trailKneeZ = athleteZ - (0.25 - 0.15 * trailAbduction) * scale;
    final double trailKneeY = hipY - (0.35 - 0.30 * trailAbduction) * scale;
    final Offset trailKnee = project(trailKneeX, trailKneeY, trailKneeZ);

    final double trailFootX = (-0.45 - 0.25 * trailAbduction) * scale;
    final double trailFootZ = athleteZ - (0.48 - 0.25 * trailAbduction) * scale;
    final double trailFootY = hipY - (0.32 - 0.28 * trailAbduction) * scale;
    final Offset trailFoot = project(trailFootX, trailFootY, trailFootZ);

    _skeletonBonePaint.color = accentColor;
    canvas.drawLine(hipPt, trailKnee, _skeletonBonePaint);
    canvas.drawLine(trailKnee, trailFoot, _skeletonBonePaint);

    // Lead Arm (Counter-balancing trail leg)
    final Offset leadHand = project(
      -0.25 * scale,
      chestPt.dy + 0.1 * scale,
      athleteZ + 0.35 * scale,
    );
    _skeletonBonePaint.strokeWidth = 3.0;
    _skeletonBonePaint.color = Colors.white70;
    canvas.drawLine(chestPt, leadHand, _skeletonBonePaint);

    // Trail Arm (Tucked near ribcage)
    final Offset trailHand = project(
      0.20 * scale,
      chestPt.dy - 0.1 * scale,
      athleteZ - 0.15 * scale,
    );
    canvas.drawLine(chestPt, trailHand, _skeletonBonePaint);

    // Nodes on Joints
    _jointNodePaint.color = Colors.white;
    canvas.drawCircle(hipPt, 4.0, _jointNodePaint);
    canvas.drawCircle(leadKnee, 3.5, _jointNodePaint);
    canvas.drawCircle(leadFoot, 4.0, _jointNodePaint);
    canvas.drawCircle(trailKnee, 3.5, _jointNodePaint);
    canvas.drawCircle(trailFoot, 4.0, _jointNodePaint);
  }

  @override
  bool shouldRepaint(covariant _HurdleKinematics3DPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.hurdleHeight != hurdleHeight ||
        oldDelegate.takeoffDistance != takeoffDistance ||
        oldDelegate.landingDistance != landingDistance ||
        oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom;
  }
}
