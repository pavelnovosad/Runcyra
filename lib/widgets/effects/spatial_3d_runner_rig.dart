import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import 'spatial_3d_engine.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Articulated 3D joint representation in the kinematic chain.
class Joint3D {
  final String name;
  final Vector3D position;
  final Color color;
  final double radius;
  final double stress; // 0.0 to 1.0 (determines warning glow)

  const Joint3D({
    required this.name,
    required this.position,
    required this.color,
    this.radius = 4.0,
    this.stress = 0.0,
  });
}

/// A 3D skeletal connection (bone/segment) between two joints.
class Bone3D {
  final int startIndex;
  final int endIndex;
  final Color color;
  final double strokeWidth;

  const Bone3D(
    this.startIndex,
    this.endIndex, {
    this.color = const Color(0xFF00D1FA),
    this.strokeWidth = 2.5,
  });
}

/// A high-precision 3D Biomechanical Running Kinematics Rig.
/// Renders an articulated 16-joint skeletal runner performing a true 3D
/// running gait cycle with ground reaction force vectors, joint stress indicators,
/// orbit camera controls, and interactive stride scrub.
class Spatial3DRunnerRig extends StatefulWidget {
  const Spatial3DRunnerRig({
    super.key,
    this.height = 360.0,
    this.cadence = 180.0, // Steps per minute (140 - 210)
    this.primaryColor = const Color(0xFF00D1FA),
    this.accentColor = const Color(0xFF10B981),
    this.showGrfVector = true, // Ground Reaction Force
    this.showJointLabels = false,
    this.interactive = true,
  });

  final double height;
  final double cadence;
  final Color primaryColor;
  final Color accentColor;
  final bool showGrfVector;
  final bool showJointLabels;
  final bool interactive;

  @override
  State<Spatial3DRunnerRig> createState() => Spatial3DRunnerRigState();
}

