import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../localization/app_strings.dart';
import '../../models/race_pacing_fuel_models.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../services/training/race_pacing_strategizer_service.dart';
import '../../widgets/common/accessible_chart_scope.dart';
import '../training/activity_recording_screen.dart';
import '../nutrition/race_fueling_strategy_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_route_title.dart';
import '../../widgets/cyra/semantic_heading.dart';

class TacticalRacePacingScreen extends StatefulWidget {
  final RaceRoutePreset? initialPreset;
  final Duration? initialTargetTime;

  const TacticalRacePacingScreen({
    super.key,
    this.initialPreset,
    this.initialTargetTime,
  });

  @override
  State<TacticalRacePacingScreen> createState() =>
      _TacticalRacePacingScreenState();
}

class _TacticalRacePacingScreenState extends State<TacticalRacePacingScreen> {
  static const Color _bgDark = Colors.black;
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _cardSubtle = Color(0xFF1E1E22);
  static const Color _brandOrange = Color(0xFFFF5E3A);
  static const Color _accentSky = Color(0xFF38BDF8);
  static const Color _accentGold = Color(0xFFFFD60A);
  static const Color _accentGreen = Color(0xFF30D158);
  static const Color _accentAmber = Color(0xFFFF9F0A);
  static const Color _accentRed = Color(0xFFFF453A);

  final RacePacingStrategizerService _strategizer =
      const RacePacingStrategizerService();

  late List<RaceRoutePreset> _presets;
  late RaceRoutePreset _selectedPreset;

  RacePacingStrategyType _strategy = RacePacingStrategyType.negativeSplit;
  late int _targetMinutes;
  int? _inspectedKm; // Selected km on scrubber

  final ValueNotifier<int> _targetTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _scrubTick = ValueNotifier<int>(0);
  RaceRoutePreset? _cachedPlanPreset;
  RacePacingStrategyType? _cachedPlanStrategy;
  int? _cachedPlanTargetMinutes;
  bool? _cachedPlanIsImperial;
  List<double> _cachedElevDeltas = const <double>[];
  late RacePacingPlan _cachedPlan;
  late RaceEnergyMatrix _cachedEnergy;

