import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Major anatomical muscle groups tracked for athletic recovery.
enum MuscleGroupKey { deltoids, core, glutes, quadriceps, hamstrings, calves }

/// Recovery data for a single muscle group.
class MuscleFatigueData {
  const MuscleFatigueData({
    required this.name,
    required this.fatiguePct, // 0.0 to 1.0 (0.0 = fresh, 1.0 = exhausted)
    required this.sorenessDoms, // 1 to 10
    required this.recoveryHoursLeft,
    required this.recommendedRecovery,
  });

  final String name;
  final double fatiguePct;
  final int sorenessDoms;
  final int recoveryHoursLeft;
  final String recommendedRecovery;
}

/// Interactive 3D Anatomical Muscle Stress & Fatigue Hologram.
///
/// Projects a full-body 3D athletic muscular wireframe with thermal fatigue
/// coloring, anterior/posterior camera rotation, tap-to-inspect muscle diagnostics,
/// and recovery recommendations.
class Spatial3DMuscleAnatomy extends StatefulWidget {
  const Spatial3DMuscleAnatomy({
    super.key,
    this.fatigueLevels,
    this.height = 390.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoRotate = false,
  });

  final Map<MuscleGroupKey, MuscleFatigueData>? fatigueLevels;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoRotate;

  @override
  State<Spatial3DMuscleAnatomy> createState() => _Spatial3DMuscleAnatomyState();
}

