import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';

class CgmGlucoseScreen extends StatefulWidget {
  const CgmGlucoseScreen({super.key});

  @override
  State<CgmGlucoseScreen> createState() => _CgmGlucoseScreenState();
}

class _CgmGlucoseScreenState extends State<CgmGlucoseScreen>
    with TickerProviderStateMixin {
  // Simulator State
  bool _isStreaming = true;
  double _glucoseValue = 104.0; // mg/dL
  String _trendDirection = 'STEADY'; // 'STEADY' | 'RISING' | 'FALLING'
  Timer? _simulationTimer;

  // History list for the graph
  final List<double> _glucoseHistory = [98, 102, 105, 108, 112, 109, 104];

  late AnimationController _alertBlinkController;
  late AnimationController _graphAnimController;

  // Interactive GI Distress State (Point 71)
  double _gForceShakes = 3.5; // 1.0 to 10.0 scale (running impact)
  double _dehydrationFraction = 0.20; // 0.0 to 1.0
  String _lastMealSelection = 'LIGHT'; // 'HEAVY' | 'LIGHT' | 'SNACK'
  double _giDistressIndex = 18.0; // calculated %

  // Carb Absorption Rate Calculator State (Point 72)
  double _hourlyCarbIntake = 60.0; // g/hour
  double _maltoFructRatio = 2.0; // e.g. 2:1 is 2.0, 1:0.8 is 1.25
  double _estimatedAbsorbed = 54.0; // g/hour

  // Gastric Emptying Countdown Timer (Point 73)
  int _emptyTimeRemaining = 8100; // 2 hours 15 mins in seconds
  final ValueNotifier<int> _glucoseTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _emptyTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _glycogenTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _giTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _carbTick = ValueNotifier<int>(0);
  Timer? _emptyTimer;
  bool _emptyTimerRunning = true;

  // Gut Training Protocol State (Point 74)
  int _gutTrainingWeek = 3;
  double _gutWeeklyTarget = 75.0; // g/hr
  final List<bool> _gutWeekChecklist = [true, true, false, false];

  // Post-Run 30min Glycogen Window Timer (Point 75)
  int _glycogenWindowRemaining = 1800; // 30 minutes in seconds
  Timer? _glycogenTimer;

  // Osmolarity Calculator State (Point 77)
  double _carbGrams = 30.0; // g of carbs in gel
  double _waterMl = 250.0; // ml of water
  double _calculatedOsmolarity = 280.0; // mOsmol/L
  String _tonicity = 'ISOTONIC';

  // FODMAP Checklist State (Point 78)
  bool _fodmapLactose = false;
  bool _fodmapFructose = false;
  bool _fodmapGluten = false;
  bool _fodmapLegumes = false;

  // Guild Feast State (Point 80)
  bool _feastJoined = false;
  int _feastContributors = 11;
  double _guildCarbBonus = 1.15; // +15% glycogen synthesis speed

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF); // Apple Blue
  static const Color _neonPurple = Color(0xFFBF5AF2); // Apple Purple
  static const Color _neonGold = Color(0xFFFF9F0A); // Apple Amber
  static const Color _neonRed = Color(0xFFFF453A); // Apple Red
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _alertBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _graphAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _startGlucoseStreaming();
    _startGastricTimer();
    _startGlycogenTimer();
    _calculateGiDistress();
    _calculateCarbAbsorption();
    _calculateOsmolarity();
  }

  bool _didInitGraphMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitGraphMotion) {
      _didInitGraphMotion = true;
      if (AppMotion.reduced(context)) {
        _graphAnimController.value = 1.0;
      } else {
        _graphAnimController.forward();
      }
    }
    _syncBlinkAnimation();
  }

  void _syncBlinkAnimation() {
    if (!mounted) return;
    if (AppMotion.reduced(context) ||
        AppMotion.pauseLiveUpdates.value ||
        !_isStreaming) {
      _alertBlinkController.stop();
    } else if (!_alertBlinkController.isAnimating) {
      _alertBlinkController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    _emptyTimer?.cancel();
    _glycogenTimer?.cancel();
    _glucoseTick.dispose();
    _emptyTick.dispose();
    _glycogenTick.dispose();
    _giTick.dispose();
    _carbTick.dispose();
    _alertBlinkController.dispose();
    _graphAnimController.dispose();
    super.dispose();
  }

  void _startGlucoseStreaming() {
    final rand = math.Random();
    _simulationTimer = Timer.periodic(const Duration(milliseconds: 1500), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_isStreaming ||
          AppMotion.pauseLiveUpdates.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }

      // Simulating glucose level fluctuation with insulin response
      final double change = (rand.nextDouble() * 5.5) - 2.9;
      _glucoseValue = (_glucoseValue + change).clamp(55.0, 195.0);

      if (change < -0.8) {
        _trendDirection = 'FALLING';
      } else if (change > 0.8) {
        _trendDirection = 'RISING';
      } else {
        _trendDirection = 'STEADY';
      }

      // Add to history
      _glucoseHistory.add(_glucoseValue);
      if (_glucoseHistory.length > 15) {
        _glucoseHistory.removeAt(0);
      }
      _glucoseTick.value++;
    });
  }

  void _computeGiDistress() {
    double mealBase = 10.0;
    if (_lastMealSelection == 'HEAVY') {
      mealBase = 50.0;
    } else if (_lastMealSelection == 'LIGHT') {
      mealBase = 25.0;
    }

    _giDistressIndex =
        (mealBase + _gForceShakes * 4.0 + _dehydrationFraction * 35.0).clamp(
          5.0,
          100.0,
        );
  }

  void _calculateGiDistress() {
    setState(_computeGiDistress);
  }

  void _computeCarbAbsorption() {
    // SGLT1 (glucose/maltodextrin) has a limit around 60g/hr
    // GLUT5 (fructose) has a limit around 30g/hr
    // Max absolute absorption is 90g/hr unless trained.
    final double totalIn = _hourlyCarbIntake;
    // Resolve ratio into proportions
    final double maltoPortion =
        totalIn * (_maltoFructRatio / (_maltoFructRatio + 1));
    final double fructPortion = totalIn * (1 / (_maltoFructRatio + 1));

    // Limit SGLT1 capacity (60g/hr max)
    final double absorbedSglt = math.min(maltoPortion, 60.0);
    // Limit GLUT5 capacity (30g/hr max)
    final double absorbedGlut = math.min(fructPortion, 30.0);

    _estimatedAbsorbed = absorbedSglt + absorbedGlut;
  }

  void _calculateCarbAbsorption() {
    setState(_computeCarbAbsorption);
  }

  void _calculateOsmolarity() {
    setState(() {
      // Hypertonic (>330 mOsm/L), Isotonic (270-330 mOsm/L), Hypotonic (<270 mOsm/L)
      // Basic estimate of osmolarity from carbs per ml
      if (_waterMl <= 0) {
        _calculatedOsmolarity = 999.0;
        _tonicity = 'HYPERTONIC';
        return;
      }

      _calculatedOsmolarity = (_carbGrams * 1000 * 2.8) / _waterMl;

      if (_calculatedOsmolarity > 330.0) {
        _tonicity = 'HYPERTONIC (RETAINS WATER IN STOMACH)';
      } else if (_calculatedOsmolarity >= 270.0) {
        _tonicity = 'ISOTONIC (FAST ABSORPTION)';
      } else {
        _tonicity = 'HYPOTONIC (RAPID HYDRATION)';
      }
    });
  }

  void _startGastricTimer() {
    _emptyTimer?.cancel();
    _emptyTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (AppMotion.pauseLiveUpdates.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (_emptyTimerRunning && _emptyTimeRemaining > 0) {
        _emptyTimeRemaining--;
        _emptyTick.value++;
      }
    });
  }

  void _startGlycogenTimer() {
    _glycogenTimer?.cancel();
    _glycogenTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (AppMotion.pauseLiveUpdates.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (_glycogenWindowRemaining > 0) {
        _glycogenWindowRemaining--;
        _glycogenTick.value++;
      }
    });
  }

  void _triggerFuelingSimulation() {
    setState(() {
      _glucoseValue = 138.0;
      _trendDirection = 'RISING';
      _glucoseHistory.add(_glucoseValue);
      _glucoseHistory.add(_glucoseValue + 4.0);
      // reset window countdown
      _glycogenWindowRemaining = 1800;
    });

    _calculateCarbAbsorption();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonCyan,
        content: Text(
          'Carbs absorbed! Glucose is rising and muscle glycogen is replenishing.'
              .tr(),
          style: TextStyle(
            color: Color(0xFF05070B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _joinFeast() {
    setState(() {
      _feastJoined = true;
      _feastContributors++;
      _guildCarbBonus = 1.15 + (_feastContributors - 11) * 0.01;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _neonGold,
        content: Text(
          'Guild Feast activated. Glycogen synthesis rate boosted by 15%!'.tr(),
          style: TextStyle(
            color: Color(0xFF05070B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  String _formatSeconds(int totalSecs) {
    final int hours = totalSecs ~/ 3600;
    final int mins = (totalSecs % 3600) ~/ 60;
    final int secs = totalSecs % 60;

    if (hours > 0) {
      return '${hours}h ${mins}m ${secs}s';
    }
    return '${mins}m ${secs}s';
  }

  IconData _getTrendIcon() {
    switch (_trendDirection) {
      case 'RISING':
        return Icons.trending_up_rounded;
      case 'FALLING':
        return Icons.trending_down_rounded;
      case 'STEADY':
      default:
        return Icons.trending_flat_rounded;
    }
  }

  Color _getTrendColor() {
    switch (_trendDirection) {
      case 'RISING':
        return _neonCyan;
      case 'FALLING':
        return _neonRed;
      case 'STEADY':
      default:
        return _neonGold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDepleted = _glucoseValue < 80.0;

    return AppSectionScaffold(
      variant: AppBackgroundVariant.nutrition,
      hueShift: 0.55,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'CGM Metabolic Pacing'.tr(),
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
          tooltip: _isStreaming
              ? 'Pause live stream'.tr(context)
              : 'Resume live stream'.tr(context),
          icon: Icon(
            _isStreaming ? Icons.sensors_rounded : Icons.sensors_off_rounded,
            color: _isStreaming ? _neonCyan : _textMuted,
          ),
          onPressed: () {
            setState(() {
              _isStreaming = !_isStreaming;
            });
            _syncBlinkAnimation();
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
              // Header description
              Text(
                'LIVE CGM GLUCOSE STREAM (DEXCOM LINK)'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track glycemic status in real time. Sensors monitor glycogen depletion, gastric emptying, and GI risk.'
                    .tr(),
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),

              // 1. Critical Glycogen Depletion Alert
              if (isDepleted)
                AnimatedBuilder(
                  animation: _alertBlinkController,
                  builder: (context, child) {
                    final double blinkVal = _alertBlinkController.value;
                    return CyraCard(
                      radius: 24,
                      glow: _neonRed.withValues(alpha: 0.2 + blinkVal * 0.4),
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: _neonRed,
                            size: 32,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'WARNING: GLYCOGEN DEPLETION!'.tr(),
                                  style: TextStyle(
                                    color: _neonRed,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Muscle glycogen stores are critically low. Risk of sudden pace drop. Recommend 40 g carbohydrates.'
                                      .tr(),
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 11,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

              // 2. Glucose Live Metric Ring card
              ValueListenableBuilder<int>(
                valueListenable: _glucoseTick,
                builder: (context, _, _) {
                  final liveDepleted = _glucoseValue < 80.0;
                  return _buildGlassmorphicCard(
                    child: Row(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 100,
                              height: 100,
                              child: CircularProgressIndicator(
                                value: (_glucoseValue / 200.0).clamp(0.0, 1.0),
                                semanticsLabel: 'Progress'.tr(),
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.04,
                                ),
                                color: liveDepleted ? _neonRed : _neonCyan,
                                strokeWidth: 10,
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _glucoseValue.toStringAsFixed(0),
                                  style:
                                      AppType.metricLarge(
                                        color: Colors.white,
                                      ).copyWith(
                                        shadows: [
                                          Shadow(
                                            color: liveDepleted
                                                ? _neonRed
                                                : _neonCyan,
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                ),
                                const Text(
                                  'mg/dL',
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'TREND GLYKEMIE'.tr(),
                                    style: TextStyle(
                                      color: _getTrendColor(),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    _getTrendIcon(),
                                    color: _getTrendColor(),
                                    size: 16,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                liveDepleted
                                    ? 'Blood sugar is low. Glycemic curve shows signs of depletion.'
                                          .tr()
                                    : 'Glucose corridor is stable. Metabolic fueling is optimal.'
                                          .tr(),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 11,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Live Switch indicators
                              Row(
                                children: [
                                  _buildMiniBadge(
                                    label: 'FAT BURN'.tr(),
                                    active: _glucoseValue < 110.0,
                                    color: _neonCyan,
                                  ),
                                  const SizedBox(width: 8),
                                  _buildMiniBadge(
                                    label: 'SACHARIDY',
                                    active: _glucoseValue >= 110.0,
                                    color: _neonPurple,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 3. GI Distress Risk Index (Point 71) & Intestinal Permeability (Point 76)
              _buildGlassmorphicCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _giTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GI DISTRESS RISK INDEX'.tr(),
                        style: TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Estimates cramp and GI permeability risk from impact load, dehydration, and your previous meal.'
                            .tr(),
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Sliders for interactive calculation
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Impact intensity (G-Force):'.tr(),
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Text(
                            '${_gForceShakes.toStringAsFixed(1)} G',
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
                          label: 'Mechanical shake G-force',
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                '${v.toStringAsFixed(1)} G',
                            value: _gForceShakes,
                            min: 1.0,
                            max: 10.0,
                            divisions: 90,
                            onChanged: (val) {
                              _gForceShakes = val;
                              _computeGiDistress();
                              _giTick.value++;
                            },
                          ),
                        ),
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Body dehydration:'.tr(),
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Text(
                            '${(_dehydrationFraction * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: _neonRed,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: _neonRed,
                          thumbColor: _neonRed,
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                        ),
                        child: Semantics(
                          label: 'Dehydration fraction',
                          child: Slider(
                            semanticFormatterCallback: (double v) => v <= 1.0
                                ? '${(v * 100).round()}%'
                                : '${v.round()}%',
                            value: _dehydrationFraction,
                            min: 0.0,
                            max: 0.8,
                            divisions: 80,
                            onChanged: (val) {
                              _dehydrationFraction = val;
                              _computeGiDistress();
                              _giTick.value++;
                            },
                          ),
                        ),
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Previous meal type:'.tr(),
                            style: TextStyle(color: _textMuted, fontSize: 11),
                          ),
                          Row(
                            children: [
                              _buildChoiceChip('SNACK', 'SNACK'),
                              const SizedBox(width: 4),
                              _buildChoiceChip('LIGHT', 'LIGHT'),
                              const SizedBox(width: 4),
                              _buildChoiceChip('HEAVY', 'HEAVY'),
                            ],
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10, height: 24),

                      // Show GI Distress Index
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'GI distress risk:'.tr(),
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_giDistressIndex.toStringAsFixed(0)}%',
                            style: TextStyle(
                              color: _giDistressIndex > 60.0
                                  ? _neonRed
                                  : (_giDistressIndex > 35.0
                                        ? _neonGold
                                        : _neonCyan),
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Intestinal Permeability Warning (Point 76)
                      if (_dehydrationFraction > 0.4 && _gForceShakes > 6.0)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _neonRed.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _neonRed.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: _neonRed,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'WARNING: GI ischemia risk! Long run combined with dehydration and impact threatens digestion. Slow down and hydrate with electrolytes.'
                                      .tr(),
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 10,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4. Carbohydrate Absorption & Osmolarity Calculator (Points 72 & 77)
              _buildGlassmorphicCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _carbTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CARBOHYDRATE ABSORPTION & OSMOLARITA'.tr(),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Calculate SGLT1 (glucose) and GLUT5 (fructose) transporter capacity for optimal absorption without gastric distress.'
                            .tr(),
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 16),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Target carb intake:'.tr(),
                            style: TextStyle(color: _textWhite, fontSize: 11),
                          ),
                          Text(
                            '${_hourlyCarbIntake.toStringAsFixed(0)} g/hod',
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
                          thumbColor: _neonCyan,
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                        ),
                        child: Semantics(
                          label: 'Hourly carbohydrate intake',
                          child: Slider(
                            semanticFormatterCallback: (double v) =>
                                v == v.roundToDouble()
                                ? '${v.round()}'
                                : v.toStringAsFixed(1),
                            value: _hourlyCarbIntake,
                            min: 20.0,
                            max: 120.0,
                            divisions: 100,
                            onChanged: (val) {
                              _hourlyCarbIntake = val;
                              _computeCarbAbsorption();
                              _carbTick.value++;
                            },
                          ),
                        ),
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Glucose : Fructose ratio:'.tr(),
                            style: TextStyle(color: _textWhite, fontSize: 11),
                          ),
                          Text(
                            _maltoFructRatio == 2.0
                                ? '2:1 (SGLT1 Saturation)'
                                : '1:0.8 (Optimal Dual Path)',
                            style: const TextStyle(
                              color: _neonPurple,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _maltoFructRatio == 2.0
                                  ? _neonPurple.withValues(alpha: 0.2)
                                  : Colors.white10,
                              foregroundColor: _maltoFructRatio == 2.0
                                  ? _neonPurple
                                  : _textMuted,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              setState(() => _maltoFructRatio = 2.0);
                              _calculateCarbAbsorption();
                            },
                            child: Text(
                              'RATIO 2 : 1'.tr(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _maltoFructRatio == 1.25
                                  ? _neonPurple.withValues(alpha: 0.2)
                                  : Colors.white10,
                              foregroundColor: _maltoFructRatio == 1.25
                                  ? _neonPurple
                                  : _textMuted,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              setState(() => _maltoFructRatio = 1.25);
                              _calculateCarbAbsorption();
                            },
                            child: Text(
                              'RATIO 1 : 0.8'.tr(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Absorbed output
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Absorbable amount (Max):'.tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${_estimatedAbsorbed.toStringAsFixed(0)} g/hod',
                              style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_hourlyCarbIntake > 90.0 &&
                          _estimatedAbsorbed < _hourlyCarbIntake)
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            'Caution! You exceeded max SGLT1/GLUT5 transport capacity. Excess carbs may cause GI cramping.'
                                .tr(),
                            style: TextStyle(
                              color: _neonRed.withValues(alpha: 0.95),
                              fontSize: 10,
                              height: 1.3,
                            ),
                          ),
                        ),

                      const Divider(color: Colors.white10, height: 24),

                      // Osmolarity Calculator block (Point 77)
                      Row(
                        children: [
                          Text(
                            'Drink osmolarity:'.tr(),
                            style: TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${_calculatedOsmolarity.toStringAsFixed(0)} mOsmol/L',
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Carbohydrate grams:'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: 'Decrease {label}'.trWith({
                                        'label': 'Carbohydrates'.tr(),
                                      }),
                                      icon: const Icon(
                                        Icons.remove,
                                        size: 14,
                                        color: _textMuted,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _carbGrams = math.max(
                                            10.0,
                                            _carbGrams - 5.0,
                                          ),
                                        );
                                        _calculateOsmolarity();
                                      },
                                    ),
                                    Text(
                                      '${_carbGrams.toStringAsFixed(0)}g',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Increase {label}'.trWith({
                                        'label': 'Carbohydrates'.tr(),
                                      }),
                                      icon: const Icon(
                                        Icons.add,
                                        size: 14,
                                        color: _textMuted,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _carbGrams = math.min(
                                            100.0,
                                            _carbGrams + 5.0,
                                          ),
                                        );
                                        _calculateOsmolarity();
                                      },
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
                                  'Voda (ml):'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      tooltip: 'Decrease {label}'.trWith({
                                        'label': 'Water'.tr(),
                                      }),
                                      icon: const Icon(
                                        Icons.remove,
                                        size: 14,
                                        color: _textMuted,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _waterMl = math.max(
                                            100.0,
                                            _waterMl - 50.0,
                                          ),
                                        );
                                        _calculateOsmolarity();
                                      },
                                    ),
                                    Text(
                                      '${_waterMl.toStringAsFixed(0)}ml',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Increase {label}'.trWith({
                                        'label': 'Water'.tr(),
                                      }),
                                      icon: const Icon(
                                        Icons.add,
                                        size: 14,
                                        color: _textMuted,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _waterMl = math.min(
                                            1000.0,
                                            _waterMl + 50.0,
                                          ),
                                        );
                                        _calculateOsmolarity();
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tonicity: {value}'.trWith({'value': _tonicity.tr()}),
                        style: TextStyle(
                          color: _calculatedOsmolarity > 330.0
                              ? _neonRed
                              : _neonCyan,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 5. Gastric Emptying & Glycogen Window Timers (Points 73 & 75)
              _buildGlassmorphicCard(
                child: Row(
                  children: [
                    // Gastric Emptying
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _emptyTimerRunning = !_emptyTimerRunning;
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'GASTRIC DIGESTION'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  _emptyTimerRunning
                                      ? Icons.pause_circle_filled_rounded
                                      : Icons.play_circle_filled_rounded,
                                  color: _neonCyan,
                                  size: 11,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ValueListenableBuilder<int>(
                              valueListenable: _emptyTick,
                              builder: (context, _, _) => Text(
                                _emptyTimeRemaining > 0
                                    ? _formatSeconds(_emptyTimeRemaining)
                                    : 'DIGESTED'.tr(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _emptyTimerRunning
                                  ? 'Counting down. Tap to pause.'.tr()
                                  : 'Paused. Tap to resume.'.tr(),
                              style: const TextStyle(
                                color: _textMuted,
                                fontSize: 8,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const VerticalDivider(color: Colors.white10, width: 20),
                    // Glycogen Window
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ANABOLIC CARB WINDOW'.tr(),
                            style: TextStyle(
                              color: _neonGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ValueListenableBuilder<int>(
                            valueListenable: _glycogenTick,
                            builder: (context, _, _) => Text(
                              _glycogenWindowRemaining > 0
                                  ? _formatSeconds(_glycogenWindowRemaining)
                                  : 'CLOSED'.tr(),
                              style: TextStyle(
                                color: _glycogenWindowRemaining > 0
                                    ? _neonGold
                                    : _neonRed,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Optimal 30-min post-run window for 3:1 glycogen recovery.'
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
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 6. Gut Training Protocol (Point 74)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.fitness_center_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'GUT TRAINING PROTOCOL'.tr(),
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
                      'Progressively train your gut for higher carb intake. Ultra-distance target is up to 90 g/h.'
                          .tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Selector for Training Week
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Current training week:'.tr(),
                          style: TextStyle(color: _textWhite, fontSize: 11),
                        ),
                        Semantics(
                          label: 'Current training week'.tr(),
                          child: DropdownButton<int>(
                            dropdownColor: const Color(0xFF141722),
                            value: _gutTrainingWeek,
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _gutTrainingWeek = val;
                                  _gutWeeklyTarget = val == 1
                                      ? 60.0
                                      : (val == 3 ? 75.0 : 90.0);
                                });
                              }
                            },
                            items: [
                              DropdownMenuItem(
                                value: 1,
                                child: Text('Week 1-2 (Target 60 g/h)'.tr()),
                              ),
                              DropdownMenuItem(
                                value: 3,
                                child: Text('Week 3-4 (Target 75 g/h)'.tr()),
                              ),
                              DropdownMenuItem(
                                value: 6,
                                child: Text('Week 5-6+ (Target 90 g/h)'.tr()),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Checklist for this week
                    Text(
                      'Gut adaptation tasks this week:'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildChecklistItem(
                      0,
                      'Increase fluid intake during 90-min+ runs by 150 ml.'
                          .tr(),
                    ),
                    _buildChecklistItem(
                      1,
                      'Add a fructose gel twice weekly to train GLUT5.'.tr(),
                    ),
                    _buildChecklistItem(
                      2,
                      'Test the full dose of {target} g/h during a tempo run.'
                          .trWith({'target': _gutWeeklyTarget}),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 7. Pre-Race FODMAP Check & Hypoglycemic Crash (Points 78 & 79)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.restaurant_rounded,
                          color: _neonGold,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'PRE-RACE DIET & REACTIVE HYPOGLYCEMIA'.tr(),
                          style: const TextStyle(
                            color: _neonGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Flag foods that cause bloating and avoid them 48 h before racing. Avoid simple sugars 15–45 min pre-start to prevent reactive drops.'
                          .tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'FODMAP trigger foods:'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              _buildFodmapCheckbox(
                                'Laktoza',
                                _fodmapLactose,
                                (val) => setState(
                                  () => _fodmapLactose = val ?? false,
                                ),
                              ),
                              _buildFodmapCheckbox(
                                'Fruktoza',
                                _fodmapFructose,
                                (val) => setState(
                                  () => _fodmapFructose = val ?? false,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              _buildFodmapCheckbox(
                                'Lepek (Gluten)',
                                _fodmapGluten,
                                (val) => setState(
                                  () => _fodmapGluten = val ?? false,
                                ),
                              ),
                              _buildFodmapCheckbox(
                                'Legumes',
                                _fodmapLegumes,
                                (val) => setState(
                                  () => _fodmapLegumes = val ?? false,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // Hypoglycemic crash alert
                    const Divider(color: Colors.white10, height: 20),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _neonRed.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _neonRed.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.trending_down_rounded,
                            color: _neonRed,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'REACTIVE HYPOGLYCEMIC DROP'.tr(),
                                  style: const TextStyle(
                                    color: _neonRed,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Taking a gel 30 min pre-start spikes insulin and drops blood sugar once running starts. Fuel either 60+ min before or within 5 min of starting.'
                                      .tr(),
                                  style: TextStyle(
                                    color: _textWhite,
                                    fontSize: 10,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 8. Glucose History Graph Card
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GLUCOSE TREND (LAST 6 HOURS)'.tr(),
                      style: TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 150,
                        color: Colors.black.withValues(alpha: 0.4),
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: Listenable.merge([
                              _graphAnimController,
                              _glucoseTick,
                            ]),
                            builder: (context, child) {
                              return Semantics(
                                image: true,
                                label:
                                    'CGM glucose trend chart: ${_glucoseValue.toStringAsFixed(0)} mg/dL over the last 6 hours',
                                child: CustomPaint(
                                  painter: _GlucoseGraphPainter(
                                    history: _glucoseHistory,
                                    progress: _graphAnimController.value,
                                    colorCyan: _neonCyan,
                                    colorRed: _neonRed,
                                    isDepleted: _glucoseValue < 80.0,
                                  ),
                                  child: Container(),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '-6 hod'.tr(),
                          style: TextStyle(color: _textMuted, fontSize: 9),
                        ),
                        Text(
                          '-3 hod'.tr(),
                          style: TextStyle(color: _textMuted, fontSize: 9),
                        ),
                        Text(
                          'RUNNING NOW'.tr(),
                          style: TextStyle(
                            color: _neonCyan,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 9. Cechovní Hostina (Point 80)
              _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.dining_rounded,
                              color: _neonPurple,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'GUILD FEAST (CARBO-LOADING)'.tr(),
                              style: const TextStyle(
                                color: _neonPurple,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        if (_feastJoined)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _neonGold.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: _neonGold, width: 0.5),
                            ),
                            child: Text(
                              'ACTIVE FEAST BONUS'.tr(),
                              style: TextStyle(
                                color: _neonGold,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Plan pre-race carb loading with your guild. Each contributor boosts glycogen storage rate and eases CNS fatigue.'
                          .tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.3,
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
                                'Active guild contributors: {count}'.trWith({
                                  'count': _feastContributors,
                                }),
                                style: const TextStyle(
                                  color: _textWhite,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Glycogen synthesis bonus: +{pct}%'.trWith({
                                  'pct': ((_guildCarbBonus - 1.0) * 100)
                                      .toStringAsFixed(0),
                                }),
                                style: const TextStyle(
                                  color: _neonPurple,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _feastJoined
                                ? Colors.white10
                                : _neonPurple,
                            foregroundColor: _feastJoined
                                ? _textMuted
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: _feastJoined ? null : _joinFeast,
                          child: Text(
                            _feastJoined
                                ? 'ALREADY JOINED'.tr()
                                : 'CONTRIBUTE TO FEAST'.tr(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Fueling Simulation Trigger Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _neonCyan,
                  foregroundColor: const Color(0xFF05070B),
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 8,
                ),
                onPressed: _triggerFuelingSimulation,
                icon: const Icon(Icons.flash_on_rounded),
                label: Text(
                  'LOG 40 G CARBS'.tr(),
                  style: TextStyle(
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

  Widget _buildMiniBadge({
    required String label,
    required bool active,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active
            ? color.withValues(alpha: 0.15)
            : Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: active ? color.withValues(alpha: 0.4) : Colors.white10,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? color : _textMuted,
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildChoiceChip(String label, String code) {
    final bool active = _lastMealSelection == code;
    return InkWell(
      onTap: () {
        setState(() {
          _lastMealSelection = code;
          _calculateGiDistress();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? _neonCyan.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.02),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? _neonCyan : Colors.white10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? _neonCyan : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildFodmapCheckbox(
    String label,
    bool value,
    ValueChanged<bool?> onChanged,
  ) {
    return Theme(
      data: ThemeData.dark().copyWith(
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? _neonGold
                : Colors.transparent,
          ),
        ),
      ),
      child: CheckboxListTile(
        title: Text(
          label,
          style: const TextStyle(color: _textWhite, fontSize: 10),
        ),
        value: value,
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildChecklistItem(int index, String label) {
    final bool checked = _gutWeekChecklist[index];
    return CheckboxListTile(
      title: Text(
        label,
        style: TextStyle(
          color: checked ? _textMuted : _textWhite,
          fontSize: 10,
          decoration: checked ? TextDecoration.lineThrough : null,
        ),
      ),
      value: checked,
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      onChanged: (val) {
        setState(() {
          _gutWeekChecklist[index] = val ?? false;
        });
      },
    );
  }
}

class _GlucoseGraphPainter extends CustomPainter {
  final List<double> history;
  final double progress;
  final Color colorCyan;
  final Color colorRed;
  final bool isDepleted;

  _GlucoseGraphPainter({
    required this.history,
    required this.progress,
    required this.colorCyan,
    required this.colorRed,
    required this.isDepleted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) return;

    final width = size.width;
    final height = size.height;

    // Draw reference lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw horizontal grid lines representing key values
    final double yLow = height * 0.75; // Low sugar boundary
    final double yHigh = height * 0.25; // High sugar boundary

    canvas.drawLine(Offset(0, yLow), Offset(width, yLow), gridPaint);
    canvas.drawLine(Offset(0, yHigh), Offset(width, yHigh), gridPaint);

    final lowLabelPaint = Paint()
      ..color = colorRed.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, yLow), Offset(width, yLow), lowLabelPaint);

    // Plot values
    final path = Path();
    final step = width / (history.length - 1);

    // Low value: 60 mg/dL maps to height * 0.9
    // High value: 180 mg/dL maps to height * 0.1
    double mapValueToY(double val) {
      final double normalized = ((val - 60.0) / 120.0).clamp(0.0, 1.0);
      return height * (0.9 - 0.8 * normalized);
    }

    path.moveTo(0, mapValueToY(history[0]));

    for (int i = 1; i < history.length * progress; i++) {
      final double x = i * step;
      final double y = mapValueToY(history[i]);
      path.lineTo(x, y);
    }

    final activeColor = isDepleted ? colorRed : colorCyan;

    final linePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final glowOuterPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;

    final glowInnerPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, glowOuterPaint);
    canvas.drawPath(path, glowInnerPaint);
    canvas.drawPath(path, linePaint);

    // Draw a pulsing dot at the last point
    if (progress >= 0.95 && history.isNotEmpty) {
      final double lastX = (history.length - 1) * step;
      final double lastY = mapValueToY(history.last);

      final dotPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(lastX, lastY),
        11.0,
        Paint()..color = activeColor.withValues(alpha: 0.18),
      );
      canvas.drawCircle(
        Offset(lastX, lastY),
        7.5,
        Paint()..color = activeColor.withValues(alpha: 0.38),
      );
      canvas.drawCircle(Offset(lastX, lastY), 4.0, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GlucoseGraphPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorRed != colorRed ||
        oldDelegate.isDepleted != isDepleted ||
        oldDelegate.history.length != history.length ||
        (history.isNotEmpty && oldDelegate.history.last != history.last);
  }
}
