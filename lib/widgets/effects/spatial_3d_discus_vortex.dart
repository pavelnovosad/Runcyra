import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// World Athletics Discus Throw Preset Profile.
class DiscusPreset {
  const DiscusPreset({
    required this.athleteName,
    required this.distanceMeters,
    required this.releaseSpeedMs,
    required this.releaseAngleDeg,
    required this.spinRpm,
    required this.hipShoulderSepDeg,
    required this.notes,
  });

  final String athleteName;
  final double distanceMeters;
  final double releaseSpeedMs;
  final double releaseAngleDeg;
  final double spinRpm;
  final double hipShoulderSepDeg;
  final String notes;

  static const List<DiscusPreset> all = [
    DiscusPreset(
      athleteName: 'Mykolas Alekna (74.35m WR)',
      distanceMeters: 74.35,
      releaseSpeedMs: 25.8,
      releaseAngleDeg: 36.2,
      spinRpm: 460,
      hipShoulderSepDeg: 68.0,
      notes:
          'Historický světový rekord (Ramona 2024), ideální aerodynamický vztlak.',
    ),
    DiscusPreset(
      athleteName: 'Jürgen Schult (74.08m)',
      distanceMeters: 74.08,
      releaseSpeedMs: 25.4,
      releaseAngleDeg: 35.8,
      spinRpm: 440,
      hipShoulderSepDeg: 65.0,
      notes: 'Legendární rekord platný téměř 38 let (1986).',
    ),
    DiscusPreset(
      athleteName: 'Sandra Elkasević (71.41m)',
      distanceMeters: 71.41,
      releaseSpeedMs: 24.9,
      releaseAngleDeg: 37.0,
      spinRpm: 430,
      hipShoulderSepDeg: 66.5,
      notes: 'Extrémní rychlost v odhodovém kruhu a stabilní gyroskopický let.',
    ),
    DiscusPreset(
      athleteName: 'Desetibojařský Standard (48.50m)',
      distanceMeters: 48.50,
      releaseSpeedMs: 21.2,
      releaseAngleDeg: 34.5,
      spinRpm: 380,
      hipShoulderSepDeg: 54.0,
      notes: 'Klíčová technická disciplína druhého dne víceboje (840 bodů).',
    ),
  ];
}

/// Camera perspective preset for 3D discus & rotational throws.
enum DiscusCameraPreset {
  cageIso('3D Klec & Výseč', 0.32, -0.45, 1.0),
  circlePOV('Detail Kruhu', 0.12, -0.15, 1.35),
  sectorFlight('Boční Let', 0.08, -math.pi / 2, 1.05),
  topDownSector('Půdorys Sektoru', 0.88, 0.0, 0.92);

  const DiscusCameraPreset(this.label, this.pitch, this.yaw, this.zoom);
  final String label;
  final double pitch;
  final double yaw;
  final double zoom;
}

/// Interactive 3D Discus Throw & Rotational Biomechanics Vortex Studio.
///
/// Features:
/// - World Athletics 2.50m throwing circle with steel rim and layout divider
/// - Protective safety netting cage structure with steel uprights
/// - 34.92° landing sector with distance arcs (40m, 50m, 60m, 70m, 80m)
/// - Articulated skeleton executing rotational 1.5-turn technique:
///   1. Windup & Wide Sweep Entry
///   2. Airborne Non-Support Pivot
///   3. Power Position & Torque Accrual ($\Delta\theta_{\text{hip-shoulder}}$)
///   4. Release snap with gyroscopic spin
///   5. Aerodynamic flight trajectory & particle wake vortex
/// - Interactive camera orbit with inertia glide, scrubber, and historical presets.
class Spatial3DDiscusThrowVortex extends StatefulWidget {
  const Spatial3DDiscusThrowVortex({
    super.key,
    this.initialPresetIndex = 0,
    this.height = 430.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoPlay = true,
  });

  final int initialPresetIndex;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoPlay;

  @override
  State<Spatial3DDiscusThrowVortex> createState() =>
      _Spatial3DDiscusThrowVortexState();
}

