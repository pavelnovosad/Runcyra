import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../theme/app_motion.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class InteractivePacingScreen extends StatefulWidget {
  const InteractivePacingScreen({super.key});

  @override
  State<InteractivePacingScreen> createState() =>
      _InteractivePacingScreenState();
}

class _InteractivePacingScreenState extends State<InteractivePacingScreen>
    with SingleTickerProviderStateMixin {
  // Inputs
  double _slopePct = 4.0; // Slope percentage -15% to +15%
  double _basePaceSec = 300.0; // Flat pace: 5:00 / km (300 seconds)

  // Calculations
  double _gapPaceSec = 278.0; // Grade Adjusted Pace (seconds)
  double _relativeEffortMultiplier = 1.15;

  // Wave motion controller (pauses automatically when obscured)
  late final AnimationController _waveController;
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  // Aesthetics
  static const Color _darkBg = Color(0xFF05070B);
  static const Color _cardBg = Color(0xFF0D121F);
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7500),
    );

    _recalculateGAP(notifyRoot: false);
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _waveController.stop(canceled: false);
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
    AppMotion.pauseLiveUpdates.removeListener(_syncContinuousMotion);
    _waveController.dispose();
    _controlsTick.dispose();
    super.dispose();
  }

  void _recalculateGAP({bool notifyRoot = true}) {
    void updateValues() {
      // Minetti physiological grade metabolic equations
      // C(i) = 155.4 * i^5 - 30.4 * i^4 - 43.3 * i^3 + 46.3 * i^2 + 19.5 * i + 3.6
      // We approximate GAP multiplier where i = slope / 100
      final double i = _slopePct / 100.0;

      // Simple quadratic/cubic fitting Minetti curve
      // Flat = 1.0 multiplier
      // Climb +10% = ~1.4x relative effort (GAP pace is faster than real pace)
      // Downhill -6% = ~0.85x relative effort (easiest metabolic point)
      // Steep downhill -15% = ~1.1x (braking forces rise metabolic cost again)
      final double multiplier =
          1.0 + (3.2 * i) + (18.0 * i * i) + (15.0 * i * i * i);

      _relativeEffortMultiplier = multiplier.clamp(0.7, 2.5);

      // GAP Pace = Real flat pace / Multiplier
      // i.e. if climbing, multiplier is > 1.0, so GAP is faster (lower seconds)
      _gapPaceSec = _basePaceSec / _relativeEffortMultiplier;
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  String _formatPace(double seconds) {
    final formatted = RunCyraFormatters.formatPaceSeconds(
      seconds,
      fallback: '0:00',
      respectUnitPreference: true,
    );
    return '$formatted / ${UnitPreferencesService.instance.isImperial ? 'mi' : 'km'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _darkBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back'.tr(),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: _textWhite,
            size: 20,
          ),
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'GAP Slope Pacing'.tr(),
            style: const TextStyle(
              color: _textWhite,
              fontWeight: FontWeight.w900,
              fontSize: 20,
              letterSpacing: 0.5,
            ),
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
                '3D ELEVATION GAP PACE SIMULATOR'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Grade Adjusted Pace (GAP) přepočítává tvůj běžecký výkon do kopce a z kopce na ekvivalentní tempo na rovné silnici. Pomáhá ti přesně kontrolovat zátěž v členitém terénu.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. 3D Elevation wave map Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '3D ELEVATION PROFILE TRAJECTORY'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: _controlsTick,
                          builder: (context, _, _) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _slopePct >= 0
                                  ? _neonPurple.withValues(alpha: 0.1)
                                  : _neonCyan.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _slopePct >= 0
                                    ? _neonPurple.withValues(alpha: 0.3)
                                    : _neonCyan.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _slopePct >= 0
                                  ? 'STOUPÁNÍ: ${_slopePct.toStringAsFixed(1)}%'
                                  : 'KLESÁNÍ: ${_slopePct.toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: _slopePct >= 0 ? _neonPurple : _neonCyan,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  ui.FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // 3D elevation CustomPainter
                    SizedBox(
                      height: 180,
                      width: double.infinity,
                      child: Semantics(
                        image: true,
                        label:
                            'Elevation slope visualization, grade ${_slopePct.toStringAsFixed(1)}%',
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _waveController,
                                _controlsTick,
                              ]),
                              builder: (context, _) => CustomPaint(
                                painter: _Slope3DPainter(
                                  slopePct: _slopePct,
                                  animPhase:
                                      _waveController.value * math.pi * 2,
                                  colorCyan: _neonCyan,
                                  colorPurple: _neonPurple,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Pace Adjuster Controls
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GRADE AND PACE CONTROL'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),

                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Slope slider
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Incline / Decline (%)'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_slopePct > 0 ? '+' : ''}${_slopePct.toStringAsFixed(1)} %',
                                style: TextStyle(
                                  color: _slopePct >= 0
                                      ? _neonPurple
                                      : _neonCyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [
                                    ui.FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Slope percentage',
                            child: AccessibleAdaptiveSlider(
                              label: 'Slope percentage',
                              semanticFormatterCallback: (double v) =>
                                  v.abs() < 0.05
                                  ? '0.0%'
                                  : '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)}%',
                              activeColor: _slopePct >= 0
                                  ? _neonPurple
                                  : _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: -15.0,
                              max: 15.0,
                              value: _slopePct,
                              onChanged: (val) {
                                _slopePct = val;
                                _recalculateGAP(notifyRoot: false);
                              },
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Flat pace slider
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Target flat road pace'.tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _formatPace(_basePaceSec),
                                style: const TextStyle(
                                  color: _neonGold,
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
                            label: 'Target flat road pace',
                            child: AccessibleAdaptiveSlider(
                              label: 'Target flat road pace',
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              activeColor: _neonGold,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 210.0, // 3:30 / km
                              max: 420.0, // 7:00 / km
                              value: _basePaceSec,
                              onChanged: (val) {
                                _basePaceSec = val;
                                _recalculateGAP(notifyRoot: false);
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

              // 3. Calculated values metrics
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) => Row(
                  children: [
                    Expanded(
                      child: _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Equivalent GAP Pace'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatPace(_gapPaceSec),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Pace after grade correction'.tr(),
                              style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Metabolic Cost'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${(_relativeEffortMultiplier * 100).toStringAsFixed(0)} %',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Relative to flat'.tr(),
                              style: const TextStyle(
                                color: _neonGold,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Biomechanical Elevation Running advice
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.terrain_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ELEVATION RUNNING AI GUIDE'.tr(),
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Rady pro správnou techniku běhu:',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Text(
                        _slopePct > 5.0
                            ? 'Běh do kopce (Sklon ${_slopePct.toStringAsFixed(1)}%): Zkraťte krok a mírně zvyšte kadenci k zachování nízkých brzdných rázů. Došlapujte výhradně přes bříško chodidla (forefoot) a zapojte intenzivní pohyb paží k udržení hybnosti těla. Předkloňte se v bocích, nikoliv v hrudníku, abyste neomezovali plicní ventilaci. Tvůj kardio index ukazuje, že tempo ${_formatPace(_basePaceSec)} v tomto kopci odpovídá zátěži ${_formatPace(_gapPaceSec)} na rovině.'
                            : (_slopePct < -3.0
                                  ? 'Běh z kopce (Klesání ${_slopePct.toStringAsFixed(1)}%): Pozor na dopady přes patu! Gravitace zrychluje vaše tělo, což svádí k záklonu a "brzdění" patami. To extrémně přetěžuje kvadricepsy a kolena (riziko běžeckého kolene). Udržujte mírný předklon těla ve směru spádu, zvyšte kadenci a dopadejte na celou plochu chodidla pod těžištěm.'
                                  : 'Téměř rovinatý profil. Udržujte své přirozené tempo, stabilní kadenci kolem 178 kroků za minutu a soustřeďte se na zklidněný dechový vzorec. Běh v tomto terénu nevyžaduje výrazné korekce techniky.'),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: child,
    );
  }
}

class _Slope3DPainter extends CustomPainter {
  final double slopePct;
  final double animPhase;
  final Color colorCyan;
  final Color colorPurple;

  _Slope3DPainter({
    required this.slopePct,
    required this.animPhase,
    required this.colorCyan,
    required this.colorPurple,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);

    // Draw background 3D gridfloor mesh
    final meshPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 8; i++) {
      final double y = height * (i / 8);
      canvas.drawLine(Offset(0, y), Offset(width, y), meshPaint);
    }

    // Dynamic slope trajectory
    final path = Path();
    final double yOffset = slopePct * 5.0; // visual slope exaggeration

    path.moveTo(0, center.dy + yOffset);
    for (double x = 0; x <= width; x += 3) {
      final double relativeX = x / width;
      // Synthesize smooth wave elevation profile
      final double wave =
          math.sin((relativeX * 1.5 * math.pi) + animPhase) * 12.0;
      final double slopeY = center.dy + yOffset - (relativeX * yOffset * 2.0);
      path.lineTo(x, slopeY + wave);
    }

    final accentColor = slopePct >= 0 ? colorPurple : colorCyan;

    final linePaint = Paint()
      ..color = accentColor.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0;

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, linePaint);

    // Draw runner avatar dot on the slope path
    final double runnerX = width * 0.45;
    final double relativeRunnerX = runnerX / width;
    final double runnerWave =
        math.sin((relativeRunnerX * 1.5 * math.pi) + animPhase) * 12.0;
    final double runnerY =
        center.dy + yOffset - (relativeRunnerX * yOffset * 2.0) + runnerWave;

    final runnerPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(runnerX, runnerY), 8.5, runnerPaint);
    runnerPaint.color = Colors.white;
    canvas.drawCircle(Offset(runnerX, runnerY), 4.0, runnerPaint);
  }

  @override
  bool shouldRepaint(covariant _Slope3DPainter oldDelegate) =>
      oldDelegate.slopePct != slopePct ||
      oldDelegate.animPhase != animPhase ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPurple != colorPurple;
}
