import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class CircadianOptimizerScreen extends StatefulWidget {
  const CircadianOptimizerScreen({super.key});

  @override
  State<CircadianOptimizerScreen> createState() =>
      _CircadianOptimizerScreenState();
}

class _CircadianOptimizerScreenState extends State<CircadianOptimizerScreen>
    with TickerProviderStateMixin {
  // Travel shift in hours (-12 to +12)
  double _timezoneShift = 6.0; // default +6 hours (e.g. Europe to East Asia)
  String _chronotype =
      'LARK'; // 'LARK' (skřivan) | 'OWL' (sova) | 'DOLPHIN' (delfín)
  double _sleepDuration = 7.5; // sleep duration in hours (4.0 to 10.0)

  // Dynamic Calculations (Topic 4 points)
  double _alignmentScore = 78.0; // Circadian Phase Alignment Score
  String _circadianStress = 'NÍZKÝ STRES'; // Circadian stress level
  double _hrvSleepBaseline = 65.0; // HRV Sleep Baseline (ms)
  bool _bonusClaimed = false; // Spánkový energetický bonus
  bool _raceAdapterActive = false; // Závodní časový adaptér

  // Chronotype Quiz (Item 36)
  bool _quizActive = false;
  int _quizStep = 0;
  final List<int> _quizAnswers = [];

  // HRV Coherence biofeedback scanner (Item 37)
  bool _hrvScannerActive = false;
  late AnimationController _hrvScanController;

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF); // Apple Blue
  static const Color _neonPurple = Color(0xFFBF5AF2); // Apple Purple
  static const Color _neonAmber = Color(0xFFFF9F0A); // Apple Amber
  static const Color _neonPink = Color(0xFFFF453A); // Apple Red
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  late AnimationController _spectrogramAnimController;
  bool _didInitMotion = false;
  final ValueNotifier<int> _metricsTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _spectrogramAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _hrvScanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    _hrvScanController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            _hrvScannerActive = false;
            _hrvSleepBaseline = (65.0 + math.Random().nextDouble() * 12.0)
                .roundToDouble();
            _recalculateCircadianMetrics();
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '📊 HRV Biofeedback dokončen! Kalibrovaná ranní baseline: ${_hrvSleepBaseline.toStringAsFixed(0)} ms (Vysoká koherence).',
              ),
              backgroundColor: _neonCyan,
            ),
          );
        }
      }
    });
    _recalculateCircadianMetrics();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitMotion) {
      _didInitMotion = true;
      if (AppMotion.reduced(context)) {
        _spectrogramAnimController.value = 1.0;
      } else {
        _spectrogramAnimController.forward();
      }
    }
  }

  @override
  void dispose() {
    _spectrogramAnimController.dispose();
    _hrvScanController.dispose();
    _metricsTick.dispose();
    super.dispose();
  }

  void _startHrvCoherenceScan() {
    setState(() {
      _hrvScannerActive = true;
    });
    if (AppMotion.reduced(context)) {
      _hrvScanController.value = 1.0;
    } else {
      _hrvScanController.forward(from: 0.0);
    }
  }

  void _answerQuizQuestion(int score) {
    setState(() {
      _quizAnswers.add(score);
      if (_quizStep < 2) {
        _quizStep++;
      } else {
        int totalScore = _quizAnswers.reduce((a, b) => a + b);
        _quizActive = false;
        _quizStep = 0;
        _quizAnswers.clear();

        if (totalScore <= 4) {
          _chronotype = 'LARK';
        } else if (totalScore <= 7) {
          _chronotype = 'OWL';
        } else {
          _chronotype = 'DOLPHIN';
        }

        _recalculateCircadianMetrics();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '🧬 Váš chronotyp byl analyzován jako: ${_chronotype == "LARK" ? "SKŘIVAN" : (_chronotype == "OWL" ? "SOVA" : "DELFÍN")}!',
            ),
            backgroundColor: _neonAmber,
          ),
        );
      }
    });
  }

  void _recalculateCircadianMetrics() {
    // Alignment drops as timezone shift gets larger, but rises slightly if sleep duration is good
    final double shiftFactor = _timezoneShift.abs() * 7.5;
    _alignmentScore = (100.0 - shiftFactor + (_sleepDuration - 7.5) * 4.0)
        .clamp(15.0, 100.0);

    if (_alignmentScore < 50.0) {
      _circadianStress = 'KRITICKÉ NARUŠENÍ (HIGH STRESS)';
    } else if (_alignmentScore < 80.0) {
      _circadianStress = 'STŘEDNÍ DESYNCHRONIZACE';
    } else {
      _circadianStress = 'VYNIKAJÍCÍ SYNCHRONIZACE';
    }

    // HRV Baseline is lower when desynchronized
    _hrvSleepBaseline =
        (68.0 - (_timezoneShift.abs() * 1.8) + (_sleepDuration - 7.5) * 3.0)
            .clamp(40.0, 95.0);
    _metricsTick.value += 1;
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.recovery,
      hueShift: 0.43,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Chronobiologický Plánovač',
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
              // Header description
              const Text(
                'CIRKADIÁNNÍ JET LAG ENGINE & SLEEP HYGIENE',
                style: TextStyle(
                  color: _neonAmber,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upravte svůj vnitřní chronobiologický rytmus při přeletu časových pásem. Systém určí přesná okna pro světelnou terapii, kompenzaci melatoninu, tréninková maxima a optimalizuje spánkovou architekturu.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Timezone Shift Dial Card & Chronotype Selectors
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NASTAVENÍ TRANS-KONTINENTÁLNÍCH VSTUPŮ',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<int>(
                      valueListenable: _metricsTick,
                      builder: (context, _, _) => Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'ČASOVÝ POSUN (JET LAG DIAL)',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _timezoneShift == 0
                                    ? 'Bez posunu'
                                    : (_timezoneShift > 0
                                          ? '+${_timezoneShift.toStringAsFixed(0)} hod'
                                          : '${_timezoneShift.toStringAsFixed(0)} hod'),
                                style: TextStyle(
                                  color: _timezoneShift == 0
                                      ? _neonCyan
                                      : (_timezoneShift > 0
                                            ? _neonAmber
                                            : _neonPurple),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Timezone shift',
                            child: AccessibleAdaptiveSlider(
                              label: 'Timezone shift',
                              semanticFormatterCallback: (double v) =>
                                  '${v.round()} h',
                              value: _timezoneShift,
                              min: -12.0,
                              max: 12.0,
                              divisions: 24,
                              activeColor: _timezoneShift > 0
                                  ? _neonAmber
                                  : _neonPurple,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              onChanged: (val) {
                                _timezoneShift = val;
                                _recalculateCircadianMetrics();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Západ (-12h)',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Domov (0h)'.tr(),
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Východ (+12h)',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    // Chronotype Classification Select (Item 36)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'CHRONOTYP UŽIVATELE',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Určuje biologické okno aktivity',
                              style: TextStyle(color: _textMuted, fontSize: 8),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            ChoiceChip(
                              label: const Text(
                                'SKŘIVAN',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              selected: _chronotype == 'LARK',
                              selectedColor: _neonAmber.withValues(alpha: 0.24),
                              labelStyle: TextStyle(
                                color: _chronotype == 'LARK'
                                    ? Colors.white
                                    : _textMuted,
                              ),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.03,
                              ),
                              side: BorderSide(
                                color: _chronotype == 'LARK'
                                    ? _neonAmber
                                    : Colors.white.withValues(alpha: 0.08),
                                width: 1.2,
                              ),
                              onSelected: (val) {
                                if (val) {
                                  setState(() {
                                    _chronotype = 'LARK';
                                    _recalculateCircadianMetrics();
                                  });
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(
                                'SOVA'.tr(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              selected: _chronotype == 'OWL',
                              selectedColor: _neonPurple.withValues(
                                alpha: 0.24,
                              ),
                              labelStyle: TextStyle(
                                color: _chronotype == 'OWL'
                                    ? Colors.white
                                    : _textMuted,
                              ),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.03,
                              ),
                              side: BorderSide(
                                color: _chronotype == 'OWL'
                                    ? _neonPurple
                                    : Colors.white.withValues(alpha: 0.08),
                                width: 1.2,
                              ),
                              onSelected: (val) {
                                if (val) {
                                  setState(() {
                                    _chronotype = 'OWL';
                                    _recalculateCircadianMetrics();
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!_quizActive) ...[
                      Center(
                        child: TextButton.icon(
                          onPressed: () => setState(() => _quizActive = true),
                          icon: const Icon(
                            Icons.psychology_rounded,
                            size: 14,
                            color: _neonAmber,
                          ),
                          label: const Text(
                            'SPUSTIT INTERAKTIVNÍ KVIZ CHRONOTYPU',
                            style: TextStyle(
                              color: _neonAmber,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _neonAmber.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'CHRONO-KVÍZ: KROK ${_quizStep + 1} Z 3',
                                  style: const TextStyle(
                                    color: _neonAmber,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Close'.tr(),
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 14,
                                    color: _neonPink,
                                  ),
                                  onPressed: () => setState(() {
                                    _quizActive = false;
                                    _quizStep = 0;
                                    _quizAnswers.clear();
                                  }),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_quizStep == 0) ...[
                              const Text(
                                'Kdy se ráno budíte bez budíku úplně nejpřirozeněji?',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildQuizOption(
                                'Před 6:30 (Velmi rané ptáče)',
                                1,
                              ),
                              _buildQuizOption(
                                'Mezi 7:00 a 8:30 (Běžný průměr)',
                                2,
                              ),
                              _buildQuizOption('Po 9:30 (Pozdní sova)', 3),
                            ] else if (_quizStep == 1) ...[
                              const Text(
                                'Která denní doba je pro vás nejlepší na těžký intervalový běh?',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildQuizOption('Brzy ráno (do 9:00)', 1),
                              _buildQuizOption('Odpoledne (14:00 - 17:00)', 2),
                              _buildQuizOption(
                                'Večer po setmění (po 20:00)',
                                3,
                              ),
                            ] else ...[
                              const Text(
                                'Kdy začínáte večer pociťovat přirozenou únavu a ospalost?',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildQuizOption('Už kolem 21:30 - 22:00', 1),
                              _buildQuizOption('Kolem 23:00 - 23:30', 2),
                              _buildQuizOption('Dlouho po půlnoci (01:00+)', 3),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const Divider(color: Colors.white10, height: 24),
                    ValueListenableBuilder<int>(
                      valueListenable: _metricsTick,
                      builder: (context, _, _) => Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'CELKOVÁ DÉLKA SPÁNKU',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_sleepDuration.toStringAsFixed(1)} hod',
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Sleep duration',
                            child: AccessibleAdaptiveSlider(
                              label: 'Sleep duration',
                              semanticFormatterCallback: (double v) =>
                                  '${v.round()} h',
                              activeColor: _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 4.0,
                              max: 10.0,
                              divisions: 12,
                              value: _sleepDuration,
                              onChanged: (val) {
                                _sleepDuration = val;
                                _recalculateCircadianMetrics();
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

              // NEW CARD: Circadian Alignment & Stress Telemetry (Item 31, 37, 39)
              const Text(
                'TELEMETRIE CIRKADIÁNNÍ SHODY',
                style: TextStyle(
                  color: _neonAmber,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<int>(
                valueListenable: _metricsTick,
                builder: (context, _, _) => _buildGlassmorphicCard(
                  child: Column(
                    children: [
                      _buildMetricRow(
                        title: 'Cirkadiánní soulad (Phase Alignment)',
                        value: '${_alignmentScore.toStringAsFixed(0)} %',
                        color: _alignmentScore > 80.0
                            ? _neonCyan
                            : (_alignmentScore > 50.0 ? _neonAmber : _neonPink),
                        subtitle:
                            'Skóre synchronizace vnitřních buněčných hodin',
                      ),
                      const Divider(color: Colors.white10),
                      // Item 39: Circadian Stress Detector
                      _buildMetricRow(
                        title: 'Cirkadiánní stres organismu',
                        value: _circadianStress,
                        color: _alignmentScore > 80.0
                            ? _neonCyan
                            : (_alignmentScore > 50.0 ? _neonAmber : _neonPink),
                        subtitle:
                            'Zvýšení tepové frekvence vlivem časového posunu',
                      ),
                      const Divider(color: Colors.white10),
                      // Item 37: Morning Readiness HRV Baseline
                      _buildMetricRow(
                        title: 'Spánková HRV baseline',
                        value: '${_hrvSleepBaseline.toStringAsFixed(0)} ms',
                        color: _hrvSleepBaseline > 60.0 ? _neonCyan : _neonPink,
                        subtitle:
                            'Korekce připravenosti autonomního nervového systému',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Měření coherence HRV (Item 37)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: const [
                            Icon(
                              Icons.favorite_rounded,
                              color: _neonPink,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'MĚŘENÍ COHERENCE HRV (READINESS)',
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: _hrvScannerActive
                              ? null
                              : _startHrvCoherenceScan,
                          child: Text(
                            _hrvScannerActive ? 'PROBÍHÁ' : 'MĚŘIT',
                            style: TextStyle(
                              color: _hrvScannerActive ? _textMuted : _neonCyan,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Položte prst na kameru telefonu pro 10sekundový zkušební scan coherence autonomního systému a kalibraci ranního HRV.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        height: 1.4,
                      ),
                    ),
                    if (_hrvScannerActive) ...[
                      AnimatedBuilder(
                        animation: _hrvScanController,
                        builder: (context, child) {
                          final double progress = _hrvScanController.value;
                          final double pulsePhase =
                              progress * 2.0 * math.pi * 10.0;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: progress,
                                color: _neonPink,
                                backgroundColor: Colors.white10,
                                minHeight: 4,
                                semanticsLabel: 'HRV scan progress',
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 40,
                                width: double.infinity,
                                child: RepaintBoundary(
                                  child: ExcludeSemantics(
                                    child: CustomPaint(
                                      painter: _PulseWavePainter(
                                        phase: pulsePhase,
                                        color: _neonPink,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Jet Lag Fast-Recovery Planner (Item 32)
              ValueListenableBuilder<int>(
                valueListenable: _metricsTick,
                builder: (context, _, _) {
                  if (_timezoneShift.abs() <= 0) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'JET LAG EXPEDITED RECOVERY SCHEDULE'.tr(),
                        style: TextStyle(
                          color: _neonAmber,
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
                                  Icons.flight_takeoff_rounded,
                                  color: _neonAmber,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'DENNÍ PROTOKOL OBNOVY (JET LAG)',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _timezoneShift > 0
                                  ? '✈️ LET NA VÝCHOD: Fáze buněčných hodin musí být POSUNUTA DOPŘEDU.'
                                  : '✈️ LET NA ZÁPAD: Fáze buněčných hodin musí být ZPOŽDĚNA.',
                              style: const TextStyle(
                                color: _neonAmber,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildJetLagStep(
                              day: 'DEN 1',
                              title: 'Světelné okno & lehký běh',
                              desc: _timezoneShift > 0
                                  ? 'Ranní intenzivní světelná terapie (slunce nebo 10k luxů) od 7:30. Odpoledne lehký 30minutový klus v Zóně 1 k prokrvení svalů po letu.'
                                  : 'Odpolední a večerní vystavení se světlu pro potlačení spánku do 22:00. Běh zařaďte až pozdě odpoledne.',
                            ),
                            const Divider(color: Colors.white10),
                            _buildJetLagStep(
                              day: 'DEN 2',
                              title: 'Hormonální re-sync',
                              desc: _timezoneShift > 0
                                  ? 'Užití melatoninu (0.5 mg) v 22:00 místního času. Hlavní trénink zařaďte kolem 16:00 (vnitřní odpolední maximum).'
                                  : 'Melatonin není nutný, pokud nebudíte příliš brzy ráno. Běh v zóně 2 kolem poledne pro zvýšení tělesné teploty.',
                            ),
                            const Divider(color: Colors.white10),
                            _buildJetLagStep(
                              day: 'DEN 3',
                              title: 'Plná synchronizace',
                              desc:
                                  'Běžný tréninkový režim s plnou intenzitou. Ranní HRV baseline by se měla vrátit do standardního rozptylu.',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                },
              ),

              // 2. 24h Chrono Clock Visualization
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '24HODINOVÝ BIOLOGICKÝ CYKLUS',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Circular Dial Clock View representation or segmented bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 60,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF020408),
                              _neonCyan.withValues(alpha: 0.15),
                              _neonAmber.withValues(alpha: 0.2),
                              _neonCyan.withValues(alpha: 0.15),
                              const Color(0xFF020408),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _metricsTick,
                            builder: (context, _, _) {
                              final double chronotypeOffset =
                                  _chronotype == 'OWL' ? 1.5 : 0.0;
                              final double sleepStart =
                                  (23.0 + chronotypeOffset - _timezoneShift) %
                                  24;
                              final double sleepEnd =
                                  ((23.0 + chronotypeOffset + _sleepDuration) -
                                      _timezoneShift) %
                                  24;
                              final double lightStart = sleepEnd;
                              final double lightEnd = (sleepEnd + 5.0) % 24;
                              final double peakStart =
                                  (16.0 + chronotypeOffset - _timezoneShift) %
                                  24;
                              final double peakEnd =
                                  (19.0 + chronotypeOffset - _timezoneShift) %
                                  24;
                              return Semantics(
                                image: true,
                                label:
                                    'Circadian rhythm timeline chart: sleep, daylight, and peak performance windows',
                                child: CustomPaint(
                                  size: const Size(double.infinity, 60),
                                  painter: _CircadianTimelinePainter(
                                    sleepStart: sleepStart,
                                    sleepEnd: sleepEnd,
                                    lightStart: lightStart,
                                    lightEnd: lightEnd,
                                    peakStart: peakStart,
                                    peakEnd: peakEnd,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Color Legend
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildLegendItem('Spánek', _neonPurple),
                        _buildLegendItem('Sluneční světlo', _neonAmber),
                        _buildLegendItem('Sportovní vrchol', _neonCyan),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Sleep Spectrogram & Sleep Architecture (Item 34)
              const Text(
                'ARCHITEKTURA SPÁNKU (SPECTROGRAM)',
                style: TextStyle(
                  color: _neonAmber,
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
                        const Text(
                          'SPÁNKOVÉ CYKLY A REGENERACE CNS',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _neonPurple.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'CNS OBNOVA'.tr(),
                            style: TextStyle(
                              color: _neonPurple,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 130,
                      width: double.infinity,
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _spectrogramAnimController,
                          builder: (context, child) {
                            return Semantics(
                              image: true,
                              label: 'Sleep stages spectrogram chart',
                              child: CustomPaint(
                                painter: _SleepSpectrogramPainter(
                                  progress: _spectrogramAnimController.value,
                                  colorPurple: _neonPurple,
                                  colorCyan: _neonCyan,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Cyklus 1 a 2 dominuje hluboký spánek (fyzická obnova). Cykly 3 a 4 vykazují prodloužený REM spánek (kognitivní regenerace a paměťová syntéza).',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Chronobiology Action Advice
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.lightbulb_outline,
                          color: _neonAmber,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'AI CHRONOBIOLOGICKÝ PLÁN',
                          style: TextStyle(
                            color: _neonAmber,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    ValueListenableBuilder<int>(
                      valueListenable: _metricsTick,
                      builder: (context, _, _) {
                        final double chronotypeOffset = _chronotype == 'OWL'
                            ? 1.5
                            : 0.0;
                        final double sleepStart =
                            (23.0 + chronotypeOffset - _timezoneShift) % 24;
                        final double sleepEnd =
                            ((23.0 + chronotypeOffset + _sleepDuration) -
                                _timezoneShift) %
                            24;
                        final double lightStart = sleepEnd;
                        final double lightEnd = (sleepEnd + 5.0) % 24;
                        final double peakStart =
                            (16.0 + chronotypeOffset - _timezoneShift) % 24;
                        final double peakEnd =
                            (19.0 + chronotypeOffset - _timezoneShift) % 24;
                        return Column(
                          children: [
                            _buildAdviceTile(
                              time:
                                  '${_formatHour(lightStart)} - ${_formatHour(lightEnd)}',
                              title: 'Světelná terapie (Melatonin Shift)',
                              desc:
                                  'Vystavte se jasnému slunečnímu světlu (min 10 000 luxů). To potlačí produkci melatoninu a urychlí posun hodin o 1.5 hodiny za den.',
                              color: _neonAmber,
                            ),
                            const Divider(color: Colors.white10, height: 24),
                            _buildAdviceTile(
                              time:
                                  '${_formatHour(peakStart)} - ${_formatHour(peakEnd)}',
                              title: 'Tréninkové maximum (Cortisol & Temp)',
                              desc:
                                  'Doporučený čas pro hlavní trénink. Svalová teplota, reaktivita a hladina kortizolu jsou na maximu. Ideální pro intervalové a VO2 Max zatížení.',
                              color: _neonCyan,
                            ),
                            const Divider(color: Colors.white10, height: 24),
                            _buildAdviceTile(
                              time: _formatHour((sleepStart - 1.0) % 24),
                              title: 'Podání melatoninu (0.5 - 1.0 mg)',
                              desc:
                                  'Užijte malou dávku melatoninu hodinu před spánkem pro ulehčení usnutí a signalizaci zklidnění organismu do centrálního nervového systému.',
                              color: _neonPurple,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: RPG Status & Social / Race Adapter (Item 38, 40)
              const Text(
                'HERNÍ RPG & PŘÍPRAVA ZÁVODU',
                style: TextStyle(
                  color: _neonAmber,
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
                    // Item 40: Spánkový energetický bonus
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'SPÁNKOVÝ ENERGETICKÝ BONUS',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Bonus za stabilní spánkovou hygienu (odchylka do 15 min).',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _bonusClaimed = !_bonusClaimed;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _bonusClaimed
                                      ? 'Spánkový energetický bonus vyzvednut! (+15 GET Coiny)'
                                      : 'Bonus zrušen.',
                                ),
                                backgroundColor: _neonAmber.withValues(
                                  alpha: 0.8,
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _bonusClaimed
                                ? _neonAmber.withValues(alpha: 0.1)
                                : _neonAmber,
                            foregroundColor: _bonusClaimed
                                ? _neonAmber
                                : Colors.black,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: const BorderSide(color: _neonAmber),
                            ),
                          ),
                          child: Text(
                            _bonusClaimed ? 'VYBRÁNO' : 'VYBRAT',
                            style: const TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    // Item 38: Závodní časový adaptér
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'ZÁVODNÍ ČASOVÝ ADAPTÉR',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Třítýdenní příprava spánkového rytmu na ranní start maratonu.',
                                style: TextStyle(
                                  color: _textMuted,
                                  fontSize: 8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Semantics(
                          label: 'Závodní časový adaptér',
                          child: Switch.adaptive(
                            value: _raceAdapterActive,
                            activeThumbColor: _neonCyan,
                            activeTrackColor: _neonCyan.withValues(alpha: 0.5),
                            onChanged: (val) {
                              setState(() {
                                _raceAdapterActive = val;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _raceAdapterActive
                                        ? 'Závodní časový adaptér aktivován! Spánek bude posouván o -15 minut denně.'
                                        : 'Závodní adaptér vypnut.',
                                  ),
                                  backgroundColor: _neonCyan,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Save Travel Log
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _neonAmber,
                  foregroundColor: const Color(0xFF040609),
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                ),
                onPressed: () {
                  final double chronotypeOffset = _chronotype == 'OWL'
                      ? 1.5
                      : 0.0;
                  final double sleepStart =
                      (23.0 + chronotypeOffset - _timezoneShift) % 24;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: _neonAmber,
                      content: Text(
                        '✈️ Cirkadiánní cestovní plán aplikován. Cílový spánek synchronizován na ${_formatHour(sleepStart)}.',
                        style: const TextStyle(
                          color: Color(0xFF040609),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                  Navigator.of(context).pop();
                },
                child: const Text(
                  'APLIKOVAT CESTOVNÍ PLÁN',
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

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: _textMuted,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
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

  Widget _buildAdviceTile({
    required String time,
    required String title,
    required String desc,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            time,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuizOption(String text, int score) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: InkWell(
        onTap: () => _answerQuizQuestion(score),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white10),
          ),
          child: Text(
            text,
            style: const TextStyle(color: _textMuted, fontSize: 9),
          ),
        ),
      ),
    );
  }

  Widget _buildJetLagStep({
    required String day,
    required String title,
    required String desc,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _neonAmber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              day,
              style: const TextStyle(
                color: _neonAmber,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _textWhite,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 8.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatHour(double hr) {
    final int hours = hr.floor();
    final int minutes = ((hr - hours) * 60).round();
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  }
}

class _CircadianTimelinePainter extends CustomPainter {
  final double sleepStart;
  final double sleepEnd;
  final double lightStart;
  final double lightEnd;
  final double peakStart;
  final double peakEnd;

  _CircadianTimelinePainter({
    required this.sleepStart,
    required this.sleepEnd,
    required this.lightStart,
    required this.lightEnd,
    required this.peakStart,
    required this.peakEnd,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw background 24h graduation ticks
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    for (int i = 0; i < 24; i++) {
      final x = width * (i / 24.0);
      final double tickHeight = (i % 6 == 0) ? height * 0.4 : height * 0.2;
      canvas.drawLine(Offset(x, 0), Offset(x, tickHeight), tickPaint);
    }

    // Paint sleeping block (Purple)
    _drawSegment(
      canvas,
      width,
      height,
      sleepStart,
      sleepEnd,
      const Color(0xFFBF5AF2),
      6.0,
    );

    // Paint light exposure block (Amber)
    _drawSegment(
      canvas,
      width,
      height,
      lightStart,
      lightEnd,
      const Color(0xFFFF9F0A),
      12.0,
    );

    // Paint athletic peak block (Blue)
    _drawSegment(
      canvas,
      width,
      height,
      peakStart,
      peakEnd,
      const Color(0xFF0A84FF),
      18.0,
    );
  }

  void _drawSegment(
    Canvas canvas,
    double width,
    double height,
    double start,
    double end,
    Color color,
    double yOffset,
  ) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    final double xStart = width * (start / 24.0);
    final double xEnd = width * (end / 24.0);

    if (xStart <= xEnd) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            xStart,
            height * 0.5 + yOffset - 12,
            xEnd,
            height * 0.5 + yOffset - 6,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    } else {
      // Overlap: split segment in two parts (0 to end, start to 24)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            xStart,
            height * 0.5 + yOffset - 12,
            width,
            height * 0.5 + yOffset - 6,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            0,
            height * 0.5 + yOffset - 12,
            xEnd,
            height * 0.5 + yOffset - 6,
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CircadianTimelinePainter oldDelegate) {
    return oldDelegate.sleepStart != sleepStart ||
        oldDelegate.sleepEnd != sleepEnd ||
        oldDelegate.lightStart != lightStart ||
        oldDelegate.lightEnd != lightEnd ||
        oldDelegate.peakStart != peakStart ||
        oldDelegate.peakEnd != peakEnd;
  }
}

class _SleepSpectrogramPainter extends CustomPainter {
  static final Map<String, TextPainter> _stageLabels = <String, TextPainter>{};

  static TextPainter _getStageLabel(String text) {
    return _stageLabels.putIfAbsent(
      text,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.35),
            fontSize: 6,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  final double progress;
  final Color colorPurple;
  final Color colorCyan;

  _SleepSpectrogramPainter({
    required this.progress,
    required this.colorPurple,
    required this.colorCyan,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1.0;

    // Draw horizontal grid lines for Sleep Stages (Wake, REM, Light, Deep)
    for (double i = 0.25; i < 1.0; i += 0.25) {
      canvas.drawLine(
        Offset(0, height * i),
        Offset(width, height * i),
        gridPaint,
      );
    }

    final path = Path();
    path.moveTo(0, height * 0.2); // Start at wakefulness

    // Draw 4 sleep cycles (hypnogram)
    final int points = 120;
    final double step = width / points;

    for (int i = 0; i <= points * progress; i++) {
      final double x = i * step;
      final double ratio = i / points;

      // mathematical model of 4 sleep cycles shifting from deep to light
      double yVal = 0.5;
      if (ratio < 0.2) {
        // Cycle 1: goes very deep
        yVal = 0.2 + math.sin(ratio * math.pi * 5.0) * 0.65;
      } else if (ratio < 0.45) {
        // Cycle 2: goes deep
        yVal = 0.35 + math.sin((ratio - 0.2) * math.pi * 4.0) * 0.5;
      } else if (ratio < 0.7) {
        // Cycle 3: more REM/light sleep
        yVal = 0.45 + math.sin((ratio - 0.45) * math.pi * 4.0) * 0.4;
      } else {
        // Cycle 4: light/REM sleep and waking up
        yVal = 0.35 + math.sin((ratio - 0.7) * math.pi * 3.33) * 0.55;
      }

      final double y = height * (1.0 - yVal.clamp(0.05, 0.95));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final linePaint = Paint()
      ..color = colorPurple
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final glowPaint = Paint()
      ..color = colorPurple.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, linePaint);

    // Draw labels for sleep stages
    _getStageLabel('WAKE').paint(canvas, Offset(4, height * 0.1 - 8));
    _getStageLabel('REM').paint(canvas, Offset(4, height * 0.35 - 8));
    _getStageLabel('LIGHT').paint(canvas, Offset(4, height * 0.6 - 8));
    _getStageLabel('DEEP').paint(canvas, Offset(4, height * 0.85 - 8));
  }

  @override
  bool shouldRepaint(covariant _SleepSpectrogramPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorCyan != colorCyan;
  }
}

class _PulseWavePainter extends CustomPainter {
  final double phase;
  final Color color;

  _PulseWavePainter({required this.phase, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    final path = Path();
    path.moveTo(0, height * 0.5);

    final points = 80;
    final step = width / points;

    for (int i = 0; i <= points; i++) {
      final x = i * step;
      final double angle = (i / points) * math.pi * 8 - phase;
      final double amplitude =
          height *
          0.45 *
          math.sin(angle) *
          math.exp(-math.pow(math.sin(angle * 0.5), 4));
      path.lineTo(x, height * 0.5 + amplitude);
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final glow = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;

    canvas.drawPath(path, glow);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PulseWavePainter oldDelegate) {
    return oldDelegate.phase != phase || oldDelegate.color != color;
  }
}
