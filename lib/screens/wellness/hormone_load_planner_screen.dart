import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

class HormoneLoadPlannerScreen extends StatefulWidget {
  const HormoneLoadPlannerScreen({super.key});

  @override
  State<HormoneLoadPlannerScreen> createState() =>
      _HormoneLoadPlannerScreenState();
}

class _HormoneLoadPlannerScreenState extends State<HormoneLoadPlannerScreen> {
  // Inputs
  double _currentDay = 14.0; // day in the cycle (1 to 35)
  double _cycleLength = 28.0; // cycle length in days (21 to 35)
  double _symptomSeverity = 2.0; // Pain log (0.0 to 10.0)

  // Calculations
  String _phaseName = 'Ovulace';
  String _intensityAdvice =
      'Maximální kapacita pro anaerobní trénink, ale dbejte na techniku.';
  double _strainBudgetMultiplier =
      1.0; // load multiplier (e.g. 0.85 = 15% reduction)
  double _coreTempOffset = 0.0; // °C temperature shift
  String _nutritionAdvice =
      'Zaměření na sacharidovou dostupnost, tělo je vysoce inzulínově senzitivní.';
  String _hydrationModifier = 'Standardní hydratace (cca 500-750ml/h).';

  // ACWR Injury Risk variables
  double _acuteLoad = 48.0; // acute workload
  double _chronicLoad = 38.0; // chronic workload
  double _acwrIndex = 1.26; // ACWR = Acute / Chronic
  String _injuryRiskLevel = 'OPTIMÁLNÍ AKLIMATIZACE';