class Spatial3DRunnerRigState extends State<Spatial3DRunnerRig>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late final AnimationController _strideController;
  double _manualPhase = 0.0;
  bool _isManualScrubbing = false;

  // 3D Camera Angles & Kinetic Momentum Physics
  double _rotX = 0.25; // Slight top elevation
  double _rotY = -0.95; // 3/4 front-side profile view
  double _zoomScale = 1.0;
  double _baseZoomScale = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    final double cycleDurationMs =
        (60.0 / widget.cadence) * 2000.0; // Full 2-step cycle
    _strideController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: cycleDurationMs.toInt()),
    )..addListener(_onTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(
      _strideController,
      enabled: !_isManualScrubbing,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(
      _strideController,
      enabled: !_isManualScrubbing,
    );
  }

  void _onTick() {
    if (!_isDragging && (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001)) {
      setState(() {
        _rotY += _velYaw;
        _rotX = (_rotX - _velPitch).clamp(-1.2, 1.2);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(covariant Spatial3DRunnerRig oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cadence != widget.cadence) {
      final double cycleDurationMs = (60.0 / widget.cadence) * 2000.0;
      _strideController.duration = Duration(
        milliseconds: cycleDurationMs.toInt(),
      );
      syncSpatialAnimationController(
        _strideController,
        enabled: !_isManualScrubbing,
      );
    }
  }

  @override
  void dispose() {
    _strideController.removeListener(_onTick);
    _strideController.dispose();
    super.dispose();
  }

  void resetCameraSide() {
    setState(() {
      _rotX = 0.0;
      _rotY = -1.57; // 90 deg side sagittal view
      _zoomScale = 1.0;
    });
    HapticService.light();
  }

  void resetCameraFront() {
    setState(() {
      _rotX = 0.0;
      _rotY = 0.0; // Front coronal view
      _zoomScale = 1.0;
    });
    HapticService.light();
  }

  void resetCameraIsometric() {
    setState(() {
      _rotX = 0.35;
      _rotY = -0.85; // Dynamic 3D diagonal angle
      _zoomScale = 1.0;
    });
    HapticService.light();
  }

  void setManualScrub(double phase) {
    setState(() {
      _isManualScrubbing = true;
      _manualPhase = phase.clamp(0.0, 1.0);
      _strideController.stop();
    });
  }

  void resumeAutoRun() {
    setState(() {
      _isManualScrubbing = false;
      syncSpatialAnimationController(
        _strideController,
        enabled: !_isManualScrubbing,
      );
    });
    HapticService.light();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _strideController,
      builder: (context, _) {
        final double phase = _isManualScrubbing
            ? _manualPhase
            : _strideController.value;
        final double phi = phase * math.pi * 2; // Gait cycle angle

        final _RigKinematics kinematics = _calculate3DGaitKinematics(
          phi: phi,
          primaryColor: widget.primaryColor,
          accentColor: widget.accentColor,
        );

        return GestureDetector(
          onScaleStart: (details) {
            if (!widget.interactive) return;
            _baseZoomScale = _zoomScale;
            _isDragging = true;
            _velYaw = 0.0;
            _velPitch = 0.0;
          },
          onScaleUpdate: (details) {
            if (!widget.interactive) return;
            setState(() {
              if (details.pointerCount > 1) {
                _zoomScale = (_baseZoomScale * details.scale).clamp(0.5, 2.5);
              } else {
                final double dyaw = details.focalPointDelta.dx * 0.012;
                final double dpitch = details.focalPointDelta.dy * 0.012;
                _rotY += dyaw;
                _rotX = (_rotX - dpitch).clamp(-1.2, 1.2);
                _velYaw = dyaw * 0.5;
                _velPitch = dpitch * 0.5;
              }
            });
          },
          onScaleEnd: (details) {
            _isDragging = false;
            final v = details.velocity.pixelsPerSecond;
            if (v.distanceSquared > 100) {
              _velYaw = (v.dx * 0.00003).clamp(-0.05, 0.05);
              _velPitch = (v.dy * 0.00003).clamp(-0.04, 0.04);
            }
          },
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: const Color(0xFF0C0C0E),
              borderRadius: BorderRadius.circular(20.0),
              border: Border.all(
                color: widget.primaryColor.withValues(alpha: 0.25),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 3D Canvas Rendering (Repaint boundary isolated)
                Positioned.fill(
                  child: Semantics(
                    image: true,
                    label: '3D runner biomechanics rig model',
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          isComplex: true,
                          willChange: true,
                          painter: _RunnerRig3DPainter(
                            joints: kinematics.joints,
                            bones: kinematics.bones,
                            grfVector: kinematics.activeGrf,
                            grfOrigin: kinematics.activeFootStrike,
                            showGrf: widget.showGrfVector,
                            showLabels: widget.showJointLabels,
                            rotX: _rotX,
                            rotY: _rotY,
                            zoomScale: _zoomScale,
                            primaryColor: widget.primaryColor,
                            accentColor: widget.accentColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top Camera Preset HUD
                Positioned(
                  top: 12.0,
                  right: 12.0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildMiniHudBtn('Side'.tr(), resetCameraSide),
                      const SizedBox(width: 6.0),
                      _buildMiniHudBtn('3/4 3D'.tr(), resetCameraIsometric),
                      const SizedBox(width: 6.0),
                      _buildMiniHudBtn('Front'.tr(), resetCameraFront),
                    ],
                  ),
                ),

                // Bottom Stride Phase Scrubber
                Positioned(
                  bottom: 8.0,
                  left: 12.0,
                  right: 12.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 6.0,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161618).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12.0),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: _isManualScrubbing
                              ? 'Play animation'
                              : 'Pause animation',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: Icon(
                            _isManualScrubbing
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            color: widget.primaryColor,
                            size: 22.0,
                          ),
                          onPressed: () {
                            if (_isManualScrubbing) {
                              resumeAutoRun();
                            } else {
                              setManualScrub(_strideController.value);
                            }
                          },
                        ),
                        const SizedBox(width: 8.0),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2.5,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6.0,
                              ),
                            ),
                            child: Semantics(
                              label: 'Runner rig gait phase',
                              child: Slider(
                                semanticFormatterCallback: (double v) =>
                                    v <= 1.0
                                    ? '${(v * 100).round()}%'
                                    : '${v.round()}%',
                                value: phase,
                                activeColor: widget.primaryColor,
                                inactiveColor: Colors.white12,
                                onChanged: setManualScrub,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Text(
                          kinematics.gaitPhaseName,
                          style: TextStyle(
                            color: kinematics.phaseColor,
                            fontSize: 10.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (widget.interactive)
                  Positioned(
                    top: 56,
                    right: 6,
                    child: SinglePointerOrbitControls(
                      visualSize: 28,
                      minTargetSize: 44,
                      onRotateLeft: () {
                        setState(() => _rotY -= 0.28);
                      },
                      onRotateRight: () {
                        setState(() => _rotY += 0.28);
                      },
                      onTiltUp: () {
                        setState(() {
                          _velPitch = 0;
                          _rotX = (_rotX - 0.20).clamp(-1.2, 1.2);
                        });
                      },
                      onTiltDown: () {
                        setState(() {
                          _velPitch = 0;
                          _rotX = (_rotX + 0.20).clamp(-1.2, 1.2);
                        });
                      },
                      onZoomIn: () {
                        setState(
                          () => _zoomScale = (_zoomScale + 0.2).clamp(0.5, 2.5),
                        );
                      },
                      onZoomOut: () {
                        setState(
                          () => _zoomScale = (_zoomScale - 0.2).clamp(0.5, 2.5),
                        );
                      },
                      onReset: () {
                        setState(() {
                          _rotY = -0.95;
                          _rotX = 0.25;
                          _zoomScale = 1.0;
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMiniHudBtn(String label, VoidCallback onTap) {
    return CyraFocusableTap(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 32, minHeight: 28),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B).withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(6.0),
          border: Border.all(color: Colors.white24),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.0,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  /// Calculates mathematically accurate 3D biomechanical joint positions
  /// during running gait cycle angle `phi` [0 to 2*pi].
  _RigKinematics _calculate3DGaitKinematics({
    required double phi,
    required Color primaryColor,
    required Color accentColor,
  }) {
    // Vertical body bounce (2 oscillations per full 2-step cycle)
    final double vertBounce = math.sin(phi * 2.0) * 10.0;
    // Lateral hip sway (1 oscillation per full cycle)
    final double lateralSway = math.sin(phi) * 6.0;
    // Pelvic axial rotation (yaw around Y axis)
    final double pelvicYaw = math.sin(phi) * 0.18;

    // Center of pelvis in 3D
    final Vector3D pelvis = Vector3D(lateralSway, -10.0 + vertBounce, 0.0);

    // Spine and Upper Body
    final Vector3D lumbar = pelvis.add(Vector3D(0.0, -28.0, 4.0));
    final Vector3D thorax = lumbar.add(Vector3D(0.0, -32.0, 3.0));
    final Vector3D neck = thorax.add(Vector3D(0.0, -18.0, 2.0));
    final Vector3D head = neck.add(Vector3D(0.0, -16.0, 2.0));

    // Hip joints (offset laterally from pelvis and rotated by pelvicYaw)
    const double hipDist = 18.0;
    final Vector3D hipLeft = pelvis.add(
      Vector3D(
        -hipDist * math.cos(pelvicYaw),
        6.0,
        -hipDist * math.sin(pelvicYaw),
      ),
    );
    final Vector3D hipRight = pelvis.add(
      Vector3D(
        hipDist * math.cos(pelvicYaw),
        6.0,
        hipDist * math.sin(pelvicYaw),
      ),
    );

    // -------------------------------------------------------------
    // LEGS KINEMATICS (Sagittal angles + 3D lateral stance width)
    // -------------------------------------------------------------
    // Left Leg
    final double hipAngleL = 0.65 * math.sin(phi); // flexion / extension
    final double kneeFlexL = (0.75 + 0.85 * math.cos(phi - 0.4)).clamp(
      0.2,
      2.2,
    );

    final Vector3D kneeLeft = hipLeft.add(
      Vector3D(-2.0, 48.0 * math.cos(hipAngleL), 48.0 * math.sin(hipAngleL)),
    );

    final double shankAngleL = hipAngleL - kneeFlexL;
    final Vector3D ankleLeft = kneeLeft.add(
      Vector3D(
        -1.0,
        45.0 * math.cos(shankAngleL),
        45.0 * math.sin(shankAngleL),
      ),
    );

    final Vector3D footLeft = ankleLeft.add(
      Vector3D(0.0, 4.0, 18.0 * math.cos(shankAngleL * 0.5)),
    );

    // Right Leg (phase offset by pi)
    final double hipAngleR = 0.65 * math.sin(phi + math.pi);
    final double kneeFlexR = (0.75 + 0.85 * math.cos(phi + math.pi - 0.4))
        .clamp(0.2, 2.2);

    final Vector3D kneeRight = hipRight.add(
      Vector3D(2.0, 48.0 * math.cos(hipAngleR), 48.0 * math.sin(hipAngleR)),
    );

    final double shankAngleR = hipAngleR - kneeFlexR;
    final Vector3D ankleRight = kneeRight.add(
      Vector3D(1.0, 45.0 * math.cos(shankAngleR), 45.0 * math.sin(shankAngleR)),
    );

    final Vector3D footRight = ankleRight.add(
      Vector3D(0.0, 4.0, 18.0 * math.cos(shankAngleR * 0.5)),
    );

    // -------------------------------------------------------------
    // ARMS KINEMATICS (Counter-swings oppositely to legs)
    // -------------------------------------------------------------
    const double shoulderDist = 26.0;
    final Vector3D shoulderLeft = thorax.add(Vector3D(-shoulderDist, 2.0, 0.0));
    final Vector3D shoulderRight = thorax.add(Vector3D(shoulderDist, 2.0, 0.0));

    // Left arm swings with Right leg
    final double armAngleL = -0.75 * math.sin(phi);
    final Vector3D elbowLeft = shoulderLeft.add(
      Vector3D(-4.0, 32.0 * math.cos(armAngleL), 32.0 * math.sin(armAngleL)),
    );
    final Vector3D wristLeft = elbowLeft.add(
      Vector3D(4.0, -8.0, 28.0 * math.cos(armAngleL + 0.4)),
    );

    // Right arm swings with Left leg
    final double armAngleR = -0.75 * math.sin(phi + math.pi);
    final Vector3D elbowRight = shoulderRight.add(
      Vector3D(4.0, 32.0 * math.cos(armAngleR), 32.0 * math.sin(armAngleR)),
    );
    final Vector3D wristRight = elbowRight.add(
      Vector3D(-4.0, -8.0, 28.0 * math.cos(armAngleR + 0.4)),
    );

    // Compute joint impact stress (peaks at heel/forefoot strike stance phase)
    final double stressKneeL = (math.sin(phi).clamp(0.0, 1.0) * 0.9);
    final double stressKneeR = (math.sin(phi + math.pi).clamp(0.0, 1.0) * 0.9);

    final List<Joint3D> joints = [
      Joint3D(name: 'Head', position: head, color: Colors.white, radius: 8.5),
      Joint3D(name: 'Neck', position: neck, color: primaryColor, radius: 4.0),
      Joint3D(
        name: 'Thorax',
        position: thorax,
        color: primaryColor,
        radius: 6.0,
      ),
      Joint3D(
        name: 'Lumbar',
        position: lumbar,
        color: primaryColor,
        radius: 5.0,
      ),
      Joint3D(
        name: 'Pelvis',
        position: pelvis,
        color: primaryColor,
        radius: 6.5,
      ),

      // Left leg (indices 5, 6, 7, 8)
      Joint3D(
        name: 'Hip L',
        position: hipLeft,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Knee L',
        position: kneeLeft,
        color: stressKneeL > 0.6 ? const Color(0xFFFF5252) : primaryColor,
        radius: 5.5,
        stress: stressKneeL,
      ),
      Joint3D(
        name: 'Ankle L',
        position: ankleLeft,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Foot L',
        position: footLeft,
        color: accentColor,
        radius: 4.0,
      ),

      // Right leg (indices 9, 10, 11, 12)
      Joint3D(
        name: 'Hip R',
        position: hipRight,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Knee R',
        position: kneeRight,
        color: stressKneeR > 0.6 ? const Color(0xFFFF5252) : primaryColor,
        radius: 5.5,
        stress: stressKneeR,
      ),
      Joint3D(
        name: 'Ankle R',
        position: ankleRight,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Foot R',
        position: footRight,
        color: accentColor,
        radius: 4.0,
      ),

      // Left arm (indices 13, 14, 15)
      Joint3D(
        name: 'Shoulder L',
        position: shoulderLeft,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Elbow L',
        position: elbowLeft,
        color: primaryColor,
        radius: 4.0,
      ),
      Joint3D(
        name: 'Wrist L',
        position: wristLeft,
        color: accentColor,
        radius: 3.5,
      ),

      // Right arm (indices 16, 17, 18)
      Joint3D(
        name: 'Shoulder R',
        position: shoulderRight,
        color: primaryColor,
        radius: 4.5,
      ),
      Joint3D(
        name: 'Elbow R',
        position: elbowRight,
        color: primaryColor,
        radius: 4.0,
      ),
      Joint3D(
        name: 'Wrist R',
        position: wristRight,
        color: accentColor,
        radius: 3.5,
      ),
    ];

    final List<Bone3D> bones = [
      // Spine
      const Bone3D(0, 1),
      const Bone3D(1, 2),
      const Bone3D(2, 3),
      const Bone3D(3, 4),
      // Pelvis to hips
      const Bone3D(4, 5),
      const Bone3D(4, 9),
      // Left leg
      const Bone3D(5, 6, strokeWidth: 3.2),
      const Bone3D(6, 7, strokeWidth: 2.8),
      const Bone3D(7, 8, strokeWidth: 2.5),
      // Right leg
      const Bone3D(9, 10, strokeWidth: 3.2),
      const Bone3D(10, 11, strokeWidth: 2.8),
      const Bone3D(11, 12, strokeWidth: 2.5),
      // Clavicle to shoulders
      const Bone3D(2, 13),
      const Bone3D(2, 16),
      // Left arm
      const Bone3D(13, 14, strokeWidth: 2.5),
      const Bone3D(14, 15, strokeWidth: 2.0),
      // Right arm
      const Bone3D(16, 17, strokeWidth: 2.5),
      const Bone3D(17, 18, strokeWidth: 2.0),
    ];

    // Determine current gait phase name and active ground reaction force
    String phaseName;
    Color phaseColor;
    Vector3D? activeGrf;
    Vector3D? activeFoot;

    final double norm = (phi / (math.pi * 2)) % 1.0;
    if (norm < 0.20) {
      phaseName = 'LEFT INITIAL CONTACT';
      phaseColor = const Color(0xFFFF5252);
      activeGrf = const Vector3D(0.0, -38.0, -12.0);
      activeFoot = footLeft;
    } else if (norm < 0.45) {
      phaseName = 'LEFT MID-STANCE (MAX GRF)';
      phaseColor = const Color(0xFFF59E0B);
      activeGrf = const Vector3D(0.0, -50.0, 0.0);
      activeFoot = footLeft;
    } else if (norm < 0.50) {
      phaseName = 'LEFT TOE-OFF / FLIGHT';
      phaseColor = const Color(0xFF10B981);
    } else if (norm < 0.70) {
      phaseName = 'RIGHT INITIAL CONTACT';
      phaseColor = const Color(0xFFFF5252);
      activeGrf = const Vector3D(0.0, -38.0, -12.0);
      activeFoot = footRight;
    } else if (norm < 0.95) {
      phaseName = 'RIGHT MID-STANCE (MAX GRF)';
      phaseColor = const Color(0xFFF59E0B);
      activeGrf = const Vector3D(0.0, -50.0, 0.0);
      activeFoot = footRight;
    } else {
      phaseName = 'RIGHT TOE-OFF / FLIGHT';
      phaseColor = const Color(0xFF10B981);
    }

    return _RigKinematics(
      joints: joints,
      bones: bones,
      gaitPhaseName: phaseName,
      phaseColor: phaseColor,
      activeGrf: activeGrf,
      activeFootStrike: activeFoot,
    );
  }
}

class _RigKinematics {
  final List<Joint3D> joints;
  final List<Bone3D> bones;
  final String gaitPhaseName;
  final Color phaseColor;
  final Vector3D? activeGrf;
  final Vector3D? activeFootStrike;

  const _RigKinematics({
    required this.joints,
    required this.bones,
    required this.gaitPhaseName,
    required this.phaseColor,
    this.activeGrf,
    this.activeFootStrike,
  });
}

class _RunnerRig3DPainter extends CustomPainter {
  final List<Joint3D> joints;
  final List<Bone3D> bones;
  final Vector3D? grfVector;
  final Vector3D? grfOrigin;
  final bool showGrf;
  final bool showLabels;
  final double rotX;
  final double rotY;
  final double zoomScale;
  final Color primaryColor;
  final Color accentColor;

  _RunnerRig3DPainter({
    required this.joints,
    required this.bones,
    this.grfVector,
    this.grfOrigin,
    required this.showGrf,
    required this.showLabels,
    required this.rotX,
    required this.rotY,
    required this.zoomScale,
    required this.primaryColor,
    required this.accentColor,
  });

  static final List<Vector3D> _transformed = [];
  static final List<Offset> _projected = [];
  static final List<double> _depthFactors = [];

  static final Paint _bonePaint = Paint()
    ..isAntiAlias = true
    ..strokeCap = StrokeCap.round;

  static final Paint _jointPaint = Paint()..isAntiAlias = true;

  static final Paint _haloPaint = Paint()..isAntiAlias = true;

  static final Paint _grfPaint = Paint()
    ..strokeWidth = 3.0
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  static final Paint _headPaint = Paint()..isAntiAlias = true;

  static final Paint _lanePaint = Paint()
    ..strokeWidth = 1.0
    ..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2 + 10.0);
    const double cameraDistance = 450.0;
    const double focalLength = 380.0;

    // 1. Draw 3D Running Track Surface Below Runner
    _drawTrackSurface(canvas, size, center, cameraDistance, focalLength);

    // 2. Transform and project all joints (reusable buffers)
    _transformed.clear();
    _projected.clear();
    _depthFactors.clear();

    for (final joint in joints) {
      final Vector3D scaled = joint.position.scale(zoomScale);
      final Vector3D rotated = scaled.rotateY(rotY).rotateX(rotX);
      _transformed.add(rotated);

      final double zDistance = cameraDistance + rotated.z;
      final double factor = zDistance > 10.0 ? focalLength / zDistance : 0.001;
      _depthFactors.add(factor);

      _projected.add(
        Offset(center.dx + rotated.x * factor, center.dy + rotated.y * factor),
      );
    }

    // 3. Render Bones (Skeletal segments)
    for (final bone in bones) {
      if (bone.startIndex >= _projected.length ||
          bone.endIndex >= _projected.length) {
        continue;
      }

      final Offset p1 = _projected[bone.startIndex];
      final Offset p2 = _projected[bone.endIndex];

      final double avgFactor =
          (_depthFactors[bone.startIndex] + _depthFactors[bone.endIndex]) / 2;

      _bonePaint.strokeWidth = bone.strokeWidth * avgFactor * 1.2;
      _bonePaint.color = bone.color.withValues(alpha: 0.85);

      canvas.drawLine(p1, p2, _bonePaint);
    }

    // 4. Render Joints with volumetric glowing halo
    for (int i = 0; i < _projected.length; i++) {
      final Joint3D j = joints[i];
      final Offset pt = _projected[i];
      final double factor = _depthFactors[i];
      final double r = (j.radius * factor * 1.1).clamp(1.5, 14.0);

      // Warning stress glow if joint is bearing heavy shock
      if (j.stress > 0.5) {
        _haloPaint.color = const Color(0xFFFF5252).withValues(alpha: 0.65);
        canvas.drawCircle(pt, r * 2.2, _haloPaint);
      }

      _haloPaint.color = j.color.withValues(alpha: 0.45);
      canvas.drawCircle(pt, r * 1.5, _haloPaint);

      _jointPaint.color = j.color;
      canvas.drawCircle(pt, r, _jointPaint);
    }

    // 5. Render Ground Reaction Force (GRF) 3D Vector Arrow
    if (showGrf && grfVector != null && grfOrigin != null) {
      final Vector3D startRot = grfOrigin!
          .scale(zoomScale)
          .rotateY(rotY)
          .rotateX(rotX);
      final Vector3D endRot = grfOrigin!
          .add(grfVector!)
          .scale(zoomScale)
          .rotateY(rotY)
          .rotateX(rotX);

      final double z1 = cameraDistance + startRot.z;
      final double z2 = cameraDistance + endRot.z;

      if (z1 > 10.0 && z2 > 10.0) {
        final Offset startPt = Offset(
          center.dx + startRot.x * (focalLength / z1),
          center.dy + startRot.y * (focalLength / z1),
        );
        final Offset endPt = Offset(
          center.dx + endRot.x * (focalLength / z2),
          center.dy + endRot.y * (focalLength / z2),
        );

        _grfPaint.color = const Color(0xFFFFB703);
        canvas.drawLine(startPt, endPt, _grfPaint);

        // Arrowhead
        _headPaint.color = const Color(0xFFFFB703);
        canvas.drawCircle(endPt, 4.5, _headPaint);
      }
    }
  }

  /// Draws 3D tartan athletic track lane lines beneath the runner.
  void _drawTrackSurface(
    Canvas canvas,
    Size size,
    Offset center,
    double cameraDistance,
    double focalLength,
  ) {
    _lanePaint.color = primaryColor.withValues(alpha: 0.15);

    final double floorY = 96.0 * zoomScale;
    const double length = 260.0;

    // Track lane lines parallel to running direction
    for (int lane = -2; lane <= 2; lane++) {
      final double x = lane * 32.0;
      final Vector3D pFront = Vector3D(
        x,
        floorY,
        -length / 2,
      ).rotateY(rotY).rotateX(rotX);
      final Vector3D pBack = Vector3D(
        x,
        floorY,
        length / 2,
      ).rotateY(rotY).rotateX(rotX);

      final double z1 = cameraDistance + pFront.z;
      final double z2 = cameraDistance + pBack.z;
      if (z1 <= 10 || z2 <= 10) {
        continue;
      }

      final Offset pt1 = Offset(
        center.dx + pFront.x * (focalLength / z1),
        center.dy + pFront.y * (focalLength / z1),
      );
      final Offset pt2 = Offset(
        center.dx + pBack.x * (focalLength / z2),
        center.dy + pBack.y * (focalLength / z2),
      );

      canvas.drawLine(pt1, pt2, _lanePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RunnerRig3DPainter oldDelegate) => true;
}