class _Spatial3DMuscleAnatomyState extends State<Spatial3DMuscleAnatomy>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;

  // 3D Camera Angles & Kinetic Momentum Physics
  double _pitch = 0.05;
  double _yaw = 0.0;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;
  bool _isDragging = false;

  // Selected muscle group for inspection HUD
  MuscleGroupKey? _selectedMuscle;
  bool _isPosterior = false;

  late Map<MuscleGroupKey, MuscleFatigueData> _fatigue;

  @override
  void initState() {
    super.initState();
    _fatigue = widget.fatigueLevels ?? _defaultFatigueData();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..addListener(_onTick);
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

  void _onTick() {
    if (!_isDragging && (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001)) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch - _velPitch).clamp(-0.4, 0.4);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DMuscleAnatomy oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.fatigueLevels != oldWidget.fatigueLevels &&
        widget.fatigueLevels != null) {
      _fatigue = widget.fatigueLevels!;
    }
  }

  @override
  void dispose() {
    _animController.removeListener(_onTick);
    _animController.dispose();
    super.dispose();
  }

  Map<MuscleGroupKey, MuscleFatigueData> _defaultFatigueData() {
    return const {
      MuscleGroupKey.quadriceps: MuscleFatigueData(
        name: 'Quadriceps Femoris',
        fatiguePct: 0.82,
        sorenessDoms: 8,
        recoveryHoursLeft: 18,
        recommendedRecovery: 'Cryotherapy & light stationary bike flush',
      ),
      MuscleGroupKey.hamstrings: MuscleFatigueData(
        name: 'Biceps Femoris (Hamstrings)',
        fatiguePct: 0.68,
        sorenessDoms: 6,
        recoveryHoursLeft: 14,
        recommendedRecovery: 'Eccentric Nordic curls & foam rolling',
      ),
      MuscleGroupKey.calves: MuscleFatigueData(
        name: 'Gastrocnemius & Soleus',
        fatiguePct: 0.45,
        sorenessDoms: 4,
        recoveryHoursLeft: 8,
        recommendedRecovery: 'Compression socks & plantar fascia rolling',
      ),
      MuscleGroupKey.glutes: MuscleFatigueData(
        name: 'Gluteus Maximus',
        fatiguePct: 0.74,
        sorenessDoms: 7,
        recoveryHoursLeft: 16,
        recommendedRecovery: 'Pigeon stretch & percussion massage',
      ),
      MuscleGroupKey.core: MuscleFatigueData(
        name: 'Rectus Abdominis & Obliques',
        fatiguePct: 0.28,
        sorenessDoms: 2,
        recoveryHoursLeft: 4,
        recommendedRecovery: 'Hydration & diaphragmatic breathing',
      ),
      MuscleGroupKey.deltoids: MuscleFatigueData(
        name: 'Deltoideus & Upper Traps',
        fatiguePct: 0.35,
        sorenessDoms: 3,
        recoveryHoursLeft: 6,
        recommendedRecovery: 'Arm pendulums & dynamic thoracic openers',
      ),
    };
  }

  double get _overallReadinessScore {
    double total = 0;
    for (final m in _fatigue.values) {
      total += (1.0 - m.fatiguePct);
    }
    return (total / _fatigue.length) * 100.0;
  }

  void _toggleAnteriorPosterior() {
    HapticService.light();
    setState(() {
      _isPosterior = !_isPosterior;
      _yaw = _isPosterior ? math.pi : 0.0;
      _pitch = 0.05;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeInfo = _selectedMuscle != null
        ? _fatigue[_selectedMuscle]
        : null;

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
            // 3D Interactive Anatomy Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleStart: (details) {
                        _baseZoom = _zoom;
                        _isDragging = true;
                        _velYaw = 0.0;
                        _velPitch = 0.0;
                      },
                      onScaleUpdate: (details) {
                        setState(() {
                          if (details.pointerCount > 1) {
                            _zoom = (_baseZoom * details.scale).clamp(0.7, 1.8);
                          } else {
                            final double dyaw =
                                details.focalPointDelta.dx * 0.01;
                            final double dpitch =
                                details.focalPointDelta.dy * 0.01;
                            _yaw += dyaw;
                            _pitch = (_pitch - dpitch).clamp(-0.4, 0.4);
                            _velYaw = dyaw * 0.5;
                            _velPitch = dpitch * 0.5;
                          }
                        });
                      },
                      onScaleEnd: (details) {
                        _isDragging = false;
                        final v = details.velocity.pixelsPerSecond;
                        if (v.distanceSquared > 100) {
                          _velYaw = (v.dx * 0.000045).clamp(-0.05, 0.05);
                          _velPitch = (v.dy * 0.000045).clamp(-0.04, 0.04);
                        }
                      },
                      child: _buildCanvas(),
                    )
                  : _buildCanvas(),
            ),

            // Top Readiness Badge & Viewpoint Switcher
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Readiness Score Pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D1527).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF00D1FA).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.health_and_safety_outlined,
                          size: 14,
                          color: Color(0xFF00D1FA),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'READINESS: ${_overallReadinessScore.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Anterior / Posterior Flip Button
                  OutlinedButton.icon(
                    onPressed: _toggleAnteriorPosterior,
                    icon: Icon(
                      _isPosterior ? Icons.flip_camera_android : Icons.person,
                      size: 14,
                      color: const Color(0xFF00D1FA),
                    ),
                    label: Text(
                      _isPosterior ? 'POSTERIOR (BACK)' : 'ANTERIOR (FRONT)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(
                        0xFF161618,
                      ).withValues(alpha: 0.8),
                      side: const BorderSide(
                        color: Color(0xFF00D1FA),
                        width: 1.0,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Muscle Diagnostic Inspector Overlay
            if (activeInfo != null)
              Positioned(
                bottom: 12,
                left: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF1E293B).withValues(alpha: 0.95),
                        const Color(0xFF161618).withValues(alpha: 0.98),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _getFatigueColor(activeInfo.fatiguePct),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              activeInfo.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _getFatigueColor(
                                activeInfo.fatiguePct,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'LOAD ${(activeInfo.fatiguePct * 100).toStringAsFixed(0)}% • DOMS ${activeInfo.sorenessDoms}/10',
                              style: TextStyle(
                                color: _getFatigueColor(activeInfo.fatiguePct),
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recovery time: ~${activeInfo.recoveryHoursLeft}h • ${activeInfo.recommendedRecovery}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              // Muscle Quick Selector Chips (Bottom)
              Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: MuscleGroupKey.values.map((mg) {
                      final data = _fatigue[mg]!;
                      final color = _getFatigueColor(data.fatiguePct);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4.0),
                        child: CyraFocusableTap(
                          useMaterialInk: true,
                          onTap: () {
                            HapticService.selection();
                            setState(() => _selectedMuscle = mg);
                          },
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
                              color: const Color(
                                0xFF161618,
                              ).withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: color.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  mg.name.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

            // Close Inspector Button (When active)
            if (_selectedMuscle != null)
              Positioned(
                top: 50,
                right: 14,
                child: IconButton(
                  tooltip: 'Close Inspector',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white54,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _selectedMuscle = null),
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
                top: 96,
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
                      _pitch = (_pitch - 0.20).clamp(-0.4, 0.4);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.4, 0.4);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.7, 1.8));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.7, 1.8));
                  },
                  onReset: () {
                    setState(() {
                      _yaw = 0.0;
                      _pitch = 0.05;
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

  Widget _buildCanvas() {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, _) {
        final autoAngle = widget.autoRotate
            ? _animController.value * math.pi * 2
            : 0.0;
        return Semantics(
          image: true,
          label:
              '3D muscle fatigue anatomy model${_selectedMuscle != null ? ', selected ${_selectedMuscle!.name}' : ''}',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _MuscleAnatomy3DPainter(
                  pitch: _pitch,
                  yaw: _yaw + autoAngle,
                  zoom: _zoom,
                  fatigue: _fatigue,
                  selectedMuscle: _selectedMuscle,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
      },
    );
  }

  static Color _getFatigueColor(double pct) {
    if (pct < 0.35) {
      return const Color(0xFF10B981); // Emerald fresh
    } else if (pct < 0.70) {
      return const Color(0xFFF59E0B); // Amber moderate
    } else {
      return const Color(0xFFEF4444); // Crimson high fatigue
    }
  }
}

/// Custom painter for the 3D Athletic Muscle Anatomy model.
class _MuscleAnatomy3DPainter extends CustomPainter {
  _MuscleAnatomy3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.fatigue,
    required this.selectedMuscle,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final Map<MuscleGroupKey, MuscleFatigueData> fatigue;
  final MuscleGroupKey? selectedMuscle;

  static final Paint _basePaint = Paint();
  static final Paint _ringPaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.35)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _bonePaint = Paint()
    ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25)
    ..strokeWidth = 1.4;
  static final Paint _glowPaint = Paint();
  static final Paint _musclePaint = Paint();
  static final Paint _borderPaint = Paint()..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 + 10;
    const fov = 440.0;
    const cameraDist = 480.0;

    // 3D Projection
    Offset project(Vector3D v) {
      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final cosP = math.cos(pitch);
      final sinP = math.sin(pitch);

      final rx = v.x * cosY - v.y * sinY;
      final ry = v.x * sinY + v.y * cosY;

      final rz = ry * sinP + v.z * cosP;
      final camY = ry * cosP - v.z * sinP;

      final zTotal = cameraDist - camY;
      final factor = (fov / (zTotal <= 10 ? 10 : zTotal)) * zoom;

      return Offset(cx + rx * factor, cy - rz * factor);
    }

    // 1. Draw 3D Holographic Scanner Pedestal Base
    _drawScannerBase(canvas, cx, cy, project);

    // 2. Anatomical Skeletal Nodes & Core Spine
    _drawSkeletalCore(canvas, project);

    // 3. Volumetric Muscle Group Pods
    _drawMuscleGroups(canvas, project);
  }

  void _drawScannerBase(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D) project,
  ) {
    final pCenter = project(const Vector3D(0, 0, -110));
    _basePaint.shader = RadialGradient(
      colors: [
        const Color(0xFF00D1FA).withValues(alpha: 0.25),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: pCenter, radius: 90 * zoom));

    canvas.drawOval(
      Rect.fromCenter(center: pCenter, width: 140 * zoom, height: 50 * zoom),
      _basePaint,
    );

    // Concentric scanner rings
    canvas.drawOval(
      Rect.fromCenter(center: pCenter, width: 120 * zoom, height: 42 * zoom),
      _ringPaint,
    );
  }

  void _drawSkeletalCore(Canvas canvas, Offset Function(Vector3D) project) {
    // Head
    final pHead = project(const Vector3D(0, 0, 95));
    canvas.drawCircle(pHead, 12 * zoom, _bonePaint);

    // Spine
    final pNeck = project(const Vector3D(0, 0, 75));
    final pPelvis = project(const Vector3D(0, 0, 5));
    canvas.drawLine(pNeck, pPelvis, _bonePaint);

    // Collarbone / Shoulder span
    final pLShoulder = project(const Vector3D(-32, 0, 70));
    final pRShoulder = project(const Vector3D(32, 0, 70));
    canvas.drawLine(pLShoulder, pRShoulder, _bonePaint);

    // Hip span
    final pLHip = project(const Vector3D(-18, 0, 5));
    final pRHip = project(const Vector3D(18, 0, 5));
    canvas.drawLine(pLHip, pRHip, _bonePaint);

    // Arms
    final pLElbow = project(const Vector3D(-42, 0, 40));
    final pLWrist = project(const Vector3D(-46, 0, 10));
    canvas.drawLine(pLShoulder, pLElbow, _bonePaint);
    canvas.drawLine(pLElbow, pLWrist, _bonePaint);

    final pRElbow = project(const Vector3D(42, 0, 40));
    final pRWrist = project(const Vector3D(46, 0, 10));
    canvas.drawLine(pRShoulder, pRElbow, _bonePaint);
    canvas.drawLine(pRElbow, pRWrist, _bonePaint);

    // Legs
    final pLKnee = project(const Vector3D(-20, 0, -45));
    final pLAnkle = project(const Vector3D(-18, 0, -95));
    canvas.drawLine(pLHip, pLKnee, _bonePaint);
    canvas.drawLine(pLKnee, pLAnkle, _bonePaint);

    final pRKnee = project(const Vector3D(20, 0, -45));
    final pRAnkle = project(const Vector3D(18, 0, -95));
    canvas.drawLine(pRHip, pRKnee, _bonePaint);
    canvas.drawLine(pRKnee, pRAnkle, _bonePaint);
  }

  void _drawMuscleGroups(Canvas canvas, Offset Function(Vector3D) project) {
    // 1. Shoulders / Deltoids
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.deltoids,
      leftCenter: const Vector3D(-34, 0, 68),
      rightCenter: const Vector3D(34, 0, 68),
      rx: 10,
      ry: 14,
    );

    // 2. Core / Abdominals (center torso)
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.core,
      leftCenter: const Vector3D(-8, 6, 38),
      rightCenter: const Vector3D(8, 6, 38),
      rx: 11,
      ry: 20,
    );

    // 3. Glutes (posterior hips)
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.glutes,
      leftCenter: const Vector3D(-14, -8, 2),
      rightCenter: const Vector3D(14, -8, 2),
      rx: 15,
      ry: 16,
    );

    // 4. Quadriceps (anterior thighs)
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.quadriceps,
      leftCenter: const Vector3D(-19, 6, -24),
      rightCenter: const Vector3D(19, 6, -24),
      rx: 13,
      ry: 24,
    );

    // 5. Hamstrings (posterior thighs)
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.hamstrings,
      leftCenter: const Vector3D(-19, -8, -24),
      rightCenter: const Vector3D(19, -8, -24),
      rx: 12,
      ry: 24,
    );

    // 6. Calves (Gastrocnemius)
    _drawMuscleVolume(
      canvas: canvas,
      project: project,
      key: MuscleGroupKey.calves,
      leftCenter: const Vector3D(-18, -6, -70),
      rightCenter: const Vector3D(18, -6, -70),
      rx: 11,
      ry: 22,
    );
  }

  void _drawMuscleVolume({
    required Canvas canvas,
    required Offset Function(Vector3D) project,
    required MuscleGroupKey key,
    required Vector3D leftCenter,
    required Vector3D rightCenter,
    required double rx,
    required double ry,
  }) {
    final data = fatigue[key]!;
    final fatigueColor = _Spatial3DMuscleAnatomyState._getFatigueColor(
      data.fatiguePct,
    );
    final isSelected = selectedMuscle == key;

    for (final center3D in [leftCenter, rightCenter]) {
      final pCenter = project(center3D);

      // Glow halo
      _glowPaint.color = fatigueColor.withValues(
        alpha: isSelected ? 0.34 : 0.18 * data.fatiguePct + 0.06,
      );

      canvas.drawOval(
        Rect.fromCenter(
          center: pCenter,
          width: (rx * 2 + (isSelected ? 6 : 0)) * zoom,
          height: (ry * 2 + (isSelected ? 6 : 0)) * zoom,
        ),
        _glowPaint,
      );

      // Main volumetric muscle node gradient
      _musclePaint.shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: isSelected ? 0.9 : 0.45),
          fatigueColor,
          fatigueColor.withValues(alpha: 0.1),
        ],
      ).createShader(Rect.fromCircle(center: pCenter, radius: rx * zoom));

      canvas.drawOval(
        Rect.fromCenter(
          center: pCenter,
          width: rx * 2 * zoom,
          height: ry * 2 * zoom,
        ),
        _musclePaint,
      );

      // Muscle contour edge
      _borderPaint
        ..color = isSelected
            ? Colors.white
            : fatigueColor.withValues(alpha: 0.8)
        ..strokeWidth = isSelected ? 2.0 : 1.0;

      canvas.drawOval(
        Rect.fromCenter(
          center: pCenter,
          width: rx * 2 * zoom,
          height: ry * 2 * zoom,
        ),
        _borderPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MuscleAnatomy3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.fatigue != fatigue ||
        oldDelegate.selectedMuscle != selectedMuscle;
  }
}
