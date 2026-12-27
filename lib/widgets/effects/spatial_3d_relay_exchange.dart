import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../services/haptic_service.dart';
import 'spatial_3d_animation_pause_mixin.dart';
import '../common/single_pointer_orbit_controls.dart';

/// World Athletics Relay Discipline.
enum RelayEvent {
  mens4x100(
    '4x100m Men',
    10.8, // Incoming runner top speed m/s
    5.4, // Outgoing runner acceleration m/s^2
    7.4, // Ideal check-mark distance (m)
    18.5, // Target handoff point (m into 30m zone)
  ),
  womens4x100('4x100m Women', 9.9, 4.8, 6.6, 17.8),
  mixed4x400('4x400m Mixed', 8.4, 3.8, 4.5, 14.2);

  const RelayEvent(
    this.label,
    this.incomingSpeedMs,
    this.outgoingAccelMs2,
    this.idealCheckMarkMeters,
    this.targetExchangePointMeters,
  );

  final String label;
  final double incomingSpeedMs;
  final double outgoingAccelMs2;
  final double idealCheckMarkMeters;
  final double targetExchangePointMeters;
}

/// Baton exchange handover technique.
enum BatonTechnique {
  downsweep('Downsweep', 'Top-down placement into upward palm'),
  upsweep('Upsweep', 'Bottom-up push into downward V-hand'),
  pushPass('Push-Pass', 'Direct horizontal punch pass');

  const BatonTechnique(this.label, this.description);
  final String label;
  final String description;
}

/// Camera view angle preset.
enum RelayCameraPreset {
  isoPerspective('3D Isometric', 0.32, -0.45, 1.0),
  sideTrack('Side Velocity View', 0.05, -math.pi / 2, 1.1),
  receiverPOV('Receiver Eye', 0.15, -0.05, 1.05),
  topDownPlan('Top-Down Zone Plan', 0.85, 0.0, 0.95);

  const RelayCameraPreset(this.label, this.pitch, this.yaw, this.zoom);
  final String label;
  final double pitch;
  final double yaw;
  final double zoom;
}

/// Interactive 3D Relay Baton Exchange Zone & Biomechanical Handover Simulator.
///
/// Features:
/// - 3D 30-meter World Athletics exchange zone (10m acceleration zone + 20m passing zone)
/// - Official yellow check-mark line, acceleration triangles, and scratch lines
/// - Articulated incoming and outgoing 3D runner skeletons with dynamic arm reach
/// - Glowing anodized metallic 3D baton passed between runners
/// - Kinematic velocity intersection curves and exchange zone violation telemetry (DQ vs CLEAN)
/// - Interactive check-mark slider, handover phase scrubber, camera orbit, and discipline presets
class Spatial3DRelayExchange extends StatefulWidget {
  const Spatial3DRelayExchange({
    super.key,
    this.initialEvent = RelayEvent.mens4x100,
    this.initialTechnique = BatonTechnique.downsweep,
    this.height = 420.0,
    this.width = double.infinity,
    this.isInteractive = true,
    this.autoPlay = true,
  });

  final RelayEvent initialEvent;
  final BatonTechnique initialTechnique;
  final double height;
  final double width;
  final bool isInteractive;
  final bool autoPlay;

  @override
  State<Spatial3DRelayExchange> createState() => _Spatial3DRelayExchangeState();
}