  @override
  void initState() {
    super.initState();
    _presets = RaceRoutePreset.defaultPresets;
    _selectedPreset = widget.initialPreset ?? _presets.first;

    if (widget.initialTargetTime != null) {
      _targetMinutes = widget.initialTargetTime!.inMinutes;
    } else {
      // Default to realistic time for selected preset:
      // Half marathon ~ 1h 45m (105 min), Marathon ~ 3h 30m (210 min), 10K ~ 45 min, 5K ~ 21 min
      _targetMinutes = _getDefaultTargetMinutes(_selectedPreset.distanceKm);
    }
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _ensurePlanComputed();
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _targetTick.dispose();
    _scrubTick.dispose();
    super.dispose();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) {
      _inspectedKm = null;
      _ensurePlanComputed();
      setState(() {});
    }
  }

  void _ensurePlanComputed() {
    final isImperial = UnitPreferencesService.instance.isImperial;
    if (_cachedPlanPreset == _selectedPreset &&
        _cachedPlanStrategy == _strategy &&
        _cachedPlanTargetMinutes == _targetMinutes &&
        _cachedPlanIsImperial == isImperial) {
      return;
    }
    final targetDuration = Duration(minutes: _targetMinutes);
    if (_cachedPlanPreset != _selectedPreset) {
      final profile = _selectedPreset.elevationProfileM;
      final deltas = <double>[];
      for (int i = 0; i < profile.length - 1; i++) {
        deltas.add(profile[i + 1] - profile[i]);
      }
      _cachedElevDeltas = deltas;
    }
    _cachedPlan = _strategizer.generatePlan(
      raceDistanceKm: _selectedPreset.distanceKm,
      targetTime: targetDuration,
      strategy: _strategy,
      elevationDeltaPerKm: _cachedElevDeltas,
      isImperial: isImperial,
    );
    _cachedEnergy = RaceEnergyMatrix.calculate(
      raceDistanceKm: _selectedPreset.distanceKm,
      targetTime: targetDuration,
      runnerWeightKg: 70.0,
    );
    _cachedPlanPreset = _selectedPreset;
    _cachedPlanStrategy = _strategy;
    _cachedPlanTargetMinutes = _targetMinutes;
    _cachedPlanIsImperial = isImperial;
  }

  int _getDefaultTargetMinutes(double distanceKm) {
    if (distanceKm >= 40.0) return 210; // 3:30 marathon
    if (distanceKm >= 20.0) return 105; // 1:45 half marathon
    if (distanceKm >= 9.0) return 46; // 46 min 10K
    return 21; // 21 min 5K
  }

  void _onPresetChanged(RaceRoutePreset preset) {
    HapticService.selection();
    setState(() {
      _selectedPreset = preset;
      _targetMinutes = _getDefaultTargetMinutes(preset.distanceKm);
      _inspectedKm = null;
      _ensurePlanComputed();
    });
  }

  @override
  Widget build(BuildContext context) {
    _ensurePlanComputed();
    final profile = _selectedPreset.elevationProfileM;

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back'.tr(),
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _brandOrange.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _brandOrange.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.flag_rounded, color: _brandOrange, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'PACING STRATEGIZER',
                    style: TextStyle(
                      color: _brandOrange,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                headingLevel: 1,
                child: Text(
                  'Tactical Race Plan'.tr(context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Race Fueling Plan & Hydration'.tr(context),
            icon: const Icon(Icons.bolt_rounded, color: Color(0xFFFF9F0A)),
            onPressed: () {
              HapticService.selection();
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/race_fueling_strategy_screen',
                  title: 'Race Fueling Strategy',
                  builder: (_) => RaceFuelingStrategyScreen(
                    distanceKm: _selectedPreset.distanceKm,
                    targetDuration: Duration(minutes: _targetMinutes),
                    raceName: _selectedPreset.name,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Race Route Preset Selector
              _buildPresetSelector(),

              const SizedBox(height: 16),

              // 2. Target Time & Pacing Configuration Card
              ValueListenableBuilder<int>(
                valueListenable: _targetTick,
                builder: (context, _, _) => _buildTargetConfigCard(
                  _targetMinutes.toDouble() / _selectedPreset.distanceKm,
                ),
              ),

              const SizedBox(height: 16),

              // 3. Strategy Type Segmented Selector
              _buildStrategySelector(),

              const SizedBox(height: 16),

              // 4. Interactive Elevation Profile with Scrubbing
              AnimatedBuilder(
                animation: Listenable.merge([_targetTick, _scrubTick]),
                builder: (context, _) {
                  _ensurePlanComputed();
                  final inspectedSplit =
                      _inspectedKm != null &&
                          _inspectedKm! <= _cachedPlan.splits.length
                      ? _cachedPlan.splits[_inspectedKm! - 1]
                      : null;
                  return _buildElevationProfileCard(
                    profile,
                    _cachedPlan,
                    inspectedSplit,
                  );
                },
              ),

              const SizedBox(height: 16),

              // 5-8. Energy, Fueling, Splits & Start Button
              ValueListenableBuilder<int>(
                valueListenable: _targetTick,
                builder: (context, _, _) {
                  _ensurePlanComputed();
                  final plan = _cachedPlan;
                  final energy = _cachedEnergy;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 5. Energetická Matrice & Glykogenová Křivka
                      _buildEnergyMatrixCard(energy),

                      const SizedBox(height: 16),

                      // 6. Fueling Timetable
                      if (energy.fuelingSchedule.isNotEmpty) ...[
                        _buildFuelingScheduleCard(energy),
                        const SizedBox(height: 16),
                      ],

                      // 7. Kilometer Splits Table
                      _buildSplitsTableCard(plan),

                      const SizedBox(height: 24),

                      // 8. Launch Workout with this Pacing Blueprint CTA
                      _buildStartRaceButton(plan),
                    ],
                  );
                },
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetSelector() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            for (var index = 0; index < _presets.length; index++) ...[
              if (index > 0) const SizedBox(width: 8),
              Builder(
                builder: (context) {
                  final preset = _presets[index];
                  final isSelected = preset.id == _selectedPreset.id;

                  return ChoiceChip(
                    label: Text(
                      '${preset.name} (${UnitPreferencesService.instance.formatDistance(preset.distanceKm, decimals: 1)})',
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: isSelected
                            ? FontWeight.w900
                            : FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: _brandOrange,
                    backgroundColor: _cardSubtle,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isSelected
                            ? _brandOrange
                            : Colors.white.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    onSelected: (_) => _onPresetChanged(preset),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTargetConfigCard(double avgPaceMinKm) {
    final hours = _targetMinutes ~/ 60;
    final mins = _targetMinutes % 60;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TARGET RACE TIME'.tr(context),
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hours > 0 ? '$hours h $mins min' : '$mins min',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _cardSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'AVERAGE PACE'.tr(),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      UnitPreferencesService.instance.formatPaceSecondsPerKm(
                        avgPaceMinKm * 60,
                      ),
                      style: const TextStyle(
                        color: _brandOrange,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Interactive target slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: _brandOrange,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.08),
              thumbColor: _brandOrange,
              overlayColor: _brandOrange.withValues(alpha: 0.2),
              trackHeight: 4,
            ),
            child: Semantics(
              label: 'Target finish time',
              child: Slider(
                semanticFormatterCallback: (double v) => '${v.round()} min',
                value: _targetMinutes.toDouble(),
                min: math
                    .max(12.0, (_selectedPreset.distanceKm * 2.8))
                    .toDouble(),
                max: math
                    .min(360.0, (_selectedPreset.distanceKm * 8.5))
                    .toDouble(),
                divisions: 80,
                onChanged: (val) {
                  final next = val.round();
                  if (_targetMinutes == next) return;
                  _targetMinutes = next;
                  _ensurePlanComputed();
                  _targetTick.value++;
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStrategySelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Semantics(
        role: SemanticsRole.radioGroup,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: [
            _buildStrategyTab(
              label: 'Negative Split'.tr(context),
              type: RacePacingStrategyType.negativeSplit,
              tooltip: 'Conservative start, fast finish (-2.5%)'.tr(context),
            ),
            _buildStrategyTab(
              label: 'Even Pace'.tr(context),
              type: RacePacingStrategyType.evenPacing,
              tooltip: 'Steady pace throughout the course'.tr(context),
            ),
            _buildStrategyTab(
              label: 'By Profile'.tr(context),
              type: RacePacingStrategyType.gradeAdjusted,
              tooltip: 'Adjusted pace for climbs and descents'.tr(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStrategyTab({
    required String label,
    required RacePacingStrategyType type,
    required String tooltip,
  }) {
    final isSelected = _strategy == type;

    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: Semantics(
          button: false,
          selected: isSelected,
          checked: isSelected,
          inMutuallyExclusiveGroup: true,
          child: InkWell(
            onTap: () {
              HapticService.selection();
              setState(() => _strategy = type);
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? _brandOrange.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? _brandOrange : Colors.transparent,
                  width: 0.8,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? _brandOrange : Colors.white60,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildElevationProfileCard(
    List<double> profile,
    RacePacingPlan plan,
    RaceSplitTarget? inspectedSplit,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.terrain_rounded,
                    color: _brandOrange,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  SemanticHeading(
                    level: 2,
                    child: Text(
                      'COURSE ELEVATION PROFILE'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '+${_selectedPreset.totalElevationGainM.round()} m / -${_selectedPreset.totalElevationLossM.round()} m',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Custom Drawn Elevation Chart
          AccessibleChartScope(
            label: 'Race elevation profile',
            itemCount: plan.splits.length,
            activeIndex: _inspectedKm != null
                ? (_inspectedKm! - 1).clamp(0, plan.splits.length - 1)
                : null,
            stepSize: 1,
            borderRadius: 12,
            valueBuilder: (index) {
              final split = plan.splits[index];
              final distLabel = UnitPreferencesService.instance.isImperial
                  ? '${UnitPreferencesService.instance.distanceUnit} ${(index + 1)}'
                  : 'km ${index + 1}';
              return '$distLabel, ${split.formattedPace}';
            },
            onIndexChanged: (index) {
              final next = (index + 1).clamp(1, plan.splits.length);
              if (_inspectedKm != next) {
                HapticService.selection();
                _inspectedKm = next;
                _scrubTick.value++;
              }
            },
            onClear: () {
              if (_inspectedKm != null) {
                _inspectedKm = null;
                _scrubTick.value++;
              }
            },
            child: GestureDetector(
              onHorizontalDragUpdate: (details) {
                final box = context.findRenderObject() as RenderBox?;
                if (box == null) return;
                final width = box.size.width - 68;
                final fraction = (details.localPosition.dx / width).clamp(
                  0.0,
                  1.0,
                );
                final km = (fraction * _selectedPreset.distanceKm)
                    .round()
                    .clamp(1, plan.splits.length);
                if (_inspectedKm != km) {
                  HapticService.selection();
                  _inspectedKm = km;
                  _scrubTick.value++;
                }
              },
              onTapUp: (details) {
                final box = context.findRenderObject() as RenderBox?;
                if (box == null) return;
                final width = box.size.width - 68;
                final fraction = (details.localPosition.dx / width).clamp(
                  0.0,
                  1.0,
                );
                final km = (fraction * _selectedPreset.distanceKm)
                    .round()
                    .clamp(1, plan.splits.length);
                HapticService.selection();
                _inspectedKm = km;
                _scrubTick.value++;
              },
              child: SizedBox(
                height: 110,
                width: double.infinity,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _RaceElevationProfilePainter(
                      elevationPoints: profile,
                      selectedIndex: _inspectedKm != null
                          ? _inspectedKm! - 1
                          : null,
                      lineColor: _brandOrange,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Scrubber Information Pill
          if (inspectedSplit != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _cardSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _brandOrange.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${UnitPreferencesService.instance.isImperial ? 'MI' : 'KM'} ${inspectedSplit.kmNumber}: ${inspectedSplit.formattedPace}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '${inspectedSplit.targetPowerWatts} W • ${inspectedSplit.formattedCumulativeTime}',
                    style: const TextStyle(
                      color: _brandOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  if (inspectedSplit.fuelingCue != null)
                    Semantics(
                      label: 'Fueling reminder'.tr(),
                      excludeSemantics: true,
                      child: const Text('🥤', style: TextStyle(fontSize: 13)),
                    ),
                ],
              ),
            ),
          ] else ...[
            Center(
              child: Text(
                'Swipe finger across the graph to inspect route kilometers'
                    .tr(),
                style: TextStyle(
                  color: SovereignColors.textMuted,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEnergyMatrixCard(RaceEnergyMatrix energy) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: _accentGold, size: 18),
                  const SizedBox(width: 8),
                  SemanticHeading(
                    level: 2,
                    child: Text(
                      'ENERGY MATRIX & GLYCOGEN'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (energy.isWallRiskDetected ? _accentRed : _accentGreen)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  energy.isWallRiskDetected
                      ? 'WATCH THE WALL'.tr()
                      : 'STABLE FUEL'.tr(),
                  style: TextStyle(
                    color: energy.isWallRiskDetected
                        ? _accentRed
                        : _accentGreen,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildMetricCell(
                'Calories burned',
                '${energy.totalCaloriesKcal.round()} kcal',
                _accentGold,
              ),
              _buildMetricCell(
                'Carbohydrates',
                '${energy.totalCarbsBurnedGrams.round()} g',
                _accentSky,
              ),
              _buildMetricCell(
                'Hourly expenditure',
                '${energy.carbBurnRatePerHour.round()} g/h',
                _brandOrange,
              ),
              _buildMetricCell(
                'Fluid loss',
                '${(energy.totalFluidLossMl / 1000).toStringAsFixed(1)} l',
                _accentAmber,
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Glycogen consumption context bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (energy.totalCarbsBurnedGrams / 450.0).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: SovereignColors.progressTrack,
              valueColor: AlwaysStoppedAnimation<Color>(
                energy.isWallRiskDetected ? _accentRed : _accentGreen,
              ),
              semanticsLabel: 'Glycogen reserve',
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Liver and muscle glycogen reserve (~450 g)'.tr(context),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 10,
                ),
              ),
              Text(
                '{pct}% depleted'.trWith({
                  'pct':
                      '${((energy.totalCarbsBurnedGrams / 450.0) * 100).round()}',
                }),
                style: TextStyle(
                  color: energy.isWallRiskDetected
                      ? _accentRed
                      : Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFuelingScheduleCard(RaceEnergyMatrix energy) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lunch_dining_rounded,
                color: _brandOrange,
                size: 18,
              ),
              const SizedBox(width: 8),
              SemanticHeading(
                level: 2,
                child: Text(
                  'ENERGY GEL SCHEDULE'.tr(context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < energy.fuelingSchedule.length; i++) ...[
                if (i > 0)
                  Divider(
                    color: Colors.white.withValues(alpha: 0.06),
                    height: 16,
                  ),
                Builder(
                  builder: (context) {
                    final station = energy.fuelingSchedule[i];
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _cardSubtle,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _brandOrange.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            UnitPreferencesService.instance.isImperial
                                ? '${UnitPreferencesService.instance.distanceInPreferredUnit(station.km.toDouble()).toStringAsFixed(1)}mi'
                                : '${station.km}k',
                            style: const TextStyle(
                              color: _brandOrange,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    station.gelType,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${station.estimatedTime.inHours > 0 ? '${station.estimatedTime.inHours}h ' : ''}${station.estimatedTime.inMinutes.remainder(60)}m',
                                    style: const TextStyle(
                                      color: _brandOrange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                station.tacticalNote,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          CyraFocusableTap(
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/race_fueling_strategy_screen',
                  title: 'Race Fueling Strategy',
                  builder: (_) => RaceFuelingStrategyScreen(
                    distanceKm: _selectedPreset.distanceKm,
                    targetDuration: Duration(minutes: _targetMinutes),
                    raceName: _selectedPreset.name,
                  ),
                ),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF9F0A).withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFFF9F0A),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Open full fueling & hydration plan'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFFFF9F0A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Color(0xFFFF9F0A),
                    size: 10,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitsTableCard(RacePacingPlan plan) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'KILOMETER SPLITS & ZONES'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                '{count} splits'.trWith({'count': '${plan.splits.length}'}),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Splits list
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < plan.splits.length; i++) ...[
                if (i > 0)
                  Divider(
                    color: Colors.white.withValues(alpha: 0.06),
                    height: 10,
                  ),
                Builder(
                  builder: (context) {
                    final split = plan.splits[i];
                    final zoneColor = switch (split.targetHeartRateZone) {
                      1 => const Color(0xFF8E8E93),
                      2 => _accentSky,
                      3 => _accentGreen,
                      4 => _accentAmber,
                      _ => _accentRed,
                    };

                    return Row(
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            '${split.kmNumber}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: zoneColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Z${split.targetHeartRateZone}',
                            style: TextStyle(
                              color: zoneColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          split.formattedPace,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${split.targetPowerWatts} W',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 11,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          split.formattedCumulativeTime,
                          style: const TextStyle(
                            color: _brandOrange,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          CyraFocusableTap(
            onTap: () {
              HapticService.selection();
              Navigator.push(
                context,
                cyraPageRoute(
                  routeName: '/race_fueling_strategy_screen',
                  title: 'Race Fueling Strategy',
                  builder: (_) => RaceFuelingStrategyScreen(
                    distanceKm: _selectedPreset.distanceKm,
                    targetDuration: Duration(minutes: _targetMinutes),
                    raceName: _selectedPreset.name,
                  ),
                ),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFF9F0A).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF9F0A).withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFFF9F0A),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Open full fueling & hydration plan'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFFFF9F0A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Color(0xFFFF9F0A),
                    size: 10,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartRaceButton(RacePacingPlan plan) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () {
          HapticService.success();
          Navigator.push(
            context,
            cyraPageRoute(
              routeName: '/activity_recording_screen',
              title: 'Activity Recording',
              builder: (_) => ActivityRecordingScreen(
                initialTargetPace: plan.averagePaceSecondsPerKm,
              ),
            ),
          );
        },
        icon: const Icon(Icons.rocket_launch_rounded, size: 20),
        label: Text('START RACE WITH THIS PACER'.tr(context)),
        style: ElevatedButton.styleFrom(
          backgroundColor: _brandOrange,
          foregroundColor: AppTheme.onSurfaceForBackground(_brandOrange),
          iconColor: AppTheme.onSurfaceForBackground(_brandOrange),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: 0.5,
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Widget _buildMetricCell(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: _cardSubtle,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.06),
            width: 0.8,
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 13,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label.tr(),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 9.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom painter rendering the neon ribbon elevation profile
class _RaceElevationProfilePainter extends CustomPainter {
  final List<double> elevationPoints;
  final int? selectedIndex;
  final Color lineColor;

  const _RaceElevationProfilePainter({
    required this.elevationPoints,
    required this.selectedIndex,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (elevationPoints.length < 2) return;

    final minElev = elevationPoints.reduce(math.min);
    final maxElev = elevationPoints.reduce(math.max);
    final elevRange = math.max(10.0, maxElev - minElev);

    final path = Path();
    final fillPath = Path();

    final stepX = size.width / (elevationPoints.length - 1);

    for (int i = 0; i < elevationPoints.length; i++) {
      final x = i * stepX;
      final normalized = (elevationPoints[i] - minElev) / elevRange;
      final y = size.height - (normalized * (size.height * 0.75)) - 10;

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    // Fill gradient
    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, size.height), [
        lineColor.withValues(alpha: 0.35),
        lineColor.withValues(alpha: 0.0),
      ])
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    // Line stroke
    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, strokePaint);

    // Highlight selected index dot
    if (selectedIndex != null && selectedIndex! < elevationPoints.length) {
      final selX = selectedIndex! * stepX;
      final selNorm = (elevationPoints[selectedIndex!] - minElev) / elevRange;
      final selY = size.height - (selNorm * (size.height * 0.75)) - 10;

      canvas.drawLine(
        Offset(selX, 0),
        Offset(selX, size.height),
        Paint()
          ..color = Colors.white24
          ..strokeWidth = 1.0,
      );

      canvas.drawCircle(Offset(selX, selY), 6.0, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(selX, selY), 4.0, Paint()..color = lineColor);
    }
  }

  @override
  bool shouldRepaint(covariant _RaceElevationProfilePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.elevationPoints != elevationPoints;
  }
}
