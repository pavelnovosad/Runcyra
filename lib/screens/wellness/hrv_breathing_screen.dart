import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/audio/guided_audio_service.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

enum _BreathPhase { inhale, holdIn, exhale, holdOut }

class HrvBreathingScreen extends StatefulWidget {
  const HrvBreathingScreen({super.key, this.onSessionCompleted});

  final void Function(double hrvIndex, double stressReduced)?
  onSessionCompleted;

  @override
  State<HrvBreathingScreen> createState() => _HrvBreathingScreenState();
}

class _HrvBreathingScreenState extends State<HrvBreathingScreen>
    with TickerProviderStateMixin {
  Timer? _timer;

  // Box breathing phases: 5s inhale, 5s hold, 5s exhale, 5s hold
  _BreathPhase _breathPhase = _BreathPhase.inhale;

  String _phaseLabel(BuildContext context, _BreathPhase phase) {
    return switch (phase) {
      _BreathPhase.inhale => 'INHALE'.tr(context),
      _BreathPhase.holdIn || _BreathPhase.holdOut => 'HOLD BREATH'.tr(context),
      _BreathPhase.exhale => 'EXHALE'.tr(context),
    };
  }

  int _secondsInPhase = 0;
  static const int _phaseDuration = 5; // 5s inhale, 5s hold, etc.

  // Physiological simulated telemetry
  int _currentHeartRate = 72;
  double _accumulatedStressReduction = 0.0;
  double _hrvIndex = 62.4; // ms (higher is better)

  // Animations
  late AnimationController _bubbleController;
  late Animation<double> _bubbleScale;
  late AnimationController _waveController;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();

    // Setup bubble expanding/contracting animations
    _bubbleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _phaseDuration),
    );

    _bubbleScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _bubbleController, curve: Curves.easeInOut),
    );

    // Continuous wave animation loop
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.addListener(_syncContinuousMotion);
    _startBreathingCycle();
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _waveController.stop();
      _waveController.value = 0.0;
      if (AppMotion.pauseLiveUpdates.value) {
        _bubbleController.stop();
      }
    } else if (!_waveController.isAnimating) {
      _waveController.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncContinuousMotion();
  }

  @override
  void dispose() {
    unawaited(GuidedAudioService.instance.stopAll());
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    AppMotion.reduceMotionOverride.removeListener(_syncContinuousMotion);
    _timer?.cancel();
    _tickNotifier.dispose();
    _bubbleController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  final ValueNotifier<int> _tickNotifier = ValueNotifier<int>(0);

  void _startBreathingCycle() {
    _bubbleController.forward(); // start first inhale
    unawaited(GuidedAudioService.instance.startRecoveryMusic());
    unawaited(
      GuidedAudioService.instance.playBreathCue(
        BreathCueType.inhale,
        languageCode: AppLocaleController.instance.currentCode,
      ),
    );

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (AppMotion.pauseLiveUpdates.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }

      _secondsInPhase++;

      if (_secondsInPhase >= _phaseDuration) {
        _secondsInPhase = 0;
        _transitionToNextPhase();
      }

      // Simulating Respiratory Sinus Arrhythmia (HRV breathing response)
      if (_breathPhase == _BreathPhase.inhale) {
        // Heart rate rises during inhalation
        _currentHeartRate = math.min(84, _currentHeartRate + 2);
        _accumulatedStressReduction += 0.4;
        _hrvIndex += 0.2;
      } else if (_breathPhase == _BreathPhase.exhale) {
        // Heart rate drops during exhalation (vagus nerve stimulation)
        _currentHeartRate = math.max(60, _currentHeartRate - 3);
        _accumulatedStressReduction += 0.8;
        _hrvIndex += 0.3;
      } else {
        // Stable during breath hold
        _currentHeartRate = _currentHeartRate > 70
            ? _currentHeartRate - 1
            : _currentHeartRate + 1;
        _accumulatedStressReduction += 0.2;
      }
      _tickNotifier.value++;
    });
  }

  void _transitionToNextPhase() {
    switch (_breathPhase) {
      case _BreathPhase.inhale:
        _breathPhase = _BreathPhase.holdIn;
        // Hold high: keep scale at max (1.0)
        _bubbleController.value = 1.0;
      case _BreathPhase.holdIn:
        _breathPhase = _BreathPhase.exhale;
        _bubbleController.reverse(); // contract bubble
      case _BreathPhase.exhale:
        _breathPhase = _BreathPhase.holdOut; // hold after exhale
        _bubbleController.value = 0.4; // keep scale at min (0.4)
      case _BreathPhase.holdOut:
        _breathPhase = _BreathPhase.inhale;
        _bubbleController.forward(); // expand bubble
    }
    if (mounted &&
        ModalRoute.of(context)?.isCurrent != false &&
        !AppMotion.pauseLiveUpdates.value) {
      unawaited(
        AccessibilityAnnouncer.announce(
          context,
          _phaseLabel(context, _breathPhase),
        ),
      );
      final cue = switch (_breathPhase) {
        _BreathPhase.inhale => BreathCueType.inhale,
        _BreathPhase.holdIn || _BreathPhase.holdOut => BreathCueType.hold,
        _BreathPhase.exhale => BreathCueType.exhale,
      };
      unawaited(
        GuidedAudioService.instance.playBreathCue(
          cue,
          languageCode: AppLocaleController.instance.currentCode,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'HRV Biofeedback Coach'.tr(),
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
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Coach Intro block
              Semantics(
                header: true,
                headingLevel: 2,
                child: Text(
                  'RESPIRATORY HRV BIOFEEDBACK'.tr(context),
                  style: const TextStyle(
                    color: AppTheme.accessibleCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Synchronized 5s-5s breathing stimulates the vagus nerve, boosts your HRV index, and optimizes recovery.'
                    .tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 32),

              // Breathing Bubble Center stage
              Center(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_bubbleScale, _tickNotifier]),
                  builder: (context, child) {
                    final scale = _bubbleScale.value;
                    return Container(
                      width: 220,
                      height: 220,
                      alignment: Alignment.center,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Radiant outer glassmorphic rings
                          Container(
                            width: 220 * scale,
                            height: 220 * scale,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  _neonCyan.withValues(alpha: 0.20),
                                  _neonPurple.withValues(alpha: 0.05),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          // Core breathing circle
                          Container(
                            width: 140 * scale,
                            height: 140 * scale,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _neonCyan.withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  _neonCyan.withValues(alpha: 0.6),
                                  _neonPurple.withValues(alpha: 0.4),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _neonCyan.withValues(alpha: 0.25),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _phaseLabel(context, _breathPhase),
                                      style: TextStyle(
                                        color: AppTheme.shellText,
                                        fontSize: scale < 0.65 ? 12 : 16,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_phaseDuration - _secondsInPhase}s',
                                      style: AppType.metricMedium(
                                        color: AppTheme.shellText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 32),
              AnimatedBuilder(
                animation: _waveController,
                builder: (context, child) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'LIVE RESPIRATORY SINUS ARRHYTHMIA (RSA)'.tr(
                              context,
                            ),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            'ACTIVE VAGAL STIMULATION'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.accessibleCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 65,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label:
                                'Live HRV breathing wave, heart rate $_currentHeartRate bpm',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: _LiveHrvWavePainter(
                                  animationValue: _waveController.value,
                                  bubbleScale: _bubbleScale.value,
                                  heartRate: _currentHeartRate,
                                  neonCyan: _neonCyan,
                                  neonPurple: _neonPurple,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),

              // Live HRV recovery stat deck
              CyraCard(
                tone: CyraCardTone.dark,
                radius: 20,
                padding: const EdgeInsets.all(18),
                child: ValueListenableBuilder<int>(
                  valueListenable: _tickNotifier,
                  builder: (context, _, _) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildFeedbackStat(
                          'Heart Rate'.tr(context),
                          '$_currentHeartRate bpm',
                          Icons.favorite_border,
                        ),
                        _buildFeedbackStat(
                          'HRV Index',
                          '${_hrvIndex.toStringAsFixed(1)} ms',
                          Icons.query_stats,
                        ),
                        _buildFeedbackStat(
                          'Stress reduction'.tr(context),
                          '${_accumulatedStressReduction.toStringAsFixed(0)}%',
                          Icons.spa_outlined,
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // End biofeedback cycle button
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.accessibleCyan,
                  backgroundColor: AppTheme.shellSurface,
                  minimumSize: const Size.fromHeight(56),
                  side: const BorderSide(
                    color: AppTheme.accessibleCyan,
                    width: 1.5,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ).withFocusRingSide(),
                onPressed: () {
                  widget.onSessionCompleted?.call(
                    _hrvIndex,
                    _accumulatedStressReduction,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: _neonCyan,
                      content: Text(
                        '🧘 Breathing session saved. HRV stabilized at {hrv} ms.'
                            .tr(context)
                            .replaceAll('{hrv}', _hrvIndex.toStringAsFixed(1)),
                        style: const TextStyle(
                          color: Color(0xFF04070C),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                  Navigator.of(context).pop();
                },
                child: Text(
                  'FINISH RELAXATION'.tr(context),
                  style: TextStyle(
                    fontSize: 14,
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

  Widget _buildFeedbackStat(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: _neonCyan, size: 20),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: AppType.metricSmall(color: _textWhite)),
      ],
    );
  }
}

// ── LIVE HRV respiratory sinus arrhythmia WAVE PAINTER ────────────────────────
class _LiveHrvWavePainter extends CustomPainter {
  static Size? _cachedShaderSize;
  static Color? _cachedShaderCyan;
  static Color? _cachedShaderPurple;
  static Shader? _cachedLineShader;

  static Shader _getLineShader(Size size, Color cyan, Color purple) {
    if (_cachedLineShader != null &&
        _cachedShaderSize == size &&
        _cachedShaderCyan == cyan &&
        _cachedShaderPurple == purple) {
      return _cachedLineShader!;
    }
    _cachedShaderSize = size;
    _cachedShaderCyan = cyan;
    _cachedShaderPurple = purple;
    _cachedLineShader = LinearGradient(
      colors: [cyan, purple],
    ).createShader(Rect.fromLTRB(0, 0, size.width, size.height));
    return _cachedLineShader!;
  }

  final double animationValue;
  final double bubbleScale;
  final int heartRate;
  final Color neonCyan;
  final Color neonPurple;

  _LiveHrvWavePainter({
    required this.animationValue,
    required this.bubbleScale,
    required this.heartRate,
    required this.neonCyan,
    required this.neonPurple,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;
    final double centerY = height / 2;

    // Draw background grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1.0;

    for (double x = 0; x < width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }
    for (double y = 0; y < height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Wave parameters modulated by bubbleScale
    // bubbleScale ranges from 0.4 to 1.0
    final double normalizedScale = (bubbleScale - 0.4) / 0.6; // 0.0 to 1.0
    final double amplitude = 8.0 + normalizedScale * 14.0;
    final double frequency = 0.02 + normalizedScale * 0.025;
    // Shift the vertical center of the wave to represent heart rate changes (higher HR = shifted up)
    final double baseShift = (1.0 - normalizedScale) * 16.0 - 8.0;

    final path = Path();
    final double speed = animationValue * 2 * math.pi;

    path.moveTo(0, centerY + baseShift + amplitude * math.sin(-speed));

    for (double x = 3; x < width; x += 3) {
      final double y =
          centerY + baseShift + amplitude * math.sin(x * frequency - speed);
      path.lineTo(x, y);
    }

    // Soft halo without GPU MaskFilter.blur
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..color = neonCyan.withValues(alpha: 0.20);
    canvas.drawPath(path, glowPaint);

    // Fine line foreground
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..shader = _getLineShader(size, neonCyan, neonPurple);
    canvas.drawPath(path, linePaint);

    // Draw a pulsing heartbeat dot on the wave
    final double dotX = width * 0.75;
    final double dotY =
        centerY + baseShift + amplitude * math.sin(dotX * frequency - speed);

    final dotPaint = Paint()..color = neonCyan;
    canvas.drawCircle(Offset(dotX, dotY), 6, dotPaint);
    dotPaint.color = Colors.white;
    canvas.drawCircle(Offset(dotX, dotY), 3, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _LiveHrvWavePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.bubbleScale != bubbleScale ||
        oldDelegate.heartRate != heartRate ||
        oldDelegate.neonCyan != neonCyan ||
        oldDelegate.neonPurple != neonPurple;
  }
}