  // Advanced bio-IoT parameters (Domain E / Topic 44 improvements)
  double _ironLossIndex =
      0.15; // Extra daily iron loss in mg (Anemic Risk Tracker)
  double _hrvBaselineShift = 0.0; // Dynamic HRV baseline shift in ms
  double _hpaStressScore = 45.0; // Stress axis HPA index (0.0 to 100.0)
  bool _rpgBalanceClaimed = false; // RPG status "Hormonální Rovnováha"
  bool _showGuildCircle = false; // Guild female circle trigger

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA); // Estrogen
  static const Color _neonPink = Color(0xFFFF2A85); // Progesterone
  static const Color _neonGold = Color(0xFFFFD700); // Highlight/Ovulation
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _recalculateHormoneMetrics();
  }

  void _recalculateHormoneMetrics() {
    setState(() {
      // Normalize day relative to cycle length
      final double normalizedDay = _currentDay.clamp(1.0, _cycleLength);

      if (normalizedDay <= 5.0) {
        // Menstruation (days 1-5)
        _phaseName = 'Menstruační fáze';
        _intensityAdvice =
            'Aktivní regenerace a lehký vytrvalostní běh v Zóně 2. Vyhněte se maximálnímu úsilí.';
        _strainBudgetMultiplier =
            0.80 -
            (_symptomSeverity * 0.04); // lower capacity if symptoms are high
        _coreTempOffset = 0.0;
        _nutritionAdvice =
            'Doplňujte železo (Fe), vitamín C a protizánětlivé omega-3 mastné kyseliny.';
        _hydrationModifier =
            'Zvýšená citlivost na křeče. Pijte teplé minerální tekutiny a doplňte hořčík (Mg).';
        _ironLossIndex =
            1.8 +
            (_symptomSeverity * 0.2); // high iron loss during menstruation
        _hrvBaselineShift =
            -2.5 - (_symptomSeverity * 0.5); // HRV baseline depressed slightly
        _hpaStressScore = 55.0 + (_symptomSeverity * 3.5);
      } else if (normalizedDay <= 13.0) {
        // Follicular phase (days 6-13)
        _phaseName = 'Folikulární fáze';
        _intensityAdvice =
            'Ideální čas na intervaly a VO2 max rozvoj! Estrogen je na vrcholu, tělo skvěle regeneruje a snáší vysokou zátěž.';
        _strainBudgetMultiplier = 1.15 - (_symptomSeverity * 0.02);
        _coreTempOffset = -0.1;
        _nutritionAdvice =
            'Vysoká citlivost na inzulín. Svalový glykogen je snadno přístupný, ideální pro vysoce intenzivní sacharidové spalování.';
        _hydrationModifier =
            'Vynikající termoregulace. Standardní hydratační protokol (cca 500 ml/hod).';
        _ironLossIndex = 0.2 + (_symptomSeverity * 0.05);
        _hrvBaselineShift =
            4.0 - (_symptomSeverity * 0.3); // Estrogen boosts HRV baseline
        _hpaStressScore =
            30.0 + (_symptomSeverity * 2.0); // low baseline stress
      } else if (normalizedDay <= 16.0) {
        // Ovulation (days 14-16)
        _phaseName = 'Ovulační fáze';
        _intensityAdvice =
            'Svalová síla na vrcholu (Estrogen Peak), ale pozor na vyšší laxitu (uvolněnost) vaziva. Vyhněte se složitému terénu (riziko zvrtnutí kolene/kotníku).';
        _strainBudgetMultiplier = 1.05 - (_symptomSeverity * 0.03);
        _coreTempOffset = 0.1;
        _nutritionAdvice =
            'Snažte se o dostatek bílkovin a lehce stravitelných sacharidů před tréninkem.';
        _hydrationModifier =
            'Mírně stoupající pocení. Udržujte optimální poměr vody a elektrolytů.';
        _ironLossIndex = 0.15;
        _hrvBaselineShift = 1.5;
        _hpaStressScore = 40.0 + (_symptomSeverity * 2.5);
      } else {
        // Luteal phase (days 17+)
        _phaseName = 'Luteální fáze';
        _intensityAdvice =
            'Mírný aerobní trénink a tempo. Progesteron ztěžuje přístup k sacharidům, tělo šetří glykogen a spaluje více tuků.';
        _strainBudgetMultiplier =
            0.85 -
            (_symptomSeverity * 0.05); // low load capacity due to progesteron
        _coreTempOffset = 0.4; // Core temp rise
        _nutritionAdvice =
            'Snížená inzulínová citlivost. Nutné doplňovat sacharidy (cca 45-60g/h) i při mírné zátěži, tělo je hůře uvolňuje ze svalů.';
        _hydrationModifier =
            'Vysoké riziko kardiovaskulárního driftu a křečí! Zadržování vody. Zvyšte příjem tekutin o +25 % a doplňte sodík (+500mg Na/l).';
        _ironLossIndex = 0.10;
        _hrvBaselineShift =
            -3.5 -
            (_symptomSeverity *
                0.4); // elevated core temp decreases HRV baseline slightly
        _hpaStressScore =
            65.0 +
            (_symptomSeverity *
                3.0); // elevated progesterone + cortisol sensitivity
      }

      // Calculate ACWR index dynamically based on hormone-induced budget and current workload
      _acuteLoad =
          (35.0 * _strainBudgetMultiplier +
                  (math.sin(normalizedDay / 4.0) * 3.0))
              .clamp(15.0, 70.0);
      _chronicLoad = 36.0; // constant chronic baseline
      _acwrIndex = _acuteLoad / _chronicLoad;

      if (_acwrIndex > 1.3) {
        _injuryRiskLevel = 'RIZIKOVÁ ZÓNA (VYSOKÁ ZRANITELNOST)';
      } else if (_acwrIndex < 0.8) {
        _injuryRiskLevel = 'DETRAINING (NÍZKÁ ZÁTĚŽ)';
      } else {
        _injuryRiskLevel = 'OPTIMÁLNÍ ZÓNA (SWEET SPOT)';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final double strainOffsetPct = (_strainBudgetMultiplier - 1.0) * 100.0;

    return AppSectionScaffold(
      variant: AppBackgroundVariant.biometric,
      hueShift: 0.71,
      title: const Text(
        'Hormonální Adaptér Zátěže',
        style: TextStyle(
          color: AppTheme.shellText,
          fontWeight: FontWeight.w900,
          fontSize: 20,
          letterSpacing: 0.5,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header description
              Text(
                'MENSTRUAL & HORMONE-DRIVEN LOAD ADJUSTER'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upravte své tréninkové cíle podle biologického rytmu. Vlnová analýza v reálném čase propočítává vliv estrogenu a progesteronu na hydrataci, teplotu těla a přístup k sacharidům.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Hormonal Wave Graphic Card
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonPink.withValues(alpha: 0.12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _phaseName.toUpperCase(),
                              style: const TextStyle(
                                color: _textWhite,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_currentDay.toInt()}. den z ${_cycleLength.toInt()} dnů cyklu',
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: strainOffsetPct >= 0.0
                                ? _neonCyan.withValues(alpha: 0.1)
                                : _neonPink.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: strainOffsetPct >= 0.0
                                  ? _neonCyan.withValues(alpha: 0.3)
                                  : _neonPink.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            strainOffsetPct >= 0.0
                                ? 'KAPACITA ZÁTĚŽE: +${strainOffsetPct.toStringAsFixed(0)}%'
                                : 'DOPORUČENÉ SNÍŽENÍ: ${strainOffsetPct.toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: strainOffsetPct >= 0.0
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

                    // Hormonal Wave Painter
                    SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _HormonalWavePainter(
                          currentDay: _currentDay,
                          cycleLength: _cycleLength,
                          colorCyan: _neonCyan,
                          colorPink: _neonPink,
                          colorGold: _neonGold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Horizontal Color Legend
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: _neonCyan,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Estrogen (Anabolický)',
                          style: TextStyle(color: _textMuted, fontSize: 9),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: _neonPink,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Progesteron (Katabolický)',
                          style: TextStyle(color: _textMuted, fontSize: 9),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 2. Input sliders for Day of Cycle, Cycle Length & Menstrual Pain Log (Item 435)
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonPink.withValues(alpha: 0.12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.calendar_month_rounded,
                          color: _neonPink,
                          size: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'NASTAVENÍ BIORYTMICKÝCH VSTUPŮ',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'AKTUÁLNÍ DEN CYKLU',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${_currentDay.toInt()}. den',
                          style: const TextStyle(
                            color: _neonPink,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Slider.adaptive(
                      activeColor: _neonPink,
                      inactiveColor: Colors.white.withValues(alpha: 0.05),
                      min: 1.0,
                      max: _cycleLength,
                      divisions: _cycleLength.toInt() - 1,
                      value: _currentDay,
                      onChanged: (val) {
                        setState(() {
                          _currentDay = val;
                          _recalculateHormoneMetrics();
                        });
                      },
                    ),
                    const Divider(color: Colors.white10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'CELKOVÁ DÉLKA CYKLU (DNŮ)',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${_cycleLength.toInt()} dnů',
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Slider.adaptive(
                      activeColor: _neonCyan,
                      inactiveColor: Colors.white.withValues(alpha: 0.05),
                      min: 21.0,
                      max: 35.0,
                      divisions: 14,
                      value: _cycleLength,
                      onChanged: (val) {
                        setState(() {
                          _cycleLength = val;
                          if (_currentDay > _cycleLength) {
                            _currentDay = _cycleLength;
                          }
                          _recalculateHormoneMetrics();
                        });
                      },
                    ),
                    const Divider(color: Colors.white10),
                    // Item 435: Menstrual Cycle Pain Log / Symptom Severity slider
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'INTENZITA SYMPTOMŮ & BOLESTÍ',
                          style: TextStyle(
                            color: _textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${_symptomSeverity.toStringAsFixed(1)} / 10',
                          style: TextStyle(
                            color: _symptomSeverity > 6.0
                                ? _neonPink
                                : (_symptomSeverity > 3.0
                                      ? _neonGold
                                      : _neonCyan),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Slider.adaptive(
                      activeColor: _symptomSeverity > 6.0
                          ? _neonPink
                          : (_symptomSeverity > 3.0 ? _neonGold : _neonCyan),
                      inactiveColor: Colors.white.withValues(alpha: 0.05),
                      min: 0.0,
                      max: 10.0,
                      divisions: 20,
                      value: _symptomSeverity,
                      onChanged: (val) {
                        setState(() {
                          _symptomSeverity = val;
                          _recalculateHormoneMetrics();
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: Injury Vulnerability Scanner (ACWR + HRV) - Item 13 & 431
              Text(
                'SKENER ZRANITELNOSTI & PREVENCE (ACWR)'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonCyan.withValues(alpha: 0.12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _injuryRiskLevel.toUpperCase(),
                          style: TextStyle(
                            color: _acwrIndex > 1.3
                                ? _neonPink
                                : (_acwrIndex < 0.8 ? _neonGold : _neonCyan),
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'INDEX: {value}'.trWith({
                              'value': _acwrIndex.toStringAsFixed(2),
                            }),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Visual progress bar for ACWR
                    Stack(
                      children: [
                        Container(
                          height: 8,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: (_acwrIndex / 2.0).clamp(0.0, 1.0),
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  _neonCyan,
                                  _acwrIndex > 1.3 ? _neonPink : _neonCyan,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      (_acwrIndex > 1.3 ? _neonPink : _neonCyan)
                                          .withValues(alpha: 0.3),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildAcwrIndicator(
                          'Akutní zátěž',
                          '${_acuteLoad.toStringAsFixed(1)} XP',
                          'Posledních 7 dní',
                        ),
                        _buildAcwrIndicator(
                          'Chronická zátěž',
                          '${_chronicLoad.toStringAsFixed(1)} XP',
                          'Posledních 28 dní',
                        ),
                        _buildAcwrIndicator(
                          'Pásmo bezpečí',
                          '0.8 - 1.3',
                          'Sweet Spot',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Advanced Biomarker metrics panel (Item 436, 437, 438)
              const Text(
                'POKROČILÁ BIOMETRICKÁ TELEMETRIE',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonCyan.withValues(alpha: 0.12),
                child: Column(
                  children: [
                    _buildMetricRow(
                      title: 'Teplotní offset tělesného jádra',
                      value: _coreTempOffset >= 0.0
                          ? '+${_coreTempOffset.toStringAsFixed(1)} °C'
                          : '${_coreTempOffset.toStringAsFixed(1)} °C',
                      color: _coreTempOffset > 0.1 ? _neonPink : _neonCyan,
                      subtitle: 'Zvýšení teploty těla vlivem progesteronu',
                    ),
                    const Divider(color: Colors.white10),
                    // Item 437: HRV Baseline Adjustment
                    _buildMetricRow(
                      title: 'HRV Baseline kalibrace',
                      value: _hrvBaselineShift >= 0.0
                          ? '+${_hrvBaselineShift.toStringAsFixed(1)} ms'
                          : '${_hrvBaselineShift.toStringAsFixed(1)} ms',
                      color: _hrvBaselineShift >= 0.0 ? _neonCyan : _neonPink,
                      subtitle: 'Úprava bazální HRV variability pro danou fázi',
                    ),
                    const Divider(color: Colors.white10),
                    // Item 436: Anemic Risk Tracker
                    _buildMetricRow(
                      title: 'Ztráta železa & anemic risk',
                      value: '${_ironLossIndex.toStringAsFixed(2)} mg/den',
                      color: _ironLossIndex > 1.5 ? _neonPink : _neonCyan,
                      subtitle: _currentDay <= 5.0
                          ? 'Zvýšená ztráta železa. Doplňte Fe + vitamín C!'
                          : 'Nízké riziko deficitu železa',
                    ),
                    const Divider(color: Colors.white10),
                    // Item 438: Stress Axis HPA Profiler
                    _buildMetricRow(
                      title: 'HPA stresový index osy',
                      value: '${_hpaStressScore.toStringAsFixed(0)} / 100',
                      color: _hpaStressScore > 60.0 ? _neonPink : _neonCyan,
                      subtitle: 'Reaktivita na kortizol a zatížení nadledvinek',
                    ),
                    const Divider(color: Colors.white10),
                    _buildMetricRow(
                      title: 'Hydratační a sodíkový nárok',
                      value: _coreTempOffset > 0.1
                          ? '+25 % tekutin'
                          : 'Standardní',
                      color: _coreTempOffset > 0.1 ? _neonPink : _neonCyan,
                      subtitle: _hydrationModifier,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // NEW CARD: RPG & Guild Social Integration (Item 439, 440)
              const Text(
                'HERNÍ RPG & CECHOVNÍ INTEGRACE',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonCyan.withValues(alpha: 0.12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Item 440: RPG status "Hormonální Rovnováha"
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text(
                                'STATUS: HORMONÁLNÍ ROVNOVÁHA',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Aktivní synchronizace poskytuje +10% k regeneraci postavy.',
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
                              _rpgBalanceClaimed = !_rpgBalanceClaimed;
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _rpgBalanceClaimed
                                      ? 'RPG Status "Hormonální Rovnováha" aktivován! (+10% Health Regen)'
                                      : 'RPG Status deaktivován.',
                                ),
                                backgroundColor: _neonCyan.withValues(
                                  alpha: 0.8,
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            backgroundColor: _rpgBalanceClaimed
                                ? _neonCyan.withValues(alpha: 0.1)
                                : _neonCyan,
                            foregroundColor: _rpgBalanceClaimed
                                ? _neonCyan
                                : Colors.black,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: _neonCyan),
                            ),
                          ),
                          child: Text(
                            _rpgBalanceClaimed ? 'AKTIVNÍ' : 'AKTIVOVAT',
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
                    // Item 439: Cechovní ženský kruh
                    InkWell(
                      onTap: () {
                        setState(() {
                          _showGuildCircle = !_showGuildCircle;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: const [
                              Icon(
                                Icons.diversity_3_rounded,
                                color: _neonPink,
                                size: 18,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'CECHOVNÍ ŽENSKÝ KRUH (COMMUNITY)',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Icon(
                            _showGuildCircle
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: _textMuted,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                    if (_showGuildCircle) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Sdílejte biorytmická data a tréninkové tipy se svými klanovými družkami. Získejte bezpečné zázemí a extra klanový bonus k morálce (+5% Guild Morale) za synchronizované cyklické tréninky.',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 9,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Vstoupili jste do Cechovního Ženského Kruhu.',
                                  ),
                                  backgroundColor: _neonPink,
                                ),
                              );
                            },
                            child: Text(
                              'VSTOUPIT DO KRUHU'.tr(),
                              style: TextStyle(
                                color: _neonPink,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Detailed Clinical Strategy
              const Text(
                'KLINICKÝ TRÉNINKOVÝ RECEPT (CZ)',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                radius: 24,
                padding: const EdgeInsets.all(18),
                glow: _neonCyan.withValues(alpha: 0.12),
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
                          'AI ANALÝZA FYZIOLOGIE A VÝŽIVY',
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
                      'METODIKA TRÉNINKU INTENZITY:',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _intensityAdvice,
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.45,
                      ),
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    const Text(
                      'METABOLICKÁ FLEXIBILITA & STRAVA:',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _nutritionAdvice,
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

  Widget _buildAcwrIndicator(String label, String value, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.tr(),
          style: const TextStyle(
            color: _textWhite,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value.tr(),
          style: const TextStyle(
            color: _neonCyan,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 1),
        Text(
          subtitle.tr(),
          style: const TextStyle(color: _textMuted, fontSize: 7),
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
}

class _HormonalWavePainter extends CustomPainter {
  final double currentDay;
  final double cycleLength;
  final Color colorCyan; // Estrogen
  final Color colorPink; // Progesterone
  final Color colorGold; // Highlight

  _HormonalWavePainter({
    required this.currentDay,
    required this.cycleLength,
    required this.colorCyan,
    required this.colorPink,
    required this.colorGold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // 1. Science Oscilloscope Grid
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Horizontální čáry mřížky (25%, 50%, 75%)
    for (double i = 0.25; i < 1.0; i += 0.25) {
      canvas.drawLine(
        Offset(0, height * i),
        Offset(width, height * i),
        gridPaint,
      );
    }

    // Vertikální čáry mřížky (4 sekce)
    final double daysSpacing = cycleLength / 4;
    for (int i = 1; i < 4; i++) {
      final double xVal = (i * daysSpacing / cycleLength) * width;
      canvas.drawLine(Offset(xVal, 0), Offset(xVal, height), gridPaint);
    }

    // Axis bottom line
    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, height), Offset(width, height), axisPaint);

    // 2. Pre-calculate paths for Area Gradient Fill and Glow Curves
    final estrogenPath = Path();
    final estrogenAreaPath = Path();
    estrogenPath.moveTo(0, height * 0.9);
    estrogenAreaPath.moveTo(0, height);
    estrogenAreaPath.lineTo(0, height * 0.9);

    final progesteronePath = Path();
    final progesteroneAreaPath = Path();
    progesteronePath.moveTo(0, height * 0.95);
    progesteroneAreaPath.moveTo(0, height);
    progesteroneAreaPath.lineTo(0, height * 0.95);

    for (double x = 0; x <= width; x++) {
      final double ratio = x / width;
      final double day = ratio * cycleLength;

      // Estrogen wave approximation
      double eVal = 0.0;
      if (day <= 13.0) {
        eVal = 0.1 + math.sin((day / 13.0) * math.pi / 2) * 0.75;
      } else if (day <= 18.0) {
        eVal = 0.85 - ((day - 13.0) / 5.0) * 0.65;
      } else {
        eVal =
            0.2 +
            math.sin(((day - 18.0) / (cycleLength - 18.0)) * math.pi) * 0.25;
      }
      final double ey = height * (1.0 - eVal.clamp(0.0, 1.0) * 0.8);
      estrogenPath.lineTo(x, ey);
      estrogenAreaPath.lineTo(x, ey);

      // Progesterone wave approximation
      double pVal = 0.0;
      if (day <= 14.0) {
        pVal = 0.03 + (day / 14.0) * 0.03;
      } else {
        pVal =
            0.06 +
            math.sin(((day - 14.0) / (cycleLength - 14.0)) * math.pi) * 0.75;
      }
      final double py = height * (1.0 - pVal.clamp(0.0, 1.0) * 0.8);
      progesteronePath.lineTo(x, py);
      progesteroneAreaPath.lineTo(x, py);
    }

    estrogenAreaPath.lineTo(width, height);
    estrogenAreaPath.close();

    progesteroneAreaPath.lineTo(width, height);
    progesteroneAreaPath.close();

    // 3. Draw Area Gradient Fills under paths
    final estrogenAreaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorCyan.withValues(alpha: 0.15),
          colorCyan.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTRB(0, 0, width, height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(estrogenAreaPath, estrogenAreaPaint);

    final progesteroneAreaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorPink.withValues(alpha: 0.12),
          colorPink.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTRB(0, 0, width, height))
      ..style = PaintingStyle.fill;
    canvas.drawPath(progesteroneAreaPath, progesteroneAreaPaint);

    // 4. Draw Neon Glow Curves (underneath, wide blur)
    final estrogenGlowPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawPath(estrogenPath, estrogenGlowPaint);

    final progesteroneGlowPaint = Paint()
      ..color = colorPink.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawPath(progesteronePath, progesteroneGlowPaint);

    // 5. Draw Sharp Foreground Neon Curves
    final estrogenPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawPath(estrogenPath, estrogenPaint);

    final progesteronePaint = Paint()
      ..color = colorPink.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawPath(progesteronePath, progesteronePaint);

    // 6. Draw Vertical Target Day Indicator (Neon Beam)
    final double indicatorX = (currentDay / cycleLength) * width;

    final beamPaint = Paint()
      ..shader =
          LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.02),
              colorCyan.withValues(alpha: 0.25),
              Colors.white.withValues(alpha: 0.02),
            ],
          ).createShader(
            Rect.fromLTRB(indicatorX - 1.5, 0, indicatorX + 1.5, height),
          )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(indicatorX, 0),
      Offset(indicatorX, height),
      beamPaint,
    );

    // 7. Render High-fidelity target dots for Estrogen and Progesterone
    final double estrogenRatio = currentDay <= 13.0
        ? 0.1 + math.sin((currentDay / 13.0) * math.pi / 2) * 0.75
        : (currentDay <= 18.0
              ? 0.85 - ((currentDay - 13.0) / 5.0) * 0.65
              : 0.2 +
                    math.sin(
                          ((currentDay - 18.0) / (cycleLength - 18.0)) *
                              math.pi,
                        ) *
                        0.25);

    final double estrogenY =
        height * (1.0 - estrogenRatio.clamp(0.0, 1.0) * 0.8);

    // Estrogen Dot Glow & Rings
    final estrogenDotGlow = Paint()
      ..color = colorCyan.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawCircle(Offset(indicatorX, estrogenY), 9.0, estrogenDotGlow);

    final estrogenDotBorder = Paint()
      ..color = colorCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(Offset(indicatorX, estrogenY), 5.5, estrogenDotBorder);

    final estrogenDotCore = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(indicatorX, estrogenY), 2.5, estrogenDotCore);

    // Progesterone Dot Glow & Rings
    final double progesteroneRatio = currentDay <= 14.0
        ? 0.03 + (currentDay / 14.0) * 0.03
        : 0.06 +
              math.sin(((currentDay - 14.0) / (cycleLength - 14.0)) * math.pi) *
                  0.75;

    final double progesteroneY =
        height * (1.0 - progesteroneRatio.clamp(0.0, 1.0) * 0.8);

    final progesteroneDotGlow = Paint()
      ..color = colorPink.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawCircle(
      Offset(indicatorX, progesteroneY),
      9.0,
      progesteroneDotGlow,
    );

    final progesteroneDotBorder = Paint()
      ..color = colorPink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(
      Offset(indicatorX, progesteroneY),
      5.5,
      progesteroneDotBorder,
    );

    final progesteroneDotCore = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(indicatorX, progesteroneY),
      2.5,
      progesteroneDotCore,
    );
  }

  @override
  bool shouldRepaint(covariant _HormonalWavePainter oldDelegate) => true;
}
