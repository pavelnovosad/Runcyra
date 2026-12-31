import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../theme/app_motion.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class AiShadowDuelScreen extends StatefulWidget {
  const AiShadowDuelScreen({super.key});

  @override
  State<AiShadowDuelScreen> createState() => _AiShadowDuelScreenState();
}

class _AiShadowDuelScreenState extends State<AiShadowDuelScreen>
    with SingleTickerProviderStateMixin {
  // Duel States
  bool _isDuelActive = false;
  double _distanceOffset =
      -15.0; // Negative = behind shadow, Positive = in front of shadow (meters)
  double _userSpeed = 12.5; // km/h
  double _shadowSpeed = 12.8; // km/h

  // Timer & Animations
  Timer? _gameTimer;
  late AnimationController _hudController;
  int _elapsedSeconds = 0;
  final ValueNotifier<int> _duelTick = ValueNotifier<int>(0);

  // Cyber Coach Motivational Logs
  late final List<String> _coachLogs = [
    '🤖 CYBER COACH: Run started! AI shadow holds strict 4:41/km pace.'.tr(),
  ];

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _darkBg = Colors.black;
  static const Color _neonCyan = Color(0xFF0A84FF);
  static const Color _neonPink = Color(0xFFFF453A);
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _hudController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _hudController.stop();
    } else if (!_hudController.isAnimating) {
      _hudController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.removeListener(_syncContinuousMotion);
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _gameTimer?.cancel();
    _duelTick.dispose();
    _hudController.dispose();
    super.dispose();
  }

  void _toggleDuel() {
    if (_isDuelActive) {
      HapticService.medium();
      _gameTimer?.cancel();
      setState(() {
        _isDuelActive = false;
      });
    } else {
      HapticService.heavy();
      setState(() {
        _isDuelActive = true;
        _elapsedSeconds = 0;
        _distanceOffset = -15.0;
        _coachLogs.clear();
        _coachLogs.add(
          '🤖 CYBER COACH: Personal best (PB) hologram activated!'.tr(),
        );
      });
      if (ModalRoute.of(context)?.isCurrent != false &&
          !AppMotion.pauseLiveUpdates.value) {
        unawaited(AccessibilityAnnouncer.announce(context, _coachLogs.first));
      }

      _gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (ModalRoute.of(context)?.isCurrent == false ||
            AppMotion.pauseLiveUpdates.value) {
          return;
        }
        _elapsedSeconds++;

        // Random tiny variations in speed
        final double speedDiff = _userSpeed - _shadowSpeed;
        // Speed difference in meters per second
        final double speedDiffMps = speedDiff / 3.6;
        final double prevOffset = _distanceOffset;
        _distanceOffset += speedDiffMps;

        // Haptic tick if crossing the shadow
        if (prevOffset < 0 && _distanceOffset >= 0) {
          HapticService.success();
        }

        // Randomly trigger cyber coach commentaries
        if (_elapsedSeconds % 5 == 0) {
          final String coachMessage;
          if (_distanceOffset < -10) {
            coachMessage =
                '🤖 COACH: Trailing by {meters}m! Increase cadence to 182, drive with knees and align aerodynamically.'
                    .trWith({
                      'meters': (_distanceOffset.abs()).toStringAsFixed(0),
                    });
          } else if (_distanceOffset < 0) {
            coachMessage =
                '🤖 COACH: Excellent, shadow in sight! Surge by 0.5 km/h to break its lactate threshold.'
                    .tr();
          } else if (_distanceOffset > 10) {
            coachMessage =
                '🤖 COACH: Incredible! Leading by {meters}m. Hold the rhythm, your anaerobic zone is stable.'
                    .trWith({'meters': _distanceOffset.toStringAsFixed(0)});
          } else {
            coachMessage =
                '🤖 COACH: Running stride for stride! Mental grit will decide the final kilometer.'
                    .tr();
          }
          _coachLogs.insert(0, coachMessage);
          unawaited(AccessibilityAnnouncer.announce(context, coachMessage));
        }
        _duelTick.value++;
      });
    }
  }

  String _formatDuration(int seconds) =>
      RunCyraFormatters.formatDuration(Duration(seconds: seconds));

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'AI Shadow Duel'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header title
              Text(
                'QUANTUM DUELS AGAINST YOUR BEST SELF'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Holographic shadow duel lets you race real-time against your Personal Best (PB) ghost or an AI-generated pacer.'
                    .tr(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Dynamic HUD dashboard comparing stats
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            'HOLOGRAPHIC DUEL COCKPIT'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _isDuelActive
                                ? _neonPink.withValues(alpha: 0.15)
                                : Colors.white.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _isDuelActive
                                  ? _neonPink.withValues(alpha: 0.4)
                                  : Colors.white10,
                            ),
                          ),
                          child: Text(
                            _isDuelActive ? 'LIVE BATTLE'.tr() : 'READY'.tr(),
                            style: TextStyle(
                              color: _isDuelActive ? _neonPink : _textMuted,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // HUD CustomPainter
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          height: 190,
                          width: double.infinity,
                          child: Semantics(
                            image: true,
                            label:
                                'Shadow duel gap HUD, offset ${_distanceOffset.toStringAsFixed(1)} meters, user ${_userSpeed.toStringAsFixed(1)}, shadow ${_shadowSpeed.toStringAsFixed(1)}',
                            child: ExcludeSemantics(
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _hudController,
                                  _duelTick,
                                ]),
                                builder: (context, child) {
                                  return RepaintBoundary(
                                    child: CustomPaint(
                                      painter: _ShadowHudPainter(
                                        hudProgress: _hudController.value,
                                        distanceOffset: _distanceOffset,
                                        userSpeed: _userSpeed,
                                        shadowSpeed: _shadowSpeed,
                                        colorCyan: _neonCyan,
                                        colorPink: _neonPink,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: _duelTick,
                          builder: (context, _, _) => Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _distanceOffset >= 0
                                    ? '+${_distanceOffset.toStringAsFixed(1)} m'
                                    : '${_distanceOffset.toStringAsFixed(1)} m',
                                style: TextStyle(
                                  color: _distanceOffset >= 0
                                      ? _neonCyan
                                      : _neonPink,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                  shadows: [
                                    Shadow(
                                      color: _distanceOffset >= 0
                                          ? _neonCyan
                                          : _neonPink,
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'GAP TO SHADOW'.tr(),
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              if (_isDuelActive) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'DUEL TIME: {time}'.trWith({
                                    'time': _formatDuration(_elapsedSeconds),
                                  }),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Interactive telemetry adjustments sliders
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DUEL SPEED CONTROL PANEL (SIMULATION)'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Adjust your running speed and cadence to test shadow reactions and cyber coach feedback.'
                          .tr(),
                      style: const TextStyle(color: _textMuted, fontSize: 10),
                    ),
                    const SizedBox(height: 16),

                    // User speed slider
                    ValueListenableBuilder<int>(
                      valueListenable: _duelTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Your Running Speed'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${UnitPreferencesService.instance.speedInPreferredUnit(_userSpeed).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Your running speed',
                            child: AccessibleAdaptiveSlider(
                              label: 'Your running speed',
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              activeColor: _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 8.0,
                              max: 18.0,
                              divisions: 100,
                              value: _userSpeed,
                              onChangeStart: (_) => HapticService.selection(),
                              onChanged: (val) {
                                _userSpeed = val;
                                _duelTick.value += 1;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Shadow speed slider
                    ValueListenableBuilder<int>(
                      valueListenable: _duelTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'AI Shadow Speed (PB)'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${UnitPreferencesService.instance.speedInPreferredUnit(_shadowSpeed).toStringAsFixed(1)} ${UnitPreferencesService.instance.speedUnit}',
                                style: const TextStyle(
                                  color: _neonPink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'AI shadow speed',
                            child: AccessibleAdaptiveSlider(
                              label: 'AI shadow speed',
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              activeColor: _neonPink,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 8.0,
                              max: 18.0,
                              divisions: 100,
                              value: _shadowSpeed,
                              onChangeStart: (_) => HapticService.selection(),
                              onChanged: (val) {
                                _shadowSpeed = val;
                                _duelTick.value += 1;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Cyber Coach Commentary Logs Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.terminal_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'CYBERNETIC COACH - AUDIO TELEMETRY LOG'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      height: 130,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.04),
                        ),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: ValueListenableBuilder<int>(
                        valueListenable: _duelTick,
                        builder: (context, _, _) => ListView.builder(
                          itemCount: _coachLogs.length,
                          itemBuilder: (context, index) {
                            final logWidget = Text(
                              _coachLogs[index],
                              style: TextStyle(
                                color: index == 0 ? _neonCyan : _textMuted,
                                fontSize: 10,
                                fontFamily: 'monospace',
                                height: 1.4,
                              ),
                            );
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: index == 0
                                  ? Semantics(
                                      liveRegion: true,
                                      container: true,
                                      child: logWidget,
                                    )
                                  : logWidget,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Duel Action Trigger Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isDuelActive ? _neonPink : _neonCyan,
                  foregroundColor: _darkBg,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                ).withDualContrastFocus(),
                onPressed: _toggleDuel,
                icon: Icon(
                  _isDuelActive ? Icons.stop_rounded : Icons.flash_on_rounded,
                ),
                label: Text(
                  _isDuelActive
                      ? 'END SHADOW DUEL'.tr()
                      : 'ACTIVATE HOLOGRAM & START'.tr(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _isDuelActive
          ? _neonPink.withValues(alpha: 0.25)
          : _neonCyan.withValues(alpha: 0.15),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

class _ShadowHudPainter extends CustomPainter {
  final double hudProgress;
  final double distanceOffset;
  final double userSpeed;
  final double shadowSpeed;
  final Color colorCyan;
  final Color colorPink;

  _ShadowHudPainter({
    required this.hudProgress,
    required this.distanceOffset,
    required this.userSpeed,
    required this.shadowSpeed,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);
    final radius = math.min(width, height) / 2 * 0.9;

    // Draw grid radar lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final outerRingPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(center, radius, outerRingPaint);
    canvas.drawCircle(center, radius * 0.7, gridPaint);
    canvas.drawCircle(center, radius * 0.4, gridPaint);

    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      gridPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      gridPaint,
    );

    // Reticle tick marks at 12, 3, 6, 9 o'clock
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 2.0;

    for (int i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      final p1 = Offset(
        center.dx + (radius - 6) * math.cos(a),
        center.dy + (radius - 6) * math.sin(a),
      );
      final p2 = Offset(
        center.dx + (radius + 4) * math.cos(a),
        center.dy + (radius + 4) * math.sin(a),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Left gauge (User Speed Indicator)
    final double userAnglePct = (userSpeed - 8.0) / 10.0;
    final double userArcSweep = userAnglePct * math.pi * 0.8;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Draw user speed arc on the left side of circular radar
    final userRect = Rect.fromCircle(center: center, radius: radius * 0.85);
    strokePaint
      ..color = colorCyan.withValues(alpha: 0.14)
      ..strokeWidth = 12.0;
    canvas.drawArc(userRect, math.pi * 0.9, userArcSweep, false, strokePaint);
    strokePaint
      ..color = colorCyan
      ..strokeWidth = 5.0;
    canvas.drawArc(userRect, math.pi * 0.9, userArcSweep, false, strokePaint);

    // Right gauge (Shadow Speed Indicator)
    final double shadowAnglePct = (shadowSpeed - 8.0) / 10.0;
    final double shadowArcSweep = shadowAnglePct * math.pi * 0.8;

    // Draw shadow speed arc on the right side (sweeping downwards clockwise)
    final shadowRect = Rect.fromCircle(center: center, radius: radius * 0.85);
    strokePaint
      ..color = colorPink.withValues(alpha: 0.14)
      ..strokeWidth = 12.0;
    canvas.drawArc(
      shadowRect,
      math.pi * 2.1,
      shadowArcSweep,
      false,
      strokePaint,
    );
    strokePaint
      ..color = colorPink
      ..strokeWidth = 5.0;
    canvas.drawArc(
      shadowRect,
      math.pi * 2.1,
      shadowArcSweep,
      false,
      strokePaint,
    );

    // Small rotating holographic crosshair blips
    final double angle = hudProgress * math.pi * 2;
    final double dotX = center.dx + radius * 0.7 * math.cos(angle);
    final double dotY = center.dy + radius * 0.7 * math.sin(angle);

    final dotPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(dotX, dotY), 7.5, dotPaint);
    dotPaint.color = Colors.white;
    canvas.drawCircle(Offset(dotX, dotY), 3.0, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _ShadowHudPainter oldDelegate) {
    return oldDelegate.hudProgress != hudProgress ||
        oldDelegate.distanceOffset != distanceOffset ||
        oldDelegate.userSpeed != userSpeed ||
        oldDelegate.shadowSpeed != shadowSpeed ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink;
  }
}
