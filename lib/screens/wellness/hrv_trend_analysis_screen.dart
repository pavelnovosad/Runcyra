import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import 'hrv_readiness_diagnostic_screen.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class HrvTrendAnalysisScreen extends StatefulWidget {
  const HrvTrendAnalysisScreen({super.key});

  @override
  State<HrvTrendAnalysisScreen> createState() => _HrvTrendAnalysisScreenState();
}

class _HrvTrendAnalysisScreenState extends State<HrvTrendAnalysisScreen>
    with SingleTickerProviderStateMixin {
  // Inputs
  double _recoveryLevel =
      0.85; // 0.0 (high stress/fatigue) to 1.0 (supercompensated/max vagal)

  // Calculated Metrics
  double _rmssdMs = 74.0; // vagal modulation
  double _sdnnMs = 145.0; // overall variability
  double _lfHfRatio = 0.85; // autonomic balance
  double _restingHeartRateBpm = 44.0;
  final ValueNotifier<int> _recoveryTick = ValueNotifier<int>(0);

  // Wave phase for waterfall sweep
  late AnimationController _waterfallController;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _waterfallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _recalculateHrvMetrics();
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _waterfallController.stop(canceled: false);
    } else if (!_waterfallController.isAnimating) {
      _waterfallController.repeat();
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
    _waterfallController.dispose();
    _recoveryTick.dispose();
    super.dispose();
  }

  void _computeHrvMetrics() {
    final double r = _recoveryLevel;

    // RMSSD directly correlates with parasympathetic/vagal activity
    _rmssdMs = (20.0 + r * 75.0).clamp(15.0, 110.0);

    // SDNN indicates overall autonomic variability
    _sdnnMs = (60.0 + r * 110.0).clamp(50.0, 200.0);

    // LF/HF ratio: lower is better (more vagal / HF dominance).
    // Stress (low recovery) causes high LF/HF due to sympathetic overdrive.
    _lfHfRatio = (4.5 - r * 3.8).clamp(0.4, 5.0);

    // Resting HR is inversely proportional to recovery/vagal tone
    _restingHeartRateBpm = (62.0 - r * 22.0).clamp(38.0, 75.0);
  }

  void _recalculateHrvMetrics() {
    setState(_computeHrvMetrics);
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.cardio,
      hueShift: 0.44,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Spánkový HRV Spektrogram',
          style: TextStyle(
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
          child: ValueListenableBuilder<int>(
            valueListenable: _recoveryTick,
            builder: (context, _, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SimulatedLabBanner(),
                // Header title
                Text(
                  'AUTONOMIC NERVOUS SYSTEM RECOVERY'.tr(),
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pokročilá spektrální frekvenční analýza nočních vln. Rozlišuje parasympatickou (vysokofrekvenční HF) a sympatickou (nízkofrekvenční LF) modulaci pro posouzení hloubky regenerace nervové soustavy.',
                  style: TextStyle(
                    color: _textMuted,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),

                // Ranní HRV Readiness Diagnostic Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0x2200FFCC), Color(0x110B111D)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _neonCyan.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _neonCyan.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.monitor_heart_rounded,
                          color: _neonCyan,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Ranní HRV Readiness Test',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _neonCyan.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'SMART REST',
                                    style: TextStyle(
                                      color: _neonCyan,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '60s diagnostika variability, Poincaré plotu a doporučení intenzity pro dnešek.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _neonCyan,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              settings: const RouteSettings(
                                name: '/hrv_readiness_diagnostic_screen',
                              ),
                              builder: (_) =>
                                  const HrvReadinessDiagnosticScreen(),
                            ),
                          );
                        },
                        child: const Text(
                          'TEST',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 1. Spektrogram Visualizer Card
                _buildGlassmorphicCard(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'SPEKTRÁLNÍ ANALÝZA NOČNÍHO SPÁNKU',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _recoveryLevel > 0.6
                                  ? _neonCyan.withValues(alpha: 0.1)
                                  : _neonPink.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _recoveryLevel > 0.6
                                    ? _neonCyan.withValues(alpha: 0.3)
                                    : _neonPink.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _recoveryLevel > 0.6
                                  ? 'VAGÁLNÍ DOMINANCE (HF)'
                                  : 'SYMPATICKÝ STRES (LF)',
                              style: TextStyle(
                                color: _recoveryLevel > 0.6
                                    ? _neonCyan
                                    : _neonPink,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // HRV Sleep Waterfall Spectrogram Painter
                      SizedBox(
                        height: 180,
                        width: double.infinity,
                        child: AnimatedBuilder(
                          animation: _waterfallController,
                          builder: (context, child) {
                            return RepaintBoundary(
                              child: Semantics(
                                image: true,
                                label:
                                    'HRV sleep spectrogram chart, recovery level ${(_recoveryLevel * 100).round()}%',
                                child: CustomPaint(
                                  painter: _HrvWaterfallSpectrogramPainter(
                                    waterfallPhase:
                                        _waterfallController.value *
                                        2.0 *
                                        math.pi,
                                    recovery: _recoveryLevel,
                                    colorCyan: _neonCyan,
                                    colorPurple: _neonPurple,
                                    colorPink: _neonPink,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Recovery level simulation Slider
                _buildGlassmorphicCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'SIMULOVAT STAV VAGÁLNÍ REGENERACE',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${(_recoveryLevel * 100).toStringAsFixed(0)} %',
                            style: TextStyle(
                              color: _recoveryLevel > 0.6
                                  ? _neonCyan
                                  : _neonPink,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        label: 'Simulated vagal recovery level',
                        child: AccessibleAdaptiveSlider(
                          label: 'Simulated vagal recovery level',
                          semanticFormatterCallback: (double v) => v <= 1.0
                              ? '${(v * 100).round()}%'
                              : '${v.round()}%',
                          activeColor: _recoveryLevel > 0.6
                              ? _neonCyan
                              : _neonPink,
                          inactiveColor: Colors.white.withValues(alpha: 0.05),
                          min: 0.1,
                          max: 1.0,
                          divisions: 90,
                          value: _recoveryLevel,
                          onChanged: (val) {
                            _recoveryLevel = val;
                            _computeHrvMetrics();
                            _recoveryTick.value++;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. HRV Metrics indicators grid
                Row(
                  children: [
                    Expanded(
                      child: _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'RMSSD (VAGÁLNÍ HRV)',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_rmssdMs.toStringAsFixed(0)} ms',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Parasympatická aktivita',
                              style: TextStyle(color: _neonCyan, fontSize: 8),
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
                              'SDNN (VARIABILITA)'.tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_sdnnMs.toStringAsFixed(0)} ms',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Celková odolnost ANS',
                              style: TextStyle(color: _neonPurple, fontSize: 8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'AUTONOMNÍ BALANCE (LF/HF)',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _lfHfRatio.toStringAsFixed(2),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Poměr stress / klid',
                              style: TextStyle(color: _neonGold, fontSize: 8),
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
                            const Text(
                              'NOČNÍ TEPOVÝ PRŮMĚR',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_restingHeartRateBpm.toStringAsFixed(0)} BPM',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Klidový tep (RHR)',
                              style: TextStyle(color: _neonCyan, fontSize: 8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 4. Clinical Neurological review in Czech
                _buildGlassmorphicCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(
                            Icons.psychology_rounded,
                            color: _neonCyan,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'NEUROLOGICKÝ ROZBOR SYSTÉMU (CZ)',
                            style: TextStyle(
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
                        'Měření vagálního tonu a vagového nervu (Nervus Vagus):',
                        style: TextStyle(
                          color: _textWhite,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _recoveryLevel > 0.6
                            ? 'Vynikající parasympatická dominance! Tvá noční spektrální analýza vykazuje silné zbarvení ve vysokofrekvenčním pásmu HF (0.15 - 0.40 Hz), což značí mohutnou aktivaci vagového nervu (Nervus Vagus). Hodnota RMSSD ${_rmssdMs.toStringAsFixed(0)} ms ukazuje na vysokou časovou variabilitu mezi RR intervaly. Autonomní balance LF/HF ratio je ${_lfHfRatio.toStringAsFixed(2)}, což potvrzuje hlubokou buněčnou regeneraci, snížení systémového zánětu a skvělý stav pro absorbování extrémních silových či intervalových tréninků.'
                            : 'Autonomní disbalance a sympatický overdrive! Noční spektrogram vykazuje dominantní nízkofrekvenční LF složku (0.04 - 0.15 Hz), což značí přetrvávající aktivaci sympatiku (bojuj nebo uteč) i během hlubokých spánkových fází. Nízká hodnota RMSSD ${_rmssdMs.toStringAsFixed(0)} ms indikuje rigidní srdeční rytmus řízený stresem. Tato disbalance (LF/HF ratio: ${_lfHfRatio.toStringAsFixed(2)}) bývá způsobena přetrénováním, chronickou únavou, pozdní stravou nebo zánětlivým procesem. Doporučujeme zařadit výhradně regenerační klus v Zóně 1 a dechová cvičení.',
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.45,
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
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }
}

class _HrvWaterfallSpectrogramPainter extends CustomPainter {
  final double waterfallPhase;
  final double recovery;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorPink;

  static const int _sampleCount = 64;
  static final Float64List _lfWeights = _buildGaussianTable(0.25, 28.0);
  static final Float64List _hfWeights = _buildGaussianTable(0.68, 16.0);

  static Float64List _buildGaussianTable(double center, double sharpness) {
    final table = Float64List(_sampleCount + 1);
    for (var i = 0; i <= _sampleCount; i++) {
      final d = (i / _sampleCount) - center;
      table[i] = math.exp(-(d * d) * sharpness);
    }
    return table;
  }

  _HrvWaterfallSpectrogramPainter({
    required this.waterfallPhase,
    required this.recovery,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int i = 1; i < 5; i++) {
      final double y = height * (i / 5);
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Hoist loop-invariant color, paints, and span outside per-layer/sample loops.
    const int layersCount = 4;
    final double spanWidth = width - (layersCount * 12.0);
    if (spanWidth <= 0) return;
    final double stepX = spanWidth / _sampleCount;
    final Color streamColor = Color.lerp(colorPink, colorCyan, recovery)!;
    final layerPaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    // Vykreslení 3D sleep waterfall vln (4 vrstvy s posunem perspektivy)
    for (int l = 0; l < layersCount; l++) {
      final double yBase = height * 0.8 - (l * 18.0);
      final double xOffset = l * 12.0;
      final double lfAmp =
          25.0 * (1.1 - recovery) * (1.0 + 0.25 * math.sin(waterfallPhase + l));
      final double hfAmp =
          38.0 * recovery * (1.0 + 0.3 * math.sin(waterfallPhase * 1.5 + l));

      final Path path = Path()..moveTo(xOffset, yBase);
      for (int i = 0; i <= _sampleCount; i++) {
        final double x = xOffset + (i * stepX);
        final double totalVal =
            (lfAmp * _lfWeights[i]) + (hfAmp * _hfWeights[i]);
        path.lineTo(x, yBase - totalVal);
      }

      path.lineTo(xOffset + spanWidth, yBase);
      path.close();

      layerPaint.color = streamColor.withValues(alpha: 0.12 - (l * 0.02));
      borderPaint.color = streamColor.withValues(alpha: 0.6 - (l * 0.08));

      canvas.drawPath(path, layerPaint);
      canvas.drawPath(path, borderPaint);
    }

    // Labels for the frequency domains (LF and HF)
    final textPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Nízké frekvence - LF (sympatikus)
    canvas.drawLine(
      Offset(width * 0.25, height * 0.82),
      Offset(width * 0.25, height * 0.95),
      textPaint,
    );
    // Vysoké frekvence - HF (parasympatikus)
    canvas.drawLine(
      Offset(width * 0.68, height * 0.82),
      Offset(width * 0.68, height * 0.95),
      textPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HrvWaterfallSpectrogramPainter oldDelegate) =>
      oldDelegate.waterfallPhase != waterfallPhase ||
      oldDelegate.recovery != recovery ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPurple != colorPurple ||
      oldDelegate.colorPink != colorPink;
}
