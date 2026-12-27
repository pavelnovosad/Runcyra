import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class SweatSodiumScreen extends StatefulWidget {
  const SweatSodiumScreen({super.key});

  @override
  State<SweatSodiumScreen> createState() => _SweatSodiumScreenState();
}

class _SweatSodiumScreenState extends State<SweatSodiumScreen>
    with SingleTickerProviderStateMixin {
  // Inputs
  double _airTemperatureC = 26.0; // °C (10 to 40)
  double _runningPaceMinKm = 5.0; // min/km (3.5 to 7.0)
  double _relativeHumidity = 55.0; // % (10 to 100) (Point 1)

  // Calculated Metrics
  double _sweatRateLh = 1.15; // L/h
  double _sodiumLossMgh = 920.0; // mg/h
  double _targetOsmolalityMiosm = 224.0; // mOsm/kg
  String _beverageRecommendation = 'HYPOTONICKÝ ROZTOK (LEHKÝ ELEKTROLYT)';

  // Interactive Calibrator (Point 9)
  double _preRunWeightKg = 76.5;
  double _postRunWeightKg = 75.3;
  final double _fluidsIntakeMl = 350.0;
  double _calibratedSweatRate = 0.0;
  bool _isCalibrated = false;

  // Cramp Vulnerability variables (Point 7)
  double _footStrikeGForce = 4.2; // G-force (1.0 to 10.0)
  double _crampVulnerabilityIndex = 25.0; // calculated %

  // Smart Bottle simulation (Point 6)
  bool _isBottleConnected = false;
  int _syncedFlidsMl = 0;

  // Haptic interval calculations (Point 4)
  int _hapticDrinkInterval = 18; // mins

  // Wave animation controller for fluid simulation (pauses when obscured)
  late final AnimationController _waveController;
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  // Clan share state
  bool _statusShared = false;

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
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );

    _recalculateHydrationMetrics(notifyRoot: false);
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
    _waveController.dispose();
    _controlsTick.dispose();
    super.dispose();
  }

  void _recalculateHydrationMetrics({bool notifyRoot = true}) {
    void updateValues() {
      final double temp = _airTemperatureC;
      final double humidity = _relativeHumidity;
      final double speedKmh = 60.0 / _runningPaceMinKm;

      // Sweat rate increases with temperature, speed, and humidity (which blocks evaporative cooling)
      _sweatRateLh =
          (0.32 +
                  (temp - 10) * 0.038 +
                  (speedKmh - 8) * 0.075 +
                  (humidity / 100.0) * 0.22)
              .clamp(0.4, 2.5);

      // Sodium concentration increases with sweating rate and temperature (plasma dilation)
      final double concentrationMgL =
          680.0 + (temp - 15) * 16.0 + (humidity - 50) * 2.0;
      _sodiumLossMgh = _sweatRateLh * concentrationMgL.clamp(500.0, 1500.0);

      // timing recommendation (Point 4)
      // High sweat rate requires drinking every 12 minutes, lower can be 20+ mins
      _hapticDrinkInterval = (22 - (_sweatRateLh * 6)).round().clamp(10, 24);

      // Cramp Vulnerability (Point 7)
      _crampVulnerabilityIndex =
          (_sweatRateLh * 20.0 + _footStrikeGForce * 6.5 + (temp - 15) * 1.5)
              .clamp(5.0, 100.0);

      // Beverage osmolality
      _targetOsmolalityMiosm = (260.0 - _sweatRateLh * 32.0).clamp(
        180.0,
        280.0,
      );

      if (_targetOsmolalityMiosm < 215.0) {
        _beverageRecommendation = 'HYPOTONICKÝ ROZTOK (LEHKÝ ELEKTROLYT)';
      } else if (_targetOsmolalityMiosm < 245.0) {
        _beverageRecommendation = 'STŘEDNÍ HYPOTONIKUM (SACHARIDY + SODÍK)';
      } else {
        _beverageRecommendation = 'IZOTONICKÝ ROZTOK (STANDARDIZOVANÝ)';
      }
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  void _calibrateSweatRate() {
    setState(() {
      final double weightLossGrams =
          (_preRunWeightKg - _postRunWeightKg) * 1000.0;
      // Sweat rate (mL/h) = weight loss (g) + fluids drunk (mL) - urine (assumed 0 here)
      _calibratedSweatRate = weightLossGrams + _fluidsIntakeMl;
      _isCalibrated = true;

      // Adjust the sweat rate calculation multiplier
      _sweatRateLh = _calibratedSweatRate / 1000.0;
      _recalculateHydrationMetrics(notifyRoot: false);
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonCyan,
        content: Text(
          '⚖️ Kalibrace dokončena. Zjištěný potní profil: ${_calibratedSweatRate.toStringAsFixed(0)} mL/hod.',
          style: const TextStyle(
            color: Color(0xFF05070B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _toggleGarminBottle() {
    setState(() {
      _isBottleConnected = !_isBottleConnected;
      if (_isBottleConnected) {
        _syncedFlidsMl = 350;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: _neonCyan,
            content: Text(
              '🍼 Láhev Garmin Smart Bottle spárována. Synchronizováno 350 ml tekutin.',
              style: TextStyle(
                color: Color(0xFF05070B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else {
        _syncedFlidsMl = 0;
      }
    });
  }

  void _shareStatus() {
    setState(() {
      _statusShared = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: _neonPurple,
        content: Text(
          '🌌 Hydratační status odeslán klanovému kouči a nasdílen do cechovního chatu.',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _previewDeficitWarning() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppTheme.shellSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _neonPink),
          ),
          title: Row(
            children: const [
              Icon(Icons.warning_amber_rounded, color: _neonPink),
              SizedBox(width: 8),
              Text(
                'KRITICKÝ DEFICIT SOLI!',
                style: TextStyle(
                  color: AppTheme.shellText,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: const Text(
            'Hladina sodíku v krevní plazmě klesá pod kritických 135 mmol/L (počínající hyponatrémie). Hrozí pokles krevního tlaku a křeče. Okamžitě doplňte 800mg sodíku!',
            style: TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'POTVRDIT PŘIJEM SOLI',
                style: TextStyle(
                  color: AppTheme.blueAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.nutrition,
      hueShift: 0.91,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: const Text(
          'Skener Sodíku & Osmolality',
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
                'SWEAT SODIUM LOSS & OSMOTIC BALANCE'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Vědecký odhad úbytku sodíku na základě klimatu a tempa. Správná osmolalita iontového nápoje zabraňuje poklesu krevního tlaku a vzniku svalových křečí.',
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // Sodium warning alert preview
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) {
                  final bool isExtremeDehydration =
                      _sweatRateLh > 1.3 && _airTemperatureC > 30.0;
                  if (!isExtremeDehydration) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: _neonPink.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _neonPink.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: _neonPink,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'VAROVÁNÍ: RIZIKO HYPONATRÉMIE!',
                                style: TextStyle(
                                  color: _neonPink,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Masivní ztráta soli (${_sodiumLossMgh.toStringAsFixed(0)} mg/h) v kombinaci s vysokou teplotou ohrožuje plasmatický objem. Vyvarujte se pití čisté vody.',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _neonPink.withValues(alpha: 0.2),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: _previewDeficitWarning,
                          child: Text(
                            'SKEN ALARMU'.tr(),
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // 1. Density Wave Card
              _buildGlassmorphicCard(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'HUSTOTA ELEKTROLYTŮ (OSMOLALITA)',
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
                              color: _targetOsmolalityMiosm < 230
                                  ? _neonCyan.withValues(alpha: 0.1)
                                  : _neonGold.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _targetOsmolalityMiosm < 230
                                    ? _neonCyan.withValues(alpha: 0.3)
                                    : _neonGold.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              'OSMOLALITA: {value} mOsm/kg'.trWith({
                                'value': _targetOsmolalityMiosm.toStringAsFixed(
                                  0,
                                ),
                              }),
                              style: TextStyle(
                                color: _targetOsmolalityMiosm < 230
                                    ? _neonCyan
                                    : _neonGold,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Electrolyte Wave Painter
                    SizedBox(
                      height: 160,
                      width: double.infinity,
                      child: Semantics(
                        image: true,
                        label:
                            'Electrolyte osmolality wave chart, target ${_targetOsmolalityMiosm.round()} mOsm/kg',
                        child: ExcludeSemantics(
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _waveController,
                                _controlsTick,
                              ]),
                              builder: (context, _) => CustomPaint(
                                painter: _ElectrolyteWavePainter(
                                  wavePhase:
                                      _waveController.value * math.pi * 2,
                                  osmolality: _targetOsmolalityMiosm,
                                  colorCyan: _neonCyan,
                                  colorPurple: _neonPurple,
                                  colorPink: _neonPink,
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

              // 2. Air Temperature, Pace & Humidity Sliders (Point 1)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text(
                          'ENVIRONMENTÁLNÍ KLIMATICKÝ SKENER',
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Icon(
                          Icons.cloud_sync_rounded,
                          color: _neonCyan,
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Teplota okolního vzduchu (${UnitPreferencesService.instance.temperatureUnit}):',
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                UnitPreferencesService.instance
                                    .formatTemperature(_airTemperatureC),
                                style: const TextStyle(
                                  color: _neonPink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Air temperature',
                            child: AccessibleAdaptiveSlider(
                              label: 'Air temperature',
                              semanticFormatterCallback: (double v) =>
                                  '${v.toStringAsFixed(1)}°',
                              activeColor: _neonPink,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 10.0,
                              max: 40.0,
                              divisions: 30,
                              value: _airTemperatureC,
                              onChanged: (val) {
                                _airTemperatureC = val;
                                _recalculateHydrationMetrics(notifyRoot: false);
                              },
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Relativní vlhkost vzduchu:',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_relativeHumidity.toStringAsFixed(0)} %',
                                style: const TextStyle(
                                  color: _neonPurple,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Relative humidity',
                            child: AccessibleAdaptiveSlider(
                              label: 'Relative humidity',
                              semanticFormatterCallback: (double v) => v <= 1.0
                                  ? '${(v * 100).round()}%'
                                  : '${v.round()}%',
                              activeColor: _neonPurple,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 10.0,
                              max: 100.0,
                              divisions: 90,
                              value: _relativeHumidity,
                              onChanged: (val) {
                                _relativeHumidity = val;
                                _recalculateHydrationMetrics(notifyRoot: false);
                              },
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Plánované tréninkové tempo:',
                                style: TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                UnitPreferencesService.instance
                                    .formatPaceSecondsPerKm(
                                      _runningPaceMinKm * 60.0,
                                    ),
                                style: const TextStyle(
                                  color: _neonCyan,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Semantics(
                            label: 'Planned running pace',
                            child: AccessibleAdaptiveSlider(
                              label: 'Planned running pace',
                              semanticFormatterCallback: (double v) =>
                                  v == v.roundToDouble()
                                  ? '${v.round()}'
                                  : v.toStringAsFixed(1),
                              activeColor: _neonCyan,
                              inactiveColor: Colors.white.withValues(
                                alpha: 0.05,
                              ),
                              min: 3.5,
                              max: 7.0,
                              divisions: 70,
                              value: _runningPaceMinKm,
                              onChanged: (val) {
                                _runningPaceMinKm = val;
                                _recalculateHydrationMetrics(notifyRoot: false);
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

              // 3. FootStrike Shock & Cramp Risk (Point 7)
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
                            'DOPAD SHOCK & PREDIKCE KŘEČÍ',
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            '{value}% RIZIKO'.trWith({
                              'value': _crampVulnerabilityIndex.toStringAsFixed(
                                0,
                              ),
                            }),
                            style: TextStyle(
                              color: _crampVulnerabilityIndex > 50.0
                                  ? _neonPink
                                  : _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Deficit sodíku v kombinaci s vysokou rázovou zátěží nohou (G-Force) způsobuje předčasnou únavu nervosvalových vřetének a svalové spasmy.',
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Rázové zrychlení dopadu (Shoe G-Force):',
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Text(
                            '${_footStrikeGForce.toStringAsFixed(1)} G',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: _neonCyan,
                          thumbColor: _neonCyan,
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                        ),
                        child: Semantics(
                          label: 'Foot strike G-force',
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                '${v.toStringAsFixed(1)} G',
                            value: _footStrikeGForce,
                            min: 1.0,
                            max: 10.0,
                            divisions: 90,
                            onChanged: (val) {
                              _footStrikeGForce = val;
                              _recalculateHydrationMetrics(notifyRoot: false);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4. Drink Haptic Reminder & Smart Bottle Integration (Points 4 & 6)
              _buildGlassmorphicCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'UPOMÍNKA (HAPTIC REMINDER)',
                            style: TextStyle(
                              color: _neonCyan,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ValueListenableBuilder<int>(
                            valueListenable: _controlsTick,
                            builder: (context, _, _) => Text(
                              'Každých $_hapticDrinkInterval minut',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Pijte 150ml k udržení krevního tlaku.',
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
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'GARMIN CHYTRÁ LÁHEV',
                                style: TextStyle(
                                  color: _neonPurple,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Icon(
                                Icons.bluetooth_connected_rounded,
                                color: _isBottleConnected
                                    ? _neonCyan
                                    : _textMuted,
                                size: 10,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _isBottleConnected
                                ? 'Synchronizováno: $_syncedFlidsMl ml'
                                : 'Odpojeno',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isBottleConnected
                                  ? Colors.white10
                                  : _neonPurple.withValues(alpha: 0.15),
                              foregroundColor: _isBottleConnected
                                  ? _textMuted
                                  : _neonPurple,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                            ),
                            onPressed: _toggleGarminBottle,
                            child: Text(
                              _isBottleConnected ? 'ODPOJIT' : 'PŘIPOJIT',
                              style: const TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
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

              // 5. Calculated Indicators grid
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) => Row(
                  children: [
                    Expanded(
                      child: _buildGlassmorphicCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ODHADOVANÝ ÚBYTEK TEKUTIN',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_sweatRateLh.toStringAsFixed(2)} L/h',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Index sweat rate'.tr(),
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
                              'ZTRÁTA SODÍKU (ELEKTROLYTY)',
                              style: TextStyle(
                                color: _textMuted,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${_sodiumLossMgh.toStringAsFixed(0)} mg/h',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Sodíkový deficit svalů',
                              style: TextStyle(color: _neonPink, fontSize: 8),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 6. Interactive Pre/Post Weight Sweat Rate Calibrator (Point 9)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'KALIBRÁTOR POTNÍHO PROFILU (WEIGHT METHOD)',
                          style: TextStyle(
                            color: _textWhite,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        if (_isCalibrated)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _neonCyan.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: _neonCyan, width: 0.5),
                            ),
                            child: const Text(
                              'KALIBROVÁNO',
                              style: TextStyle(
                                color: _neonCyan,
                                fontSize: 7,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Zadejte hmotnost před a po 60minutovém tréninku pro přesné zjištění individuální hustoty potu.',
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Váha před (${UnitPreferencesService.instance.weightUnit}):',
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 9,
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Decrease {label}'.trWith({
                                      'label': 'Pre-run weight'.tr(),
                                    }),
                                    icon: const Icon(
                                      Icons.remove,
                                      size: 12,
                                      color: _textMuted,
                                    ),
                                    onPressed: () =>
                                        setState(() => _preRunWeightKg -= 0.1),
                                  ),
                                  Text(
                                    UnitPreferencesService.instance
                                        .weightInPreferredUnit(_preRunWeightKg)
                                        .toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Increase {label}'.trWith({
                                      'label': 'Pre-run weight'.tr(),
                                    }),
                                    icon: const Icon(
                                      Icons.add,
                                      size: 12,
                                      color: _textMuted,
                                    ),
                                    onPressed: () =>
                                        setState(() => _preRunWeightKg += 0.1),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Váha po (${UnitPreferencesService.instance.weightUnit}):',
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontSize: 9,
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Decrease {label}'.trWith({
                                      'label': 'Post-run weight'.tr(),
                                    }),
                                    icon: const Icon(
                                      Icons.remove,
                                      size: 12,
                                      color: _textMuted,
                                    ),
                                    onPressed: () =>
                                        setState(() => _postRunWeightKg -= 0.1),
                                  ),
                                  Text(
                                    UnitPreferencesService.instance
                                        .weightInPreferredUnit(_postRunWeightKg)
                                        .toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Increase {label}'.trWith({
                                      'label': 'Post-run weight'.tr(),
                                    }),
                                    icon: const Icon(
                                      Icons.add,
                                      size: 12,
                                      color: _textMuted,
                                    ),
                                    onPressed: () =>
                                        setState(() => _postRunWeightKg += 0.1),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Center(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _neonCyan.withValues(alpha: 0.15),
                          foregroundColor: _neonCyan,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: _calibrateSweatRate,
                        child: Text(
                          'CALIBRATE SWEAT RATE'.tr(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 7. Heat Adaptation profile (Point 5)
              _buildGlassmorphicCard(
                child: ExpansionTile(
                  iconColor: _neonCyan,
                  collapsedIconColor: _textMuted,
                  tilePadding: EdgeInsets.zero,
                  title: Row(
                    children: const [
                      Icon(
                        Icons.thermostat_rounded,
                        color: _neonCyan,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'TENDENCE ADAPTACE NA TEPLO (5-DENNÍ PROFIL)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  children: [
                    const SizedBox(height: 12),
                    const Text(
                      'Se zvyšující se adaptací na horko tělesné buňky zadržují ionty a pot se stává více zředěným, což chrání tělo před solným deficitem.',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white10, width: 0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Semantics(
                        role: SemanticsRole.table,
                        container: true,
                        explicitChildNodes: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildAdaptationRow(
                              cells: [
                                Text(
                                  'Den adaptace'.tr(),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'Hustota potu'.tr(),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  'Pocení L/h',
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                              isHeader: true,
                              isLastRow: false,
                            ),
                            _buildAdaptationRow(
                              cells: [
                                Text(
                                  'Den 1'.tr(),
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                                const Text(
                                  '980 mg Na/L',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                                const Text(
                                  '1.05 L/h',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                              isHeader: false,
                              isLastRow: false,
                            ),
                            _buildAdaptationRow(
                              cells: [
                                Text(
                                  'Den 3'.tr(),
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                                const Text(
                                  '810 mg Na/L',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                                const Text(
                                  '1.15 L/h',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                              isHeader: false,
                              isLastRow: false,
                            ),
                            _buildAdaptationRow(
                              cells: [
                                Text(
                                  'Den 5 (Dnes)'.tr(),
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  '710 mg Na/L',
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  '1.25 L/h',
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                              isHeader: false,
                              isLastRow: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 8. Custom Recovery Food recommendations (Point 8)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.restaurant_menu_rounded,
                          color: _neonGold,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'DOPORUČENÉ REGENERAČNÍ POTRAVINY',
                          style: TextStyle(
                            color: _neonGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sodíková deplece vyvolává buněčný deficit. K rychlému zotavení po tréninku zařaďte potraviny bohaté na draslík a hořčík k nastolení rovnováhy:',
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 10,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        _buildFoodBadge('🥑 Avokádo', 'Draslík / Hořčík'),
                        const SizedBox(width: 6),
                        _buildFoodBadge('🥥 Kokos. voda', 'Přírodní ionty'),
                        const SizedBox(width: 6),
                        _buildFoodBadge('🍌 Banán', 'Sacharidy + K'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 9. Detailed biochemical recommendation
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.science_rounded, color: _neonCyan, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'BIOCHEMICKÉ DOPORUČENÍ (CZ)',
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
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DOPORUČENÝ NÁPOJ: $_beverageRecommendation',
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _sweatRateLh > 1.2
                                ? 'Extrémní pocení detekováno! Běh v teplotě ${UnitPreferencesService.instance.formatTemperature(_airTemperatureC)} vyžaduje rychlou gastrickou evakuaci vody. Krevní plazma ztrácí sodík rychlostí ${_sodiumLossMgh.toStringAsFixed(0)} mg za hodinu. Pití čisté vody je nebezpečné a může vyvolat diluční hyponatrémii (otok mozkových buněk). Doporučujeme hypotonický nápoj o osmolalitě ${_targetOsmolalityMiosm.toStringAsFixed(0)} mOsm/kg obsahující 700 - 900 mg sodíku na litr a maximálně 3-4 % sacharidů (maltodextrin). To zajistí maximální transport přes sodíkovo-glukózový kotransportér SGLT1 v tenkém střevě bez žaludečních křečí.'
                                : 'Standardní potní profil. Ztráta sodíku dosahuje mírných ${_sodiumLossMgh.toStringAsFixed(0)} mg/h. Pro udržení osmotického tlaku a svalových kontrakcí postačí klasický izotonický roztok s koncentrací sodíku okolo 400 - 500 mg/L. Dbejte na průběžné doplňování tekutin v malých doušcích každých 15 minut.',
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
                ),
              ),
              const SizedBox(height: 20),

              // Share Hydration Status & Save (Point 10)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _neonPurple,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                ),
                onPressed: _shareStatus,
                icon: const Icon(Icons.share_rounded),
                label: Text(
                  _statusShared
                      ? 'STATUS SDÍLEN DO CECHU'
                      : 'SDÍLET DEHYDRATACI DO CECHU',
                  style: const TextStyle(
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
      radius: 24,
      glow: _neonCyan.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildAdaptationRow({
    required List<Widget> cells,
    required bool isHeader,
    required bool isLastRow,
  }) {
    const borderSide = BorderSide(color: Colors.white10, width: 0.5);
    return Semantics(
      role: SemanticsRole.row,
      container: true,
      explicitChildNodes: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                child: Semantics(
                  role: isHeader
                      ? SemanticsRole.columnHeader
                      : SemanticsRole.cell,
                  container: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        right: i < cells.length - 1
                            ? borderSide
                            : BorderSide.none,
                        bottom: isLastRow ? BorderSide.none : borderSide,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: cells[i],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodBadge(String name, String detail) {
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
              name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: const TextStyle(color: _textMuted, fontSize: 8),
            ),
          ],
        ),
      ),
    );
  }
}

class _ElectrolyteWavePainter extends CustomPainter {
  final double wavePhase;
  final double osmolality;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorPink;

  _ElectrolyteWavePainter({
    required this.wavePhase,
    required this.osmolality,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw background fluid level
    final Path wavePath1 = Path();
    wavePath1.moveTo(0, height * 0.6);

    for (double x = 0; x <= width; x++) {
      final double waveY =
          height * 0.65 + 12.0 * math.sin(x * 0.015 + wavePhase);
      wavePath1.lineTo(x, waveY);
    }
    wavePath1.lineTo(width, height);
    wavePath1.lineTo(0, height);
    wavePath1.close();

    final wavePaint1 = Paint()
      ..color = colorCyan.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    canvas.drawPath(wavePath1, wavePaint1);

    // Draw foreground wave
    final Path wavePath2 = Path();
    wavePath2.moveTo(0, height * 0.7);

    for (double x = 0; x <= width; x++) {
      final double waveY =
          height * 0.7 + 10.0 * math.sin(x * 0.02 - wavePhase * 1.2);
      wavePath2.lineTo(x, waveY);
    }
    wavePath2.lineTo(width, height);
    wavePath2.lineTo(0, height);
    wavePath2.close();

    final wavePaint2 = Paint()
      ..color = colorCyan.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    canvas.drawPath(wavePath2, wavePaint2);

    // Draw glowing ions (Sodium Na+ and Chloride Cl-) in the fluid
    final int ionCount = (osmolality / 12.0).toInt().clamp(10, 30);
    final math.Random random = math.Random(42);

    for (int i = 0; i < ionCount; i++) {
      final double x = random.nextDouble() * width;
      // Keep ions inside the fluid zone
      final double yBase = height * 0.75 + random.nextDouble() * (height * 0.2);
      final double floatOffset = 4.0 * math.sin(wavePhase * 2.0 + i);
      final Offset ionOffset = Offset(x, yBase + floatOffset);

      final isSodium = i % 2 == 0;
      final ionPaint = Paint()
        ..color = isSodium
            ? colorPink.withValues(alpha: 0.7)
            : colorPurple.withValues(alpha: 0.7)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(ionOffset, 3.0, ionPaint);

      // Draw outer glowing halo (layered non-blurred fills avoid GPU blur)
      final haloColor = isSodium ? colorPink : colorPurple;
      final glowOuterPaint = Paint()
        ..color = haloColor.withValues(alpha: 0.08)
        ..style = PaintingStyle.fill;
      final glowInnerPaint = Paint()
        ..color = haloColor.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(ionOffset, 9.0, glowOuterPaint);
      canvas.drawCircle(ionOffset, 6.0, glowInnerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ElectrolyteWavePainter oldDelegate) =>
      oldDelegate.wavePhase != wavePhase ||
      oldDelegate.osmolality != osmolality ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPurple != colorPurple ||
      oldDelegate.colorPink != colorPink;
}
