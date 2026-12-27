import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class HydrationOptimizerScreen extends StatefulWidget {
  const HydrationOptimizerScreen({super.key});

  @override
  State<HydrationOptimizerScreen> createState() =>
      _HydrationOptimizerScreenState();
}

class _HydrationOptimizerScreenState extends State<HydrationOptimizerScreen>
    with TickerProviderStateMixin {
  // Inputs
  double _ambientTemperature = 26.0; // °C
  double _workoutIntensity = 6.5; // 0.0 - 10.0

  // Calculated Stats
  double _sweatRate = 780; // mL / hr
  double _sodiumLoss = 680; // mg / hr
  double _sodiumConcentration = 880; // mg / L
  double _osmolalityIndex = 286; // mOsm/kg
  double _crampVulnerability = 15.0; // %
  double _hypotonicRatio = 60.0; // %
  double _isotonicRatio = 40.0; // %

  // 1. Urine Color Scanner State (Point 138)
  int _selectedUrineColorIndex = 0; // 0 = clear, 1 = pale, 2 = dark, 3 = amber
  final List<Color> _urineColorStrip = [
    const Color(0xFFFDFDF0), // clear
    const Color(0xFFFCF3C2), // pale
    const Color(0xFFF9E75D), // dark
    const Color(0xFFE5B80B), // amber
  ];
  final List<String> _urineStatusTexts = [
    'HYDRATOVANÝ (Vynikající)',
    'MÍRNÁ DEHYDRATACE (Doplň 200ml)',
    'VÝRAZNÁ DEHYDRATACE (Doplň 500ml + soli)',
    'KRITICKÁ DEHYDRATACE (Zastav trénink a pij!)',
  ];

  // 2. Carbo-loading Calculator State (Point 139)
  double _userWeightKg = 75.0;
  double _dailyCarbLoadGrams = 600.0; // 8g/kg of weight

  // 3. Vitamin D & UV Sun Exposure (Point 136)
  final double _sunExposureMins = 30.0;
  final double _currentUvIndex = 4.0;
  double _vitaminDGeneratedIu = 800.0;

  // 4. RPG Alchemy Brewing State (Point 140)
  String _selectedIngredient1 = 'Zázvor';
  String _selectedIngredient2 = 'Kurkuma';
  bool _potionBrewed = false;
  String _potionName = '';

  // Fluid Animation Timer
  late AnimationController _fluidController;
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF); // Apple Blue / Hydration
  static const Color _neonPurple = Color(
    0xFFBF5AF2,
  ); // Apple Purple / Electrolytes
  static const Color _neonGold = Color(0xFFFF9F0A); // Apple Amber / Sodium
  static const Color _neonPink = Color(
    0xFFFF453A,
  ); // Apple Red / Dehydration alert
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _fluidController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    _recalculateMetrics(notifyRoot: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _fluidController.stop();
    } else if (!_fluidController.isAnimating) {
      _fluidController.repeat();
    }
  }

  @override
  void dispose() {
    _fluidController.dispose();
    _controlsTick.dispose();
    super.dispose();
  }

  void _recalculateMetrics({bool notifyRoot = true}) {
    void updateValues() {
      _sweatRate = 220 + (38 * _ambientTemperature) + (85 * _workoutIntensity);
      _sodiumConcentration =
          420 + (16 * _ambientTemperature) + (26 * _workoutIntensity);
      _sodiumLoss = (_sweatRate / 1000.0) * _sodiumConcentration;
      _osmolalityIndex =
          290 - (_workoutIntensity * 1.6) + (_ambientTemperature * 0.45);

      _crampVulnerability =
          (_workoutIntensity * 4.8) +
          (_ambientTemperature * 1.3) +
          (_sodiumLoss * 0.022);
      _crampVulnerability = _crampVulnerability.clamp(5.0, 99.0);

      // Carbo-loading recalculation
      _dailyCarbLoadGrams = _userWeightKg * 8.0; // 8g carbs per kg bodyweight

      // UV index vitamin D
      _vitaminDGeneratedIu = (_sunExposureMins * 10 * _currentUvIndex).clamp(
        100.0,
        10000.0,
      );

      if (_ambientTemperature > 30.0 || _workoutIntensity > 8.0) {
        _hypotonicRatio = 80.0;
        _isotonicRatio = 20.0;
      } else if (_ambientTemperature < 15.0 && _workoutIntensity < 5.0) {
        _hypotonicRatio = 25.0;
        _isotonicRatio = 75.0;
      } else {
        _hypotonicRatio = 55.0;
        _isotonicRatio = 45.0;
      }
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  void _brewPotion() {
    setState(() {
      _potionBrewed = true;
      _potionName =
          'Lektvar klanové vytrvalosti ($_selectedIngredient1 + $_selectedIngredient2)';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonPurple,
        content: Text(
          '🧪 Uvařeno: $_potionName! Váš klanový avatar získává +10% k regeneraci staminy.',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.nutrition,
      hueShift: 0.73,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Hydratace & Osmolalita'.tr(),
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
              const SizedBox(height: 12),
              // Header title
              const Text(
                'METABOLICKÁ ROVNOVÁHA A HYDRO-DIAL',
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tento panel monitoruje osmolalitu krve, ztrátu tekutin pocením a deficit sodíku k zamezení hyponatremie během vytrvalostní zátěže.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Neon Liquid Wave fluid dial
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'STAV TEKUTIN A ELEKTROLYTŮ',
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
                              color:
                                  _osmolalityIndex >= 280 &&
                                      _osmolalityIndex <= 295
                                  ? _neonCyan.withValues(alpha: 0.15)
                                  : _neonPink.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color:
                                    _osmolalityIndex >= 280 &&
                                        _osmolalityIndex <= 295
                                    ? _neonCyan.withValues(alpha: 0.3)
                                    : _neonPink.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _osmolalityIndex >= 280 && _osmolalityIndex <= 295
                                  ? 'HOMEOSTÁZA OPTIMÁLNÍ'
                                  : 'RIZIKO HUSTOTY KRVE',
                              style: TextStyle(
                                color:
                                    _osmolalityIndex >= 280 &&
                                        _osmolalityIndex <= 295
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

                    // Liquid wave CustomPainter container
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: Semantics(
                            image: true,
                            label:
                                'Hydration osmolality wave gauge, sodium loss ${_sodiumLoss.round()} mg per liter, intensity ${_workoutIntensity.round()}',
                            child: ExcludeSemantics(
                              child: AnimatedBuilder(
                                animation: Listenable.merge([
                                  _fluidController,
                                  _controlsTick,
                                ]),
                                builder: (context, child) {
                                  return RepaintBoundary(
                                    child: CustomPaint(
                                      painter: _LiquidWavePainter(
                                        waveProgress: _fluidController.value,
                                        simTime:
                                            _fluidController.value *
                                            2.0 *
                                            math.pi,
                                        fillLevel:
                                            0.7 - (_workoutIntensity * 0.025),
                                        sodiumDensity: _sodiumLoss / 1200.0,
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
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ValueListenableBuilder<int>(
                              valueListenable: _controlsTick,
                              builder: (context, _, _) => Text(
                                _osmolalityIndex.toStringAsFixed(0),
                                style: AppType.metricHero(color: Colors.white)
                                    .copyWith(
                                      fontSize: 44,
                                      shadows: [
                                        Shadow(
                                          color: _neonCyan.withValues(
                                            alpha: 0.8,
                                          ),
                                          blurRadius: 15,
                                        ),
                                      ],
                                    ),
                              ),
                            ),
                            Text(
                              'mOsm / kg H2O'.tr(),
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'INDEX OSMOLALITY KRVE'.tr(),
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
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

              // 2. Interactive Environmental & Intensity sliders
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SIMULACE ŽIVOTNÍHO PROSTŘEDÍ A ZÁTĚŽE',
                      style: TextStyle(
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
                          // Ambient temperature slider
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Vnější okolní teplota (${UnitPreferencesService.instance.temperatureUnit})',
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                UnitPreferencesService.instance
                                    .formatTemperature(
                                      _ambientTemperature,
                                      decimals: 1,
                                    ),
                                style: const TextStyle(
                                  color: _neonGold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Ambient temperature',
                            child: AccessibleAdaptiveSlider(
                              label: 'Ambient temperature',
                              semanticFormatterCallback: (double v) =>
                                  '${v.toStringAsFixed(1)}°',
                              activeColor: _neonGold,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 5.0,
                              max: 42.0,
                              value: _ambientTemperature,
                              onChanged: (val) {
                                _ambientTemperature = val;
                                _recalculateMetrics(notifyRoot: false);
                              },
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Workout Intensity slider
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Intenzita tréninku (Aerobní zátěž)',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_workoutIntensity.toStringAsFixed(1)} / 10',
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Workout intensity',
                            child: AccessibleAdaptiveSlider(
                              label: 'Workout intensity',
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              activeColor: _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 1.0,
                              max: 10.0,
                              value: _workoutIntensity,
                              onChanged: (val) {
                                _workoutIntensity = val;
                                _recalculateMetrics(notifyRoot: false);
                              },
                            ),
                          ),
                          const Divider(color: Colors.white10, height: 20),

                          // Recommended Osmolality Ratio Bar
                          const Text(
                            'DOPORUČENÝ OSMOLÁLNÍ POMĚR NÁPOJE:',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              height: 14,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: _hypotonicRatio.toInt(),
                                    child: Container(
                                      color: _neonCyan,
                                      child: Center(
                                        child: Text(
                                          'HYPOTONICKÝ ${_hypotonicRatio.toStringAsFixed(0)}%',
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 7,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: _isotonicRatio.toInt(),
                                    child: Container(
                                      color: _neonGold,
                                      child: Center(
                                        child: Text(
                                          'ISOTONICKÝ ${_isotonicRatio.toStringAsFixed(0)}%',
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 7,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Hydration Status Urine Color Scanner (Point 138)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.camera_enhance_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'SKENER BARVY MOČI (DEHYDRATION INDEX)',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Rychlý odhad dehydratace organismu. Vyberte barvu moči z testovacího stripu na základě ranního vzorku.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(4, (index) {
                        final bool active = _selectedUrineColorIndex == index;
                        return Semantics(
                          container: true,
                          button: true,
                          label: 'Confirm'.tr(),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedUrineColorIndex = index;
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 60,
                              height: 40,
                              decoration: BoxDecoration(
                                color: _urineColorStrip[index],
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active ? _neonCyan : Colors.white24,
                                  width: active ? 2.5 : 1.0,
                                ),
                                boxShadow: active
                                    ? [
                                        BoxShadow(
                                          color: _neonCyan.withValues(
                                            alpha: 0.5,
                                          ),
                                          blurRadius: 10,
                                        ),
                                      ]
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: active
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: Colors.black,
                                      size: 16,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _neonCyan.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Výsledek analýzy skeneru:',
                            style: TextStyle(color: _textMuted, fontSize: 9),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _urineStatusTexts[_selectedUrineColorIndex],
                            style: TextStyle(
                              color: _selectedUrineColorIndex >= 2
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Post-Workout Glycogen & Electrolyte Replenisher (Points 131 & 132)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'POVÝTRÉNINKOVÝ REGENERAČNÍ ROZPOČET',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Vypočtený nárok na doplnění glykogenu a elektrolytů bezprostředně po ukončení tréninku:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),

                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) {
                        // Post-Workout calculations (Points 131 & 132)
                        final double postRunCarbsReplenish = (_sweatRate * 0.12)
                            .clamp(40.0, 120.0);
                        final double postRunSodiumMg = _sodiumLoss * 1.1;
                        final double postRunPotassiumMg = _sweatRate * 0.25;
                        return Row(
                          children: [
                            _buildReplenishCol(
                              'SACHARIDY GLYKOGEN',
                              '${postRunCarbsReplenish.toStringAsFixed(0)} g',
                              'Maltodextrin/Glukóza',
                            ),
                            _buildReplenishCol(
                              'SODÍK (ELEKTROLYT)',
                              '${postRunSodiumMg.toStringAsFixed(0)} mg',
                              'Doplnění sweat deficitu',
                            ),
                            _buildReplenishCol(
                              'DRASLÍK (K+)',
                              '${postRunPotassiumMg.toStringAsFixed(0)} mg',
                              'Obnova svalové buňky',
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Pre-Race 3-Day Carbo-loading Calculator (Point 139)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.calendar_today_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          '3-DENNÍ SACHARIDOVÁ SUPERKOMPENZACE',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Třídenní carbo-loading protokol před závodem k plnému nasycení jaterních a svalových glykogenových buněk.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Aktuální hmotnost běžce:',
                          style: TextStyle(color: _textWhite, fontSize: 11),
                        ),
                        Row(
                          children: [
                            IconButton(
                              tooltip: 'Decrease {label}'.trWith({
                                'label': 'Body weight'.tr(),
                              }),
                              icon: const Icon(
                                Icons.remove,
                                size: 12,
                                color: _textMuted,
                              ),
                              onPressed: () {
                                setState(() => _userWeightKg -= 1.0);
                                _recalculateMetrics();
                              },
                            ),
                            Text(
                              UnitPreferencesService.instance.formatWeight(
                                _userWeightKg,
                                decimals: 0,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Increase {label}'.trWith({
                                'label': 'Body weight'.tr(),
                              }),
                              icon: const Icon(
                                Icons.add,
                                size: 12,
                                color: _textMuted,
                              ),
                              onPressed: () {
                                setState(() => _userWeightKg += 1.0);
                                _recalculateMetrics();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Nutný denní příjem sacharidů:',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_dailyCarbLoadGrams.toStringAsFixed(0)} g/den',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 6. Caffeine Timing Protocol & Sun Exposure (Points 134 & 136)
              _buildGlassmorphicCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'KOFEINOVÝ ZÁVODNÍ ROZPIS',
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '150mg 45 min před',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '+ 50mg každých ${UnitPreferencesService.instance.formatDistance(10, decimals: 0)}',
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Zvyšuje svalovou excitaci a potlačuje RPE.',
                            style: TextStyle(color: _textMuted, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                    const VerticalDivider(color: Colors.white10, width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SLUNEČNÍ VITAMÍN D & CA',
                            style: TextStyle(
                              color: _neonGold,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'UV index: {value}'.trWith({
                              'value': _currentUvIndex.toStringAsFixed(0),
                            }),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '+ ${_vitaminDGeneratedIu.toStringAsFixed(0)} IU Vit D',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Vytvořeno ze slunce při dnešním běhu.',
                            style: TextStyle(color: _textMuted, fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 7. Daily Protein Synthesizer & Anti-Inflammatory Meal (Points 133 & 135)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DISTRIBUCE BÍLKOVIN & PROTIZÁNĚTLIVÝ RECEPT',
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Optimální regenerace vyžaduje dodání 25-30g proteinů každé 3-4 hodiny pro stimulaci proteosyntézy. Při zvýšené svalové bolesti zařaďte:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'ZÁZVOROVÝ TURMERIC-SHAKE RECEPT',
                            style: TextStyle(
                              color: _neonGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Suroviny: 200ml mandlového mléka, 1/2 lžičky kurkumy, 1cm čerstvého zázvoru, 25g izolátu syrovátkového proteinu, špetka pepře (pro vstřebatelnost kurkuminu).',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 8. Nutriční RPG alchymie (Point 140)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.science_rounded,
                          color: _neonPurple,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'NUTRIČNÍ RPG ALCHYMIE (BREWING POT)',
                          style: TextStyle(
                            color: _neonPurple,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Uvařte v reálném světě protizánětlivý shake nebo zdravé jídlo a odemkněte dočasné herní bonusy pro klanové souboje a mapová dobývání.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            label: 'Ingredience 1',
                            child: DropdownButton<String>(
                              dropdownColor: AppTheme.shellSurface,
                              value: _selectedIngredient1,
                              style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 11,
                              ),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedIngredient1 = val);
                                }
                              },
                              items: [
                                DropdownMenuItem(
                                  value: 'Zázvor',
                                  child: Text('Zázvor (Stamina)'),
                                ),
                                DropdownMenuItem(
                                  value: 'Borůvky',
                                  child: Text('Borůvky (Antiox)'),
                                ),
                                DropdownMenuItem(
                                  value: 'Matcha',
                                  child: Text('Matcha (Speed)'.tr()),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            label: 'Ingredience 2',
                            child: DropdownButton<String>(
                              dropdownColor: AppTheme.shellSurface,
                              value: _selectedIngredient2,
                              style: const TextStyle(
                                color: _neonGold,
                                fontSize: 11,
                              ),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedIngredient2 = val);
                                }
                              },
                              items: [
                                DropdownMenuItem(
                                  value: 'Kurkuma',
                                  child: Text('Kurkuma (Shield)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Maca kořen',
                                  child: Text('Maca (Power)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Kakao',
                                  child: Text('Kakao (Focus)'.tr()),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _potionBrewed
                              ? Colors.white10
                              : _neonPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _brewPotion,
                        icon: const Icon(
                          Icons.local_fire_department_rounded,
                          size: 14,
                        ),
                        label: Text(
                          _potionBrewed
                              ? 'LEKTVAR UVAŘEN!'
                              : 'UVAŘIT KLANOVÝ LEKTVAR',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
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

  Widget _buildReplenishCol(String title, String val, String desc) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _textMuted,
                fontSize: 8,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              val,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              desc,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textMuted, fontSize: 7),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiquidWavePainter extends CustomPainter {
  final double waveProgress;
  final double simTime;
  final double fillLevel; // 0.0 - 1.0
  final double sodiumDensity;
  final Color colorCyan;
  final Color colorPink;

  _LiquidWavePainter({
    required this.waveProgress,
    required this.simTime,
    required this.fillLevel,
    required this.sodiumDensity,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);
    final radius = math.min(width, height) / 2 * 0.95;

    // Draw glass jar boundary outline
    final glassPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    canvas.drawCircle(center, radius, glassPaint);

    // Clipper path to draw liquid inside the circular jar
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius - 1.5));
    canvas.save();
    canvas.clipPath(clipPath);

    // Liquid height calculation
    final double targetY =
        height - (radius * 2 * fillLevel) - (height - radius * 2) / 2;

    // Wave 1 (Deep Blue / Cyan)
    final path1 = Path();
    path1.moveTo(0, targetY);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      final double wave1 = math.sin(
        (relativeX * 2 * math.pi) + (waveProgress * 2 * math.pi),
      );
      path1.lineTo(x, targetY + wave1 * 8.0);
    }
    path1.lineTo(width, height);
    path1.lineTo(0, height);
    path1.close();

    final wavePaint1 = Paint()
      ..color = colorCyan.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path1, wavePaint1);

    // Wave 2 (Pink accent)
    final path2 = Path();
    path2.moveTo(0, targetY);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      final double wave2 = math.cos(
        (relativeX * 1.8 * math.pi) + (waveProgress * 2 * math.pi) + 0.8,
      );
      path2.lineTo(x, wave2 * 6.0 + targetY);
    }
    path2.lineTo(width, height);
    path2.lineTo(0, height);
    path2.close();

    final wavePaint2 = Paint()
      ..color = colorPink.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path2, wavePaint2);

    // Draw sodium particles inside the liquid
    final particlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final particleGlowOuter = Paint()
      ..color = colorCyan.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final particleGlow = Paint()
      ..color = colorCyan.withValues(alpha: 0.42)
      ..style = PaintingStyle.fill;

    final int particleCount = (20 + (sodiumDensity * 40)).toInt();
    for (int i = 0; i < particleCount; i++) {
      final double offsetSeed = i * (math.pi / particleCount);
      final double dx =
          center.dx +
          radius *
              0.7 *
              math.sin(simTime + offsetSeed) *
              math.cos(offsetSeed * 2);
      final double dy =
          targetY +
          30 +
          ((height - targetY - 45) *
              ((math.sin(simTime * 0.5 + offsetSeed) + 1) / 2));

      if (dx >= center.dx - radius * 0.85 &&
          dx <= center.dx + radius * 0.85 &&
          dy < height * 0.85) {
        final offset = Offset(dx, dy);
        canvas.drawCircle(offset, 5.5, particleGlowOuter);
        canvas.drawCircle(offset, 3.8, particleGlow);
        canvas.drawCircle(offset, 2.0, particlePaint);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LiquidWavePainter oldDelegate) {
    return oldDelegate.waveProgress != waveProgress ||
        oldDelegate.simTime != simTime ||
        oldDelegate.fillLevel != fillLevel ||
        oldDelegate.sodiumDensity != sodiumDensity ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink;
  }
}
