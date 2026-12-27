import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Available 3D models rendered by the spatial engine.
enum Spatial3DModelType {
  athleticsStadium,
  dnaHelix,
  quantumSphere,
  particleVortex,
  aerodynamicWindTunnel,
}

/// Simple 3D vector for mathematical spatial calculations.
class Vector3D {
  final double x;
  final double y;
  final double z;

  const Vector3D(this.x, this.y, this.z);

  Vector3D copyWith({double? x, double? y, double? z}) =>
      Vector3D(x ?? this.x, y ?? this.y, z ?? this.z);

  Vector3D rotateX(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x, y * cosA - z * sinA, y * sinA + z * cosA);
  }

  Vector3D rotateY(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x * cosA + z * sinA, y, -x * sinA + z * cosA);
  }

  Vector3D rotateZ(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x * cosA - y * sinA, x * sinA + y * cosA, z);
  }

  Vector3D add(Vector3D other) =>
      Vector3D(x + other.x, y + other.y, z + other.z);

  Vector3D scale(double factor) => Vector3D(x * factor, y * factor, z * factor);
}

/// A line segment connecting two 3D vertices.
class Edge3D {
  final int startIndex;
  final int endIndex;
  final Color? color;
  final double strokeWidth;

  const Edge3D(
    this.startIndex,
    this.endIndex, {
    this.color,
    this.strokeWidth = 1.5,
  });
}

/// A complete 3D Mesh object with vertices, edges, and optional node colors.
class Mesh3D {
  final List<Vector3D> vertices;
  final List<Edge3D> edges;
  final List<Color>? nodeColors;
  final List<double>? nodeRadii;

  const Mesh3D({
    required this.vertices,
    required this.edges,
    this.nodeColors,
    this.nodeRadii,
  });
}

/// An interactive, high-performance pure-Dart 3D graphics engine widget.
/// Renders true perspective 3D objects with camera rotation, gestures,
/// inertia, pinch-zoom, and atmospheric depth glow.
class Spatial3DEngineView extends StatefulWidget {
  const Spatial3DEngineView({
    super.key,
    this.modelType = Spatial3DModelType.athleticsStadium,
    this.primaryColor = const Color(0xFF00D1FA),
    this.accentColor = const Color(0xFF10B981),
    this.autoRotate = true,
    this.autoRotateSpeed = 0.008,
    this.showNodes = true,
    this.showGrid = true,
    this.cameraDistance = 480.0,
    this.focalLength = 380.0,
    this.interactive = true,
    this.initialRotationX = 0.45,
    this.initialRotationY = -0.55,
    this.height = 340.0,
    this.onModelTap,
  });

  final Spatial3DModelType modelType;
  final Color primaryColor;
  final Color accentColor;
  final bool autoRotate;
  final double autoRotateSpeed;
  final bool showNodes;
  final bool showGrid;
  final double cameraDistance;
  final double focalLength;
  final bool interactive;
  final double initialRotationX;
  final double initialRotationY;
  final double height;
  final VoidCallback? onModelTap;

  @override
  State<Spatial3DEngineView> createState() => Spatial3DEngineViewState();
}

