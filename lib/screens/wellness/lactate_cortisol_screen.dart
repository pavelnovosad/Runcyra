import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';

class LactateCortisolScreen extends StatefulWidget {
  const LactateCortisolScreen({super.key});

  @override
  State<LactateCortisolScreen> createState() => _LactateCortisolScreenState();
}

class _LactateCortisolScreenState extends State<LactateCortisolScreen>
    with TickerProviderStateMixin {
  // BLE Connection & Scanner state
  bool _isBleConnected = false;
  bool _isScanning = false;
  late final AnimationController _scanProgressController;

  // Metabolic Data (Dynamic)
  double _lactateValue = 1.8; // mmol/L
  double _cortisolValue = 12.4; // mcg/dL
  String _metabolicZone = 'AEROBIC (REST)';

  // Interactive Estimator sliders (Point 61)
  double _simulatedPaceSecs = 300.0; // 5:00 min/km (seconds)
  double _simulatedHeartRate = 135.0; // bpm

  // Advanced telemetries
  double _cortisolSpikeRisk = 18.0; // %
  double _anabolicRatio = 65.0; // % anabolic, remaining is catabolic
  double _lactateShuttle = 68.0; // %

  // Acidosis cellular pH recovery timer (Point 68)
  double _currentPh = 7.4;
  int _recoveryTimeSeconds = 0;
  final ValueNotifier<int> _phTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _breathingTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _estimatorTick = ValueNotifier<int>(0);
  Timer? _phTimer;

  // Cortisol Breathing Guide state (Point 65)
  bool _isBreathingActive = false;
  int _breathingTimeLeft = 60;
  Timer? _breathingTimer;
  String _breathingPhase = 'INHALE';

  // Custom Animation Controllers
  late AnimationController _scannerAnimationController;
  late AnimationController _graphAnimationController;
  late AnimationController _breathingPulseController;

  // Aesthetics (Apple HIG System Palette)
  static const Color _neonCyan = Color(0xFF007AFF);
  static const Color _neonPurple = Color(0xFFAF52DE);
  static const Color _neonGold = Color(0xFFFF9F0A);
  static const Color _neonPink = Color(0xFFFF3B30);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _scannerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _scanProgressController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              if (!mounted) return;
              setState(() {
                _isScanning = false;
                _isBleConnected = true;
                _scannerAnimationController.stop();

                // Re-estimate based on sliders after scanning
                _recalculateMetabolicMetrics();
                _startAcidosisRecoveryTimer();

                if (AppMotion.reduced(context)) {
                  _graphAnimationController.value = 1.0;
                } else {
                  _graphAnimationController.reset();
                  _graphAnimationController.forward();
                }
              });
            }
          });
    _graphAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _breathingPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _recalculateMetabolicMetrics();
  }

  bool _didInitGraphMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = AppMotion.reduced(context);
    if (!_didInitGraphMotion) {
      _didInitGraphMotion = true;
      if (reduced) {
        _graphAnimationController.value = 1.0;
      } else {
        _graphAnimationController.forward();
      }
    }
    if (reduced) {
      _breathingPulseController.stop();
      _scannerAnimationController.stop();
    } else if (!_breathingPulseController.isAnimating) {
      _breathingPulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _scanProgressController.dispose();
    _phTimer?.cancel();
    _breathingTimer?.cancel();
    _phTick.dispose();
    _breathingTick.dispose();
    _estimatorTick.dispose();
    _scannerAnimationController.dispose();
    _graphAnimationController.dispose();
    _breathingPulseController.dispose();
    super.dispose();
  }

  void _computeMetabolicMetrics() {
    final double hrFraction = ((_simulatedHeartRate - 100.0) / 100.0).clamp(
      0.0,
      1.0,
    ); // 100 - 200 bpm
    final double paceFraction = ((480.0 - _simulatedPaceSecs) / 300.0).clamp(
      0.0,
      1.0,
    ); // 8:00 to 3:00 min/km

    // LT2 at 4.0 mmol/L. Lactate spikes exponentially with high heart rate and faster pace
    _lactateValue =
        1.0 +
        8.5 * math.pow(hrFraction, 4.2) +
        2.5 * math.pow(paceFraction, 2.5);
    _lactateValue = _lactateValue.clamp(1.0, 15.0);

    // Cortisol spikes
    _cortisolValue =
        10.0 + 18.0 * math.pow(hrFraction, 2.5) + 3.0 * paceFraction;
    _cortisolValue = _cortisolValue.clamp(8.0, 35.0);

    // Risk of cortisol spikes
    _cortisolSpikeRisk = (10.0 + 88.0 * math.pow(hrFraction, 3.2)).clamp(
      5.0,
      100.0,
    );

    // Anabolic / Catabolic ratio
    _anabolicRatio = (85.0 - 68.0 * hrFraction).clamp(15.0, 95.0);

    // Lactate shuttle efficiency
    _lactateShuttle = (45.0 + 38.0 * paceFraction + 12.0 * (1.0 - hrFraction))
        .clamp(40.0, 95.0);

    if (_lactateValue < 2.0) {
      _metabolicZone = 'AEROBIC ZONE (FAT BURN - LT1)';
    } else if (_lactateValue < 4.0) {
      _metabolicZone = 'TEMPO ENDURANCE (AEROBIC THRESHOLD)';
    } else if (_lactateValue < 7.0) {
      _metabolicZone = 'ANAEROBIC THRESHOLD (LACTATE ACCUMULATION - LT2)';
    } else {
      _metabolicZone = 'MAXIMAL LACTATE ACIDOSIS ZONE';
    }
  }

  void _recalculateMetabolicMetrics() {
    setState(_computeMetabolicMetrics);
  }

  void _startScanning() {
    setState(() {
      _isScanning = true;
    });
    if (!AppMotion.reduced(context)) {
      _scannerAnimationController.repeat(reverse: true);
    }
    _scanProgressController.forward(from: 0.0);
  }

  void _startAcidosisRecoveryTimer() {
    _phTimer?.cancel();
    // pH drops below 7.4 as lactate level increases
    _currentPh = (7.4 - (_lactateValue / 15.0) * 0.55).clamp(6.8, 7.4);
    // recovery time in seconds (up to 30 mins)
    _recoveryTimeSeconds = ((_lactateValue - 1.5) * 150).round().clamp(0, 1800);

    if (_recoveryTimeSeconds > 0) {
      _phTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (ModalRoute.of(context)?.isCurrent == false ||
            AppMotion.pauseLiveUpdates.value) {
          return;
        }
        if (_recoveryTimeSeconds > 1) {
          _recoveryTimeSeconds--;
          // Gradually normalize pH back to 7.4
          _currentPh = (_currentPh + (7.4 - _currentPh) / _recoveryTimeSeconds)
              .clamp(6.8, 7.4);
        } else {
          _recoveryTimeSeconds = 0;
          _currentPh = 7.4;
          timer.cancel();
        }
        _phTick.value++;
      });
    }
  }

  void _startBreathingGuide() {
    _breathingTimer?.cancel();
    setState(() {
      _isBreathingActive = true;
      _breathingTimeLeft = 45;
      _breathingPhase = 'DEEP INHALE (4s)';
    });

    _breathingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      if (_breathingTimeLeft > 1) {
        _breathingTimeLeft--;
        final int cycleSecs = (45 - _breathingTimeLeft) % 12;
        if (cycleSecs < 4) {
          _breathingPhase = 'DEEP INHALE (4s)';
        } else if (cycleSecs < 8) {
          _breathingPhase = 'HOLD BREATH (4s)';
        } else {
          _breathingPhase = 'SLOW EXHALE (4s)';
        }
        _breathingTick.value++;
      } else {
        timer.cancel();
        setState(() {
          _breathingTimeLeft = 0;
          _isBreathingActive = false;

          // Lower cortisol value dynamically
          _cortisolValue = (_cortisolValue * 0.82).clamp(8.0, 35.0);
          _cortisolSpikeRisk = (_cortisolSpikeRisk * 0.78).clamp(5.0, 100.0);
          _anabolicRatio = (_anabolicRatio + 10.0).clamp(15.0, 95.0);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _neonCyan,
            content: Text(
              'Breathing drill complete. Estimated cortisol and mental load decreased by 18%.'
                  .tr(),
              style: TextStyle(
                color: Color(0xFF05070B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      }
    });
  }

  void _stopBreathingGuide() {
    _breathingTimer?.cancel();
    setState(() {
      _isBreathingActive = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.energy,
      hueShift: 0.2,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Metabolic Monitor'.tr(),
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: 0.5,
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Bluetooth'.tr(),
          icon: Icon(
            _isBleConnected
                ? Icons.bluetooth_connected_rounded
                : Icons.bluetooth_disabled_rounded,
            color: _isBleConnected ? _neonCyan : _textMuted,
          ),
          onPressed: () {
            setState(() {
              _isBleConnected = !_isBleConnected;
              if (!_isBleConnected) {
                _lactateValue = 1.8;
                _cortisolValue = 12.4;
                _metabolicZone = 'AEROBIC (REST)';
                _recoveryTimeSeconds = 0;
                _phTimer?.cancel();
              } else {
                _recalculateMetabolicMetrics();
                _startAcidosisRecoveryTimer();
              }
            });
          },
        ),
      ],
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SimulatedLabBanner(),
              // Welcome header
              Text(
                'LACTATE & CORTISOL SYSTEM (FLOWBIO LINK)'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Analyze lactate curve and cortisol levels from saliva or sweat using optical strip scanning or real-time modeling.'
                    .tr(),
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // Scanner / Analysis module
              if (!_isBleConnected && !_isScanning)
                _buildGlassmorphicCard(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.biotech_rounded,
                        color: _neonCyan,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'NO METABOLIC DIAGNOSTICS LOADED'.tr(),
                        style: TextStyle(
                          color: _textWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Insert a test strip into the analyzer or scan it optically to compute your lactate curve and cortisol load.'
                            .tr(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _neonCyan.withValues(alpha: 0.15),
                          foregroundColor: _neonCyan,
                          side: const BorderSide(color: _neonCyan, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          elevation: 6,
                        ),
                        onPressed: _startScanning,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: Text(
                          'SCAN OPTICAL STRIP'.tr(),
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_isScanning)
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _scannerAnimationController,
                    _scanProgressController,
                  ]),
                  builder: (context, child) {
                    final progressVal = _scanProgressController.value;
                    final topVal = _scannerAnimationController.value * 140;
                    return _buildGlassmorphicCard(
                      child: Column(
                        children: [
                          Text(
                            'ANALYZING BIO-STRIP CHROMATOGRAPHY...'.tr(),
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Camera Scan Preview
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 140,
                              width: double.infinity,
                              color: Colors.black.withValues(alpha: 0.5),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Scanner grid representation
                                  GridView.builder(
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 10,
                                        ),
                                    itemCount: 40,
                                    itemBuilder: (context, index) {
                                      return Container(
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.02,
                                            ),
                                            width: 0.5,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  // Visual strip representation
                                  Container(
                                    width: 130,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.95,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: _neonCyan.withValues(alpha: 0.6),
                                        width: 2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _neonCyan.withValues(
                                            alpha: 0.3,
                                          ),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        Container(
                                          width: 10,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: _neonPurple,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 10,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: _neonCyan,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 10,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: _neonGold,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Animated Laser line
                                  Positioned(
                                    top: topVal,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: _neonCyan,
                                        boxShadow: [
                                          BoxShadow(
                                            color: _neonCyan,
                                            blurRadius: 12,
                                            spreadRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          LinearProgressIndicator(
                            value: progressVal,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.05,
                            ),
                            color: _neonCyan,
                            minHeight: 6,
                            semanticsLabel: 'Spectral chromatic scan progress',
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Spectral chromatic read: {pct}%'.trWith({
                              'pct': (progressVal * 100).toStringAsFixed(0),
                            }),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                )
              else
                ValueListenableBuilder<int>(
                  valueListenable: _estimatorTick,
                  builder: (context, _, _) => Column(
                    children: [
                      // 1. Real-Time Estimator Controls (Point 61)
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'REAL-TIME VALUE ESTIMATOR (MODELLED)'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                Icon(
                                  Icons.query_stats_rounded,
                                  color: _neonCyan,
                                  size: 16,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Adjust sliders to simulate workout intensity and compute modeled metabolic and hormonal concentrations.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Pace Slider
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Simulated pace:'.tr(),
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  UnitPreferencesService.instance
                                      .formatPaceSecondsPerKm(
                                        _simulatedPaceSecs,
                                      ),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: _neonCyan,
                                inactiveTrackColor: Colors.white10,
                                thumbColor: _neonCyan,
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: Semantics(
                                label: 'Simulated running pace',
                                child: Slider(
                                  semanticFormatterCallback: (double v) =>
                                      v == v.roundToDouble()
                                      ? '${v.round()}'
                                      : v.toStringAsFixed(1),
                                  value: _simulatedPaceSecs,
                                  min: 180.0, // 3:00 min/km
                                  max: 480.0, // 8:00 min/km
                                  divisions: 300,
                                  onChanged: (val) {
                                    _simulatedPaceSecs = val;
                                    _computeMetabolicMetrics();
                                    _estimatorTick.value++;
                                  },
                                  onChangeEnd: (_) {
                                    _startAcidosisRecoveryTimer();
                                  },
                                ),
                              ),
                            ),

                            // Heart Rate Slider
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Simulated heart rate:'.tr(),
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${_simulatedHeartRate.toStringAsFixed(0)} BPM',
                                  style: const TextStyle(
                                    color: _neonPurple,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: _neonPurple,
                                inactiveTrackColor: Colors.white10,
                                thumbColor: _neonPurple,
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: Semantics(
                                label: 'Simulated heart rate',
                                child: Slider(
                                  semanticFormatterCallback: (double v) =>
                                      '${v.round()} BPM',
                                  value: _simulatedHeartRate,
                                  min: 100.0,
                                  max: 200.0,
                                  divisions: 100,
                                  onChanged: (val) {
                                    _simulatedHeartRate = val;
                                    _computeMetabolicMetrics();
                                    _estimatorTick.value++;
                                  },
                                  onChangeEnd: (_) {
                                    _startAcidosisRecoveryTimer();
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Dials: Live Biochemical indicators
                      Row(
                        children: [
                          Expanded(
                            child: _buildMetricCard(
                              title: 'MUSCLE LACTATE'.tr(),
                              value: _lactateValue.toStringAsFixed(1),
                              unit: 'mmol/L',
                              color: _neonCyan,
                              contextText: _lactateValue < 2.0
                                  ? 'Below aerobic threshold.'.tr()
                                  : (_lactateValue < 4.0
                                        ? 'Mild accumulation (LT1).'.tr()
                                        : (_lactateValue < 7.0
                                              ? 'LT2 threshold exceeded.'.tr()
                                              : 'Severe muscle acidosis.'
                                                    .tr())),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildMetricCard(
                              title: 'CORTISOL LEVEL'.tr(),
                              value: _cortisolValue.toStringAsFixed(1),
                              unit: 'mcg/dL',
                              color: _neonPurple,
                              contextText: _cortisolValue < 15.0
                                  ? 'Normal CNS load.'.tr()
                                  : (_cortisolValue < 22.0
                                        ? 'Stress zone active.'.tr()
                                        : 'Impending catabolism.'.tr()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Diagnostic status band
                      _buildGlassmorphicCard(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _neonGold.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.flash_on_rounded,
                                color: _neonGold,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'RUNNER METABOLIC STATUS'.tr(),
                                    style: TextStyle(
                                      color: _neonGold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _metabolicZone.tr(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.05,
                                ),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _startScanning,
                              child: Text(
                                'NEW SCAN'.tr(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 2. Anabolic/Catabolic Ratio & Cortisol Spike Risk (Points 62 & 63)
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HORMONAL BALANCE & CNS OVERLOAD RISK'.tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Cortisol Spike Predictor Dial (Point 62)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Cortisol spike risk:'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  '${_cortisolSpikeRisk.toStringAsFixed(0)}%',
                                  style: TextStyle(
                                    color: _cortisolSpikeRisk > 70.0
                                        ? _neonPink
                                        : _neonCyan,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: Container(
                                height: 6,
                                width: double.infinity,
                                color: Colors.white.withValues(alpha: 0.05),
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: _cortisolSpikeRisk / 100.0,
                                  child: Container(
                                    color: _cortisolSpikeRisk > 70.0
                                        ? _neonPink
                                        : _neonCyan,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Anabolic vs Catabolic Balance scale (Point 63)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Anabolic process (Recovery): {pct}%'.trWith({
                                    'pct': _anabolicRatio.toStringAsFixed(0),
                                  }),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Catabolic (Breakdown): {pct}%'.trWith({
                                    'pct': (100.0 - _anabolicRatio)
                                        .toStringAsFixed(0),
                                  }),
                                  style: const TextStyle(
                                    color: _neonPink,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  flex: _anabolicRatio.round(),
                                  child: Container(
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: _neonCyan,
                                      borderRadius: BorderRadius.horizontal(
                                        left: Radius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: (100.0 - _anabolicRatio).round(),
                                  child: Container(
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: _neonPink,
                                      borderRadius: BorderRadius.horizontal(
                                        right: Radius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _anabolicRatio < 40.0
                                  ? 'WARNING: Catabolic state dominates. Risk of muscle breakdown and prolonged fatigue.'
                                        .tr()
                                  : 'STATUS: Body is in anabolic balance. Protein synthesis and recovery are optimal.'
                                        .tr(),
                              style: TextStyle(
                                color: _anabolicRatio < 40.0
                                    ? _neonPink
                                    : _textMuted,
                                fontSize: 10,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Acidosis Recovery Timer & Lactate Shuttle (Points 64 & 68)
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MUSCLE pH & LACTATE SHUTTLE EFFICIENCY'.tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 12),

                            ValueListenableBuilder<int>(
                              valueListenable: _phTick,
                              builder: (context, _, _) => Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Cellular pH countdown
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Muscle pH:'.tr(),
                                        style: TextStyle(
                                          color: _textMuted,
                                          fontSize: 10,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _currentPh.toStringAsFixed(2),
                                        style: TextStyle(
                                          color: _currentPh < 7.1
                                              ? _neonPink
                                              : _neonCyan,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Recovery time countdown
                                  if (_recoveryTimeSeconds > 0)
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'pH recovery time:'.tr(),
                                          style: TextStyle(
                                            color: _textMuted,
                                            fontSize: 10,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${(_recoveryTimeSeconds ~/ 60)}m ${(_recoveryTimeSeconds % 60)}s',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Text(
                                      'pH STABILIZED'.tr(),
                                      style: TextStyle(
                                        color: _neonCyan,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(color: Colors.white10, height: 20),

                            // Lactate Shuttle efficiency
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Lactate shuttle capacity (fuel):'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  '${_lactateShuttle.toStringAsFixed(0)}%',
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Indicates how well the heart and slow-twitch fibers clear lactate from fast glycolytic fibers as secondary fuel.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 4. Interactive Cortisol Buffer Breathing Guide (Point 65)
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.air_rounded,
                                  color: _neonCyan,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'CORTISOL BREATHING BUFFER (CNS ADAPTER)'
                                      .tr(),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Start a 4s inhale / 4s hold / 4s exhale drill right after intervals to engage parasympathetic recovery and reduce cortisol.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 16),

                            if (_isBreathingActive)
                              Center(
                                child: AnimatedBuilder(
                                  animation: _breathingPulseController,
                                  builder: (context, child) {
                                    final double scale =
                                        1.0 +
                                        _breathingPulseController.value * 0.35;
                                    return Column(
                                      children: [
                                        Container(
                                          width: 80,
                                          height: 80,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _neonCyan.withValues(
                                              alpha: 0.08,
                                            ),
                                            border: Border.all(
                                              color: _neonCyan,
                                              width: 2,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: _neonCyan.withValues(
                                                  alpha: 0.25,
                                                ),
                                                blurRadius: 16 * scale,
                                                spreadRadius: 2 * scale,
                                              ),
                                            ],
                                          ),
                                          alignment: Alignment.center,
                                          child: Transform.scale(
                                            scale: scale,
                                            child: const Icon(
                                              Icons.bubble_chart_rounded,
                                              color: _neonCyan,
                                              size: 28,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        ValueListenableBuilder<int>(
                                          valueListenable: _breathingTick,
                                          builder: (context, _, _) => Column(
                                            children: [
                                              Text(
                                                _breathingPhase.tr(),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Remaining: {sec} seconds'
                                                    .trWith({
                                                      'sec': _breathingTimeLeft,
                                                    }),
                                                style: const TextStyle(
                                                  color: _textMuted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white10,
                                            foregroundColor: _neonPink,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          onPressed: _stopBreathingGuide,
                                          child: Text(
                                            'CANCEL DRILL'.tr(),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              )
                            else
                              Center(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _neonCyan.withValues(
                                      alpha: 0.1,
                                    ),
                                    foregroundColor: _neonCyan,
                                    side: const BorderSide(
                                      color: _neonCyan,
                                      width: 1.2,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: _startBreathingGuide,
                                  icon: const Icon(
                                    Icons.play_circle_outline_rounded,
                                  ),
                                  label: Text(
                                    'START BREATHING BUFFER (45s)'.tr(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Interactive Metabolic Curve graph
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'LACTATE CURVE & INTENSITY'.tr(),
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                Text(
                                  'Prah LT2: 4.0 mmol/L'.tr(),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Graphic canvas for curve
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 160,
                                color: Colors.black.withValues(alpha: 0.45),
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _graphAnimationController,
                                    builder: (context, child) {
                                      return Semantics(
                                        image: true,
                                        label:
                                            'Lactate and cortisol metabolic curve, lactate ${_lactateValue.toStringAsFixed(1)} mmol/L',
                                        child: ExcludeSemantics(
                                          child: CustomPaint(
                                            painter: _MetabolicCurvePainter(
                                              progress:
                                                  _graphAnimationController
                                                      .value,
                                              lactatePoint: _lactateValue,
                                              colorCyan: _neonCyan,
                                              colorPink: _neonPink,
                                            ),
                                            child: Container(),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            // X/Y label details
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Zone 1 (Rest)'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                                Text(
                                  'LT1 (Aerobic)'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                                Text(
                                  'LT2 (Anaerobic)'.tr(),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Zone 5 (Max)'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 5. Expandable Weekly Stress Test & Adrenal Fatigue (Points 66 & 67)
                      _buildGlassmorphicCard(
                        child: ExpansionTile(
                          iconColor: _neonCyan,
                          collapsedIconColor: _textMuted,
                          tilePadding: EdgeInsets.zero,
                          title: Row(
                            children: [
                              const Icon(
                                Icons.legend_toggle_rounded,
                                color: _neonCyan,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'WEEKLY LACTATE STRESS TEST & ADRENAL STATUS'
                                    .tr(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          children: [
                            const SizedBox(height: 12),
                            // Weekly Lactate shift
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Weekly LT2 rightward shift:'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  '+4.2% (Threshold speed gain)'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your lactate curve is shifting right, letting you produce more output and run faster at the same heart rate without acidosis.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                height: 1.35,
                              ),
                            ),
                            const Divider(color: Colors.white10, height: 16),

                            // Adrenal status
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Adrenal fatigue status:'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  'LOW RISK (HPA OK)'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No signs of adrenal exhaustion detected. Morning HRV and peak heart-rate capacity indicate healthy endocrine response.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 6. Post-Workout Dietary Cortisol Reduction Plan (Point 69)
                      _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.restaurant_menu_rounded,
                                  color: _neonGold,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'CORTISOL-LOWERING NUTRITION PLAN'.tr(),
                                  style: const TextStyle(
                                    color: _neonGold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Within 30 min post-run, refuel with 3:1 carbs to protein (e.g., 60 g carbs + 20 g whey) to blunt catabolic cortisol.'
                                  .tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 11,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 7. RPG status "Laktátový plamen" (Point 70)
                      if (_lactateValue >= 3.0 && _lactateValue <= 5.0)
                        _buildGlassmorphicCard(
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _neonPink.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _neonPink.withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: _neonPink.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.whatshot_rounded,
                                    color: _neonPink,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'RPG STATUS "LACTATE FLAME" ACTIVE!'
                                            .tr(),
                                        style: TextStyle(
                                          color: _neonPink,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'You are right at lactate threshold. Your avatar gains a +20% fire-attack bonus in guild battles!'
                                            .tr(),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),

                      // Save snapshot
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _neonCyan,
                          foregroundColor: const Color(0xFF05070B),
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 8,
                          shadowColor: _neonCyan.withValues(alpha: 0.3),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: _neonCyan,
                              content: Text(
                                'Lactate snapshot ({val} mmol/L) saved to your health record.'
                                    .trWith({
                                      'val': _lactateValue.toStringAsFixed(1),
                                    }),
                                style: const TextStyle(
                                  color: Color(0xFF05070B),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          'SAVE DATA & UPDATE PLAN'.tr(),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String unit,
    required Color color,
    required String contextText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.tr(),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: SystemMouseCursors.click == MouseCursor.defer
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: AppType.metricLarge(color: Colors.white)),
              const SizedBox(width: 4),
              Text(
                unit,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            contextText.tr(),
            style: const TextStyle(color: _textMuted, fontSize: 9, height: 1.3),
          ),
        ],
      ),
    );
  }
}

// EXPONENTIAL ZONAL METABOLIC CURVE PAINTER

class _MetabolicCurvePainter extends CustomPainter {
  final double progress;
  final double lactatePoint;
  final Color colorCyan;
  final Color colorPink;

  _MetabolicCurvePainter({
    required this.progress,
    required this.lactatePoint,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Science Oscilloscope Grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double i = 0.25; i < 1.0; i += 0.25) {
      canvas.drawLine(
        Offset(0, height * i),
        Offset(width, height * i),
        gridPaint,
      );
    }
    for (int i = 1; i < 5; i++) {
      final double xVal = (i / 5.0) * width;
      canvas.drawLine(Offset(xVal, 0), Offset(xVal, height), gridPaint);
    }

    // Draw threshold line (4.0 mmol/L)
    final double thresholdY = height * 0.55;
    final thresholdPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(0, thresholdY),
      Offset(width, thresholdY),
      thresholdPaint,
    );

    // Pre-calculate paths for Area Gradient Fill and Glow Curves
    final curvePath = Path();
    final curveAreaPath = Path();
    curvePath.moveTo(0, height * 0.85);
    curveAreaPath.moveTo(0, height);
    curveAreaPath.lineTo(0, height * 0.85);

    for (double x = 0; x <= width; x++) {
      final double normX = x / width;
      final double curveVal = 0.85 - 0.2 * normX - 0.6 * math.pow(normX, 3.5);
      final double y = height * curveVal;
      curvePath.lineTo(x, y);
      curveAreaPath.lineTo(x, y);
    }
    curveAreaPath.lineTo(width, height);
    curveAreaPath.close();

    // Draw Area Gradient Fills
    final curveAreaPaint = Paint()
      ..shader = _areaShaderFor(width, height, colorPink, colorCyan)
      ..style = PaintingStyle.fill;
    canvas.drawPath(curveAreaPath, curveAreaPaint);

    // Draw layered translucent neon glow curves (zero MaskFilter.blur)
    canvas.drawPath(
      curvePath,
      Paint()
        ..color = colorPink.withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      curvePath,
      Paint()
        ..color = colorPink.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round,
    );

    // Draw Sharp Foreground Neon Curve
    final linePaint = Paint()
      ..color = colorPink.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(curvePath, linePaint);

    // Plot user's current point & Neon Target Beam
    if (progress >= 0.8) {
      final double userLactatePercent = ((lactatePoint - 1.0) / 9.0).clamp(
        0.0,
        1.0,
      );
      final double userX = width * (0.1 + 0.8 * userLactatePercent);
      final double userCurveVal =
          0.85 - 0.2 * (userX / width) - 0.6 * math.pow(userX / width, 3.5);
      final double userY = height * userCurveVal;

      // Vertical Laser Beam (vertical gradient depends only on height/color)
      final beamPaint = Paint()
        ..shader = _beamShaderFor(height, colorCyan)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawLine(Offset(userX, 0), Offset(userX, height), beamPaint);

      // Layered translucent target glow circles (zero MaskFilter.blur)
      canvas.drawCircle(
        Offset(userX, userY),
        11.5,
        Paint()..color = colorPink.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        Offset(userX, userY),
        8.5,
        Paint()..color = colorPink.withValues(alpha: 0.30),
      );

      final pointBorder = Paint()
        ..color = colorPink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(Offset(userX, userY), 5.5, pointBorder);

      final pointPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(userX, userY), 2.5, pointPaint);
    }
  }

  static Size? _cachedAreaSize;
  static int? _cachedAreaColorsKey;
  static Shader? _cachedAreaShader;
  static double? _cachedBeamHeight;
  static int? _cachedBeamColorKey;
  static Shader? _cachedBeamShader;

  static Shader _areaShaderFor(
    double width,
    double height,
    Color colorPink,
    Color colorCyan,
  ) {
    final size = Size(width, height);
    final colorsKey = Object.hash(colorPink.toARGB32(), colorCyan.toARGB32());
    if (_cachedAreaShader == null ||
        _cachedAreaSize != size ||
        _cachedAreaColorsKey != colorsKey) {
      _cachedAreaSize = size;
      _cachedAreaColorsKey = colorsKey;
      _cachedAreaShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorPink.withValues(alpha: 0.15),
          colorCyan.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(0, 0, width, height));
    }
    return _cachedAreaShader!;
  }

  static Shader _beamShaderFor(double height, Color colorCyan) {
    final colorKey = colorCyan.toARGB32();
    if (_cachedBeamShader == null ||
        _cachedBeamHeight != height ||
        _cachedBeamColorKey != colorKey) {
      _cachedBeamHeight = height;
      _cachedBeamColorKey = colorKey;
      _cachedBeamShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.02),
          colorCyan.withValues(alpha: 0.2),
          Colors.white.withValues(alpha: 0.02),
        ],
      ).createShader(Rect.fromLTRB(0, 0, 1, height));
    }
    return _cachedBeamShader!;
  }

  @override
  bool shouldRepaint(covariant _MetabolicCurvePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.lactatePoint != lactatePoint ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink;
  }
}
