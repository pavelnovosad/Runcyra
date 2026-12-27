import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/analytics/ventilatory_threshold_engine_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/analytics/live_fueling_widget.dart';
import '../../widgets/analytics/metabolic_ramp_test_modal.dart';
import '../../widgets/analytics/metabolic_threshold_card.dart';
import '../../widgets/analytics/threshold_curve_chart.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class MetabolicZonesScreen extends StatefulWidget {
  const MetabolicZonesScreen({super.key});

  @override
  State<MetabolicZonesScreen> createState() => _MetabolicZonesScreenState();
}

class _MetabolicZonesScreenState extends State<MetabolicZonesScreen> {
  int _selectedTabIndex =
      0; // 0 = TYMEWEAR Profil & Křivky, 1 = Biochemický Simulátor

  // Active athlete ventilatory profile
  late VentilatoryThresholdProfile _profile;
  MetabolicDataPoint? _scrubbedPoint;

  // Simulator Inputs
  double _heartRateBpm = 135.0; // BPM (100 to 190)

  // Simulator Calculations
  String _currentZoneName = 'ZÓNA 2: LIPIDOVÁ EXTENZIVNÍ';
  double _fatCombustionGh = 45.0; // g/h
  double _carbCombustionGh = 85.0; // g/h
  double _lactateMmolL = 1.4; // mmol/L
  double _oxygenVentilationLmin = 2.4; // L/min

