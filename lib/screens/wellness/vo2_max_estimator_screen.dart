import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';

class Vo2MaxEstimatorScreen extends StatefulWidget {
  const Vo2MaxEstimatorScreen({super.key});

  @override
  State<Vo2MaxEstimatorScreen> createState() => _Vo2MaxEstimatorScreenState();
}

class _Vo2MaxEstimatorScreenState extends State<Vo2MaxEstimatorScreen>
    with SingleTickerProviderStateMixin {
  // VO2 Max values
  double _vo2Max = 54.2; // ml/kg/min
  double _aerobicThresholdHr = 138; // bpm
  double _anaerobicThresholdHr = 168; // bpm

  // Simulation variables
  bool _isTesting = false;
  double _testProgress = 0.0;
  int _currentHeartRate = 120;
  double _currentVentilation = 35.0; // L/min
  final ValueNotifier<({double progress, int hr, double ventilation})>
  _rampNotifier =
      ValueNotifier<({double progress, int hr, double ventilation})>((
        progress: 0.0,
        hr: 120,
        ventilation: 35.0,
      ));
  Timer? _simulationTimer;
  late AnimationController _waveController;

  // Aesthetics (Apple iOS Light Mode functional palette)
  static const Color _neonCyan = Color(0xFF007AFF); // Apple Blue / Aerobic
  static const Color _neonPurple = Color(0xFFAF52DE); // Apple Purple / Mindful
  static const Color _neonGold = Color(0xFFFF9500); // Apple Amber / Fuel
  static const Color _neonPink = Color(0xFFFF3B30); // Apple Red / Anaerobic
  static const Color _textWhite = Color(0xFF1C1C1E);
  static const Color _textMuted = Color(0xFF6C6C70);

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _waveController.stop();
    } else if (!_waveController.isAnimating) {
      _waveController.repeat();
    }
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    _rampNotifier.dispose();
    _waveController.dispose();
    super.dispose();
  }

  void _startRampTest() {
    if (_isTesting) return;
    _testProgress = 0.0;
    _currentHeartRate = 110;
    _currentVentilation = 28.0;
    _rampNotifier.value = (progress: 0.0, hr: 110, ventilation: 28.0);
    setState(() {
      _isTesting = true;
    });

    _simulationTimer?.cancel();
    _simulationTimer = Timer.periodic(const Duration(milliseconds: 150), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (AppMotion.pauseLiveUpdates.value) return;
      _testProgress = (_testProgress + 0.02).clamp(0.0, 1.0);
      _currentHeartRate = (110 + (_testProgress * 85)).toInt();

      // Non-linear ventilation increase (exponential beyond anaerobic threshold)
      if (_currentHeartRate < 162) {
        _currentVentilation = 28.0 + (_testProgress * 45);
      } else {
        // Hyperventilation kick
        _currentVentilation =
            28.0 +
            (_testProgress * 45) +
            (math.pow((_currentHeartRate - 162) / 3, 2));
      }
      _rampNotifier.value = (
        progress: _testProgress,
        hr: _currentHeartRate,
        ventilation: _currentVentilation,
      );

      if (_testProgress >= 1.0) {
        timer.cancel();
        setState(() {
          _isTesting = false;
          // Boost VO2 max slightly after simulation
          _vo2Max = (_vo2Max + 0.6).clamp(30.0, 85.0);
          _aerobicThresholdHr = 140;
          _anaerobicThresholdHr = 171;
        });
      }
    });
  }

  double _getPredictedTime(double distanceKm) {
    // Riegel's formula: T2 = T1 * (D2/D1)^1.06
    // Reference: VO2Max 54.0 = ~40 min 10k
    final double ref10kMinutes = 39.5 * (54.0 / _vo2Max);
    if (distanceKm == 5.0) {
      return ref10kMinutes * (5.0 / 10.0) * math.pow(5.0 / 10.0, 0.06);
    } else if (distanceKm == 10.0) {
      return ref10kMinutes;
    } else if (distanceKm == 21.097) {
      return ref10kMinutes * (21.097 / 10.0) * math.pow(21.097 / 10.0, 0.06);
    } else if (distanceKm == 42.195) {
      return ref10kMinutes * (42.195 / 10.0) * math.pow(42.195 / 10.0, 0.06);
    }
    return 0.0;
  }

  String _formatPredictedTime(double minutes) {
    final int hrs = minutes ~/ 60;
    final int mins = (minutes % 60).toInt();
    final int secs = (((minutes % 60) - mins) * 60).toInt();
    if (hrs > 0) {
      return '${hrs}h ${mins.toString().padLeft(2, '0')}m ${secs.toString().padLeft(2, '0')}s';
    }
    return '${mins}m ${secs.toString().padLeft(2, '0')}s';
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.wellness,
      hueShift: 0.67,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'VO2 Max & Aerobic Threshold'.tr(),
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
              const SimulatedLabBanner(),
              // Header title
              const Text(
                'SPORTOVNÍ NEURO-FYZIOLOGIE A DIAL',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tento modul odhaduje aerobní (AeT) a anaerobní (AnT) ventilační prahy. Trénink pod AeT optimalizuje tukový metabolismus, zatímco překročení AnT aktivuje laktátový akumulační limit.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. VO2 Max Neon Dial and ventilation curves
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'KARDIORESPIRAČNÍ KAPACITA',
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
                            color: _neonCyan.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _neonCyan.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Text(
                            'EXCELENTNÍ VO2MAX',
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Main graphic container with CustomPainter sinus lung waves
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: Semantics(
                            image: true,
                            label:
                                'VO2 max lung ventilation wave chart, estimated ${_vo2Max.toStringAsFixed(1)} ml/kg/min',
                            child: ExcludeSemantics(
                              child: RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([
                                    _waveController,
                                    _rampNotifier,
                                  ]),
                                  builder: (context, child) {
                                    return CustomPaint(
                                      painter: _LungVentilationPainter(
                                        waveProgress: _waveController.value,
                                        isTesting: _isTesting,
                                        intensity:
                                            _rampNotifier.value.ventilation /
                                            100.0,
                                        colorCyan: _neonCyan,
                                        colorPurple: _neonPurple,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Circular Dial overlay representing VO2 Max number
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _vo2Max.toStringAsFixed(1),
                              style: AppType.metricHero(color: _textWhite),
                            ),
                            Text(
                              'ml / kg / min'.tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ValueListenableBuilder<
                              ({double progress, int hr, double ventilation})
                            >(
                              valueListenable: _rampNotifier,
                              builder: (context, ramp, _) => Text(
                                _isTesting
                                    ? 'LIVE TF: ${ramp.hr} BPM'
                                    : 'KLIDNÝ STAV',
                                style: TextStyle(
                                  color: _isTesting ? _neonPink : _neonCyan,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Interactive Ramp Test simulator card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SIMULACE RAMP-TESTU VENTILACE PLIC'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Nastartujte zátěžovou křivku s postupným zvyšováním tepové frekvence a sledujte expanzi plicní ventilace až za hranici anaerobního prahu.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<
                      ({double progress, int hr, double ventilation})
                    >(
                      valueListenable: _rampNotifier,
                      builder: (context, ramp, _) => Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Aktuální ventilace plic',
                                      style: TextStyle(
                                        color: _textMuted,
                                        fontSize: 9,
                                      ),
                                    ),
                                    Text(
                                      '${ramp.ventilation.toStringAsFixed(1)} L/min',
                                      style: const TextStyle(
                                        color: _textWhite,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Tepová zóna (simulace)',
                                      style: TextStyle(
                                        color: _textMuted,
                                        fontSize: 9,
                                      ),
                                    ),
                                    Text(
                                      '${ramp.hr} BPM',
                                      style: TextStyle(
                                        color: _isTesting
                                            ? _neonPink
                                            : _neonCyan,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        fontFeatures: const [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          LinearProgressIndicator(
                            value: ramp.progress,
                            backgroundColor: const Color(0xFFE5E5EA),
                            color: _neonPink,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                            semanticsLabel: 'VO2 max ramp test progress',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isTesting ? _textMuted : _neonPink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _isTesting ? null : _startRampTest,
                      icon: const Icon(Icons.fitness_center_rounded),
                      label: Text(
                        _isTesting
                            ? 'SIMULUJI RAMPOVÝ ZÁTĚŽOVÝ TEST...'
                            : 'NASTARTOVAT VENTILAČNÍ TEST PRAHŮ',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Predicted Race Times Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI PŘEDPOVĚĎ ZÁVODNÍCH ČASŮ',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Maratonský prediktor přepočítává vaše cílové časy na základě ventilační kapacity a energetického krytí:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildRacePredictionRow(
                      label: '5K (Rychlostní anaerobní test)',
                      timeStr: _formatPredictedTime(_getPredictedTime(5.0)),
                      color: _neonCyan,
                    ),
                    const Divider(color: Color(0xFFE5E5EA), height: 20),
                    _buildRacePredictionRow(
                      label: '10K (Standardní aerobní test)',
                      timeStr: _formatPredictedTime(_getPredictedTime(10.0)),
                      color: _neonGold,
                    ),
                    const Divider(color: Color(0xFFE5E5EA), height: 20),
                    _buildRacePredictionRow(
                      label: 'Půlmaraton (Laktátový práh)',
                      timeStr: _formatPredictedTime(_getPredictedTime(21.097)),
                      color: _neonPurple,
                    ),
                    const Divider(color: Color(0xFFE5E5EA), height: 20),
                    _buildRacePredictionRow(
                      label: 'Maraton (Glykogenová kapacita)',
                      timeStr: _formatPredictedTime(_getPredictedTime(42.195)),
                      color: _neonPink,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Physiology Recommendations Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.query_stats_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'KARDIORESPIRAČNÍ AI RADY (CZ)',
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
                      'Rozbor ventilačních prahů:',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tvá hodnota VO2 Max $_vo2Max ml/kg/min tě řadí do top 5% tvé věkové kohorty. Tvůj aerobní práh (AeT) je na $_aerobicThresholdHr BPM – ideální intenzita pro dlouhé objemové tréninky na lačno k posílení mitochondriální hustoty. Tvůj anaerobní práh (AnT) je na $_anaerobicThresholdHr BPM. Doporučujeme zařazovat intervaly 4x8 minut v zóně AnT jednou týdně k posunutí hranice hromadění iontů vodíku.',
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
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildRacePredictionRow({
    required String label,
    required String timeStr,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: _textWhite,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'Spolehlivost předpovědi 94%',
              style: TextStyle(color: _textMuted, fontSize: 8),
            ),
          ],
        ),
        Text(
          timeStr,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _LungVentilationPainter extends CustomPainter {
  final double waveProgress;
  final bool isTesting;
  final double intensity;
  final Color colorCyan;
  final Color colorPurple;

  _LungVentilationPainter({
    required this.waveProgress,
    required this.isTesting,
    required this.intensity,
    required this.colorCyan,
    required this.colorPurple,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);

    final gridPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw background ventilation grid
    for (int i = 1; i < 6; i++) {
      final y = height * (i / 6);
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Dynamic wave settings
    final double amplitude = isTesting ? 18.0 + (intensity * 35) : 12.0;
    final double frequency = isTesting ? 2.5 + (intensity * 4) : 1.5;

    // First breathing wave (Cyan) — 3px step avoids 1px overdraw
    final path1 = Path();
    path1.moveTo(0, center.dy);
    for (double x = 0; x <= width; x += 3) {
      final double relativeX = x / width;
      final double sine = math.sin(
        (relativeX * frequency * math.pi * 2) - (waveProgress * math.pi * 2),
      );
      path1.lineTo(x, center.dy + sine * amplitude);
    }

    final paint1 = Paint()
      ..color = colorCyan.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final glow1 = Paint()
      ..color = colorCyan.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.0;

    canvas.drawPath(path1, glow1);
    canvas.drawPath(path1, paint1);

    // Second complementary breathing wave (Purple)
    final path2 = Path();
    path2.moveTo(0, center.dy);
    for (double x = 0; x <= width; x += 3) {
      final double relativeX = x / width;
      final double sine = math.cos(
        (relativeX * frequency * math.pi * 2) -
            (waveProgress * math.pi * 2) +
            1.2,
      );
      path2.lineTo(x, center.dy + sine * (amplitude * 0.7));
    }

    final paint2 = Paint()
      ..color = colorPurple.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final glow2 = Paint()
      ..color = colorPurple.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;

    canvas.drawPath(path2, glow2);
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant _LungVentilationPainter oldDelegate) =>
      oldDelegate.waveProgress != waveProgress ||
      oldDelegate.isTesting != isTesting ||
      oldDelegate.intensity != intensity ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPurple != colorPurple;
}
