import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Trophy geometry design type.
enum TrophyDesign { championshipCup, starMedal, crystalPrism, shieldAward }

/// Metallic material finish with distinct specular and ambient responses.
enum TrophyMaterial { gold24K, cyberPlatinum, olympicBronze, obsidianHolo }

/// Interactive 3D Trophy & Medal Showcase Room.
///
/// Features pure-Dart 3D polygon projection, dynamic Phong specular lighting,
/// floor reflection with depth fade, metallic material shaders, and custom engraved plaque.
class Spatial3DTrophyShowcase extends StatefulWidget {
  const Spatial3DTrophyShowcase({
    super.key,
    this.design = TrophyDesign.championshipCup,
    this.material = TrophyMaterial.gold24K,
    this.athleteName = 'PAVEL NOVOSAD',
    this.eventTitle = '100M OLYMPIC FINAL',
    this.achievement = '9.82s (PB)',
    this.width = double.infinity,
    this.height = 420,
    this.autoRotate = true,
    this.showReflection = true,
    this.showSparkles = true,
  });

  final TrophyDesign design;
  final TrophyMaterial material;
  final String athleteName;
  final String eventTitle;
  final String achievement;
  final double width;
  final double height;
  final bool autoRotate;
  final bool showReflection;
  final bool showSparkles;

  @override
  State<Spatial3DTrophyShowcase> createState() =>
      _Spatial3DTrophyShowcaseState();
}

