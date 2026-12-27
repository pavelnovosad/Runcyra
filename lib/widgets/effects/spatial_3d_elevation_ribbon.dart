import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import 'spatial_3d_engine.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// Single elevation waypoint along the 3D route.
class ElevationPoint {
  const ElevationPoint({
    required this.distanceKm,
    required this.elevationMeters,
    this.label,
  });

  final double distanceKm;
  final double elevationMeters;
  final String? label;
}

/// 3D GPS Elevation Profile & Route Ribbon Visualizer.
///
/// Extrudes route elevation into a volumetric 3D ribbon with slope gradient
/// heat-mapping, floating milestone banners, ground drop-shadow curtain,
/// and interactive runner beacon traversing the course.
class Spatial3DElevationRibbon extends StatefulWidget {
  const Spatial3DElevationRibbon({
    super.key,
    this.points,
    this.courseTitle = 'ALPINE 10K TRAIL CHALLENGE',
    this.totalDistanceKm = 10.0,
    this.totalGainMeters = 345.0,
    this.isAnimated = true,
    this.isInteractive = true,
    this.width = double.infinity,
    this.height = 380,
  });

  final List<ElevationPoint>? points;
  final String courseTitle;
  final double totalDistanceKm;
  final double totalGainMeters;
  final bool isAnimated;
  final bool isInteractive;
  final double width;
  final double height;

  @override
  State<Spatial3DElevationRibbon> createState() =>
      _Spatial3DElevationRibbonState();
}