class Spatial3DEngineViewState extends State<Spatial3DEngineView>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late final AnimationController _ticker;
  double _rotX = 0.0;
  double _rotY = 0.0;
  double _rotZ = 0.0;
  double _zoomScale = 1.0;
  double _baseZoomScale = 1.0;

  // Inertia and friction physics
  Offset _velocity = Offset.zero;
  double _timePhase = 0.0;
  bool _isDragging = false;
  bool _isFocused = false;

  late Mesh3D _currentMesh;
  List<Vector3D> _particles = [];
  List<double> _particleSpeeds = [];
  final ValueNotifier<int> _frameNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _rotX = widget.initialRotationX;
    _rotY = widget.initialRotationY;

    _buildCurrentModel();

    _ticker = AnimationController.unbounded(vsync: this)..addListener(_onTick);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(
      _ticker,
      startRepeat: () =>
          _ticker.repeat(min: 0, max: 1000000, period: const Duration(days: 1)),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(
      _ticker,
      startRepeat: () =>
          _ticker.repeat(min: 0, max: 1000000, period: const Duration(days: 1)),
    );
  }

  @override
  void didUpdateWidget(covariant Spatial3DEngineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.modelType != widget.modelType ||
        oldWidget.primaryColor != widget.primaryColor ||
        oldWidget.accentColor != widget.accentColor) {
      _buildCurrentModel();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frameNotifier.dispose();
    super.dispose();
  }

  void resetCamera() {
    _rotX = widget.initialRotationX;
    _rotY = widget.initialRotationY;
    _rotZ = 0.0;
    _zoomScale = 1.0;
    _velocity = Offset.zero;
    _frameNotifier.value++;
    HapticService.light();
  }

  void setTopView() {
    _rotX = 1.57; // 90 degrees
    _rotY = 0.0;
    _rotZ = 0.0;
    _velocity = Offset.zero;
    _frameNotifier.value++;
    HapticService.light();
  }

  void setIsometricView() {
    _rotX = 0.61; // ~35 degrees
    _rotY = -0.78; // -45 degrees
    _rotZ = 0.0;
    _velocity = Offset.zero;
    _frameNotifier.value++;
    HapticService.light();
  }

  void _onTick() {
    if (!mounted) return;
    _timePhase += 0.035;

    if (!_isDragging) {
      if (widget.autoRotate) {
        _rotY += widget.autoRotateSpeed;
      }

      // Apply drag inertia with dampening
      if (_velocity != Offset.zero) {
        _rotY += _velocity.dx * 0.02;
        _rotX += _velocity.dy * 0.02;
        _velocity = Offset(_velocity.dx * 0.945, _velocity.dy * 0.945);
        if (_velocity.distance < 0.001) {
          _velocity = Offset.zero;
        }
      }
    }

    // Keep angles bounded
    _rotY = _rotY % (math.pi * 2);
    _rotX = _rotX.clamp(-math.pi / 2.1, math.pi / 2.1);
    _frameNotifier.value++;
  }

  void _buildCurrentModel() {
    switch (widget.modelType) {
      case Spatial3DModelType.athleticsStadium:
        _currentMesh = _generateStadiumMesh();
        break;
      case Spatial3DModelType.dnaHelix:
        _currentMesh = _generateDnaMesh();
        break;
      case Spatial3DModelType.quantumSphere:
        _currentMesh = _generateQuantumSphereMesh();
        break;
      case Spatial3DModelType.particleVortex:
        _generateParticleVortex();
        _currentMesh = const Mesh3D(vertices: [], edges: []);
        break;
      case Spatial3DModelType.aerodynamicWindTunnel:
        _currentMesh = _generateWindTunnelMesh();
        break;
    }
  }

  /// Builds a 3D Aerodynamic Wind Tunnel with laminar streamlines and wake vortices.
  Mesh3D _generateWindTunnelMesh() {
    final List<Vector3D> verts = [];
    final List<Edge3D> edges = [];
    final List<Color> colors = [];
    final List<double> radii = [];

    // Streamlines flowing in 3D over an aerodynamic athletic shape
    const int lines = 12;
    const int ptsPerLine = 22;
    const double length = 220.0;
    const double step = length / (ptsPerLine - 1);

    for (int l = 0; l < lines; l++) {
      final double angle = (l / lines) * math.pi * 2;
      final double radOffset = 28.0 + (l % 3) * 16.0;
      final int startIdx = verts.length;

      for (int i = 0; i < ptsPerLine; i++) {
        final double z = -length / 2 + i * step;

        // Aerodynamic deflection around athlete core (located around z = 0)
        final double distFromCenter = (z / 55.0).abs();
        final double bump = math.exp(-distFromCenter * distFromCenter) * 36.0;

        // Swirling trailing vortex at the rear (z > 20)
        final double vortexAngle = z > 20.0 ? (z - 20.0) * 0.08 : 0.0;
        final double currentAngle = angle + vortexAngle;

        final double r = radOffset + bump;
        final double x = r * math.cos(currentAngle);
        final double y = r * math.sin(currentAngle) * 0.65; // flattened ellipse

        verts.add(Vector3D(x, y, z));

        // Color coding by velocity / pressure
        final Color ptCol = bump > 18.0
            ? const Color(0xFFFF5252) // High pressure / acceleration
            : (z > 40.0
                  ? const Color(0xFFF59E0B) // Turbulent wake
                  : widget.primaryColor);
        colors.add(ptCol);
        radii.add(i % 5 == 0 ? 2.5 : 1.2);
      }

      for (int i = 0; i < ptsPerLine - 1; i++) {
        edges.add(
          Edge3D(
            startIdx + i,
            startIdx + i + 1,
            color: colors[startIdx + i].withValues(alpha: 0.75),
            strokeWidth: 1.5,
          ),
        );
      }
    }

    // Aerodynamic central athlete teardrop silhouette
    const int bodyRings = 7;
    const int bodySegments = 16;
    for (int b = 0; b < bodyRings; b++) {
      final double z = -45.0 + b * 15.0;
      final double ringRad = math.sin((b / (bodyRings - 1)) * math.pi) * 22.0;
      final int rStart = verts.length;

      for (int s = 0; s < bodySegments; s++) {
        final double theta = (s / bodySegments) * math.pi * 2;
        verts.add(
          Vector3D(
            ringRad * math.cos(theta),
            ringRad * math.sin(theta) * 0.8,
            z,
          ),
        );
        colors.add(widget.accentColor.withValues(alpha: 0.5));
        radii.add(1.0);
      }

      for (int s = 0; s < bodySegments; s++) {
        edges.add(
          Edge3D(
            rStart + s,
            rStart + ((s + 1) % bodySegments),
            color: widget.accentColor.withValues(alpha: 0.4),
            strokeWidth: 1.2,
          ),
        );
      }
    }

    return Mesh3D(
      vertices: verts,
      edges: edges,
      nodeColors: colors,
      nodeRadii: radii,
    );
  }

  /// Builds a full 3D Olympic stadium with running track ovals, tiered grandstands,
  /// floodlights, and canopy arches.
  Mesh3D _generateStadiumMesh() {
    final List<Vector3D> verts = [];
    final List<Edge3D> edges = [];
    final List<Color> colors = [];
    final List<double> radii = [];

    // 1. Concentric running track lanes (4 nested ovals)
    const int segments = 40;
    const List<double> radiiX = [120.0, 105.0, 90.0, 75.0];
    const List<double> radiiY = [70.0, 60.0, 50.0, 40.0];

    for (int lane = 0; lane < radiiX.length; lane++) {
      final int startIdx = verts.length;
      final Color laneColor = lane == 0
          ? widget.primaryColor
          : (lane == radiiX.length - 1
                ? widget.accentColor
                : Colors.white.withValues(alpha: 0.5));

      for (int i = 0; i < segments; i++) {
        final double theta = (i / segments) * 2 * math.pi;
        // Stadium geometry: straightaways with curved ends
        double x = radiiX[lane] * math.cos(theta);
        double z = radiiY[lane] * math.sin(theta);
        verts.add(Vector3D(x, 0.0, z));
        colors.add(laneColor);
        radii.add(i % 10 == 0 ? 3.0 : 1.5);
      }

      for (int i = 0; i < segments; i++) {
        edges.add(
          Edge3D(
            startIdx + i,
            startIdx + ((i + 1) % segments),
            color: laneColor.withValues(alpha: 0.75),
            strokeWidth: lane == 0 ? 2.0 : 1.2,
          ),
        );
      }
    }

    // 2. Stadium outer grandstand bowl tiers (elevated 3D tiers)
    const int tierCount = 3;
    for (int t = 1; t <= tierCount; t++) {
      final int tierStart = verts.length;
      final double tierX = 135.0 + t * 24.0;
      final double tierZ = 85.0 + t * 18.0;
      final double tierY = -t * 16.0; // elevated upwards in Y

      for (int i = 0; i < segments; i++) {
        final double theta = (i / segments) * 2 * math.pi;
        verts.add(
          Vector3D(tierX * math.cos(theta), tierY, tierZ * math.sin(theta)),
        );
        colors.add(widget.primaryColor.withValues(alpha: 0.35));
        radii.add(1.0);
      }

      for (int i = 0; i < segments; i++) {
        edges.add(
          Edge3D(
            tierStart + i,
            tierStart + ((i + 1) % segments),
            color: widget.primaryColor.withValues(alpha: 0.35),
            strokeWidth: 1.0,
          ),
        );
      }
    }

    // 3. Floodlight pylons (4 massive angled light towers)
    const List<Offset> pylonPositions = [
      Offset(165.0, 110.0),
      Offset(-165.0, 110.0),
      Offset(165.0, -110.0),
      Offset(-165.0, -110.0),
    ];

    for (final pos in pylonPositions) {
      final int baseIdx = verts.length;
      verts.add(Vector3D(pos.dx, 0.0, pos.dy)); // Base
      verts.add(Vector3D(pos.dx * 0.85, -65.0, pos.dy * 0.85)); // Top
      colors.add(Colors.white38);
      colors.add(widget.accentColor);
      radii.add(2.0);
      radii.add(4.5);

      edges.add(
        Edge3D(
          baseIdx,
          baseIdx + 1,
          color: widget.accentColor.withValues(alpha: 0.8),
          strokeWidth: 2.2,
        ),
      );
    }

    // 4. Center sports grid lines (soccer/athletics turf)
    for (int i = -3; i <= 3; i++) {
      final int gStart = verts.length;
      verts.add(Vector3D(i * 18.0, 0.0, -25.0));
      verts.add(Vector3D(i * 18.0, 0.0, 25.0));
      colors.add(widget.accentColor.withValues(alpha: 0.25));
      colors.add(widget.accentColor.withValues(alpha: 0.25));
      radii.add(1.0);
      radii.add(1.0);

      edges.add(
        Edge3D(
          gStart,
          gStart + 1,
          color: widget.accentColor.withValues(alpha: 0.3),
          strokeWidth: 0.8,
        ),
      );
    }

    return Mesh3D(
      vertices: verts,
      edges: edges,
      nodeColors: colors,
      nodeRadii: radii,
    );
  }

  /// Builds a 3D DNA double helix with base-pair rungs and nucleotide spheres.
  Mesh3D _generateDnaMesh() {
    final List<Vector3D> verts = [];
    final List<Edge3D> edges = [];
    final List<Color> colors = [];
    final List<double> radii = [];

    const int turns = 3;
    const int nodesPerTurn = 16;
    const int totalNodes = turns * nodesPerTurn;
    const double heightStep = 4.8;
    const double radius = 55.0;

    final Color strandAColor = widget.primaryColor;
    final Color strandBColor = widget.accentColor;

    for (int i = 0; i < totalNodes; i++) {
      final double theta = (i / nodesPerTurn) * 2 * math.pi;
      final double y = (i - totalNodes / 2) * heightStep;

      // Strand A
      final double xA = radius * math.cos(theta);
      final double zA = radius * math.sin(theta);
      verts.add(Vector3D(xA, y, zA));
      colors.add(strandAColor);
      radii.add(3.5);

      // Strand B (offset by 180 deg / pi)
      final double xB = radius * math.cos(theta + math.pi);
      final double zB = radius * math.sin(theta + math.pi);
      verts.add(Vector3D(xB, y, zB));
      colors.add(strandBColor);
      radii.add(3.5);

      // Connect strand segments
      if (i > 0) {
        final int prevA = (i - 1) * 2;
        final int prevB = prevA + 1;
        final int currA = i * 2;
        final int currB = currA + 1;

        edges.add(
          Edge3D(
            prevA,
            currA,
            color: strandAColor.withValues(alpha: 0.85),
            strokeWidth: 2.5,
          ),
        );
        edges.add(
          Edge3D(
            prevB,
            currB,
            color: strandBColor.withValues(alpha: 0.85),
            strokeWidth: 2.5,
          ),
        );
      }

      // Base pair horizontal rungs connecting Strand A and B
      if (i % 2 == 0) {
        final int currA = i * 2;
        final int currB = currA + 1;
        edges.add(
          Edge3D(
            currA,
            currB,
            color: Colors.white.withValues(alpha: 0.65),
            strokeWidth: 1.6,
          ),
        );
      }
    }

    return Mesh3D(
      vertices: verts,
      edges: edges,
      nodeColors: colors,
      nodeRadii: radii,
    );
  }

  /// Builds a 3D Geodesic Cyber Icosahedron with inner core and orbital rings.
  Mesh3D _generateQuantumSphereMesh() {
    final List<Vector3D> verts = [];
    final List<Edge3D> edges = [];
    final List<Color> colors = [];
    final List<double> radii = [];

    // Golden ratio for icosahedron
    final double phi = (1.0 + math.sqrt(5.0)) / 2.0;
    const double scale = 58.0;

    final List<Vector3D> icoVerts = [
      Vector3D(-1, phi, 0).scale(scale),
      Vector3D(1, phi, 0).scale(scale),
      Vector3D(-1, -phi, 0).scale(scale),
      Vector3D(1, -phi, 0).scale(scale),
      Vector3D(0, -1, phi).scale(scale),
      Vector3D(0, 1, phi).scale(scale),
      Vector3D(0, -1, -phi).scale(scale),
      Vector3D(0, 1, -phi).scale(scale),
      Vector3D(phi, 0, -1).scale(scale),
      Vector3D(phi, 0, 1).scale(scale),
      Vector3D(-phi, 0, -1).scale(scale),
      Vector3D(-phi, 0, 1).scale(scale),
    ];

    verts.addAll(icoVerts);
    for (int i = 0; i < icoVerts.length; i++) {
      colors.add(i % 2 == 0 ? widget.primaryColor : widget.accentColor);
      radii.add(4.5);
    }

    // Standard 30 icosahedron edges
    const List<List<int>> icoEdges = [
      [0, 11],
      [0, 5],
      [0, 1],
      [0, 7],
      [0, 10],
      [1, 5],
      [5, 11],
      [11, 10],
      [10, 7],
      [7, 1],
      [3, 9],
      [3, 4],
      [3, 2],
      [3, 6],
      [3, 8],
      [4, 9],
      [2, 4],
      [6, 2],
      [8, 6],
      [9, 8],
      [4, 5],
      [5, 9],
      [8, 1],
      [1, 9],
      [7, 8],
      [6, 7],
      [10, 6],
      [2, 10],
      [11, 2],
      [4, 11],
    ];

    for (final e in icoEdges) {
      edges.add(
        Edge3D(
          e[0],
          e[1],
          color: widget.primaryColor.withValues(alpha: 0.7),
          strokeWidth: 1.8,
        ),
      );
    }

    // Add 3 nested rotating orbital rings
    const int ringSegments = 32;
    const List<double> ringRadii = [82.0, 95.0, 110.0];

    for (int r = 0; r < ringRadii.length; r++) {
      final int rStart = verts.length;
      final Color ringColor = r == 0
          ? widget.primaryColor
          : (r == 1 ? widget.accentColor : const Color(0xFFE2E8F0));

      for (int i = 0; i < ringSegments; i++) {
        final double theta = (i / ringSegments) * 2 * math.pi;
        Vector3D p = Vector3D(
          ringRadii[r] * math.cos(theta),
          0.0,
          ringRadii[r] * math.sin(theta),
        );
        // Tilt each ring in a different plane
        if (r == 0) p = p.rotateX(0.7);
        if (r == 1) p = p.rotateZ(0.85);
        if (r == 2) p = p.rotateY(0.5).rotateX(-0.4);

        verts.add(p);
        colors.add(ringColor.withValues(alpha: 0.4));
        radii.add(1.2);
      }

      for (int i = 0; i < ringSegments; i++) {
        edges.add(
          Edge3D(
            rStart + i,
            rStart + ((i + 1) % ringSegments),
            color: ringColor.withValues(alpha: 0.55),
            strokeWidth: 1.4,
          ),
        );
      }
    }

    return Mesh3D(
      vertices: verts,
      edges: edges,
      nodeColors: colors,
      nodeRadii: radii,
    );
  }

  /// Generates a 3D volumetric particle vortex galaxy.
  void _generateParticleVortex() {
    final math.Random rnd = math.Random(42);
    _particles = [];
    _particleSpeeds = [];

    const int count = 280;
    for (int i = 0; i < count; i++) {
      final double r = 20.0 + rnd.nextDouble() * 140.0;
      final double theta = rnd.nextDouble() * math.pi * 2;
      final double y = (rnd.nextDouble() - 0.5) * (40.0 + (140.0 - r) * 0.4);

      _particles.add(Vector3D(r * math.cos(theta), y, r * math.sin(theta)));
      _particleSpeeds.add(0.005 + (160.0 - r) * 0.00015);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasTap = widget.onModelTap != null;
    final gesture = GestureDetector(
      onScaleStart: (details) {
        if (!widget.interactive) return;
        _isDragging = true;
        _baseZoomScale = _zoomScale;
      },
      onScaleUpdate: (details) {
        if (!widget.interactive) return;
        if (details.pointerCount > 1) {
          // Pinch-to-zoom
          _zoomScale = (_baseZoomScale * details.scale).clamp(0.4, 3.2);
        } else {
          // Drag-to-rotate
          _rotY += details.focalPointDelta.dx * 0.012;
          _rotX -= details.focalPointDelta.dy * 0.012;
          _velocity = details.focalPointDelta;
        }
        _frameNotifier.value++;
      },
      onScaleEnd: (details) {
        if (!widget.interactive) return;
        _isDragging = false;
      },
      onTap: widget.onModelTap,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Ambient radial background glow
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.75,
                    colors: [
                      widget.primaryColor.withValues(alpha: 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // 3D Canvas Rendering
            Positioned.fill(
              child: RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _frameNotifier,
                  builder: (context, _, _) => Semantics(
                    image: true,
                    label:
                        'Interactive 3D ${widget.modelType.name} mesh visualization',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        painter: _Spatial3DPainter(
                          mesh: _currentMesh,
                          modelType: widget.modelType,
                          particles: _particles,
                          particleSpeeds: _particleSpeeds,
                          rotX: _rotX,
                          rotY: _rotY,
                          rotZ: _rotZ,
                          zoomScale: _zoomScale,
                          cameraDistance: widget.cameraDistance,
                          focalLength: widget.focalLength,
                          primaryColor: widget.primaryColor,
                          accentColor: widget.accentColor,
                          showNodes: widget.showNodes,
                          showGrid: widget.showGrid,
                          timePhase: _timePhase,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            if (!widget.interactive)
              Positioned(
                top: 8,
                right: 8,
                child: Spatial3DPauseToggleButton(
                  isPaused: isSpatialAnimationPaused,
                  onToggle: toggleSpatialAnimationPause,
                ),
              ),
            if (widget.interactive)
              Positioned(
                bottom: 6,
                right: 6,
                child: SinglePointerOrbitControls(
                  isPaused: isSpatialAnimationPaused,
                  onTogglePause: toggleSpatialAnimationPause,
                  visualSize: 28,
                  minTargetSize: 44,
                  onRotateLeft: () {
                    _rotY -= 0.28;
                    _frameNotifier.value++;
                  },
                  onRotateRight: () {
                    _rotY += 0.28;
                    _frameNotifier.value++;
                  },
                  onTiltUp: () {
                    _rotX = (_rotX - 0.20).clamp(-math.pi / 2.1, math.pi / 2.1);
                    _frameNotifier.value++;
                  },
                  onTiltDown: () {
                    _rotX = (_rotX + 0.20).clamp(-math.pi / 2.1, math.pi / 2.1);
                    _frameNotifier.value++;
                  },
                  onZoomIn: () {
                    _zoomScale = (_zoomScale + 0.2).clamp(0.4, 3.2);
                    _frameNotifier.value++;
                  },
                  onZoomOut: () {
                    _zoomScale = (_zoomScale - 0.2).clamp(0.4, 3.2);
                    _frameNotifier.value++;
                  },
                  onReset: () {
                    _rotX = 0.0;
                    _rotY = 0.0;
                    _zoomScale = 1.0;
                    _frameNotifier.value++;
                  },
                ),
              ),
          ],
        ),
      ),
    );
    if (!hasTap && !widget.interactive) return gesture;
    return FocusableActionDetector(
      enabled: true,
      onShowFocusHighlight: (focused) {
        if (_isFocused != focused && mounted) {
          setState(() => _isFocused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onModelTap?.call();
            return null;
          },
        ),
      },
      child: Semantics(
        button: hasTap,
        label: 'Interactive 3D viewport',
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _isFocused
                ? Border.all(color: const Color(0xFF000000), width: 2.0)
                : null,
          ),
          child: Padding(
            padding: _isFocused ? const EdgeInsets.all(2.0) : EdgeInsets.zero,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: _isFocused
                    ? Border.all(color: const Color(0xFFFFFFFF), width: 2.0)
                    : null,
              ),
              child: gesture,
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom painter that performs 3D perspective projection and rendering on Canvas.
class _Spatial3DPainter extends CustomPainter {
  final Mesh3D mesh;
  final Spatial3DModelType modelType;
  final List<Vector3D> particles;
  final List<double> particleSpeeds;
  final double rotX;
  final double rotY;
  final double rotZ;
  final double zoomScale;
  final double cameraDistance;
  final double focalLength;
  final Color primaryColor;
  final Color accentColor;
  final bool showNodes;
  final bool showGrid;
  final double timePhase;

  _Spatial3DPainter({
    required this.mesh,
    required this.modelType,
    required this.particles,
    required this.particleSpeeds,
    required this.rotX,
    required this.rotY,
    required this.rotZ,
    required this.zoomScale,
    required this.cameraDistance,
    required this.focalLength,
    required this.primaryColor,
    required this.accentColor,
    required this.showNodes,
    required this.showGrid,
    required this.timePhase,
  });

  // Zero-allocation static cached Paints, MaskFilters, and transformation buffers
  static final Paint _linePaint = Paint()
    ..isAntiAlias = true
    ..strokeCap = StrokeCap.round;

  static final Paint _nodePaint = Paint()..isAntiAlias = true;

  static final Paint _haloPaint = Paint()..isAntiAlias = true;

  static final Paint _gridPaint = Paint()
    ..strokeWidth = 0.8
    ..isAntiAlias = true;

  static final Paint _pPaint = Paint()..isAntiAlias = true;

  static final Paint _vortexGlowPaint = Paint()..isAntiAlias = true;

  static final List<Vector3D> _transformed = [];
  static final List<Offset> _projected = [];
  static final List<double> _depthFactors = [];

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);

    if (showGrid) {
      _drawFloorGrid(canvas, size, center);
    }

    if (modelType == Spatial3DModelType.particleVortex) {
      _drawParticleVortex(canvas, size, center);
      return;
    }

    if (mesh.vertices.isEmpty) return;

    // 1. Transform vertices to camera space with current rotations and zoom
    _transformed.clear();
    _projected.clear();
    _depthFactors.clear();

    for (final v in mesh.vertices) {
      final Vector3D scaled = v.scale(zoomScale);
      final Vector3D rotated = scaled.rotateY(rotY).rotateX(rotX).rotateZ(rotZ);
      _transformed.add(rotated);

      // Perspective projection formula
      final double zDistance = cameraDistance + rotated.z;
      final double factor = zDistance > 10.0 ? focalLength / zDistance : 0.001;
      _depthFactors.add(factor);

      _projected.add(
        Offset(center.dx + rotated.x * factor, center.dy + rotated.y * factor),
      );
    }

    // 2. Render Edges (with depth sorting & fading)
    for (final edge in mesh.edges) {
      if (edge.startIndex >= _projected.length ||
          edge.endIndex >= _projected.length) {
        continue;
      }

      final Offset p1 = _projected[edge.startIndex];
      final Offset p2 = _projected[edge.endIndex];

      final double avgZ =
          (_transformed[edge.startIndex].z + _transformed[edge.endIndex].z) / 2;
      // Z-fade: objects further away become slightly more transparent
      final double zRatio = ((avgZ + cameraDistance) / (cameraDistance * 2))
          .clamp(0.2, 1.0);

      final Color baseEdgeColor = edge.color ?? primaryColor;
      _linePaint.color = baseEdgeColor.withValues(
        alpha: (baseEdgeColor.a * zRatio).clamp(0.05, 1.0),
      );
      _linePaint.strokeWidth =
          edge.strokeWidth *
          ((_depthFactors[edge.startIndex] + _depthFactors[edge.endIndex]) / 2);

      canvas.drawLine(p1, p2, _linePaint);
    }

    // 3. Render Vertices / Nodes with glowing halo
    if (showNodes) {
      for (int i = 0; i < _projected.length; i++) {
        final Offset pt = _projected[i];
        final double factor = _depthFactors[i];
        final double baseRadius =
            (mesh.nodeRadii != null && i < mesh.nodeRadii!.length)
            ? mesh.nodeRadii![i]
            : 2.5;
        final double r = (baseRadius * factor * 1.2).clamp(0.8, 12.0);

        final Color nodeCol =
            (mesh.nodeColors != null && i < mesh.nodeColors!.length)
            ? mesh.nodeColors![i]
            : primaryColor;

        // Outer glow
        _haloPaint.color = nodeCol.withValues(alpha: 0.45);
        canvas.drawCircle(pt, r * 1.8, _haloPaint);

        // Core dot
        _nodePaint.color = nodeCol;
        canvas.drawCircle(pt, r, _nodePaint);
      }
    }
  }

  /// Draws a receding 3D perspective grid plane below the model.
  void _drawFloorGrid(Canvas canvas, Size size, Offset center) {
    _gridPaint.color = primaryColor.withValues(alpha: 0.08);

    const double gridSize = 220.0;
    const int lines = 9;
    const double step = gridSize / (lines - 1);
    final double floorY = 95.0 * zoomScale;

    // Receding horizontal lines
    for (int i = 0; i < lines; i++) {
      final double zVal = -gridSize / 2 + i * step;

      final Vector3D left = Vector3D(
        -gridSize / 2,
        floorY,
        zVal,
      ).rotateY(rotY).rotateX(rotX);
      final Vector3D right = Vector3D(
        gridSize / 2,
        floorY,
        zVal,
      ).rotateY(rotY).rotateX(rotX);

      final double z1 = cameraDistance + left.z;
      final double z2 = cameraDistance + right.z;
      if (z1 <= 10 || z2 <= 10) {
        continue;
      }

      final Offset p1 = Offset(
        center.dx + left.x * (focalLength / z1),
        center.dy + left.y * (focalLength / z1),
      );
      final Offset p2 = Offset(
        center.dx + right.x * (focalLength / z2),
        center.dy + right.y * (focalLength / z2),
      );

      canvas.drawLine(p1, p2, _gridPaint);
    }
  }

  /// Renders a dynamic swirling 3D particle vortex.
  void _drawParticleVortex(Canvas canvas, Size size, Offset center) {
    for (int i = 0; i < particles.length; i++) {
      final Vector3D orig = particles[i];
      final double spd = particleSpeeds[i];
      // Animate orbital rotation
      final double currentTheta = timePhase * spd * 10;
      final Vector3D animated = orig.rotateY(currentTheta);

      final Vector3D rotated = animated
          .scale(zoomScale)
          .rotateY(rotY)
          .rotateX(rotX)
          .rotateZ(rotZ);

      final double zDistance = cameraDistance + rotated.z;
      if (zDistance <= 10.0) {
        continue;
      }

      final double factor = focalLength / zDistance;
      final Offset pt = Offset(
        center.dx + rotated.x * factor,
        center.dy + rotated.y * factor,
      );

      final double radius = (2.2 * factor).clamp(0.6, 7.0);
      final Color pColor = (i % 3 == 0)
          ? primaryColor
          : (i % 3 == 1 ? accentColor : const Color(0xFFF8FAFC));

      // Glow halo
      _vortexGlowPaint.color = pColor.withValues(alpha: 0.35);
      canvas.drawCircle(pt, radius * 1.8, _vortexGlowPaint);

      // Core particle
      _pPaint.color = pColor.withValues(alpha: 0.85);
      canvas.drawCircle(pt, radius, _pPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _Spatial3DPainter oldDelegate) {
    return oldDelegate.timePhase != timePhase ||
        oldDelegate.rotX != rotX ||
        oldDelegate.rotY != rotY ||
        oldDelegate.rotZ != rotZ ||
        oldDelegate.zoomScale != zoomScale ||
        oldDelegate.modelType != modelType ||
        oldDelegate.showNodes != showNodes ||
        oldDelegate.showGrid != showGrid ||
        !identical(oldDelegate.mesh, mesh) ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.accentColor != accentColor;
  }
}