  // Apple / OLED Minimalist Aesthetics
  static const Color _neonCyan = Color(0xFF00D2FF);
  static const Color _neonCoral = Color(0xFFFF3B30);
  static const Color _neonGold = Color(0xFFFFB800);
  static const Color _textWhite = Color(0xFFF2F2F7);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _initDefaultProfile();
    _computeMetabolicMetrics();
  }

  final ValueNotifier<int> _simTick = ValueNotifier<int>(0);

  @override
  void dispose() {
    _simTick.dispose();
    super.dispose();
  }

  void _computeMetabolicMetrics() {
    final double hr = _heartRateBpm;

    if (hr < 115) {
      _currentZoneName = 'ZÓNA 1: AKTIVNÍ REGENERACE';
      _fatCombustionGh = 30.0 + (hr - 100) * 0.8;
      _carbCombustionGh = 20.0 + (hr - 100) * 1.5;
      _lactateMmolL = 0.8 + (hr - 100) * 0.01;
    } else if (hr < 140) {
      _currentZoneName = 'ZÓNA 2: FATMAX / AEROBNÍ BÁZE';
      final double distToPeak = (132.0 - hr).abs();
      _fatCombustionGh = (55.0 - distToPeak * 0.9).clamp(10.0, 60.0);
      _carbCombustionGh = 60.0 + (hr - 115) * 3.0;
      _lactateMmolL = 1.0 + (hr - 115) * 0.025;
    } else if (hr < 155) {
      _currentZoneName = 'ZÓNA 3: AEROBNÍ TEMPOVÁ (AeT)';
      _fatCombustionGh = (40.0 - (hr - 140) * 1.5).clamp(5.0, 45.0);
      _carbCombustionGh = 135.0 + (hr - 140) * 6.5;
      _lactateMmolL = 1.6 + (hr - 140) * 0.06;
    } else if (hr < 172) {
      _currentZoneName = 'ZÓNA 4: ANAEROBNÍ LAKTÁTOVÝ PRÁH (AnT)';
      _fatCombustionGh = (18.0 - (hr - 155) * 1.0).clamp(0.0, 20.0);
      _carbCombustionGh = 230.0 + (hr - 155) * 12.0;
      _lactateMmolL = 2.5 + math.pow((hr - 155) * 0.45, 1.8);
    } else {
      _currentZoneName = 'ZÓNA 5: VO2MAX SPRINT / NEUROMUSKULÁRNÍ';
      _fatCombustionGh = 0.0;
      _carbCombustionGh = 434.0 + (hr - 172) * 18.0;
      _lactateMmolL = 6.4 + (hr - 172) * 0.45;
    }

    _oxygenVentilationLmin = 1.0 + (hr - 90) * 0.042;
  }

  void _initDefaultProfile() {
    // Generate realistic ramp test dataset for runner:
    // Stages from 8.0 km/h up to 15.5 km/h with clear VT1 (13.0 km/h = 4:37/km) and VT2 (15.5 km/h = 3:52/km)
    final stages = [
      {'speedKmh': 8.0, 'heartRateBpm': 122.0, 'minuteVentilationLmin': 28.5},
      {'speedKmh': 9.0, 'heartRateBpm': 130.0, 'minuteVentilationLmin': 33.2},
      {'speedKmh': 10.0, 'heartRateBpm': 138.0, 'minuteVentilationLmin': 38.6},
      {'speedKmh': 11.0, 'heartRateBpm': 144.0, 'minuteVentilationLmin': 43.8},
      {
        'speedKmh': 12.0,
        'heartRateBpm': 149.0,
        'minuteVentilationLmin': 48.4,
      }, // VT1 transition onset
      {
        'speedKmh': 13.0,
        'heartRateBpm': 155.0,
        'minuteVentilationLmin': 55.6,
      }, // VT1 peak
      {
        'speedKmh': 14.0,
        'heartRateBpm': 166.0,
        'minuteVentilationLmin': 70.2,
      }, // Isocapnic buffering
      {
        'speedKmh': 15.0,
        'heartRateBpm': 175.0,
        'minuteVentilationLmin': 92.5,
      }, // VT2 inflection
      {
        'speedKmh': 16.0,
        'heartRateBpm': 184.0,
        'minuteVentilationLmin': 128.0,
      }, // Hyperventilation / acidosis
      {
        'speedKmh': 17.0,
        'heartRateBpm': 191.0,
        'minuteVentilationLmin': 152.0,
      }, // Sprint maximal
    ];

    _profile = VentilatoryThresholdEngineService.detectThresholdsFromRampTest(
      stageSamples: stages,
      runnerHeightCm: 180.0,
      runnerAgeYears: 28,
      runnerWeightKg: 72.0,
      restingHeartRateBpm: 45.0,
      maxHeartRateBpm: 192.0,
      knownVo2MaxMlKgMin: 62.5,
    );

    _scrubbedPoint = _profile.vt1CandidateOrMiddle();
  }

  Future<void> _startRampTest() async {
    final cert = await MetabolicRampTestModal.show(context);
    if (cert != null) {
      setState(() {
        _profile = cert;
        _scrubbedPoint = cert.vt1CandidateOrMiddle();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _neonCyan,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            content: const Text(
              'Metabolický profil byl úspěšně aktualizován z ramp testu!',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.energy,
      hueShift: 0.3,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Metabolický & Ventilační Engine',
          style: TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 19,
            letterSpacing: 0.3,
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(
            Icons.play_circle_fill_rounded,
            color: _neonCyan,
            size: 26,
          ),
          tooltip: 'Spustit 15min Ramp Test',
          onPressed: _startRampTest,
        ),
      ],
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopTabSelector(),
              const SizedBox(height: 16),
              if (_selectedTabIndex == 0) ...[
                _buildTymewearProfileView(),
              ] else ...[
                _buildBiochemicalSimulatorView(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopTabSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF141722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              label: 'TYMEWEAR PROFIL (VT1 / VT2)',
              icon: Icons.graphic_eq_rounded,
              isSelected: _selectedTabIndex == 0,
              onTap: () => setState(() => _selectedTabIndex = 0),
            ),
          ),
          Expanded(
            child: _buildTabButton(
              label: 'BIOCHEMICKÝ SIMULÁTOR',
              icon: Icons.science_rounded,
              isSelected: _selectedTabIndex == 1,
              onTap: () => setState(() => _selectedTabIndex = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: false,
      selected: isSelected,
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? _neonCyan.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isSelected
                ? Border.all(color: _neonCyan.withValues(alpha: 0.35))
                : Border.all(color: Colors.transparent),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: isSelected ? _neonCyan : _textMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : _textMuted,
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- TAB 1: TYMEWEAR VIRTUAL VENTILATORY & METABOLIC PROFILE ---

  Widget _buildTymewearProfileView() {
    final scrub = _scrubbedPoint ?? _profile.fittedCurve.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Dominant Floating Frosted Glass Metabolic Certificate Card
        MetabolicThresholdCard(
          profile: _profile,
          onRetestPressed: _startRampTest,
        ),
        const SizedBox(height: 18),

        // 2. Section Header: Interactive Ventilation & Lactate Spline Curve
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'VENTILACE & PRŮBĚH PRAHŮ (VE / HR)',
              style: TextStyle(
                color: _neonCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            Text(
              'DOTYKOVÝ SCRUBBER',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 3. Interactive Threshold Vector Curve Chart with Touch Scrubber
        ThresholdCurveChart(
          profile: _profile,
          height: 300,
          onScrubUpdate: (pt) {
            setState(() {
              _scrubbedPoint = pt;
            });
          },
        ),
        const SizedBox(height: 12),

        // Scrubber Highlight Callout
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF12151D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              const Icon(Icons.touch_app_rounded, size: 18, color: _neonCyan),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Při tempu ${scrub.paceMinPerKm} spálíš ${scrub.fatOxidationGramsPerHour.toStringAsFixed(0)} g tuku a ${scrub.choOxidationGramsPerHour.toStringAsFixed(0)} g sacharidů za hodinu.',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 4. Live Running HUD Substrate Indicator Preview
        const Text(
          'ŽIVÝ INDIKÁTOR V LIVE HUDU (BĚHEM TRÉNINKU)',
          style: TextStyle(
            color: _neonGold,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        LiveFuelingWidget(
          fatPercent: scrub.fatPercent,
          choPercent: scrub.choPercent,
          fatGramsPerHour: scrub.fatOxidationGramsPerHour,
          choGramsPerHour: scrub.choOxidationGramsPerHour,
          isAboveVt1: scrub.speedKmh >= _profile.vt1.speedKmh,
          isAboveVt2: scrub.speedKmh >= _profile.vt2.speedKmh,
        ),
        const SizedBox(height: 20),

        // 5. Action Card: Start 15-Minute Controlled Ramp Test
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _neonCyan.withValues(alpha: 0.12),
                _neonCoral.withValues(alpha: 0.08),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _neonCyan.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'ŘÍZENÝ 15MIN TEST NA DRÁZE / PÁSU',
                    style: TextStyle(
                      color: _neonCyan,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _neonCyan.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'HLASOVÉ VEDENÍ',
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '3 minuty rozklus, následně každých 90 sekund zrychlení o 0.5 km/h. Hlasový asistent odpočítává stupně a algoritmus automaticky vygeneruje tvé prahy VT1 a VT2 bez plynové masky.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _startRampTest,
                  icon: const Icon(Icons.timer_outlined, size: 18),
                  label: const Text(
                    'Zahájit řízený 15min Ramp Test',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _neonCyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 10,
                    shadowColor: _neonCyan.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // --- TAB 2: BIOCHEMICAL SIMULATOR ---

  Widget _buildBiochemicalSimulatorView() {
    return ValueListenableBuilder<int>(
      valueListenable: _simTick,
      builder: (context, _, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Heart Rate Control Slider
          _buildGlassmorphicCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TESTOVACÍ TEPOVÁ FREKVENCE (BPM)',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _currentZoneName,
                          style: TextStyle(
                            color: _heartRateBpm > 155 ? _neonCoral : _neonCyan,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${_heartRateBpm.toStringAsFixed(0)} BPM',
                      style: TextStyle(
                        color: _heartRateBpm > 155 ? _neonCoral : _neonCyan,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Heart rate BPM',
                  child: AccessibleAdaptiveSlider(
                    label: 'Heart rate BPM',
                    semanticFormatterCallback: (double v) => '${v.round()} BPM',
                    activeColor: _heartRateBpm > 155 ? _neonCoral : _neonCyan,
                    inactiveColor: Colors.white.withValues(alpha: 0.05),
                    min: 100.0,
                    max: 190.0,
                    divisions: 90,
                    value: _heartRateBpm,
                    onChanged: (val) {
                      _heartRateBpm = val;
                      _computeMetabolicMetrics();
                      _simTick.value++;
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Substrates & Lactate Grid
          Row(
            children: [
              Expanded(
                child: _buildGlassmorphicCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SPALOVÁNÍ TUKŮ (LIPIDY)',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_fatCombustionGh.toStringAsFixed(0)} g/h',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Ideální pro objem',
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
                      const Text(
                        'SPALOVÁNÍ CUKRŮ (GLYKOGEN)',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_carbCombustionGh.toStringAsFixed(0)} g/h',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Glykolytická energie',
                        style: TextStyle(color: _neonCoral, fontSize: 8),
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
                        'KONCENTRACE LAKTÁTU',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_lactateMmolL.toStringAsFixed(1)} mmol/L',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Laktátový drift',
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
                        'VENTILACE O2 (VO2 EKIV.)',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${_oxygenVentilationLmin.toStringAsFixed(2)} L/min',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Plicní výměna plynů',
                        style: TextStyle(color: _neonCyan, fontSize: 8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Deep Biochemistry Report
          _buildGlassmorphicCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.science_rounded, color: _neonCyan, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'BIOCHEMICKÝ ANALYTICKÝ POSUDEK (CZ)',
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
                  'Mitochondriální biogeneze a energetické krytí:',
                  style: TextStyle(
                    color: _textWhite,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _heartRateBpm < 140.0
                      ? 'Mitochondriální biogeneze aktivována! Běh při tepové frekvenci ${_heartRateBpm.toStringAsFixed(0)} BPM spadá do zóny 2 (Fatmax). V této intenzitě jsou buňky poháněny převážně beta-oxidací mastných kyselin (tuků) v mitochondriích. Dochází k optimální stimulaci enzymu CPT-1 (karnitin-palmitoyltransferáza), novotvorbě kapilár a rozvoji mitochondriální hustoty svalových vláken typu I.'
                      : (_heartRateBpm >= 155.0
                            ? 'Glykolytický posun a laktátová akumulace! Tepová frekvence ${_heartRateBpm.toStringAsFixed(0)} BPM překročila Tvůj aerobní práh a blíží se k anaerobnímu prahu (laktát dosahuje ${_lactateMmolL.toStringAsFixed(1)} mmol/L). Svaly vyčerpaly enzymatickou kapacitu pro oxidaci lipidů a přecházejí plně na anaerobní glykolýzu (spalování sacharidů rychlostí ${_carbCombustionGh.toStringAsFixed(0)} g/h).'
                            : 'Smíšená zóna tempové vytrvalosti. Tělo čerpá energii ze sacharidů i tuků přibližně v rovnováze. Dochází k rozvoji srdečního minutu-objemu (srdeční hypertrofie) a tréninku clearingu laktátu.'),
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
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      child: Padding(padding: const EdgeInsets.all(16.0), child: child),
    );
  }
}

extension on VentilatoryThresholdProfile {
  MetabolicDataPoint vt1CandidateOrMiddle() {
    if (fittedCurve.isEmpty) {
      return MetabolicDataPoint(
        speedKmh: vt1.speedKmh,
        heartRateBpm: vt1.heartRateBpm,
        minuteVentilationLmin: vt1.minuteVentilationLmin,
        breathingRateBpm: 24.0,
        tidalVolumeLiters: 1.8,
        vo2MlKgMin: vt1.vo2MlKgMin,
        rer: vt1.rer,
        fatOxidationGramsPerHour: vt1.fatOxidationGramsPerHour,
        choOxidationGramsPerHour: vt1.choOxidationGramsPerHour,
        fatPercent: vt1.fatPercent,
        choPercent: vt1.choPercent,
      );
    }
    return fittedCurve.firstWhere(
      (p) => (p.speedKmh - vt1.speedKmh).abs() < 0.2,
      orElse: () => fittedCurve[fittedCurve.length ~/ 2],
    );
  }
}