class _Spatial3DTrophyShowcaseState extends State<Spatial3DTrophyShowcase>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _rotationController;

  // Camera angles & Kinetic Momentum Physics
  double _pitch = 0.22;
  double _yaw = 0.0;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  double _velYaw = 0.0;
  double _velPitch = 0.0;
  bool _isDragging = false;

  // Selected design & material
  late TrophyDesign _currentDesign;
  late TrophyMaterial _currentMaterial;

  @override
  void initState() {
    super.initState();
    _currentDesign = widget.design;
    _currentMaterial = widget.material;

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_onTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(_rotationController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(_rotationController);
  }

  void _onTick() {
    if (!_isDragging && (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001)) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch - _velPitch).clamp(-0.2, 0.6);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DTrophyShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.design != oldWidget.design) {
      _currentDesign = widget.design;
    }
    if (widget.material != oldWidget.material) {
      _currentMaterial = widget.material;
    }
  }

  @override
  void dispose() {
    _rotationController.removeListener(_onTick);
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF060914),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // 3D Interactive Canvas
            Positioned.fill(
              child: GestureDetector(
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
                      final double dyaw = details.focalPointDelta.dx * 0.01;
                      final double dpitch = details.focalPointDelta.dy * 0.01;
                      _yaw += dyaw;
                      _pitch = (_pitch - dpitch).clamp(-0.2, 0.6);
                      _velYaw = dyaw * 0.5;
                      _velPitch = dpitch * 0.5;
                    }
                  });
                },
                onScaleEnd: (details) {
                  _isDragging = false;
                  final v = details.velocity.pixelsPerSecond;
                  if (v.distanceSquared > 100) {
                    _velYaw = (v.dx * 0.00003).clamp(-0.04, 0.04);
                    _velPitch = (v.dy * 0.00003).clamp(-0.03, 0.03);
                  }
                },
                child: AnimatedBuilder(
                  animation: _rotationController,
                  builder: (context, _) {
                    final autoYaw = widget.autoRotate
                        ? _rotationController.value * math.pi * 2
                        : 0.0;
                    return Semantics(
                      image: true,
                      label: '3D trophy showcase: ${widget.achievement}',
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            isComplex: true,
                            willChange: true,
                            painter: _Trophy3DPainter(
                              pitch: _pitch,
                              yaw: _yaw + autoYaw,
                              zoom: _zoom,
                              design: _currentDesign,
                              material: _currentMaterial,
                              showReflection: widget.showReflection,
                              showSparkles: widget.showSparkles,
                              time: _rotationController.value,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Top Material & Design Selector Bar
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Material Pills
                  Semantics(
                    role: SemanticsRole.radioGroup,
                    container: true,
                    explicitChildNodes: true,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildMaterialChip('GOLD', TrophyMaterial.gold24K),
                        _buildMaterialChip(
                          'PLATINUM',
                          TrophyMaterial.cyberPlatinum,
                        ),
                        _buildMaterialChip(
                          'BRONZE',
                          TrophyMaterial.olympicBronze,
                        ),
                        _buildMaterialChip(
                          'OBSIDIAN',
                          TrophyMaterial.obsidianHolo,
                        ),
                      ],
                    ),
                  ),

                  // Reset Camera
                  IconButton(
                    tooltip: 'Reset Orbit',
                    icon: const Icon(
                      Icons.sync_rounded,
                      color: Colors.white54,
                      size: 20,
                    ),
                    onPressed: () {
                      HapticService.light();
                      setState(() {
                        _pitch = 0.22;
                        _yaw = 0.0;
                        _zoom = 1.0;
                      });
                    },
                  ),
                ],
              ),
            ),

            // Bottom Engraved Plaque & Model Switcher
            Positioned(
              bottom: 12,
              left: 16,
              right: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Engraved Brass Plaque
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF1E293B).withValues(alpha: 0.9),
                          const Color(0xFF161618).withValues(alpha: 0.95),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _getAccentColor(
                          _currentMaterial,
                        ).withValues(alpha: 0.4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _getAccentColor(
                            _currentMaterial,
                          ).withValues(alpha: 0.15),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.athleteName,
                              style: TextStyle(
                                color: _getAccentColor(_currentMaterial),
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.eventTitle,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _getAccentColor(
                              _currentMaterial,
                            ).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _getAccentColor(_currentMaterial),
                              width: 1.0,
                            ),
                          ),
                          child: Text(
                            widget.achievement,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Design Selector Tabs
                  Semantics(
                    role: SemanticsRole.radioGroup,
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildDesignButton(
                          'CUP',
                          Icons.emoji_events,
                          TrophyDesign.championshipCup,
                        ),
                        const SizedBox(width: 8),
                        _buildDesignButton(
                          'STAR',
                          Icons.military_tech,
                          TrophyDesign.starMedal,
                        ),
                        const SizedBox(width: 8),
                        _buildDesignButton(
                          'CRYSTAL',
                          Icons.diamond,
                          TrophyDesign.crystalPrism,
                        ),
                        const SizedBox(width: 8),
                        _buildDesignButton(
                          'SHIELD',
                          Icons.shield,
                          TrophyDesign.shieldAward,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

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
                    _pitch = (_pitch - 0.20).clamp(-0.2, 0.6);
                  });
                },
                onTiltDown: () {
                  setState(() {
                    _velPitch = 0;
                    _pitch = (_pitch + 0.20).clamp(-0.2, 0.6);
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
                    _pitch = 0.22;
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

  Color _getAccentColor(TrophyMaterial mat) {
    switch (mat) {
      case TrophyMaterial.gold24K:
        return const Color(0xFFFFB703);
      case TrophyMaterial.cyberPlatinum:
        return const Color(0xFF38BDF8);
      case TrophyMaterial.olympicBronze:
        return const Color(0xFFFB923C);
      case TrophyMaterial.obsidianHolo:
        return const Color(0xFFA855F7);
    }
  }

  Widget _buildMaterialChip(String title, TrophyMaterial mat) {
    final isSelected = _currentMaterial == mat;
    final color = _getAccentColor(mat);
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _currentMaterial = mat);
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.22)
                : const Color(0xFF1E293B).withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : Colors.white.withValues(alpha: 0.1),
              width: isSelected ? 1.4 : 0.8,
            ),
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: Text(
              title,
              style: TextStyle(
                color: isSelected ? color : Colors.white60,
                fontSize: 9,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesignButton(String label, IconData icon, TrophyDesign design) {
    final isSelected = _currentDesign == design;
    final accent = _getAccentColor(_currentMaterial);
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _currentDesign = design);
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? accent.withValues(alpha: 0.2)
                : const Color(0xFF161618).withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? accent : Colors.white.withValues(alpha: 0.08),
              width: isSelected ? 1.4 : 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: isSelected ? accent : Colors.white60),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white60,
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Trophy3DPainter extends CustomPainter {
  _Trophy3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.design,
    required this.material,
    required this.showReflection,
    required this.showSparkles,
    required this.time,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final TrophyDesign design;
  final TrophyMaterial material;
  final bool showReflection;
  final bool showSparkles;
  final double time;

  static final List<_PolygonFace> _sortedFaces = [];
  static final Path _polyPath = Path();
  static final Paint _floorPaint = Paint();
  static final Paint _ringPaint = Paint()
    ..color = const Color(0xFF38BDF8).withValues(alpha: 0.25)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  static final Paint _facePaint = Paint()..style = PaintingStyle.fill;
  static final Paint _edgeStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  static final Paint _sparkPaint = Paint();
  static final Paint _sparkCorePaint = Paint()..color = Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2 - 20;
    const fov = 480.0;
    const cameraDist = 520.0;

    // Light source position in 3D world space (orbiting slightly above front)
    final lightPos = Vector3D(
      120.0 * math.cos(time * math.pi * 2),
      -180.0,
      220.0,
    );

    // Project function with mirror support
    Offset project(Vector3D v, {bool mirror = false}) {
      final zVal = mirror ? -v.z - 20.0 : v.z;

      final cosY = math.cos(yaw);
      final sinY = math.sin(yaw);
      final cosP = math.cos(pitch);
      final sinP = math.sin(pitch);

      final rx = v.x * cosY - v.y * sinY;
      final ry = v.x * sinY + v.y * cosY;

      final rz = ry * sinP + zVal * cosP;
      final camY = ry * cosP - zVal * sinP;

      final zTotal = cameraDist - camY;
      final factor = (fov / (zTotal <= 10 ? 10 : zTotal)) * zoom;

      return Offset(cx + rx * factor, cy - rz * factor);
    }

    // Draw Mirror Reflection Floor Base
    _drawFloorPedestal(canvas, cx, cy, project);

    // Build trophy polygon mesh
    final mesh = _buildTrophyMesh(design);

    // Draw Floor Reflection (if enabled)
    if (showReflection) {
      _drawMeshPass(canvas, mesh, lightPos, project, isReflection: true);
    }

    // Draw Main Trophy Mesh
    _drawMeshPass(canvas, mesh, lightPos, project, isReflection: false);

    // Draw Celebration Sparkles
    if (showSparkles) {
      _drawSparkles(canvas, cx, cy, project);
    }
  }

  void _drawFloorPedestal(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D, {bool mirror}) project,
  ) {
    // Polished dark marble pedestal ring
    final pCenter = project(const Vector3D(0, 0, -10));
    _floorPaint.shader = RadialGradient(
      colors: [
        const Color(0xFF1E293B).withValues(alpha: 0.8),
        const Color(0xFF060914).withValues(alpha: 0.1),
      ],
    ).createShader(Rect.fromCircle(center: pCenter, radius: 140 * zoom));

    canvas.drawOval(
      Rect.fromCenter(center: pCenter, width: 220 * zoom, height: 70 * zoom),
      _floorPaint,
    );

    // Outer pedestal gold trim ring
    canvas.drawOval(
      Rect.fromCenter(center: pCenter, width: 180 * zoom, height: 56 * zoom),
      _ringPaint,
    );
  }

  void _drawMeshPass(
    Canvas canvas,
    List<_PolygonFace> mesh,
    Vector3D lightPos,
    Offset Function(Vector3D, {bool mirror}) project, {
    required bool isReflection,
  }) {
    // Sort faces by camera depth (Painter's algorithm using reusable buffer)
    _sortedFaces
      ..clear()
      ..addAll(mesh);
    _sortedFaces.sort((a, b) {
      final aDepth = _calculateFaceDepth(a, yaw, pitch);
      final bDepth = _calculateFaceDepth(b, yaw, pitch);
      return isReflection ? aDepth.compareTo(bDepth) : bDepth.compareTo(aDepth);
    });

    for (final face in _sortedFaces) {
      // Calculate face normal
      final v0 = face.vertices[0];
      final v1 = face.vertices[1];
      final v2 = face.vertices[2];

      final edge1 = Vector3D(v1.x - v0.x, v1.y - v0.y, v1.z - v0.z);
      final edge2 = Vector3D(v2.x - v0.x, v2.y - v0.y, v2.z - v0.z);

      // Cross product normal
      var normal = Vector3D(
        edge1.y * edge2.z - edge1.z * edge2.y,
        edge1.z * edge2.x - edge1.x * edge2.z,
        edge1.x * edge2.y - edge1.y * edge2.x,
      );
      final len = math.sqrt(
        normal.x * normal.x + normal.y * normal.y + normal.z * normal.z,
      );
      if (len > 0.0001) {
        normal = Vector3D(normal.x / len, normal.y / len, normal.z / len);
      }

      // Compute Phong Lighting
      final centroid = _calculateCentroid(face.vertices);
      final toLight = Vector3D(
        lightPos.x - centroid.x,
        lightPos.y - centroid.y,
        lightPos.z - centroid.z,
      );
      final lightDist = math.sqrt(
        toLight.x * toLight.x + toLight.y * toLight.y + toLight.z * toLight.z,
      );
      final lNorm = lightDist > 0
          ? Vector3D(
              toLight.x / lightDist,
              toLight.y / lightDist,
              toLight.z / lightDist,
            )
          : const Vector3D(0, 0, 1);

      // Dot(N, L)
      final nDotL =
          (normal.x * lNorm.x + normal.y * lNorm.y + normal.z * lNorm.z).clamp(
            0.0,
            1.0,
          );

      // Specular reflection R = 2(N.L)N - L
      final rx = 2 * nDotL * normal.x - lNorm.x;
      final ry = 2 * nDotL * normal.y - lNorm.y;
      final rz = 2 * nDotL * normal.z - lNorm.z;

      // View vector (towards camera +Z)
      const vNorm = Vector3D(0, 0, 1);
      final rDotV = (rx * vNorm.x + ry * vNorm.y + rz * vNorm.z).clamp(
        0.0,
        1.0,
      );
      final specularIntensity = math.pow(rDotV, 16).toDouble();

      final faceColor = _computeMaterialColor(
        material: material,
        diffuseFactor: nDotL,
        specularFactor: specularIntensity,
        isReflection: isReflection,
      );

      // Draw projected polygon
      _polyPath.reset();
      for (int i = 0; i < face.vertices.length; i++) {
        final p = project(face.vertices[i], mirror: isReflection);
        if (i == 0) {
          _polyPath.moveTo(p.dx, p.dy);
        } else {
          _polyPath.lineTo(p.dx, p.dy);
        }
      }
      _polyPath.close();

      _facePaint.color = faceColor;
      canvas.drawPath(_polyPath, _facePaint);

      // Subtle edge line for metallic facet definition
      if (!isReflection) {
        _edgeStrokePaint.color = Colors.white.withValues(
          alpha: (0.15 + specularIntensity * 0.4).clamp(0.1, 0.7),
        );
        canvas.drawPath(_polyPath, _edgeStrokePaint);
      }
    }
  }

  void _drawSparkles(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D) project,
  ) {
    // 8 Orbiting sparkling stars
    for (int i = 0; i < 8; i++) {
      final angle = (time * 2 * math.pi) + (i * math.pi / 4);
      final radius = 70.0 + 20.0 * math.sin(time * 3 * math.pi + i);
      final z = 40.0 + 35.0 * math.cos(time * 2 * math.pi + i * 2);

      final sparkPos = project(
        Vector3D(radius * math.cos(angle), radius * math.sin(angle), z),
      );

      final pulse = (0.5 + 0.5 * math.sin(time * 6 * math.pi + i)).clamp(
        0.2,
        1.0,
      );
      _sparkPaint.color = _getSparkleColor(
        material,
      ).withValues(alpha: 0.75 * pulse);

      canvas.drawCircle(sparkPos, 3.5 * pulse, _sparkPaint);
      canvas.drawCircle(sparkPos, 1.5 * pulse, _sparkCorePaint);
    }
  }

  Color _getSparkleColor(TrophyMaterial mat) {
    switch (mat) {
      case TrophyMaterial.gold24K:
        return const Color(0xFFFFD700);
      case TrophyMaterial.cyberPlatinum:
        return const Color(0xFF67E8F9);
      case TrophyMaterial.olympicBronze:
        return const Color(0xFFFDBA74);
      case TrophyMaterial.obsidianHolo:
        return const Color(0xFFC084FC);
    }
  }

  double _calculateFaceDepth(_PolygonFace face, double yaw, double pitch) {
    final centroid = _calculateCentroid(face.vertices);
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    final ry = centroid.x * sinY + centroid.y * cosY;
    final camY = ry * cosP - centroid.z * sinP;
    return camY;
  }

  Vector3D _calculateCentroid(List<Vector3D> vertices) {
    double sx = 0, sy = 0, sz = 0;
    for (final v in vertices) {
      sx += v.x;
      sy += v.y;
      sz += v.z;
    }
    final count = vertices.length;
    return Vector3D(sx / count, sy / count, sz / count);
  }

  Color _computeMaterialColor({
    required TrophyMaterial material,
    required double diffuseFactor,
    required double specularFactor,
    required bool isReflection,
  }) {
    Color baseAmbient;
    Color baseDiffuse;
    Color specularColor;

    switch (material) {
      case TrophyMaterial.gold24K:
        baseAmbient = const Color(0xFF5A3E00);
        baseDiffuse = const Color(0xFFFFB703);
        specularColor = const Color(0xFFFFFBEB);
        break;

      case TrophyMaterial.cyberPlatinum:
        baseAmbient = const Color(0xFF1E293B);
        baseDiffuse = const Color(0xFF94A3B8);
        specularColor = const Color(0xFFE0F2FE);
        break;

      case TrophyMaterial.olympicBronze:
        baseAmbient = const Color(0xFF431407);
        baseDiffuse = const Color(0xFFD97706);
        specularColor = const Color(0xFFFEF3C7);
        break;

      case TrophyMaterial.obsidianHolo:
        baseAmbient = const Color(0xFF161618);
        baseDiffuse = const Color(0xFF475569);
        specularColor = const Color(0xFFE879F9);
        break;
    }

    // Blend Ambient + Diffuse
    final litColor = Color.lerp(baseAmbient, baseDiffuse, diffuseFactor)!;

    // Add specular highlight
    final finalColor = Color.lerp(litColor, specularColor, specularFactor)!;

    if (isReflection) {
      return finalColor.withValues(alpha: 0.22);
    }
    return finalColor;
  }

  List<_PolygonFace> _buildTrophyMesh(TrophyDesign design) {
    switch (design) {
      case TrophyDesign.championshipCup:
        return _buildChampionshipCupMesh();
      case TrophyDesign.starMedal:
        return _buildStarMedalMesh();
      case TrophyDesign.crystalPrism:
        return _buildCrystalPrismMesh();
      case TrophyDesign.shieldAward:
        return _buildShieldAwardMesh();
    }
  }

  List<_PolygonFace> _buildChampionshipCupMesh() {
    final faces = <_PolygonFace>[];

    // Pedestal base (Octagonal cylinder)
    faces.addAll(
      _buildCylinderMesh(
        zBottom: 0,
        zTop: 22,
        rBottom: 38,
        rTop: 32,
        segments: 8,
      ),
    );

    // Stem column (Octagonal column)
    faces.addAll(
      _buildCylinderMesh(
        zBottom: 22,
        zTop: 55,
        rBottom: 14,
        rTop: 16,
        segments: 8,
      ),
    );

    // Cup Bowl base fluting
    faces.addAll(
      _buildCylinderMesh(
        zBottom: 55,
        zTop: 85,
        rBottom: 16,
        rTop: 46,
        segments: 10,
      ),
    );

    // Cup Bowl top rim
    faces.addAll(
      _buildCylinderMesh(
        zBottom: 85,
        zTop: 125,
        rBottom: 46,
        rTop: 42,
        segments: 10,
      ),
    );

    // Left Handle
    faces.add(
      _PolygonFace([
        const Vector3D(-46, 0, 115),
        const Vector3D(-68, 0, 100),
        const Vector3D(-64, 0, 75),
        const Vector3D(-44, 0, 70),
      ]),
    );

    // Right Handle
    faces.add(
      _PolygonFace([
        const Vector3D(46, 0, 115),
        const Vector3D(68, 0, 100),
        const Vector3D(64, 0, 75),
        const Vector3D(44, 0, 70),
      ]),
    );

    return faces;
  }

  List<_PolygonFace> _buildStarMedalMesh() {
    final faces = <_PolygonFace>[];
    const points = 5;
    const rOuter = 58.0;
    const rInner = 26.0;
    const zApex = 16.0;
    const zBase = 0.0;

    // 5-Point Star with 10 beveled triangles on front and back
    for (int i = 0; i < points * 2; i++) {
      final a1 = i * math.pi / points;
      final a2 = (i + 1) * math.pi / points;
      final r1 = i.isEven ? rOuter : rInner;
      final r2 = (i + 1).isEven ? rOuter : rInner;

      final v1 = Vector3D(r1 * math.cos(a1), r1 * math.sin(a1), zBase);
      final v2 = Vector3D(r2 * math.cos(a2), r2 * math.sin(a2), zBase);
      const apexFront = Vector3D(0, 0, zApex);
      const apexBack = Vector3D(0, 0, -zApex);

      faces.add(_PolygonFace([apexFront, v1, v2]));
      faces.add(_PolygonFace([v2, v1, apexBack]));
    }

    // Suspension loop ribbon
    faces.add(
      _PolygonFace([
        const Vector3D(-14, 52, 10),
        const Vector3D(14, 52, 10),
        const Vector3D(14, 90, 8),
        const Vector3D(-14, 90, 8),
      ]),
    );

    return faces;
  }

  List<_PolygonFace> _buildCrystalPrismMesh() {
    final faces = <_PolygonFace>[];
    const segments = 6;
    const rMid = 46.0;
    const zTopApex = 120.0;
    const zBotApex = 0.0;
    const zMid = 60.0;

    for (int i = 0; i < segments; i++) {
      final a1 = i * 2 * math.pi / segments;
      final a2 = (i + 1) * 2 * math.pi / segments;

      final v1 = Vector3D(rMid * math.cos(a1), rMid * math.sin(a1), zMid);
      final v2 = Vector3D(rMid * math.cos(a2), rMid * math.sin(a2), zMid);

      const topApex = Vector3D(0, 0, zTopApex);
      const botApex = Vector3D(0, 0, zBotApex);

      // Upper cone pyramid faces
      faces.add(_PolygonFace([topApex, v1, v2]));

      // Lower cone pyramid faces
      faces.add(_PolygonFace([botApex, v2, v1]));
    }

    return faces;
  }

  List<_PolygonFace> _buildShieldAwardMesh() {
    final faces = <_PolygonFace>[];

    // Beveled heraldic shield vertices
    final frontApex = const Vector3D(0, 0, 14);
    final topL = const Vector3D(-38, 80, 0);
    final topR = const Vector3D(38, 80, 0);
    final midL = const Vector3D(-42, 20, 0);
    final midR = const Vector3D(42, 20, 0);
    final botTip = const Vector3D(0, -50, 0);

    faces.add(_PolygonFace([frontApex, topL, topR]));
    faces.add(_PolygonFace([frontApex, topR, midR]));
    faces.add(_PolygonFace([frontApex, midR, botTip]));
    faces.add(_PolygonFace([frontApex, botTip, midL]));
    faces.add(_PolygonFace([frontApex, midL, topL]));

    // Shield back plate
    faces.add(_PolygonFace([topL, topR, midR, botTip, midL]));

    return faces;
  }

  List<_PolygonFace> _buildCylinderMesh({
    required double zBottom,
    required double zTop,
    required double rBottom,
    required double rTop,
    required int segments,
  }) {
    final faces = <_PolygonFace>[];
    for (int i = 0; i < segments; i++) {
      final a1 = i * 2 * math.pi / segments;
      final a2 = (i + 1) * 2 * math.pi / segments;

      final b1 = Vector3D(
        rBottom * math.cos(a1),
        rBottom * math.sin(a1),
        zBottom,
      );
      final b2 = Vector3D(
        rBottom * math.cos(a2),
        rBottom * math.sin(a2),
        zBottom,
      );
      final t1 = Vector3D(rTop * math.cos(a1), rTop * math.sin(a1), zTop);
      final t2 = Vector3D(rTop * math.cos(a2), rTop * math.sin(a2), zTop);

      faces.add(_PolygonFace([b1, b2, t2, t1]));
    }
    return faces;
  }

  @override
  bool shouldRepaint(covariant _Trophy3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.design != design ||
        oldDelegate.material != material ||
        oldDelegate.time != time;
  }
}

class _PolygonFace {
  const _PolygonFace(this.vertices);
  final List<Vector3D> vertices;
}
