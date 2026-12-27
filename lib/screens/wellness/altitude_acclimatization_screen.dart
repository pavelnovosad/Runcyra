import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../utils/formatters.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_motion.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class AltitudeAcclimatizationScreen extends StatefulWidget {
  const AltitudeAcclimatizationScreen({super.key});

  @override
  State<AltitudeAcclimatizationScreen> createState() =>
      _AltitudeAcclimatizationScreenState();
}

class _AltitudeAcclimatizationScreenState
    extends State<AltitudeAcclimatizationScreen>
    with SingleTickerProviderStateMixin {
  // Inputs
  double _altitudeMeters = 1500.0; // 0 to 5000
  double _acclimatizationDays = 3.0; // 1 to 21
  double _targetPaceMin = 5.0; // target pace minutes part (3 to 8)
  double _targetPaceSec = 0.0; // target pace seconds part (0 to 55)

  // Calculated Metrics
  double _partialPressureO2 = 132.0; // mmHg
  double _spo2Percent = 96.0; // %
  double _epoStimulusIndex = 1.0; // x baseline
  double _vo2MaxPenaltyPct = 0.0; // % drop
  double _acclimatizationIndex = 0.0; // %

  // New High-Fidelity Altitude Metrics (Topic 2 improvements)
  double _mitochondrialAltIndex =
      98.0; // Mitochondrial altitude efficiency index (0-100)
  double _amsRiskScore = 15.0; // Acute Mountain Sickness Risk Score (0-100)
  String _adjustedPaceString =
      '5:00 min/km'; // Adjusted target pace at current altitude
  bool _guildBonusClaimed = false; // Výškový cechovní bonus status
  bool _breathingGuideActive = false; // Hypoxic breathing guide state
  int _breathCounter = 0; // Breathing breath countdown / timer
  final ValueNotifier<int> _breathTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  // Respiration rate & Hyperventilation (Item 19)
  double _respirationRateBpm = 16.0; // breaths per minute (10.0 to 45.0)
  bool _hyperventilationDetected = false;

  // Historical Altitude Journal (Item 17)
  final List<Map<String, dynamic>> _altitudeHistory = [
    {'date': 'Včera', 'altitude': 1200.0, 'spo2': 97.0, 'duration': 45},
    {'date': 'Před 3 dny', 'altitude': 1800.0, 'spo2': 94.0, 'duration': 60},
    {'date': 'Před týdnem', 'altitude': 2400.0, 'spo2': 91.0, 'duration': 30},
  ];

  // Particles for altitude simulation
  Timer? _breathingTimer;
  late AnimationController _particleController;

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
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _recalculateAltitudeMetrics();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _particleController.stop();
    } else if (!_particleController.isAnimating) {
      _particleController.repeat();
    }
  }

  @override
  void dispose() {
    _particleController.dispose();
    _breathingTimer?.cancel();
    _breathTick.dispose();
    _controlsTick.dispose();
    super.dispose();
  }

  void _recalculateAltitudeMetrics() {
    final double alt = _altitudeMeters;
    final double days = _acclimatizationDays;

    // 1. Partial pressure of oxygen PO2 drops with altitude
    _partialPressureO2 = 159.0 * math.exp(-alt / 7400.0);

    // 2. SpO2 blood saturation drops with altitude, but recovers with days
    final double unacclimatizedSpo2 = 99.0 - (alt / 100.0) * 0.38;
    final double adaptationFactor = 1.0 - math.exp(-days / 5.0);
    _spo2Percent =
        (unacclimatizedSpo2 +
                (99.0 - unacclimatizedSpo2) * 0.7 * adaptationFactor)
            .clamp(70.0, 99.0);

    // 3. EPO (Erythropoietin) production is stimulated by hypoxia. Peaks around day 3, then stabilizes
    final double rawEpo =
        1.0 + (alt / 1000.0) * 1.8 * math.exp(-math.pow(days - 3.0, 2) / 18.0);
    _epoStimulusIndex = rawEpo.clamp(1.0, 8.5);

    // 4. VO2 max penalty: drops ~1% per 100m above 1500m unacclimatized.
    if (alt <= 1500.0) {
      _vo2MaxPenaltyPct = 0.0;
    } else {
      final double basePenalty = ((alt - 1500.0) / 100.0) * 1.0;
      _vo2MaxPenaltyPct = basePenalty * (1.0 - 0.45 * adaptationFactor);
    }

    // 5. Overall Acclimatization Index
    _acclimatizationIndex = (days / 14.0 * 100.0).clamp(0.0, 100.0);

    // 6. Mitochondrial altitude index (Item 16)
    _mitochondrialAltIndex = (100.0 - (alt / 120.0) + (days * 1.8)).clamp(
      50.0,
      100.0,
    );

    // 7. AMS Risk Score (Item 15)
    // Risk is high above 2200m, especially in the first few days
    if (alt < 2000.0) {
      _amsRiskScore = 5.0;
    } else {
      final double altitudeStress = (alt - 2000.0) / 30.0;
      _amsRiskScore = (altitudeStress * math.exp(-days / 4.0)).clamp(
        10.0,
        95.0,
      );
    }

    // 8. Pace-to-Altitude Converter (Item 13)
    final double totalSeconds = (_targetPaceMin * 60) + _targetPaceSec;
    // Pace gets slower with altitude and drops again as you adapt
    double pacePaceMultiplier = 1.0;
    if (alt > 1000.0) {
      pacePaceMultiplier +=
          ((alt - 1000.0) / 1000.0) * 0.045 * (1.0 - 0.45 * adaptationFactor);
    }
    final double adjustedSeconds = totalSeconds * pacePaceMultiplier;
    _adjustedPaceString = RunCyraFormatters.formatPaceSeconds(
      adjustedSeconds,
      includeUnit: true,
    );

    // 9. Detekce hyperventilace (Item 19)
    final double safeRespirationLimit =
        22.0 + (alt > 2000.0 ? (alt - 2000.0) / 400.0 : 0.0) - (days * 0.3);
    _hyperventilationDetected = _respirationRateBpm > safeRespirationLimit;
  }

  void _addSimulatedAltitudeRun() {
    setState(() {
      final double currentAlt = _altitudeMeters.roundToDouble();
      final double currentSpo2 = _spo2Percent.roundToDouble();

      _altitudeHistory.insert(0, {
        'date': 'Právě teď',
        'altitude': currentAlt,
        'spo2': currentSpo2,
        'duration': (30 + math.Random().nextInt(60)),
      });

      if (_altitudeHistory.length > 5) {
        _altitudeHistory.removeLast();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '🏔️ Trénink ve výšce ${_altitudeMeters.toStringAsFixed(0)}m zaznamenán do deníku!',
        ),
        backgroundColor: _neonCyan,
      ),
    );
  }

  void _toggleBreathingGuide() {
    setState(() {
      _breathingGuideActive = !_breathingGuideActive;
      if (_breathingGuideActive) {
        _breathCounter = 0;
        _breathingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (!mounted || !_breathingGuideActive) {
            timer.cancel();
            return;
          }
          if (ModalRoute.of(context)?.isCurrent == false ||
              AppMotion.pauseLiveUpdates.value) {
            return;
          }
          _breathCounter =
              (_breathCounter + 1) %
              10; // 10 second loop (4s in, 2s hold, 4s out)
          _breathTick.value++;
        });
      } else {
        _breathingTimer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.wellness,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Výškový Trénink & Hypoxie',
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SimulatedLabBanner(),
              const SizedBox(height: 12),
              // Header title
              Text(
                'ALTITUDE ACCLIMATIZATION & EPO RESPONSE'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Simulátor vlivu nadmořské výšky na saturaci kyslíkem a tvorbu erythropoetinu (EPO). Optimalizujte vysokohorskou adaptaci a propočítejte kompenzační tempo.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Mountains profile visualizer Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'SPO2 SATURACE & HORIZONT HYPOXIE'.tr(),
                          style: TextStyle(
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
                              color: _spo2Percent > 92
                                  ? _neonCyan.withValues(alpha: 0.1)
                                  : _neonPink.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _spo2Percent > 92
                                    ? _neonCyan.withValues(alpha: 0.3)
                                    : _neonPink.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              'SPO2: ${_spo2Percent.toStringAsFixed(0)}%',
                              style: TextStyle(
                                color: _spo2Percent > 92
                                    ? _neonCyan
                                    : _neonPink,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Altitude Acclimatization Custom Painter
                    SizedBox(
                      height: 180,
                      width: double.infinity,
                      child: Semantics(
                        image: true,
                        label:
                            'Altitude acclimatization horizon chart at ${_altitudeMeters.round()} meters',
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _particleController,
                                _controlsTick,
                              ]),
                              builder: (context, child) {
                                return CustomPaint(
                                  painter: _AltitudeHorizonPainter(
                                    particlePhase:
                                        _particleController.value *
                                        2.0 *
                                        math.pi,
                                    altitude: _altitudeMeters,
                                    colorCyan: _neonCyan,
                                    colorPurple: _neonPurple,
                                    colorPink: _neonPink,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Altitude & Acclimatization Days Sliders
              _buildGlassmorphicCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'NADMOŘSKÁ VÝŠKA (M.N.M.)',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_altitudeMeters.toStringAsFixed(0)} m',
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Altitude meters',
                        child: AccessibleAdaptiveSlider(
                          label: 'Altitude meters',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} m',
                          activeColor: _neonGold,
                          inactiveColor: Colors.white.withValues(alpha: 0.05),
                          min: 0.0,
                          max: 5000.0,
                          divisions: 100,
                          value: _altitudeMeters,
                          onChanged: (val) {
                            _altitudeMeters = val;
                            _recalculateAltitudeMetrics();
                            _controlsTick.value += 1;
                          },
                        ),
                      ),
                      const Divider(color: Colors.white10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'DNY STRÁVENÉ VE VÝŠCE (AKLIMATIZACE)',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_acclimatizationDays.toStringAsFixed(0)} dní',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Acclimatization days',
                        child: AccessibleAdaptiveSlider(
                          label: 'Acclimatization days',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} d',
                          activeColor: _neonCyan,
                          inactiveColor: Colors.white.withValues(alpha: 0.05),
                          min: 1.0,
                          max: 21.0,
                          divisions: 20,
                          value: _acclimatizationDays,
                          onChanged: (val) {
                            _acclimatizationDays = val;
                            _recalculateAltitudeMetrics();
                            _controlsTick.value += 1;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Pace-to-Altitude Converter (Item 13)
              const Text(
                'PŘEVODNÍK TEMPA (PACE-TO-ALTITUDE)',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassmorphicCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'NÍŽINNÉ CÍLOVÉ TEMPO',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            RunCyraFormatters.formatPaceSeconds(
                              (_targetPaceMin.toInt() * 60 +
                                      _targetPaceSec.toInt())
                                  .toDouble(),
                              includeUnit: true,
                            ),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              label: 'Target pace minutes',
                              child: AccessibleAdaptiveSlider(
                                label: 'Target pace minutes',
                                semanticFormatterCallback: (double v) =>
                                    '${v.round()} min',
                                activeColor: _neonCyan,
                                inactiveColor: Colors.white.withValues(
                                  alpha: 0.05,
                                ),
                                min: 3.0,
                                max: 8.0,
                                divisions: 5,
                                value: _targetPaceMin,
                                onChanged: (val) {
                                  _targetPaceMin = val;
                                  _recalculateAltitudeMetrics();
                                  _controlsTick.value += 1;
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Semantics(
                              label: 'Target pace seconds',
                              child: AccessibleAdaptiveSlider(
                                label: 'Target pace seconds',
                                semanticFormatterCallback: (double v) =>
                                    v == v.roundToDouble()
                                    ? '${v.round()}'
                                    : v.toStringAsFixed(1),
                                activeColor: _neonCyan,
                                inactiveColor: Colors.white.withValues(
                                  alpha: 0.05,
                                ),
                                min: 0.0,
                                max: 55.0,
                                divisions: 11,
                                value: _targetPaceSec,
                                onChanged: (val) {
                                  _targetPaceSec = val;
                                  _recalculateAltitudeMetrics();
                                  _controlsTick.value += 1;
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'KOMPENZAČNÍ VÝŠKOVÉ TEMPO',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _adjustedPaceString,
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Korekce tempa zamezuje předčasné svalové acidóze a akumulaci laktátu v hypoxickém prostředí.',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 8,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: AMS Hypoxia Alarm Scanner & Mitochondrial Index (Item 15, 16)
              const Text(
                'HYPOXICKÁ TELEMETRIE A DETEKCE HOR ZRANĚNÍ',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassmorphicCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    children: [
                      _buildMetricRow(
                        title: 'Mitochondriální výškový index',
                        value: '${_mitochondrialAltIndex.toStringAsFixed(0)} %',
                        color: _mitochondrialAltIndex > 80.0
                            ? _neonCyan
                            : _neonPink,
                        subtitle:
                            'Buněčná efektivita přenosu kyslíku v hypoxii',
                      ),
                      const Divider(color: Colors.white10),
                      // Item 15: AMS Alarm
                      _buildMetricRow(
                        title: 'Riziko akutní horské nemoci (AMS)',
                        value: _altitudeMeters < 2000.0
                            ? 'BEZPEČNÉ (NÍZKÉ)'
                            : '${_amsRiskScore.toStringAsFixed(0)}% (${_amsRiskScore > 40.0 ? "POZOR" : "OPTIMÁLNÍ"})',
                        color: _amsRiskScore > 40.0 ? _neonPink : _neonCyan,
                        subtitle:
                            'Varování před horskou nemocí na základě SpO2 a HRV',
                      ),
                      const Divider(color: Colors.white10),
                      _buildMetricRow(
                        title: 'Saturace kyslíku (SpO2)',
                        value: '${_spo2Percent.toStringAsFixed(0)} %',
                        color: _spo2Percent > 92.0 ? _neonCyan : _neonPink,
                        subtitle: 'Aktuální nasycení krevního hemoglobinu',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Hypoxic Respiration Biofeedback Guide (Item 14)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.air_rounded, color: _neonCyan, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'HYPOXICKÉ DECHOVÉ CVIČENÍ',
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: _toggleBreathingGuide,
                          child: Text(
                            _breathingGuideActive ? 'ZASTAVIT' : 'SPUSTIT',
                            style: TextStyle(
                              color: _breathingGuideActive
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Speciální dechové cvičení (poměr nádechu, zádrže a výdechu 4-2-4) napomáhá zklidnění CNS a urychluje tvorbu erythropoetinu.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        height: 1.4,
                      ),
                    ),
                    if (_breathingGuideActive) ...[
                      const SizedBox(height: 16),
                      Center(
                        child: ValueListenableBuilder<int>(
                          valueListenable: _breathTick,
                          builder: (context, _, _) => AnimatedContainer(
                            duration: const Duration(seconds: 1),
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _breathCounter < 4
                                  ? _neonCyan.withValues(alpha: 0.15)
                                  : (_breathCounter < 6
                                        ? _neonPurple.withValues(alpha: 0.15)
                                        : _neonGold.withValues(alpha: 0.15)),
                              border: Border.all(
                                color: _breathCounter < 4
                                    ? _neonCyan
                                    : (_breathCounter < 6
                                          ? _neonPurple
                                          : _neonGold),
                                width: 3,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _breathCounter < 4
                                  ? 'NÁDECH'
                                  : (_breathCounter < 6 ? 'HOLD' : 'VÝDECH'),
                              style: TextStyle(
                                color: _breathCounter < 4
                                    ? _neonCyan
                                    : (_breathCounter < 6
                                          ? _neonPurple
                                          : _neonGold),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Detekce hyperventilace (Point 19)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.directions_run_rounded,
                              color: _neonPink,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'DETEKCE HYPERVENTILACE (RESPIRATION RATE)'.tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _hyperventilationDetected
                                ? _neonPink.withValues(alpha: 0.15)
                                : _neonCyan.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'DECHY: ${_respirationRateBpm.toStringAsFixed(0)} / min',
                            style: TextStyle(
                              color: _hyperventilationDetected
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Zadejte svou aktuální dechovou frekvenci při tréninku. Rychlé mělké dýchání (hyperventilace) v hypoxii vede k alkalóze a křečím.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        height: 1.4,
                      ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            label: 'Respiration rate',
                            child: AccessibleAdaptiveSlider(
                              label: 'Respiration rate',
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              activeColor: _hyperventilationDetected
                                  ? _neonPink
                                  : _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 10.0,
                              max: 45.0,
                              divisions: 35,
                              value: _respirationRateBpm,
                              onChanged: (val) {
                                _respirationRateBpm = val;
                                _recalculateAltitudeMetrics();
                                _controlsTick.value += 1;
                              },
                            ),
                          ),
                          if (_hyperventilationDetected) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _neonPink.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _neonPink.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: const [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: _neonPink,
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '⚠️ ALARM HYPERVENTILACE! Vaše dechová frekvence je kritická. Svaly nedostávají dostatek CO2 pro uvolnění kyslíku z hemoglobinu (Bohrův efekt). Okamžitě zkraťte krok a dýchejte zhluboka do břicha!',
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 8.5,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Calculated indicators grid
              Row(
                children: [
                  Expanded(
                    child: _buildGlassmorphicCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PARCIÁLNÍ TLAK O2',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_partialPressureO2.toStringAsFixed(0)} mmHg',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tlak kyslíku PO2',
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
                            'EPO STIMULACE'.tr(),
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_epoStimulusIndex.toStringAsFixed(1)}x',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Tvorba červených krvinek',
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
                          Text(
                            'PENALIZACE VO2 MAX'.tr(),
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '-${_vo2MaxPenaltyPct.toStringAsFixed(1)} %',
                            style: TextStyle(
                              color: _vo2MaxPenaltyPct > 8.0
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Výškový úbytek výkonu',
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
                          Text(
                            'INDEX AKLIMATIZACE'.tr(),
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_acclimatizationIndex.toStringAsFixed(0)} %',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Hladina adaptace plazmy'.tr(),
                            style: TextStyle(color: _neonCyan, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // NEW CARD: Příprava na vysokohorský závod (Item 18)
              const Text(
                'METODICKÁ PŘÍPRAVA NA VÝŠKOVÝ ZÁVOD',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.event_note_rounded,
                          color: _neonCyan,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'ADAPTAČNÍ PROTOKOL PŘED ZÁVODEM',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_altitudeMeters < 1800.0) ...[
                      const Text(
                        'Závod v nízké výšce (pod 1800m):',
                        style: TextStyle(
                          color: _neonCyan,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '• Příjezd: Stačí 2-3 dny před startem pro lehkou hydratační aklimatizaci.\n• Doporučení: Není nutná předchozí hypoxická komora.',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9.5,
                          height: 1.4,
                        ),
                      ),
                    ] else ...[
                      const Text(
                        'Závod ve střední/vysoké výšce (nad 1800m):',
                        style: TextStyle(
                          color: _neonGold,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '• Příjezd A (Optimální): Dorazte na místo 14-21 dní před startem pro plnou erythropoetinovou tvorbu a stabilizaci plazmatického objemu.\n• Příjezd B (Nouzový): Dorazte méně než 18 hodin před startem, abyste běželi dříve, než se plně projeví dehydratace a horský stres (AMS).\n• Hypoxická komora: Zařaďte 4x týdně 45 minut v hypoxickém stanu po dobu 4 týdnů před odletem.',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Historický výškový deník (Item 17)
              const Text(
                'DENÍK VÝŠKOVÝCH TRÉNINKŮ (LOG)',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.history_edu_rounded,
                              color: _neonCyan,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'HISTORIE POBYTU V HYPOXII'.tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: _addSimulatedAltitudeRun,
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            size: 12,
                            color: _neonCyan,
                          ),
                          label: const Text(
                            'ZAZNAMENAT BĚH',
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._altitudeHistory.map((log) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    log['date'] as String,
                                    style: const TextStyle(
                                      color: _textWhite,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Doba trvání: ${log['duration']} minut',
                                    style: const TextStyle(
                                      color: _textMuted,
                                      fontSize: 8,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${(log['altitude'] as double).toStringAsFixed(0)} m.n.m.',
                                    style: const TextStyle(
                                      color: _neonGold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'SpO2: ${(log['spo2'] as double).toStringAsFixed(0)}%',
                                    style: TextStyle(
                                      color: (log['spo2'] as double) > 92
                                          ? _neonCyan
                                          : _neonPink,
                                      fontSize: 8,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: RPG Guild / Altitude Bonus (Item 20)
              const Text(
                'HERNÍ CECHOVNÍ INTEGRACE',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'VÝŠKOVÝ CECHOVNÍ BONUS (GUILD)',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Získejte extra body za tréninky realizované nad 1500 m.n.m.',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: _altitudeMeters < 1500.0
                              ? null
                              : () {
                                  setState(() {
                                    _guildBonusClaimed = !_guildBonusClaimed;
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _guildBonusClaimed
                                            ? 'Výškový klanový bonus zaktivován! (+20% XP za kopce)'
                                            : 'Klanový bonus zrušen.',
                                      ),
                                      backgroundColor: _neonCyan,
                                    ),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _guildBonusClaimed
                                ? _neonCyan.withValues(alpha: 0.1)
                                : _neonCyan,
                            foregroundColor: _guildBonusClaimed
                                ? _neonCyan
                                : Colors.black,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: const BorderSide(color: _neonCyan),
                            ),
                          ),
                          child: Text(
                            _guildBonusClaimed ? 'AKTIVNÍ' : 'VYBRAT',
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Clinical high-altitude review in Czech
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.terrain_rounded, color: _neonCyan, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'AI VYSOKOHORSKÝ TRÉNINKOVÝ ROZBOR (CZ)',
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
                    Text(
                      'Adaptace plazmy, EPO stimulace a hematokrit:'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _altitudeMeters > 1500.0
                          ? 'Probíhá aktivní vysokohorská adaptace! Ve výšce ${_altitudeMeters.toStringAsFixed(0)} metrů klesl parciální tlak kyslíku PO2 na pouhých ${_partialPressureO2.toStringAsFixed(0)} mmHg (oproti 159 mmHg na úrovni moře). Tento nedostatek kyslíku (hypoxie) vyvolal masivní hormonální stimulaci erythropoetinu (EPO index: ${_epoStimulusIndex.toStringAsFixed(1)}x baseline). Tělo reaguje zahuštěním hematokritu pro zvýšení kyslíkové kapacity. Pokles VO2 max o ${_vo2MaxPenaltyPct.toStringAsFixed(1)} % je přirozený, proto doporučujeme snížit intenzitu tréninku v zónách. Ideální metodika je "Live High, Train Low" (spát ve výšce, trénovat v nížině), aby nedošlo k degradaci svalové síly.'
                          : 'Bez výškového stresses. Parciální tlak kyslíku a saturace SpO2 (${_spo2Percent.toStringAsFixed(0)} %) jsou v optimálním fyziologickém normálu. Erythropoetinová stimulace je stabilní a odpovídá bazální produkci. Tento stav je skvělý pro rychlostní a silové tréninky bez kyslíkové penalizace VO2 max.',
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
    return CyraCard(
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildMetricRow({
    required String title,
    required String value,
    required Color color,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.tr(),
                  style: const TextStyle(
                    color: _textWhite,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle.tr(),
                  style: const TextStyle(color: _textMuted, fontSize: 8),
                ),
              ],
            ),
          ),
          Text(
            value.tr(),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AltitudeHorizonPainter extends CustomPainter {
  final double particlePhase;
  final double altitude;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorPink;

  _AltitudeHorizonPainter({
    required this.particlePhase,
    required this.altitude,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw mountainous outline in layers
    final mountainPath1 = Path();
    mountainPath1.moveTo(0, height * 0.8);
    mountainPath1.quadraticBezierTo(
      width * 0.3,
      height * 0.45,
      width * 0.55,
      height * 0.65,
    );
    mountainPath1.quadraticBezierTo(
      width * 0.8,
      height * 0.75,
      width,
      height * 0.55,
    );
    mountainPath1.lineTo(width, height);
    mountainPath1.lineTo(0, height);
    mountainPath1.close();

    final mountainPaint1 = Paint()
      ..color = colorPurple.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawPath(mountainPath1, mountainPaint1);

    // Front mountain layer
    final mountainPath2 = Path();
    mountainPath2.moveTo(0, height * 0.9);
    mountainPath2.quadraticBezierTo(
      width * 0.25,
      height * 0.6,
      width * 0.45,
      height * 0.75,
    );
    mountainPath2.quadraticBezierTo(
      width * 0.7,
      height * 0.5,
      width,
      height * 0.8,
    );
    mountainPath2.lineTo(width, height);
    mountainPath2.lineTo(0, height);
    mountainPath2.close();

    final mountainPaint2 = Paint()
      ..color = colorCyan.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill;
    canvas.drawPath(mountainPath2, mountainPaint2);

    // Rising oxygen particles (density drops with higher altitudes representing hypoxia)
    final double densityRatio = (1.0 - (altitude / 5000.0)).clamp(0.1, 1.0);
    final int particleCount = (24 * densityRatio).toInt();

    final math.Random random = math.Random(101);
    for (int i = 0; i < particleCount; i++) {
      final double x = random.nextDouble() * width;
      final double speed = 0.8 + random.nextDouble() * 1.5;
      final double relativeY =
          (particlePhase * speed * 25.0 + (i * 15.0)) % height;
      final double y = height - relativeY;

      final double sizeVal = 2.0 + random.nextDouble() * 3.0;

      final particlePaint = Paint()
        ..color = colorCyan
            .withValues(alpha: 0.45 * (y / height)) // fades out near top
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), sizeVal, particlePaint);

      // Draw subtle glow (layered non-blurred fill avoids per-particle blur)
      final glowOuterPaint = Paint()
        ..color = colorCyan.withValues(alpha: 0.07 * (y / height))
        ..style = PaintingStyle.fill;
      final glowPaint = Paint()
        ..color = colorCyan.withValues(alpha: 0.15 * (y / height))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(x, y), sizeVal * 2.5, glowOuterPaint);
      canvas.drawCircle(Offset(x, y), sizeVal * 1.75, glowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AltitudeHorizonPainter oldDelegate) {
    return oldDelegate.particlePhase != particlePhase ||
        oldDelegate.altitude != altitude ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorPink != colorPink;
  }
}
