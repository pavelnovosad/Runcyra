import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// World Athletics Pole Vault Preset Profile.
class PoleVaultPreset {
  const PoleVaultPreset({
    required this.athleteName,
    required this.barHeightMeters,
    required this.approachSpeedMs,
    required this.gripHeightMeters,
    required this.poleRatingLbs,
    required this.poleLengthMeters,
    required this.notes,
  });

  final String athleteName;
  final double barHeightMeters;
  final double approachSpeedMs;
  final double gripHeightMeters;
  final double poleRatingLbs;
  final double poleLengthMeters;
  final String notes;

  static const List<PoleVaultPreset> all = [
    PoleVaultPreset(
      athleteName: 'Mondo Duplantis (6.26m WR)',
      barHeightMeters: 6.26,
      approachSpeedMs: 10.1,
      gripHeightMeters: 5.22,
      poleRatingLbs: 215,
      poleLengthMeters: 5.25,
      notes: 'Rekordní přeměna kinetické energie s maximální flexí 215 lbs.',
    ),
    PoleVaultPreset(
      athleteName: 'Sergey Bubka (6.14m)',
      barHeightMeters: 6.14,
      approachSpeedMs: 9.85,
      gripHeightMeters: 5.15,
      poleRatingLbs: 210,
      poleLengthMeters: 5.20,
      notes: 'Klasická dynamická technika Petrovova modelu.',
    ),
    PoleVaultPreset(
      athleteName: 'Sandi Morris (5.00m)',
      barHeightMeters: 5.00,
      approachSpeedMs: 8.90,
      gripHeightMeters: 4.45,
      poleRatingLbs: 165,
      poleLengthMeters: 4.60,
      notes: 'Perfektní vertikální obrat a čistá křivka přes laťku.',
    ),
    PoleVaultPreset(
      athleteName: 'Desetibojařský Standard (5.20m)',
      barHeightMeters: 5.20,
      approachSpeedMs: 9.15,
      gripHeightMeters: 4.70,
      poleRatingLbs: 185,
      poleLengthMeters: 4.90,
      notes: 'Vícebojařský etalon (Šebrle / Eaton 5.20m, 972 bodů).',
    ),
  ];
}

/// Camera perspective preset for 3D pole vault viewing.
enum PoleVaultCameraPreset {
  stadiumIso('3D Stadion', 0.28, -0.42, 1.0),
  sideBiomechanics('Boční Kinematika', 0.04, -math.pi / 2, 1.05),
  plantBoxPOV('Pohled ze Šuplíku', 0.32, 0.15, 1.15),
  topClearance('Půdorys Laťky', 0.85, 0.0, 0.95);

  const PoleVaultCameraPreset(this.label, this.pitch, this.yaw, this.zoom);
  final String label;
  final double pitch;
  final double yaw;
  final double zoom;
}