class _Spatial3DDiscusThrowVortexState extends State<Spatial3DDiscusThrowVortex>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late DiscusPreset _currentPreset;

  // Camera angles
  double _pitch = 0.32;
  double _yaw = -0.45;
  double _zoom = 1.0;
  double _pitchVelocity = 0.0;
  double _yawVelocity = 0.0;

  // Simulation controls
  bool _isPlaying = true;
  DiscusCameraPreset _activeCamera = DiscusCameraPreset.cageIso;

  late double _customDistance;

  @override
  void initState() {
    super.initState();
    _currentPreset = DiscusPreset
        .all[widget.initialPresetIndex.clamp(0, DiscusPreset.all.length - 1)];
    _customDistance = _currentPreset.distanceMeters;
    _pitch = _activeCamera.pitch;
    _yaw = _activeCamera.yaw;
    _zoom = _activeCamera.zoom;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    );

    if (!widget.autoPlay) {
      _animController.value = 0.65; // Power position default
      _isPlaying = false;
    }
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

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _applyCameraPreset(DiscusCameraPreset preset) {
    setState(() {
      _activeCamera = preset;
      _pitch = preset.pitch;
      _yaw = preset.yaw;
      _zoom = preset.zoom;
      _pitchVelocity = 0.0;
      _yawVelocity = 0.0;
    });
    HapticService.selection();
  }

  void _togglePlay() {
    setState(() {
      _isPlaying = !_isPlaying;
      syncSpatialAnimationController(_animController, enabled: _isPlaying);
    });
    HapticService.light();
  }

  void _selectPreset(DiscusPreset preset) {
    setState(() {
      _currentPreset = preset;
      _customDistance = preset.distanceMeters;
    });
    HapticService.medium();
  }

  @override
  Widget build(BuildContext context) {
    const primaryCyan = Color(0xFF00D1FA);
    const accentOrange = Color(0xFFFF9100);

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF0C131D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // 3D Canvas
          GestureDetector(
            onPanUpdate: widget.isInteractive
                ? (details) {
                    setState(() {
                      _yawVelocity = details.delta.dx * 0.007;
                      _pitchVelocity = -details.delta.dy * 0.007;
                      _yaw += _yawVelocity;
                      _pitch = (_pitch + _pitchVelocity).clamp(-0.2, 1.4);
                    });
                  }
                : null,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _animController,
                builder: (context, _) {
                  final phase = _animController.value;
                  return Semantics(
                    image: true,
                    label:
                        '3D discus throw aerodynamics model, distance ${_customDistance.toStringAsFixed(1)} meters',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        size: Size(widget.width, widget.height),
                        painter: _DiscusVortex3DPainter(
                          phase: phase,
                          distanceMeters: _customDistance,
                          releaseSpeed: _currentPreset.releaseSpeedMs,
                          releaseAngle: _currentPreset.releaseAngleDeg,
                          spinRpm: _currentPreset.spinRpm,
                          hipShoulderSep: _currentPreset.hipShoulderSepDeg,
                          pitch: _pitch,
                          yaw: _yaw,
                          zoom: _zoom,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Top Header & Presets
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accentOrange.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: accentOrange.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Text(
                              '3D KINEMATIKA HODU DISKEM & VÍR',
                              style: TextStyle(
                                color: accentOrange,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_customDistance.toStringAsFixed(2)} m',
                            style: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _currentPreset.athleteName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Semantics(
                  toggled: _isPlaying,
                  child: IconButton(
                    onPressed: _togglePlay,
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      color: accentOrange,
                      size: 28,
                    ),
                    tooltip: _isPlaying ? 'Pozastavit' : 'Spustit',
                  ),
                ),
              ],
            ),
          ),

          // Camera View Selector (Bottom Left Pills)
          Positioned(
            bottom: 64,
            left: 12,
            child: Semantics(
              role: SemanticsRole.radioGroup,
              container: true,
              explicitChildNodes: true,
              child: Row(
                children: DiscusCameraPreset.values.map((preset) {
                  final isSelected = _activeCamera == preset;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Semantics(
                      button: false,
                      selected: isSelected,
                      checked: isSelected,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        onTap: () => _applyCameraPreset(preset),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? accentOrange.withValues(alpha: 0.25)
                                : const Color(
                                    0xFF161F2E,
                                  ).withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? accentOrange
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Center(
                            widthFactor: 1.0,
                            heightFactor: 1.0,
                            child: Text(
                              preset.label,
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.white60,
                                fontSize: 10,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Live Phase Scrubber & Presets Menu (Bottom Bar)
          Positioned(
            bottom: 8,
            left: 12,
            right: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _animController,
                  builder: (context, _) {
                    return Row(
                      children: [
                        Text(
                          _getPhaseLabel(_animController.value),
                          style: const TextStyle(
                            color: accentOrange,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: accentOrange,
                              inactiveTrackColor: Colors.white.withValues(
                                alpha: 0.15,
                              ),
                              thumbColor: primaryCyan,
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                            ),
                            child: Semantics(
                              label: 'Discus throw timeline',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    '${(v * 100).round()}%',
                                value: _animController.value,
                                onChanged: (val) {
                                  if (_isPlaying) {
                                    _animController.stop();
                                    setState(() => _isPlaying = false);
                                  }
                                  _animController.value = val;
                                },
                              ),
                            ),
                          ),
                        ),
                        // Presets Dropdown
                        PopupMenuButton<DiscusPreset>(
                          tooltip: 'Zvolit profil atleta',
                          icon: const Icon(
                            Icons.tune,
                            color: Colors.white70,
                            size: 18,
                          ),
                          color: const Color(0xFF1E293B),
                          onSelected: _selectPreset,
                          itemBuilder: (ctx) => DiscusPreset.all.map((p) {
                            return PopupMenuItem(
                              value: p,
                              child: Text(
                                p.athleteName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          if (widget.isInteractive)
            Positioned(
              top: 48,
              right: 6,
              child: SinglePointerOrbitControls(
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
                    _pitchVelocity = 0;
                    _pitch = (_pitch - 0.20).clamp(-0.2, 1.4);
                  });
                },
                onTiltDown: () {
                  setState(() {
                    _pitchVelocity = 0;
                    _pitch = (_pitch + 0.20).clamp(-0.2, 1.4);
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
                    _yaw = -0.45;
                    _pitch = 0.32;
                    _zoom = 1.0;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }

  String _getPhaseLabel(double p) {
    if (p < 0.25) return '1. Nápřah & Široký Vstup';
    if (p < 0.50) return '2. Letová Fáze & Středový Pivot';
    if (p < 0.75) return '3. Odhodové Postavení (Torze)';
    if (p < 0.88) return '4. Explozivní Odhod & Švih';
    return '5. Aerodynamický Vír & Dopad';
  }
}

/// 3D Pure Canvas Trigonometric Perspective Painter for Discus Throw & Vortex.
class _DiscusVortex3DPainter extends CustomPainter {
  static const int _maxTextCacheEntries = 64;
  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  static TextPainter _cachedTelemetry(String text) {
    final cached = _textCache[text];
    if (cached != null) return cached;
    if (_textCache.length >= _maxTextCacheEntries) {
      _textCache.remove(_textCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          backgroundColor: Color(0xCC000000),
          height: 1.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _textCache[text] = tp;
    return tp;
  }

  _DiscusVortex3DPainter({
    required this.phase,
    required this.distanceMeters,
    required this.releaseSpeed,
    required this.releaseAngle,
    required this.spinRpm,
    required this.hipShoulderSep,
    required this.pitch,
    required this.yaw,
    required this.zoom,
  });

  final double phase;
  final double distanceMeters;
  final double releaseSpeed;
  final double releaseAngle;
  final double spinRpm;
  final double hipShoulderSep;
  final double pitch;
  final double yaw;
  final double zoom;

  // Cached static paints
  static final Paint _circleConcretePaint = Paint()
    ..color = const Color(0xFF334155)
    ..style = PaintingStyle.fill;

  static final Paint _rimPaint = Paint()
    ..color = Colors.white
    ..strokeWidth = 3.0
    ..style = PaintingStyle.stroke;

  static final Paint _sectorLinePaint = Paint()
    ..color = const Color(0xFFFFD700).withValues(alpha: 0.8)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _sectorGrassPaint = Paint()
    ..color = const Color(0xFF1B382B)
    ..style = PaintingStyle.fill;

  static final Paint _cagePolePaint = Paint()
    ..color = const Color(0xFF64748B)
    ..strokeWidth = 3.5
    ..style = PaintingStyle.stroke;

  static final Paint _cageNetPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.15)
    ..strokeWidth = 1.0
    ..style = PaintingStyle.stroke;

  static final Paint _bonePaint = Paint()
    ..color = const Color(0xFF5AC8FA)
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  static final Paint _torsoPaint = Paint()
    ..color = const Color(0xFFFF9100)
    ..strokeWidth = 5.0
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  static final Paint _discusPaint = Paint()
    ..color = const Color(0xFFFFD700)
    ..style = PaintingStyle.fill;

  static final Paint _jointPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.64;

    // Viewport trigonometric scalars
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    final focalScale = 36.0 * zoom;

    // Fast 3D -> 2D Perspective Projection Helper
    Offset project(double x, double y, double z) {
      // Rotate around Y axis (Yaw)
      final rx = x * cosY - z * sinY;
      final rz = x * sinY + z * cosY;

      // Rotate around X axis (Pitch)
      final ry = y * cosP - rz * sinP;
      final depth = y * sinP + rz * cosP + 22.0;

      final pScale = focalScale / (depth > 2.0 ? depth : 2.0);
      return Offset(cx + rx * pScale, cy - ry * pScale);
    }

    // 1. Draw Landing Sector Grass & Sector Radial Lines (34.92° angle)
    _drawSector(canvas, project);

    // 2. Draw Throwing Circle (2.50m diameter at origin)
    _drawThrowingCircle(canvas, project);

    // 3. Draw Safety Cage Structure (Horseshoe netting enclosure)
    _drawCage(canvas, project);

    // 4. Draw Athlete Skeleton & Discus Motion
    _drawAthleteAndDiscus(canvas, project);

    // 5. 3D Telemetry & Landing Sector Marker
    _drawTelemetry(canvas, project);
  }

  void _drawSector(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    const sectorHalfAngle = (34.92 * math.pi / 180.0) / 2.0; // ~17.46°
    const maxSectorDist = 18.0; // Scaled 3D sector distance

    final pCenter = project(0.0, 0.0, 0.0);
    final pLeftEdge = project(
      maxSectorDist * math.cos(sectorHalfAngle),
      0.0,
      -maxSectorDist * math.sin(sectorHalfAngle),
    );
    final pRightEdge = project(
      maxSectorDist * math.cos(sectorHalfAngle),
      0.0,
      maxSectorDist * math.sin(sectorHalfAngle),
    );

    // Sector grass surface
    final sectorPath = Path()
      ..moveTo(pCenter.dx, pCenter.dy)
      ..lineTo(pLeftEdge.dx, pLeftEdge.dy)
      ..lineTo(pRightEdge.dx, pRightEdge.dy)
      ..close();
    canvas.drawPath(sectorPath, _sectorGrassPaint);

    // Sector boundary white/gold lines
    canvas.drawLine(pCenter, pLeftEdge, _sectorLinePaint);
    canvas.drawLine(pCenter, pRightEdge, _sectorLinePaint);

    // Distance Arcs (scaled: 10m, 14m, 17m representing 50m, 60m, 70m)
    for (final arcDist in [7.0, 11.0, 15.0]) {
      final pArcL = project(
        arcDist * math.cos(sectorHalfAngle),
        0.0,
        -arcDist * math.sin(sectorHalfAngle),
      );
      final pArcM = project(arcDist, 0.0, 0.0);
      final pArcR = project(
        arcDist * math.cos(sectorHalfAngle),
        0.0,
        arcDist * math.sin(sectorHalfAngle),
      );
      final arcPath = Path()
        ..moveTo(pArcL.dx, pArcL.dy)
        ..quadraticBezierTo(pArcM.dx, pArcM.dy, pArcR.dx, pArcR.dy);
      canvas.drawPath(arcPath, _cageNetPaint);
    }
  }

  void _drawThrowingCircle(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    const circleRadius = 1.25; // 2.50m diameter
    const segments = 24;
    final points = <Offset>[];

    for (int i = 0; i <= segments; i++) {
      final angle = (i / segments) * 2 * math.pi;
      final px = circleRadius * math.cos(angle);
      final pz = circleRadius * math.sin(angle);
      points.add(project(px, 0.0, pz));
    }

    final circlePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      circlePath.lineTo(points[i].dx, points[i].dy);
    }
    circlePath.close();

    canvas.drawPath(circlePath, _circleConcretePaint);
    canvas.drawPath(circlePath, _rimPaint);

    // Center divider line
    final pL = project(0.0, 0.0, -circleRadius);
    final pR = project(0.0, 0.0, circleRadius);
    canvas.drawLine(pL, pR, _rimPaint);
  }

  void _drawCage(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    // 7 Safety Cage Uprights around the back and sides of the circle
    final polePositions = [
      [-1.8, -2.2],
      [-2.8, -1.2],
      [-3.2, 0.0],
      [-2.8, 1.2],
      [-1.8, 2.2],
      [0.0, -2.4],
      [0.0, 2.4],
    ];

    const cageHeight = 3.6;

    final topPoints = <Offset>[];
    for (final pos in polePositions) {
      final pBase = project(pos[0], 0.0, pos[1]);
      final pTop = project(pos[0], cageHeight, pos[1]);
      canvas.drawLine(pBase, pTop, _cagePolePaint);
      topPoints.add(pTop);
    }

    // Top cage netting wire
    if (topPoints.isNotEmpty) {
      final netPath = Path()..moveTo(topPoints.first.dx, topPoints.first.dy);
      for (int i = 1; i < topPoints.length; i++) {
        netPath.lineTo(topPoints[i].dx, topPoints[i].dy);
      }
      canvas.drawPath(netPath, _cageNetPaint);
    }
  }

  void _drawAthleteAndDiscus(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    double athX, athY, athZ;
    double athAngle; // Rotation around Y axis in radians
    double discusX = 0.0, discusY = 0.0, discusZ = 0.0;

    if (phase < 0.25) {
      // Phase 1: Windup at back of circle
      final t = phase / 0.25;
      athX = -0.7;
      athY = 0.95;
      athZ = 0.0;
      athAngle = math.pi + math.sin(t * math.pi) * 0.8;

      discusX = athX - 0.7 * math.cos(athAngle);
      discusY = athY + 0.2;
      discusZ = athZ - 0.7 * math.sin(athAngle);
    } else if (phase < 0.50) {
      // Phase 2: Dynamic sprint across circle center
      final t = (phase - 0.25) / 0.25;
      athX = -0.7 + 0.7 * t; // Moving from -0.7 to 0.0
      athY = 1.0;
      athZ = 0.0;
      athAngle = math.pi + t * 2.0 * math.pi; // Full 360 spin

      discusX = athX + 0.65 * math.cos(athAngle);
      discusY = athY + 0.15;
      discusZ = athZ + 0.65 * math.sin(athAngle);
    } else if (phase < 0.75) {
      // Phase 3: Power Position at front of circle (Torque Accrual)
      final t = (phase - 0.50) / 0.25;
      athX = 0.0 + 0.5 * t; // Moving to +0.5m
      athY = 0.95;
      athZ = 0.0;
      athAngle = t * math.pi * 1.5;

      discusX = athX - 0.75 * math.cos(athAngle);
      discusY = athY + 0.2;
      discusZ = athZ - 0.75 * math.sin(athAngle);
    } else if (phase < 0.88) {
      // Phase 4: Explosive Release
      final t = (phase - 0.75) / 0.13;
      athX = 0.5;
      athY = 0.95;
      athZ = 0.0;
      athAngle = 0.0;

      // Discus launches out into the sector!
      final flightDist = t * 6.0;
      discusX = 0.9 + flightDist;
      discusY = 1.6 + math.sin(t * math.pi * 0.5) * 1.8;
      discusZ = (t * 0.4); // slightly right in sector
    } else {
      // Phase 5: Flight trajectory & Vortex to landing mark
      final t = (phase - 0.88) / 0.12;
      athX = 0.5;
      athY = 0.95;
      athZ = 0.0;
      athAngle = 0.0;

      final scaledMax =
          (distanceMeters / 74.35) * 15.0; // Scaled to sector visual
      final flightDist = 6.0 + (scaledMax - 6.0) * t;
      discusX = 0.9 + flightDist;
      final apexH = 4.2;
      discusY = apexH * (1.0 - t * t).clamp(0.0, 1.0);
      discusZ = 0.4 + t * 0.8;
    }

    // 1. Draw 3D Articulated Athlete
    _drawThrowerSkeleton(canvas, project, athX, athY, athZ, athAngle);

    // 2. Draw Discus with Gyroscopic Glow & Vortex Particles
    final pDiscus = project(discusX, discusY, discusZ);
    canvas.drawCircle(pDiscus, 5.0, _discusPaint);

    if (phase >= 0.75) {
      // Draw Aerodynamic Wake Vortex Ribbon
      _drawVortexWake(canvas, project, discusX, discusY, discusZ);
    }
  }

  void _drawThrowerSkeleton(
    Canvas canvas,
    Offset Function(double, double, double) project,
    double x,
    double y,
    double z,
    double angle,
  ) {
    final pPelvis = project(x, y, z);
    final pHead = project(x, y + 0.7, z);

    // Shoulders rotated by angle
    final cosA = math.cos(angle);
    final sinA = math.sin(angle);

    final pShoulderL = project(x - 0.3 * sinA, y + 0.55, z + 0.3 * cosA);
    final pShoulderR = project(x + 0.3 * sinA, y + 0.55, z - 0.3 * cosA);

    // Arm to throwing hand
    final pThrowHand = project(x + 0.65 * cosA, y + 0.5, z + 0.65 * sinA);
    final pBlockHand = project(x - 0.45 * cosA, y + 0.6, z - 0.45 * sinA);

    // Legs
    final pKneeL = project(x - 0.25, y * 0.5, z - 0.2);
    final pFootL = project(x - 0.3, 0.0, z - 0.25);
    final pKneeR = project(x + 0.25, y * 0.5, z + 0.2);
    final pFootR = project(x + 0.3, 0.0, z + 0.25);

    // Spine
    canvas.drawLine(pPelvis, pHead, _torsoPaint);
    // Shoulders
    canvas.drawLine(pShoulderL, pShoulderR, _torsoPaint);

    // Arms
    canvas.drawLine(pShoulderR, pThrowHand, _bonePaint);
    canvas.drawLine(pShoulderL, pBlockHand, _bonePaint);

    // Legs
    canvas.drawLine(pPelvis, pKneeL, _bonePaint);
    canvas.drawLine(pKneeL, pFootL, _bonePaint);
    canvas.drawLine(pPelvis, pKneeR, _bonePaint);
    canvas.drawLine(pKneeR, pFootR, _bonePaint);

    // Head
    canvas.drawCircle(pHead, 6.0, _jointPaint);
    canvas.drawCircle(pPelvis, 4.0, _jointPaint);
    canvas.drawCircle(pThrowHand, 3.5, _discusPaint);
  }

  void _drawVortexWake(
    Canvas canvas,
    Offset Function(double, double, double) project,
    double curX,
    double curY,
    double curZ,
  ) {
    final vortexPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.7)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Helical spiral wake around flight path
    final wakePath = Path();
    bool first = true;

    for (double dx = 0.9; dx < curX; dx += 0.8) {
      final t = dx / 15.0;
      final helixY =
          1.6 + math.sin(t * math.pi) * 2.4 + math.sin(dx * 4.0) * 0.25;
      final helixZ = (t * 1.2) + math.cos(dx * 4.0) * 0.25;
      final pW = project(dx, helixY, helixZ);

      if (first) {
        wakePath.moveTo(pW.dx, pW.dy);
        first = false;
      } else {
        wakePath.lineTo(pW.dx, pW.dy);
      }
    }

    canvas.drawPath(wakePath, vortexPaint);
  }

  void _drawTelemetry(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    final scaledDist = (distanceMeters / 74.35) * 15.0;
    final pImpact = project(scaledDist, 0.0, 1.2);

    final markPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;

    // Landing marker pin
    canvas.drawCircle(pImpact, 6.0, markPaint);

    final textPainter = _cachedTelemetry(
      'VÝKON: ${distanceMeters.toStringAsFixed(2)} m\n'
      'v₀ = ${releaseSpeed.toStringAsFixed(1)} m/s | Úhel: ${releaseAngle.toStringAsFixed(1)}°\n'
      'Torze: ${hipShoulderSep.toInt()}° | Rotace: ${spinRpm.toInt()} RPM',
    );
    textPainter.paint(canvas, Offset(pImpact.dx + 8, pImpact.dy - 20));
  }

  @override
  bool shouldRepaint(covariant _DiscusVortex3DPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.distanceMeters != distanceMeters ||
        oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom;
  }
}
