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
    'HYDRATED (Excellent)',
    'MILD DEHYDRATION (Add 200 ml)',
    'SIGNIFICANT DEHYDRATION (Add 500 ml + salt)',
    'CRITICAL DEHYDRATION (Stop & drink!)',
  ];

  // 2. Carbo-loading Calculator State (Point 139)
  double _userWeightKg = 75.0;
  double _dailyCarbLoadGrams = 600.0; // 8g/kg of weight

  // 3. Vitamin D & UV Sun Exposure (Point 136)
  final double _sunExposureMins = 30.0;
  final double _currentUvIndex = 4.0;
  double _vitaminDGeneratedIu = 800.0;

  // 4. RPG Alchemy Brewing State (Point 140)
  String _selectedIngredient1 = 'Ginger';
  String _selectedIngredient2 = 'Turmeric';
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
    AppMotion.pauseLiveUpdates.addListener(_syncContinuousMotion);
  }

  void _syncContinuousMotion() {
    if (!mounted) return;
    if (AppMotion.shouldPauseContinuous(context)) {
      _fluidController.stop(canceled: false);
    } else if (!_fluidController.isAnimating) {
      _fluidController.repeat();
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
      _potionName = 'Clan Endurance Potion ({a} + {b})'.trWith({
        'a': _selectedIngredient1.tr(),
        'b': _selectedIngredient2.tr(),
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonPurple,
        content: Text(
          '🧪 Brewed: {name}! Your clan avatar gets +10% stamina recovery.'
              .trWith({'name': _potionName}),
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
              Text(
                'METABOLIC BALANCE & HYDRO-DIAL'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Monitors blood osmolality, sweat fluid loss, and sodium deficit to help prevent hyponatremia during endurance sessions.'
                    .tr(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Neon Liquid Wave fluid dial
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'FLUID & ELECTROLYTE STATUS'.tr(),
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
                              (_osmolalityIndex >= 280 &&
                                          _osmolalityIndex <= 295
                                      ? 'OPTIMAL HOMEOSTASIS'
                                      : 'BLOOD DENSITY RISK')
                                  .tr(),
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
                    Text(
                      'ENVIRONMENT & LOAD SIMULATION'.tr(),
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
                          // Ambient temperature slider
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Ambient temperature ({unit})'.trWith({
                                  'unit': UnitPreferencesService
                                      .instance
                                      .temperatureUnit,
                                }),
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
                              Text(
                                'Workout intensity (Aerobic load)'.tr(),
                                style: const TextStyle(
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
                              semanticFormatterCallback: (double v) =>
                                  '${v.toStringAsFixed(1)} / 10',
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
                          Text(
                            'RECOMMENDED DRINK OSMOLALITY RATIO:'.tr(),
                            style: const TextStyle(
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
                                          'HYPOTONIC {pct}%'.trWith({
                                            'pct': _hypotonicRatio
                                                .toStringAsFixed(0),
                                          }),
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
                                          'ISOTONIC {pct}%'.trWith({
                                            'pct': _isotonicRatio
                                                .toStringAsFixed(0),
                                          }),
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
                      children: [
                        const Icon(
                          Icons.camera_enhance_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'URINE COLOR SCANNER (DEHYDRATION INDEX)'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Quick dehydration check. Select the color matching your morning sample.'
                          .tr(),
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
                          Text(
                            'Scanner analysis result:'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _urineStatusTexts[_selectedUrineColorIndex].tr(),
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
                    Text(
                      'POST-WORKOUT RECOVERY BUDGET'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Calculated glycogen and electrolyte replacement needed right after your workout:'
                          .tr(),
                      style: const TextStyle(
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
                              'CARBS GLYCOGEN'.tr(),
                              '${postRunCarbsReplenish.toStringAsFixed(0)} g',
                              'Maltodextrin / Glucose'.tr(),
                            ),
                            _buildReplenishCol(
                              'SODIUM (ELECTROLYTE)'.tr(),
                              '${postRunSodiumMg.toStringAsFixed(0)} mg',
                              'Sweat deficit refill'.tr(),
                            ),
                            _buildReplenishCol(
                              'POTASSIUM (K+)'.tr(),
                              '${postRunPotassiumMg.toStringAsFixed(0)} mg',
                              'Muscle cell recovery'.tr(),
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
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '3-DAY CARB-LOADING CALCULATOR'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Three-day pre-race carb-loading protocol to saturate liver and muscle glycogen stores.'
                          .tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Current runner weight:'.tr(),
                          style: const TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                          ),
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
                          Text(
                            'Required daily carb intake:'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '{grams} g/day'.trWith({
                              'grams': _dailyCarbLoadGrams.toStringAsFixed(0),
                            }),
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
                          Text(
                            'CAFFEINE RACE SCHEDULE'.tr(),
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '150 mg 45 min prior'.tr(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '+ 50 mg every {distance}'.trWith({
                              'distance': UnitPreferencesService.instance
                                  .formatDistance(10, decimals: 0),
                            }),
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Boosts muscle excitation and lowers RPE.'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const VerticalDivider(color: Colors.white10, width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SUNLIGHT VITAMIN D & CA'.tr(),
                            style: const TextStyle(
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
                          Text(
                            'Synthesized from sunlight on today’s run.'.tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 8,
                            ),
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
                    Text(
                      'PROTEIN DISTRIBUTION & ANTI-INFLAMMATORY RECIPE'.tr(),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Optimal recovery requires 25–30 g of protein every 3–4 hours to stimulate synthesis. When soreness spikes, try:'
                          .tr(),
                      style: const TextStyle(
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
                        children: [
                          Text(
                            'GINGER TURMERIC SHAKE RECIPE'.tr(),
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ingredients: 200 ml almond milk, 1/2 tsp turmeric, 1 cm fresh ginger, 25 g whey isolate, pinch of black pepper (for curcumin absorption).'
                                .tr(),
                            style: const TextStyle(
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
                      children: [
                        const Icon(
                          Icons.science_rounded,
                          color: _neonPurple,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'NUTRITION RPG ALCHEMY (BREWING POT)'.tr(),
                            style: const TextStyle(
                              color: _neonPurple,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Prepare a real anti-inflammatory shake or healthy meal to unlock temporary buffs for clan battles and map conquests.'
                          .tr(),
                      style: const TextStyle(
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
                            label: 'Ingredient 1'.tr(),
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
                                  value: 'Ginger',
                                  child: Text('Ginger (Stamina)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Blueberries',
                                  child: Text('Blueberries (Antiox)'.tr()),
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
                            label: 'Ingredient 2'.tr(),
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
                                  value: 'Turmeric',
                                  child: Text('Turmeric (Shield)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Maca',
                                  child: Text('Maca (Power)'.tr()),
                                ),
                                DropdownMenuItem(
                                  value: 'Cacao',
                                  child: Text('Cacao (Focus)'.tr()),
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
                          (_potionBrewed
                                  ? 'POTION BREWED!'
                                  : 'BREW CLAN POTION')
                              .tr(),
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