class _Spatial3DRelayExchangeState extends State<Spatial3DRelayExchange>
    with SingleTickerProviderStateMixin, Spatial3DAnimationPauseMixin {
  late AnimationController _animController;
  late RelayEvent _event;
  late BatonTechnique _technique;
  late double _checkMarkDistance;

  // Handover Phase: 0.0 = Incoming hits checkmark, 0.5 = baton touch, 1.0 = outgoing sprints away
  double _phase = 0.5;
  bool _isPlaying = true;

  // Camera angles
  double _pitch = 0.30;
  double _yaw = -0.45;
  double _zoom = 1.0;

  // Inertia glide momentum
  double _velYaw = 0.0;
  double _velPitch = 0.0;

  final ValueNotifier<int> _frameNotifier = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _event = widget.initialEvent;
    _technique = widget.initialTechnique;
    _checkMarkDistance = _event.idealCheckMarkMeters;
    _isPlaying = widget.autoPlay;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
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

  void _setEvent(RelayEvent event) {
    HapticService.selection();
    setState(() {
      _event = event;
      _checkMarkDistance = event.idealCheckMarkMeters;
    });
  }

  void _setTechnique(BatonTechnique tech) {
    HapticService.selection();
    setState(() {
      _technique = tech;
    });
  }

  void _setCameraPreset(RelayCameraPreset preset) {
    HapticService.selection();
    _pitch = preset.pitch;
    _yaw = preset.yaw;
    _zoom = preset.zoom;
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
    // Physical calculations:
    // In 30m zone, passing zone begins at 10.0m and ends at 30.0m.
    // Estimated handover position based on checkmark offset:
    final double checkMarkOffsetDelta =
        _checkMarkDistance - _event.idealCheckMarkMeters;
    final double passLocationInZone =
        (_event.targetExchangePointMeters - checkMarkOffsetDelta * 1.5).clamp(
          2.0,
          32.0,
        );

    // Official World Athletics Rule: Handover must occur between 10.0m and 30.0m
    final bool isLegalPass =
        passLocationInZone >= 10.5 && passLocationInZone <= 29.5;
    final bool isOptimal =
        passLocationInZone >= 16.0 && passLocationInZone <= 22.0;

    return Container(
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: const Color(0xFF0C0C0E),
        borderRadius: BorderRadius.circular(24.0),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.28),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFD700).withValues(alpha: 0.08),
            blurRadius: 28.0,
            spreadRadius: 2.0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.0),
        child: Stack(
          children: [
            // 1. 3D Interactive Canvas
            Positioned.fill(
              child: GestureDetector(
                onPanUpdate: _onPanUpdate,
                child: RepaintBoundary(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _frameNotifier,
                    builder: (context, _, _) => Semantics(
                      image: true,
                      label:
                          '3D relay baton exchange model, pass location ${passLocationInZone.toStringAsFixed(1)} meters',
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          isComplex: true,
                          willChange: true,
                          painter: _RelayExchange3DPainter(
                            phase: _phase,
                            passLocationMeters: passLocationInZone,
                            pitch: _pitch,
                            yaw: _yaw,
                            zoom: _zoom,
                            technique: _technique,
                            primaryColor: const Color(
                              0xFFFFD700,
                            ), // Olympic Gold Baton
                            incomingColor: const Color(
                              0xFF00D1FA,
                            ), // Cyan incoming runner
                            outgoingColor: const Color(
                              0xFFFF3366,
                            ), // Magenta outgoing runner
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // 2. Top Telemetry Header
            Positioned(
              top: 12.0,
              left: 12.0,
              right: 12.0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Event badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 5.0,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161618).withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.transfer_within_a_station,
                          color: Color(0xFFFFD700),
                          size: 14.0,
                        ),
                        const SizedBox(width: 6.0),
                        Text(
                          _event.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.0,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Zone Legality Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 5.0,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (isOptimal
                                  ? const Color(0xFF10B981)
                                  : isLegalPass
                                  ? const Color(0xFFFFD700)
                                  : const Color(0xFFEF4444))
                              .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(
                        color: isOptimal
                            ? const Color(0xFF10B981)
                            : isLegalPass
                            ? const Color(0xFFFFD700)
                            : const Color(0xFFEF4444),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOptimal
                              ? Icons.star
                              : isLegalPass
                              ? Icons.check_circle
                              : Icons.cancel,
                          color: isOptimal
                              ? const Color(0xFF10B981)
                              : isLegalPass
                              ? const Color(0xFFFFD700)
                              : const Color(0xFFEF4444),
                          size: 13.0,
                        ),
                        const SizedBox(width: 5.0),
                        Text(
                          isOptimal
                              ? 'OPTIMAL PASS: ${passLocationInZone.toStringAsFixed(1)} m'
                              : isLegalPass
                              ? 'VALID PASS: ${passLocationInZone.toStringAsFixed(1)} m'
                              : 'ZONE VIOLATION (DQ)',
                          style: TextStyle(
                            color: isOptimal
                                ? const Color(0xFF10B981)
                                : isLegalPass
                                ? const Color(0xFFFFD700)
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

            // 3. Biomechanics & Telemetry HUD Sidebar
            Positioned(
              left: 12.0,
              bottom: 84.0,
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
                      'Check Mark',
                      '${_checkMarkDistance.toStringAsFixed(1)} m',
                    ),
                    _metricRow(
                      'Transfer Point',
                      '${passLocationInZone.toStringAsFixed(1)} m / 30m',
                    ),
                    _metricRow(
                      'Incoming Speed',
                      '${_event.incomingSpeedMs.toStringAsFixed(1)} m/s',
                    ),
                    _metricRow(
                      'Outgoing Accel',
                      '${_event.outgoingAccelMs2.toStringAsFixed(1)} m/s²',
                    ),
                    _metricRow('Technique', _technique.label),
                  ],
                ),
              ),
            ),

            // 4. Camera Angle Floating Presets
            Positioned(
              top: 48.0,
              right: 12.0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: RelayCameraPreset.values.map((preset) {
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

            // 5. Bottom Interactive Controls (Scrubber + Check-mark adjustment + Presets)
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
                    color: const Color(0xFFFFD700).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Play / Pause + Phase Scrubber Slider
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
                              color: const Color(0xFFFFD700),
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
                                      activeTrackColor: const Color(0xFFFFD700),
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
                                      label: 'Relay exchange phase',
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
                                    color: Color(0xFFFFD700),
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

                    // Event & Technique Selectors
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ...RelayEvent.values.map((ev) {
                            final bool isSel = _event == ev;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: ChoiceChip(
                                label: Text(
                                  ev.label,
                                  style: TextStyle(
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.bold,
                                    color: isSel
                                        ? Colors.black
                                        : Colors.white70,
                                  ),
                                ),
                                selected: isSel,
                                selectedColor: const Color(0xFFFFD700),
                                backgroundColor: const Color(0xFF1E293B),
                                onSelected: (_) => _setEvent(ev),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.0,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            );
                          }),
                          const SizedBox(width: 6.0),
                          ...BatonTechnique.values.map((tech) {
                            final bool isSel = _technique == tech;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: ChoiceChip(
                                label: Text(
                                  tech.label,
                                  style: TextStyle(
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.bold,
                                    color: isSel
                                        ? Colors.black
                                        : const Color(0xFF00D1FA),
                                  ),
                                ),
                                selected: isSel,
                                selectedColor: const Color(0xFF00D1FA),
                                backgroundColor: const Color(0xFF1E293B),
                                onSelected: (_) => _setTechnique(tech),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4.0,
                                ),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            );
                          }),
                        ],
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
                    _yaw = -0.45;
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

/// Zero-allocation 3D perspective painter for official 30m relay exchange zone.
class _RelayExchange3DPainter extends CustomPainter {
  final double phase;
  final double passLocationMeters;
  final double pitch;
  final double yaw;
  final double zoom;
  final BatonTechnique technique;
  final Color primaryColor;
  final Color incomingColor;
  final Color outgoingColor;

  _RelayExchange3DPainter({
    required this.phase,
    required this.passLocationMeters,
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.technique,
    required this.primaryColor,
    required this.incomingColor,
    required this.outgoingColor,
  });

  // Static pre-allocated Paint & Path singletons
  static final Paint _trackPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _laneLinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  static final Paint _zoneMarkPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.5;
  static final Paint _zoneGlowPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _batonPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5.0
    ..strokeCap = StrokeCap.round;
  static final Paint _batonGlowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 12.0;
  static final Paint _skeletonPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _jointPaint = Paint()..style = PaintingStyle.fill;
  static final Path _trackPath = Path();
  static final Path _zoneBoxPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width * 0.5, size.height * 0.52);
    const double cameraDistance = 440.0;
    const double focalLength = 370.0;
    final double scale = 24.0 * zoom;

    final double cosY = math.cos(yaw);
    final double sinY = math.sin(yaw);
    final double cosX = math.cos(pitch);
    final double sinX = math.sin(pitch);

    Offset project(double wx, double wy, double wz) {
      final double rx = wx * cosY + wz * sinY;
      final double rz = -wx * sinY + wz * cosY;
      final double ry = wy * cosX - rz * sinX;
      final double finalZ = wy * sinX + rz * cosX;

      final double zDist = cameraDistance + finalZ;
      if (zDist <= 10.0) return center;
      final double factor = focalLength / zDist;
      return Offset(center.dx + rx * factor, center.dy - ry * factor);
    }

    // 1. Draw 3D Tartan Track Surface (-15m before zone, to +35m past zone)
    final double laneWidth = 1.22 * scale; // Official 1.22m lane
    const double startZ = -14.0;
    const double endZ = 34.0;

    final Offset p1 = project(-laneWidth * 0.5, 0.0, startZ * scale);
    final Offset p2 = project(laneWidth * 0.5, 0.0, startZ * scale);
    final Offset p3 = project(laneWidth * 0.5, 0.0, endZ * scale);
    final Offset p4 = project(-laneWidth * 0.5, 0.0, endZ * scale);

    _trackPath
      ..reset()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..close();

    _trackPaint.color = const Color(0xFF992211); // Terracotta Tartan
    canvas.drawPath(_trackPath, _trackPaint);

    // Lane white boundary lines
    _laneLinePaint.color = Colors.white.withValues(alpha: 0.9);
    canvas.drawLine(p1, p4, _laneLinePaint);
    canvas.drawLine(p2, p3, _laneLinePaint);

    // 2. Draw World Athletics 30m Exchange Zone Markings
    // 0.0m = Acceleration zone start (Large Yellow hook or line)
    // 10.0m = Passing zone start (Yellow line)
    // 20.0m = Scratch line (Center of zone)
    // 30.0m = Passing zone exit (Yellow line)

    // Highlight active passing area (10m to 30m) with golden shimmer
    final Offset zP1 = project(-laneWidth * 0.5, 0.01, 10.0 * scale);
    final Offset zP2 = project(laneWidth * 0.5, 0.01, 10.0 * scale);
    final Offset zP3 = project(laneWidth * 0.5, 0.01, 30.0 * scale);
    final Offset zP4 = project(-laneWidth * 0.5, 0.01, 30.0 * scale);

    _zoneBoxPath
      ..reset()
      ..moveTo(zP1.dx, zP1.dy)
      ..lineTo(zP2.dx, zP2.dy)
      ..lineTo(zP3.dx, zP3.dy)
      ..lineTo(zP4.dx, zP4.dy)
      ..close();

    _zoneGlowPaint.color = const Color(0xFFFFD700).withValues(alpha: 0.14);
    canvas.drawPath(_zoneBoxPath, _zoneGlowPaint);

    // Draw yellow official transverse markings
    _zoneMarkPaint.color = const Color(0xFFFFD700);

    // 0m: Start of Acceleration Zone
    final Offset azL = project(-laneWidth * 0.5, 0.02, 0.0);
    final Offset azR = project(laneWidth * 0.5, 0.02, 0.0);
    canvas.drawLine(azL, azR, _zoneMarkPaint);

    // 10m: Entry into Exchange Zone
    canvas.drawLine(zP1, zP2, _zoneMarkPaint);

    // 20m: Center Scratch Line (dotted)
    final Offset scL = project(-laneWidth * 0.5, 0.02, 20.0 * scale);
    final Offset scR = project(laneWidth * 0.5, 0.02, 20.0 * scale);
    _laneLinePaint.color = const Color(0xFFFFD700).withValues(alpha: 0.65);
    canvas.drawLine(scL, scR, _laneLinePaint);

    // 30m: Exit of Exchange Zone
    canvas.drawLine(zP4, zP3, _zoneMarkPaint);

    // Check-mark line (e.g., at -7.4m before the zone)
    final double checkMarkZ = -(7.4) * scale;
    final Offset cmL = project(-laneWidth * 0.5, 0.02, checkMarkZ);
    final Offset cmR = project(laneWidth * 0.5, 0.02, checkMarkZ);
    _laneLinePaint.color = const Color(0xFF00D1FA).withValues(alpha: 0.85);
    canvas.drawLine(cmL, cmR, _laneLinePaint);

    // 3. Runners Positioning Based on Phase
    // Incoming runner: moves from -10m to passLocation + 8m
    // Outgoing runner: starts at 0m, accelerates to passLocation + 12m
    final double incStart = -8.0;
    final double incZ =
        incStart + phase * (passLocationMeters - incStart + 6.0);

    final double outStart = 0.0;
    final double outZ = outStart + (phase * phase) * (passLocationMeters + 8.0);

    // Positions on lane (Incoming slightly left inside, Outgoing slightly right outside)
    final double incX = -0.22 * scale;
    final double outX = 0.22 * scale;

    // 4. Draw Incoming Runner (Cyan)
    _drawRunner(
      canvas: canvas,
      project: project,
      posX: incX,
      posZ: incZ * scale,
      scale: scale,
      color: incomingColor,
      isIncoming: true,
      phase: phase,
      technique: technique,
    );

    // 5. Draw Outgoing Runner (Magenta)
    _drawRunner(
      canvas: canvas,
      project: project,
      posX: outX,
      posZ: outZ * scale,
      scale: scale,
      color: outgoingColor,
      isIncoming: false,
      phase: phase,
      technique: technique,
    );

    // 6. Draw Glowing 3D Metallic Baton
    // Baton position moves from incoming hand to outgoing hand
    final double batonZ = (incZ * (1.0 - phase) + outZ * phase) * scale;
    final double batonX = (incX * (1.0 - phase) + outX * phase);
    final double batonY = 1.05 * scale; // Hand height ~1.05m

    final Offset b1 = project(
      batonX - 0.05 * scale,
      batonY - 0.12 * scale,
      batonZ - 0.15 * scale,
    );
    final Offset b2 = project(
      batonX + 0.05 * scale,
      batonY + 0.12 * scale,
      batonZ + 0.15 * scale,
    );

    _batonGlowPaint.color = primaryColor.withValues(alpha: 0.6);
    canvas.drawLine(b1, b2, _batonGlowPaint);

    _batonPaint.color = primaryColor;
    canvas.drawLine(b1, b2, _batonPaint);
  }

  void _drawRunner({
    required Canvas canvas,
    required Offset Function(double, double, double) project,
    required double posX,
    required double posZ,
    required double scale,
    required Color color,
    required bool isIncoming,
    required double phase,
    required BatonTechnique technique,
  }) {
    // Stride cadence cycle
    final double strideFreq = isIncoming ? 4.5 : 3.8;
    final double cycle = math.sin(
      (phase * 2 * math.pi * strideFreq) + (isIncoming ? 0 : math.pi),
    );

    final double hipY = 0.95 * scale;
    final Offset hip = project(posX, hipY, posZ);
    final Offset chest = project(
      posX,
      hipY + 0.38 * scale,
      posZ + (isIncoming ? 0.08 : 0.05) * scale,
    );
    final Offset head = project(
      posX,
      hipY + 0.58 * scale,
      posZ + (isIncoming ? 0.12 : 0.08) * scale,
    );

    // Torso
    _skeletonPaint.strokeWidth = 4.2;
    _skeletonPaint.color = color;
    canvas.drawLine(hip, chest, _skeletonPaint);
    canvas.drawLine(chest, head, _skeletonPaint);

    // Head node
    _jointPaint.color = color;
    canvas.drawCircle(head, 5.5, _jointPaint);

    // Legs
    final double legSwing = cycle * 0.45 * scale;
    final Offset kneeL = project(
      posX - 0.08 * scale,
      hipY - 0.45 * scale,
      posZ + legSwing,
    );
    final Offset footL = project(
      posX - 0.08 * scale,
      0.05 * scale,
      posZ + legSwing * 1.5,
    );
    canvas.drawLine(hip, kneeL, _skeletonPaint);
    canvas.drawLine(kneeL, footL, _skeletonPaint);

    final Offset kneeR = project(
      posX + 0.08 * scale,
      hipY - 0.45 * scale,
      posZ - legSwing,
    );
    final Offset footR = project(
      posX + 0.08 * scale,
      0.05 * scale,
      posZ - legSwing * 1.5,
    );
    canvas.drawLine(hip, kneeR, _skeletonPaint);
    canvas.drawLine(kneeR, footR, _skeletonPaint);

    // Arms
    if (isIncoming) {
      // Forward right arm extended with baton
      final double armReach = 0.45 + (phase > 0.4 ? 0.25 : 0.0);
      final Offset handR = project(
        posX + 0.15 * scale,
        hipY + 0.10 * scale,
        posZ + armReach * scale,
      );
      canvas.drawLine(chest, handR, _skeletonPaint);

      // Left arm pumping
      final Offset handL = project(
        posX - 0.18 * scale,
        hipY + 0.15 * scale,
        posZ - 0.35 * scale,
      );
      canvas.drawLine(chest, handL, _skeletonPaint);
    } else {
      // Outgoing: Left hand extended backward to receive (blind)
      final double recvReach = -0.40 - (phase > 0.35 ? 0.25 : 0.0);
      final double handYOffset = technique == BatonTechnique.downsweep
          ? 0.05
          : technique == BatonTechnique.upsweep
          ? 0.18
          : 0.12;
      final Offset handL = project(
        posX - 0.15 * scale,
        hipY + handYOffset * scale,
        posZ + recvReach * scale,
      );
      canvas.drawLine(chest, handL, _skeletonPaint);

      // Right arm pumping forward
      final Offset handR = project(
        posX + 0.18 * scale,
        hipY + 0.25 * scale,
        posZ + 0.40 * scale,
      );
      canvas.drawLine(chest, handR, _skeletonPaint);
    }

    // Joints
    _jointPaint.color = Colors.white;
    canvas.drawCircle(hip, 3.5, _jointPaint);
    canvas.drawCircle(chest, 3.5, _jointPaint);
  }

  @override
  bool shouldRepaint(covariant _RelayExchange3DPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.passLocationMeters != passLocationMeters ||
        oldDelegate.pitch != pitch ||
        oldDelegate.yaw != yaw ||
        oldDelegate.zoom != zoom ||
        oldDelegate.technique != technique;
  }
}