class _Spatial3DElevationRibbonState extends State<Spatial3DElevationRibbon>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _runnerController;

  // 3D Camera Angles
  double _pitch = 0.45;
  double _yaw = -0.38;
  double _zoom = 1.0;

  // Kinetic momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  // Manual scrub override (null if auto-animating)
  double? _scrubProgress;

  late List<ElevationPoint> _routePoints;

  @override
  void initState() {
    super.initState();
    _routePoints = widget.points ?? _generateDefaultCourse();

    _runnerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 9),
    )..addListener(_applyPhysicsDecay);
  }

  @override
  void onSpatialPauseStateChanged() {
    syncSpatialAnimationController(
      _runnerController,
      enabled: widget.isAnimated,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncSpatialAnimationController(
      _runnerController,
      enabled: widget.isAnimated,
    );
  }

  void _applyPhysicsDecay() {
    if (_velYaw.abs() > 0.0001 || _velPitch.abs() > 0.0001) {
      setState(() {
        _yaw += _velYaw;
        _pitch = (_pitch + _velPitch).clamp(-0.2, 0.9);
        _velYaw *= 0.945;
        _velPitch *= 0.945;
      });
    }
  }

  @override
  void didUpdateWidget(Spatial3DElevationRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points != oldWidget.points && widget.points != null) {
      _routePoints = widget.points!;
    }
  }

  @override
  void dispose() {
    _runnerController.removeListener(_applyPhysicsDecay);
    _runnerController.dispose();
    super.dispose();
  }

  List<ElevationPoint> _generateDefaultCourse() {
    return const [
      ElevationPoint(distanceKm: 0.0, elevationMeters: 180, label: 'START'),
      ElevationPoint(distanceKm: 1.2, elevationMeters: 195),
      ElevationPoint(distanceKm: 2.5, elevationMeters: 230),
      ElevationPoint(distanceKm: 3.8, elevationMeters: 310, label: 'CLIMB 1'),
      ElevationPoint(
        distanceKm: 5.0,
        elevationMeters: 415,
        label: 'SUMMIT 415M',
      ),
      ElevationPoint(distanceKm: 6.4, elevationMeters: 360),
      ElevationPoint(distanceKm: 7.8, elevationMeters: 280, label: 'CANYON'),
      ElevationPoint(distanceKm: 8.9, elevationMeters: 220),
      ElevationPoint(distanceKm: 10.0, elevationMeters: 190, label: 'FINISH'),
    ];
  }

  double get _currentProgress => _scrubProgress ?? _runnerController.value;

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
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // 3D Canvas
            Positioned.fill(
              child: widget.isInteractive
                  ? GestureDetector(
                      onScaleUpdate: (details) {
                        setState(() {
                          _yaw += details.focalPointDelta.dx * 0.01;
                          _pitch = (_pitch - details.focalPointDelta.dy * 0.01)
                              .clamp(-0.2, 0.9);
                          _velYaw = details.focalPointDelta.dx * 0.003;
                          _velPitch = -details.focalPointDelta.dy * 0.003;
                          if (details.scale != 1.0) {
                            _zoom = (_zoom * details.scale).clamp(0.65, 2.0);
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

            // Top Course Stats Banner
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.courseTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.totalDistanceKm.toStringAsFixed(1)} KM • +${widget.totalGainMeters.toStringAsFixed(0)}M ELEVATION',
                        style: const TextStyle(
                          color: Color(0xFF00D1FA),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),

                  // Reset Camera
                  IconButton(
                    tooltip: 'Reset Camera',
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white60,
                      size: 20,
                    ),
                    onPressed: () {
                      HapticService.light();
                      setState(() {
                        _pitch = 0.45;
                        _yaw = -0.38;
                        _zoom = 1.0;
                      });
                    },
                  ),
                ],
              ),
            ),

            // Bottom Progress Scrubber & Live Telemetry
            Positioned(
              bottom: 10,
              left: 14,
              right: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Scrubber Slider
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3.5,
                      activeTrackColor: const Color(0xFF00D1FA),
                      inactiveTrackColor: Colors.white12,
                      thumbColor: const Color(0xFF00D1FA),
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 6,
                      ),
                      overlayColor: const Color(
                        0xFF00D1FA,
                      ).withValues(alpha: 0.2),
                    ),
                    child: Semantics(
                      label: 'Elevation route progress',
                      child: Slider(
                        semanticFormatterCallback: (double v) => v <= 1.0
                            ? '${(v * 100).round()}%'
                            : '${v.round()}%',
                        value: _currentProgress,
                        onChanged: (val) {
                          setState(() {
                            _scrubProgress = val;
                          });
                        },
                        onChangeEnd: (_) {
                          // Keep manual position or resume
                        },
                      ),
                    ),
                  ),

                  // Play / Resume Button
                  if (_scrubProgress != null)
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _scrubProgress = null);
                      },
                      icon: const Icon(
                        Icons.play_arrow_rounded,
                        size: 16,
                        color: Color(0xFF00D1FA),
                      ),
                      label: const Text(
                        'Resume Auto Tour',
                        style: TextStyle(
                          color: Color(0xFF00D1FA),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
                      _velPitch = 0;
                      _pitch = (_pitch - 0.20).clamp(-0.2, 0.9);
                    });
                  },
                  onTiltDown: () {
                    setState(() {
                      _velPitch = 0;
                      _pitch = (_pitch + 0.20).clamp(-0.2, 0.9);
                    });
                  },
                  onZoomIn: () {
                    setState(() => _zoom = (_zoom + 0.2).clamp(0.65, 2.0));
                  },
                  onZoomOut: () {
                    setState(() => _zoom = (_zoom - 0.2).clamp(0.65, 2.0));
                  },
                  onReset: () {
                    setState(() {
                      _yaw = -0.38;
                      _pitch = 0.45;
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
      animation: _runnerController,
      builder: (context, _) {
        return Semantics(
          image: true,
          label:
              '3D route elevation ribbon chart, progress ${(_currentProgress * 100).round()}%',
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: true,
                painter: _ElevationRibbon3DPainter(
                  pitch: _pitch,
                  yaw: _yaw,
                  zoom: _zoom,
                  points: _routePoints,
                  progress: _currentProgress,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Custom 3D painter projecting the extruded route elevation ribbon,
/// color-coded gradient slope, 3D milestone markers, and runner beacon.
class _ElevationRibbon3DPainter extends CustomPainter {
  static const int _maxTextCacheEntries = 64;
  static final Map<String, TextPainter> _labelCache = <String, TextPainter>{};

  static TextPainter _cachedText(String text, {double fontWeightBold = 800}) {
    final key = '$text|$fontWeightBold';
    final cached = _labelCache[key];
    if (cached != null) return cached;
    if (_labelCache.length >= _maxTextCacheEntries) {
      _labelCache.remove(_labelCache.keys.first);
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: fontWeightBold >= 800 ? FontWeight.w800 : FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _labelCache[key] = tp;
    return tp;
  }

  _ElevationRibbon3DPainter({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.points,
    required this.progress,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final List<ElevationPoint> points;
  final double progress;

  // Zero-allocation static Paints & Paths
  static final Paint _gridPaint = Paint()
    ..color = const Color(0xFF1E293B).withValues(alpha: 0.35)
    ..strokeWidth = 0.8;

  static final Paint _wallPaint = Paint();
  static final Paint _sliceLine = Paint()..strokeWidth = 0.9;
  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;

  static final Paint _edgePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.7)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;

  static final Paint _polePaint = Paint()
    ..color = const Color(0xFF00D1FA)
    ..strokeWidth = 1.4;

  static final Paint _dotPaint = Paint()..color = const Color(0xFF00D1FA);

  static final Paint _badgePaint = Paint()
    ..color = const Color(0xFF161618).withValues(alpha: 0.9)
    ..style = PaintingStyle.fill;

  static final Paint _badgeBorder = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;

  static final Paint _wavePaint = Paint()
    ..color = const Color(0xFF00D1FA).withValues(alpha: 0.25);

  static final Paint _beaconPaint = Paint()..color = const Color(0xFF00D1FA);
  static final Paint _corePaint = Paint()..color = Colors.white;
  static final Paint _pillPaint = Paint()
    ..color = const Color(0xFF0284C7).withValues(alpha: 0.95);

  static final Path _wallPath = Path();
  static final Path _quadPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final cx = size.width / 2;
    final cy = size.height / 2 + 25;
    const fov = 480.0;
    const cameraDist = 520.0;

    // Normalization bounds
    final minElev = points.map((p) => p.elevationMeters).reduce(math.min);
    final maxElev = points.map((p) => p.elevationMeters).reduce(math.max);
    final elevSpan = (maxElev - minElev).clamp(20.0, 5000.0);
    final totalDist = points.last.distanceKm;

    final numSamples = points.length;
    final ribbon3DPoints = <_RibbonSlice>[];

    for (int i = 0; i < numSamples; i++) {
      final p = points[i];
      final normX = ((p.distanceKm / totalDist) * 280.0) - 140.0;
      final normZ = ((p.elevationMeters - minElev) / elevSpan) * 85.0;

      double slopePct = 0.0;
      if (i > 0) {
        final dDist = (p.distanceKm - points[i - 1].distanceKm) * 1000.0;
        final dElev = p.elevationMeters - points[i - 1].elevationMeters;
        slopePct = dDist > 0 ? (dElev / dDist) * 100.0 : 0.0;
      }

      ribbon3DPoints.add(
        _RibbonSlice(
          left: Vector3D(normX, -16, normZ),
          right: Vector3D(normX, 16, normZ),
          groundLeft: Vector3D(normX, -16, 0),
          groundRight: Vector3D(normX, 16, 0),
          slopePct: slopePct,
          point: p,
        ),
      );
    }

    // 3D Perspective Projection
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

    // Draw Ground Grid Floor & Base Shadow
    _drawBaseFloor(canvas, cx, cy, project);

    // Draw Extruded Vertical Curtain Walls (Drop-shadow wall)
    _drawCurtainWalls(canvas, ribbon3DPoints, project);

    // Draw Top Ribbon Surface
    _drawTopRibbon(canvas, ribbon3DPoints, project);

    // Draw Milestone Flags / Markers in 3D
    _drawMilestones(canvas, ribbon3DPoints, project);

    // Draw Runner Position Beacon & Floating HUD
    _drawRunnerBeacon(
      canvas,
      ribbon3DPoints,
      project,
      totalDist,
      minElev,
      elevSpan,
    );
  }

  void _drawBaseFloor(
    Canvas canvas,
    double cx,
    double cy,
    Offset Function(Vector3D) project,
  ) {
    for (double x = -160; x <= 160; x += 40) {
      final p1 = project(Vector3D(x, -50, 0));
      final p2 = project(Vector3D(x, 50, 0));
      canvas.drawLine(p1, p2, _gridPaint);
    }

    for (double y = -50; y <= 50; y += 25) {
      final p1 = project(Vector3D(-160, y, 0));
      final p2 = project(Vector3D(160, y, 0));
      canvas.drawLine(p1, p2, _gridPaint);
    }
  }

  void _drawCurtainWalls(
    Canvas canvas,
    List<_RibbonSlice> slices,
    Offset Function(Vector3D) project,
  ) {
    for (int i = 0; i < slices.length - 1; i++) {
      final s1 = slices[i];
      final s2 = slices[i + 1];

      final pTop1 = project(s1.right);
      final pTop2 = project(s2.right);
      final pBot2 = project(s2.groundRight);
      final pBot1 = project(s1.groundRight);

      _wallPath.reset();
      _wallPath.moveTo(pTop1.dx, pTop1.dy);
      _wallPath.lineTo(pTop2.dx, pTop2.dy);
      _wallPath.lineTo(pBot2.dx, pBot2.dy);
      _wallPath.lineTo(pBot1.dx, pBot1.dy);
      _wallPath.close();

      final slopeColor = _getColorForSlope(s2.slopePct);
      _wallPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          slopeColor.withValues(alpha: 0.4),
          const Color(0xFF161618).withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromPoints(pTop1, pBot2));

      canvas.drawPath(_wallPath, _wallPaint);

      _sliceLine.color = slopeColor.withValues(alpha: 0.25);
      canvas.drawLine(pTop1, pBot1, _sliceLine);
    }
  }

  void _drawTopRibbon(
    Canvas canvas,
    List<_RibbonSlice> slices,
    Offset Function(Vector3D) project,
  ) {
    for (int i = 0; i < slices.length - 1; i++) {
      final s1 = slices[i];
      final s2 = slices[i + 1];

      final pL1 = project(s1.left);
      final pR1 = project(s1.right);
      final pR2 = project(s2.right);
      final pL2 = project(s2.left);

      _quadPath.reset();
      _quadPath.moveTo(pL1.dx, pL1.dy);
      _quadPath.lineTo(pR1.dx, pR1.dy);
      _quadPath.lineTo(pR2.dx, pR2.dy);
      _quadPath.lineTo(pL2.dx, pL2.dy);
      _quadPath.close();

      final slopeColor = _getColorForSlope(s2.slopePct);
      _fillPaint.color = slopeColor.withValues(alpha: 0.85);

      canvas.drawPath(_quadPath, _fillPaint);

      canvas.drawLine(pL1, pL2, _edgePaint);
      canvas.drawLine(pR1, pR2, _edgePaint);
    }
  }

  void _drawMilestones(
    Canvas canvas,
    List<_RibbonSlice> slices,
    Offset Function(Vector3D) project,
  ) {
    for (final s in slices) {
      if (s.point.label == null) continue;

      final pCenter3D = Vector3D(
        (s.left.x + s.right.x) / 2,
        (s.left.y + s.right.y) / 2,
        s.left.z,
      );
      final pFlagTop3D = Vector3D(pCenter3D.x, pCenter3D.y, pCenter3D.z + 24);

      final pBase = project(pCenter3D);
      final pTop = project(pFlagTop3D);

      // Flag pole
      canvas.drawLine(pBase, pTop, _polePaint);

      // Milestone Dot
      canvas.drawCircle(pBase, 3.0, _dotPaint);

      // Label Badge
      final tp = _cachedText(s.point.label ?? '');

      final badgeRect = Rect.fromCenter(
        center: Offset(pTop.dx + tp.width / 2 + 4, pTop.dy),
        width: tp.width + 10,
        height: 16,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)),
        _badgePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)),
        _badgeBorder,
      );

      tp.paint(
        canvas,
        Offset(badgeRect.left + 5, badgeRect.top + (16 - tp.height) / 2),
      );
    }
  }

  void _drawRunnerBeacon(
    Canvas canvas,
    List<_RibbonSlice> slices,
    Offset Function(Vector3D) project,
    double totalDist,
    double minElev,
    double elevSpan,
  ) {
    final curDist = progress * totalDist;

    // Interpolate 3D position along route
    int idx = 0;
    while (idx < slices.length - 1 &&
        slices[idx + 1].point.distanceKm < curDist) {
      idx++;
    }

    final s1 = slices[idx];
    final s2 = slices[(idx + 1).clamp(0, slices.length - 1)];
    final segSpan = (s2.point.distanceKm - s1.point.distanceKm).clamp(
      0.0001,
      100.0,
    );
    final segFrac = ((curDist - s1.point.distanceKm) / segSpan).clamp(0.0, 1.0);

    final runnerX = s1.left.x + (s2.left.x - s1.left.x) * segFrac;
    final runnerZ = s1.left.z + (s2.left.z - s1.left.z) * segFrac;
    final runnerElev =
        s1.point.elevationMeters +
        (s2.point.elevationMeters - s1.point.elevationMeters) * segFrac;

    final pRunner = project(Vector3D(runnerX, 0, runnerZ));

    // Outer pulsating wave
    canvas.drawCircle(pRunner, 12.0 * zoom, _wavePaint);

    // Inner glowing beacon
    canvas.drawCircle(pRunner, 5.0 * zoom, _beaconPaint);
    canvas.drawCircle(pRunner, 2.5 * zoom, _corePaint);

    // Floating Telemetry Pill above runner
    final pPill = Offset(pRunner.dx, pRunner.dy - 24 * zoom);
    final units = UnitPreferencesService.instance;
    final text =
        '${units.formatDistance(curDist, decimals: 1)} • ${units.formatElevation(runnerElev)} (${s2.slopePct > 0 ? "+" : ""}${s2.slopePct.toStringAsFixed(1)}%)';
    final tp = _cachedText(text);

    final pillRect = Rect.fromCenter(
      center: pPill,
      width: tp.width + 12,
      height: 18,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(9)),
      _pillPaint,
    );

    tp.paint(
      canvas,
      Offset(pillRect.left + 6, pillRect.top + (18 - tp.height) / 2),
    );
  }

  Color _getColorForSlope(double slopePct) {
    if (slopePct < 1.5) {
      return const Color(0xFF10B981); // Emerald (Flat / Downhill)
    } else if (slopePct < 5.0) {
      return const Color(0xFFF59E0B); // Amber (Moderate Climb)
    } else {
      return const Color(0xFFEF4444); // Crimson (Steep Ascent)
    }
  }

  @override
  bool shouldRepaint(covariant _ElevationRibbon3DPainter oldDelegate) {
    return oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.progress != progress;
  }
}

class _RibbonSlice {
  const _RibbonSlice({
    required this.left,
    required this.right,
    required this.groundLeft,
    required this.groundRight,
    required this.slopePct,
    required this.point,
  });

  final Vector3D left;
  final Vector3D right;
  final Vector3D groundLeft;
  final Vector3D groundRight;
  final double slopePct;
  final ElevationPoint point;
}