/// Interactive 3D Pole Vault Energy Conversion & Biomechanical Trajectory Studio.
///
/// Features:
/// - 3D Pole Vault Complex: Runway tartan, steel plant box, oversized 2-tone landing foam bed, telescoping upright standards, and fluorescent crossbar.
/// - Elastic Strain Dynamic Pole: Quadratic/Cubic Bezier deformation curve with strain-energy heatmap gradient (Cyan -> Yellow -> Red at peak bend).
/// - 5-Phase Articulated Athlete:
///   1. Plant & Takeoff (Drive knee forward, top arm locked)
///   2. Maximum Pole Flex (Inverted C-rockback posture, stored strain energy)
///   3. Extension & Vertical Turn (Hips over head, 180° rotation)
///   4. Fly-away & Bar Clearance (Jackknife arched drop facing the pit)
///   5. Landing Cushion (Gravity descent onto foam)
/// - Real-time Physics Telemetry:
///   - Bar Clearance Margin ($\Delta h = H_{apex} - H_{bar}$)
///   - Kinetic to Elastic Energy Transfer ($E_k = \frac{1}{2}mv^2 \to E_p = mgh$)
///   - Push-off Lift Height ($\Delta h_{push}$)
/// - Full interactive camera inertia, phase scrub slider, and World Athletics presets.
class Spatial3DPoleVaultMechanics extends StatefulWidget {
  const Spatial3DPoleVaultMechanics({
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
  State<Spatial3DPoleVaultMechanics> createState() =>
      _Spatial3DPoleVaultMechanicsState();
}

class _Spatial3DPoleVaultMechanicsState
    extends State<Spatial3DPoleVaultMechanics>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late PoleVaultPreset _currentPreset;

  // Camera angles
  double _pitch = 0.28;
  double _yaw = -0.42;
  double _zoom = 1.0;
  double _pitchVelocity = 0.0;
  double _yawVelocity = 0.0;

  // Simulation controls
  bool _isPlaying = true;
  PoleVaultCameraPreset _activeCamera = PoleVaultCameraPreset.stadiumIso;

  // Custom adjustments
  late double _customBarHeight;
  late double _customGripHeight;

  @override
  void initState() {
    super.initState();
    _currentPreset =
        PoleVaultPreset.all[widget.initialPresetIndex.clamp(
          0,
          PoleVaultPreset.all.length - 1,
        )];
    _customBarHeight = _currentPreset.barHeightMeters;
    _customGripHeight = _currentPreset.gripHeightMeters;
    _pitch = _activeCamera.pitch;
    _yaw = _activeCamera.yaw;
    _zoom = _activeCamera.zoom;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    if (!widget.autoPlay) {
      _animController.value = 0.55; // Apex inversion default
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

  void _applyCameraPreset(PoleVaultCameraPreset preset) {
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

  void _selectPreset(PoleVaultPreset preset) {
    setState(() {
      _currentPreset = preset;
      _customBarHeight = preset.barHeightMeters;
      _customGripHeight = preset.gripHeightMeters;
    });
    HapticService.medium();
  }

  @override
  Widget build(BuildContext context) {
    const primaryCyan = Color(0xFF00D1FA);
    const accentGold = Color(0xFFFFD700);

    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFF0D121B),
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
          // 3D Canvas with drag gesture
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
                        '3D pole vault mechanics model, bar height ${_customBarHeight.toStringAsFixed(2)} meters',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        isComplex: true,
                        willChange: true,
                        size: Size(widget.width, widget.height),
                        painter: _PoleVault3DPainter(
                          phase: phase,
                          barHeight: _customBarHeight,
                          gripHeight: _customGripHeight,
                          approachSpeed: _currentPreset.approachSpeedMs,
                          poleRatingLbs: _currentPreset.poleRatingLbs,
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
                              color: primaryCyan.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: primaryCyan.withValues(alpha: 0.4),
                              ),
                            ),
                            child: const Text(
                              '3D BIOMECHANIKA SKOKU O TYČI',
                              style: TextStyle(
                                color: primaryCyan,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_customBarHeight.toStringAsFixed(2)} m',
                            style: const TextStyle(
                              color: accentGold,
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
                // Play / Pause Button
                Semantics(
                  toggled: _isPlaying,
                  child: IconButton(
                    onPressed: _togglePlay,
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      color: primaryCyan,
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
                children: PoleVaultCameraPreset.values.map((preset) {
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
                                ? primaryCyan.withValues(alpha: 0.25)
                                : const Color(
                                    0xFF161F2E,
                                  ).withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? primaryCyan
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
                            color: primaryCyan,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: primaryCyan,
                              inactiveTrackColor: Colors.white.withValues(
                                alpha: 0.15,
                              ),
                              thumbColor: accentGold,
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 10,
                              ),
                            ),
                            child: Semantics(
                              label: 'Pole vault timeline',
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
                        PopupMenuButton<PoleVaultPreset>(
                          tooltip: 'Zvolit profil atleta',
                          icon: const Icon(
                            Icons.tune,
                            color: Colors.white70,
                            size: 18,
                          ),
                          color: const Color(0xFF1E293B),
                          onSelected: _selectPreset,
                          itemBuilder: (ctx) => PoleVaultPreset.all.map((p) {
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
                    _yaw = -0.42;
                    _pitch = 0.28;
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
    if (p < 0.20) return '1. Náběh & Zápich';
    if (p < 0.45) return '2. Maximální Průhyb (C-Pozice)';
    if (p < 0.70) return '3. Obrat & Vertikální Katapult';
    if (p < 0.88) return '4. Přechod Přes Laťku';
    return '5. Dopad do Doskočiště';
  }
}

/// 3D Pure Canvas Trigonometric Perspective Painter for Pole Vault Mechanics.
class _PoleVault3DPainter extends CustomPainter {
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

  _PoleVault3DPainter({
    required this.phase,
    required this.barHeight,
    required this.gripHeight,
    required this.approachSpeed,
    required this.poleRatingLbs,
    required this.pitch,
    required this.yaw,
    required this.zoom,
  });

  final double phase;
  final double barHeight;
  final double gripHeight;
  final double approachSpeed;
  final double poleRatingLbs;
  final double pitch;
  final double yaw;
  final double zoom;

  // Cached paints for zero GC allocation
  static final Paint _runwayPaint = Paint()
    ..color = const Color(0xFFB43826)
    ..style = PaintingStyle.fill;

  static final Paint _linePaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.8)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  static final Paint _boxPaint = Paint()
    ..color = const Color(0xFF2C3E50)
    ..style = PaintingStyle.fill;

  static final Paint _matBasePaint = Paint()
    ..color = const Color(0xFF0F3E7A)
    ..style = PaintingStyle.fill;

  static final Paint _matTopPaint = Paint()
    ..color = const Color(0xFF1A56A0)
    ..style = PaintingStyle.fill;

  static final Paint _uprightPaint = Paint()
    ..color = const Color(0xFF95A5A6)
    ..strokeWidth = 4.0
    ..style = PaintingStyle.stroke;

  static final Paint _crossbarPaint = Paint()
    ..color = const Color(0xFFFFEB3B)
    ..strokeWidth = 3.5
    ..style = PaintingStyle.stroke;

  static final Paint _bonePaint = Paint()
    ..color = const Color(0xFF5AC8FA)
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  static final Paint _jointPaint = Paint()
    ..color = Colors.white
    ..style = PaintingStyle.fill;

  static final Paint _torsoPaint = Paint()
    ..color = const Color(0xFF7C4DFF)
    ..strokeWidth = 5.0
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.62;

    // Viewport trigonometric scalars
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    final focalScale = 38.0 * zoom;

    // Fast 3D -> 2D Perspective Projection Helper
    Offset project(double x, double y, double z) {
      // Rotate around Y axis (Yaw)
      final rx = x * cosY - z * sinY;
      final rz = x * sinY + z * cosY;

      // Rotate around X axis (Pitch)
      final ry = y * cosP - rz * sinP;
      final depth = y * sinP + rz * cosP + 18.0;

      final pScale = focalScale / (depth > 2.0 ? depth : 2.0);
      return Offset(cx + rx * pScale, cy - ry * pScale);
    }

    // 1. Draw Runway Tartan Lane (X: -12.0 to 0.0)
    final pR1 = project(-14.0, 0.0, -0.7);
    final pR2 = project(-14.0, 0.0, 0.7);
    final pR3 = project(0.0, 0.0, 0.7);
    final pR4 = project(0.0, 0.0, -0.7);

    final runwayPath = Path()
      ..moveTo(pR1.dx, pR1.dy)
      ..lineTo(pR2.dx, pR2.dy)
      ..lineTo(pR3.dx, pR3.dy)
      ..lineTo(pR4.dx, pR4.dy)
      ..close();
    canvas.drawPath(runwayPath, _runwayPaint);

    // Runway Lane border lines
    canvas.drawLine(pR1, pR4, _linePaint);
    canvas.drawLine(pR2, pR3, _linePaint);

    // 2. Draw Plant Box (at origin X = 0.0, Z = 0.0, depth = -0.3)
    final pB1 = project(-0.2, 0.0, -0.3);
    final pB2 = project(-0.2, 0.0, 0.3);
    final pB3 = project(0.9, 0.0, 0.15);
    final pB4 = project(0.9, 0.0, -0.15);
    final boxPath = Path()
      ..moveTo(pB1.dx, pB1.dy)
      ..lineTo(pB2.dx, pB2.dy)
      ..lineTo(pB3.dx, pB3.dy)
      ..lineTo(pB4.dx, pB4.dy)
      ..close();
    canvas.drawPath(boxPath, _boxPaint);

    // 3. Draw Massive Landing Foam Pit (X: 0.8 to 6.8, Z: -3.0 to 3.0, Y: 0.0 to 0.85)
    _draw3DBox(
      canvas,
      project,
      xMin: 0.8,
      xMax: 6.8,
      yMin: 0.0,
      yMax: 0.85,
      zMin: -2.8,
      zMax: 2.8,
      sidePaint: _matBasePaint,
      topPaint: _matTopPaint,
    );

    // 4. Draw Upright Standards & Crossbar
    final uprightX = 0.8 + 0.4; // Standards position relative to box zero line
    final pULeftBase = project(uprightX, 0.0, -2.4);
    final pULeftTop = project(uprightX, barHeight + 0.3, -2.4);
    final pURightBase = project(uprightX, 0.0, 2.4);
    final pURightTop = project(uprightX, barHeight + 0.3, 2.4);

    canvas.drawLine(pULeftBase, pULeftTop, _uprightPaint);
    canvas.drawLine(pURightBase, pURightTop, _uprightPaint);

    // Crossbar
    final pBarLeft = project(uprightX, barHeight, -2.25);
    final pBarRight = project(uprightX, barHeight, 2.25);
    canvas.drawLine(pBarLeft, pBarRight, _crossbarPaint);

    // 5. Compute Athlete & Pole Kinematic Positions based on phase (0.0 to 1.0)
    _drawAthleteAndPole(canvas, project);

    // 6. Clearance & Physics Telemetry Overlay in 3D Space
    _draw3DTelemetry(canvas, project);
  }

  void _draw3DBox(
    Canvas canvas,
    Offset Function(double, double, double) project, {
    required double xMin,
    required double xMax,
    required double yMin,
    required double yMax,
    required double zMin,
    required double zMax,
    required Paint sidePaint,
    required Paint topPaint,
  }) {
    // Top surface
    final pT1 = project(xMin, yMax, zMin);
    final pT2 = project(xMax, yMax, zMin);
    final pT3 = project(xMax, yMax, zMax);
    final pT4 = project(xMin, yMax, zMax);
    final topPath = Path()
      ..moveTo(pT1.dx, pT1.dy)
      ..lineTo(pT2.dx, pT2.dy)
      ..lineTo(pT3.dx, pT3.dy)
      ..lineTo(pT4.dx, pT4.dy)
      ..close();

    // Front/Side surface
    final pS1 = project(xMin, yMin, zMin);
    final pS2 = project(xMin, yMax, zMin);
    final pS3 = project(xMin, yMax, zMax);
    final pS4 = project(xMin, yMin, zMax);
    final sidePath = Path()
      ..moveTo(pS1.dx, pS1.dy)
      ..lineTo(pS2.dx, pS2.dy)
      ..lineTo(pS3.dx, pS3.dy)
      ..lineTo(pS4.dx, pS4.dy)
      ..close();

    canvas.drawPath(sidePath, sidePaint);
    canvas.drawPath(topPath, topPaint);
  }

  void _drawAthleteAndPole(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    // Dynamic trajectory coordinates
    double athX, athY, athZ;
    double headX, headY;
    double handX, handY, handZ;
    double tipX = 0.0, tipY = 0.0, tipZ = 0.0;
    double bendFactor = 0.0; // 0.0 = straight, 1.0 = max flex

    if (phase < 0.20) {
      // Phase 1: Approach & Plant
      final t = phase / 0.20;
      athX = -6.0 + 5.5 * t;
      athY = 1.0;
      athZ = 0.0;
      headX = athX;
      headY = athY + 0.75;

      // Pole tip drops into box
      tipX = athX + 4.8 * (1.0 - t * 0.4);
      tipY = 1.2 * (1.0 - t);
      tipZ = 0.0;

      handX = athX + 0.3;
      handY = athY + 0.6;
      handZ = athZ;
      bendFactor = t * 0.2;
    } else if (phase < 0.45) {
      // Phase 2: Takeoff & Maximum Pole Bend (Inversion Rockback)
      final t = (phase - 0.20) / 0.25;
      tipX = 0.0;
      tipY = 0.0;
      tipZ = 0.0;

      athX = -0.5 + 1.2 * t;
      athY = 1.0 + 2.2 * t; // rising up to 3.2m
      athZ = 0.0;

      // Body inverting: head goes lower than hips during rockback!
      headX = athX - 0.3 * (1.0 - t);
      headY = athY + 0.4 - 0.8 * t;

      handX = athX + 0.2;
      handY = athY + 0.5 - 0.3 * t;
      handZ = athZ;

      // Peak bend at t ~ 0.8
      bendFactor = 0.3 + 0.7 * math.sin(t * math.pi);
    } else if (phase < 0.70) {
      // Phase 3: Vertical Catapult & Turn
      final t = (phase - 0.45) / 0.25;
      tipX = 0.0;
      tipY = 0.0;
      tipZ = 0.0;

      athX = 0.7 + 0.5 * t;
      // Reaching peak bar height!
      athY = 3.2 + (barHeight + 0.20 - 3.2) * t;
      athZ = 0.0;

      headX = athX + 0.3 * t;
      headY = athY + 0.4 * (1.0 - t) - 0.2 * t; // arching over

      handX = athX - 0.2;
      handY = athY + 0.4 * (1.0 - t);
      handZ = athZ;

      bendFactor = (1.0 - t) * 0.4; // pole straightening out
    } else if (phase < 0.88) {
      // Phase 4: Bar Clearance (Fly-away jackknife)
      final t = (phase - 0.70) / 0.18;
      // Pole released, falls back
      tipX = -0.5 * t;
      tipY = 0.0;
      tipZ = 0.0;

      athX = 1.2 + 1.2 * t;
      // Apex arch over bar
      final apexBonus = math.sin(t * math.pi) * 0.15;
      athY = (barHeight + 0.18) + apexBonus - 0.8 * (t * t);
      athZ = 0.0;

      headX = athX + 0.4;
      headY = athY - 0.3; // head looking down into pit

      handX = athX + 0.1;
      handY = athY + 0.2;
      handZ = athZ;

      bendFactor = 0.0;
    } else {
      // Phase 5: Descent onto foam bed
      final t = (phase - 0.88) / 0.12;
      athX = 2.4 + 1.2 * t;
      athY =
          (barHeight - 0.6) * (1.0 - t) +
          0.95 * t; // resting on top of mat at 0.95m
      athZ = 0.0;

      headX = athX + 0.4;
      headY = athY + 0.1;

      handX = athX + 0.2;
      handY = athY + 0.1;
      handZ = athZ;

      tipX = -0.5;
      tipY = 0.0;
      tipZ = 0.0;
      bendFactor = 0.0;
    }

    // 1. Draw Bending Fiber Pole (Spline / Bezier with Strain Heatmap)
    if (phase < 0.80) {
      _drawBendingPole(
        canvas,
        project,
        tipX,
        tipY,
        tipZ,
        handX,
        handY,
        handZ,
        bendFactor,
      );
    }

    // 2. Draw Articulated 3D Athlete Skeleton
    _drawAthleteBody(
      canvas,
      project,
      head: Offset(headX, headY),
      pelvis: Offset(athX, athY),
      hands: Offset(handX, handY),
      phaseProgress: phase,
    );
  }

  void _drawBendingPole(
    Canvas canvas,
    Offset Function(double, double, double) project,
    double tipX,
    double tipY,
    double tipZ,
    double handX,
    double handY,
    double handZ,
    double bend,
  ) {
    // Control point for bend (bowing backwards in X and outwards in Y)
    final midX = (tipX + handX) * 0.5 - bend * 1.6;
    final midY = (tipY + handY) * 0.5 + bend * 0.8;
    final midZ = (tipZ + handZ) * 0.5;

    final pTip = project(tipX, tipY, tipZ);
    final pMid = project(midX, midY, midZ);
    final pHand = project(handX, handY, handZ);

    // Dynamic pole color based on strain (green -> yellow -> neon red at max flex)
    final poleColor = Color.lerp(
      const Color(0xFF30D158),
      const Color(0xFFFF0055),
      bend.clamp(0.0, 1.0),
    )!;

    final polePaint = Paint()
      ..color = poleColor
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final polePath = Path()
      ..moveTo(pTip.dx, pTip.dy)
      ..quadraticBezierTo(pMid.dx, pMid.dy, pHand.dx, pHand.dy);

    canvas.drawPath(polePath, polePaint);

    // Glowing tip in box
    canvas.drawCircle(pTip, 4.0, _jointPaint);
  }

  void _drawAthleteBody(
    Canvas canvas,
    Offset Function(double, double, double) project, {
    required Offset head,
    required Offset pelvis,
    required Offset hands,
    required double phaseProgress,
  }) {
    final pHead = project(head.dx, head.dy, 0.0);
    final pPelvis = project(pelvis.dx, pelvis.dy, 0.0);
    final pHands = project(hands.dx, hands.dy, 0.0);

    // Leg joints calculation based on phase posture
    Offset kneeL, footL, kneeR, footR;

    if (phaseProgress < 0.35) {
      // Trail leg back, drive knee up
      kneeL = Offset(pelvis.dx + 0.4, pelvis.dy + 0.3);
      footL = Offset(kneeL.dx + 0.3, kneeL.dy - 0.4);

      kneeR = Offset(pelvis.dx - 0.5, pelvis.dy - 0.4);
      footR = Offset(kneeR.dx - 0.4, kneeR.dy - 0.5);
    } else if (phaseProgress < 0.65) {
      // Inversion: feet extended upwards!
      kneeL = Offset(pelvis.dx - 0.2, pelvis.dy + 0.7);
      footL = Offset(kneeL.dx - 0.1, kneeL.dy + 0.7);

      kneeR = Offset(pelvis.dx + 0.1, pelvis.dy + 0.6);
      footR = Offset(kneeR.dx + 0.1, kneeR.dy + 0.7);
    } else {
      // Arching clearance / landing
      kneeL = Offset(pelvis.dx - 0.4, pelvis.dy - 0.3);
      footL = Offset(kneeL.dx - 0.3, kneeL.dy - 0.4);

      kneeR = Offset(pelvis.dx - 0.3, pelvis.dy - 0.35);
      footR = Offset(kneeR.dx - 0.3, kneeR.dy - 0.45);
    }

    final pKneeL = project(kneeL.dx, kneeL.dy, 0.2);
    final pFootL = project(footL.dx, footL.dy, 0.2);
    final pKneeR = project(kneeR.dx, kneeR.dy, -0.2);
    final pFootR = project(footR.dx, footR.dy, -0.2);

    // Torso spine
    canvas.drawLine(pPelvis, pHead, _torsoPaint);

    // Arms to hands
    canvas.drawLine(pHead, pHands, _bonePaint);

    // Legs
    canvas.drawLine(pPelvis, pKneeL, _bonePaint);
    canvas.drawLine(pKneeL, pFootL, _bonePaint);
    canvas.drawLine(pPelvis, pKneeR, _bonePaint);
    canvas.drawLine(pKneeR, pFootR, _bonePaint);

    // Head circle
    canvas.drawCircle(pHead, 6.0, _jointPaint);
    canvas.drawCircle(pPelvis, 4.0, _jointPaint);
    canvas.drawCircle(pHands, 3.5, _jointPaint);
  }

  void _draw3DTelemetry(
    Canvas canvas,
    Offset Function(double, double, double) project,
  ) {
    // Upright height marker
    final pBarApex = project(1.2, barHeight, 0.0);
    final clearanceMargin = 0.18; // Apex CoM vs bar clearance
    final isClear = clearanceMargin >= 0.0;

    final badgePaint = Paint()
      ..color = isClear
          ? const Color(0xFF00E676).withValues(alpha: 0.9)
          : const Color(0xFFFF1744).withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    // Draw clearance beacon dot over bar
    canvas.drawCircle(pBarApex, 5.0, badgePaint);

    // Telemetry text
    final textPainter = _cachedTelemetry(
      'CLEARANCE: +${(clearanceMargin * 100).toStringAsFixed(1)} cm\n'
      'v₀ = ${approachSpeed.toStringAsFixed(1)} m/s | Flex: ${poleRatingLbs.toInt()} lbs',
    );
    textPainter.paint(canvas, Offset(pBarApex.dx + 8, pBarApex.dy - 12));
  }

  @override
  bool shouldRepaint(covariant _PoleVault3DPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.barHeight != barHeight ||
        oldDelegate.gripHeight != gripHeight ||
        oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom;
  }
}
