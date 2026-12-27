import 'dart:async';
import 'package:flutter/material.dart';

import '../../models/aero_wind_radar_models.dart';
import '../../models/race_pacing_fuel_models.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/weather/wind_vector_compass_painter.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../theme/app_motion.dart';

class AeroWindRadarScreen extends StatefulWidget {
  final RaceRoutePreset? initialPreset;
  final bool autoAnimateRadar;

  const AeroWindRadarScreen({
    super.key,
    this.initialPreset,
    this.autoAnimateRadar = true,
  });

  @override
  State<AeroWindRadarScreen> createState() => _AeroWindRadarScreenState();
}

class _AeroWindRadarScreenState extends State<AeroWindRadarScreen>
    with SingleTickerProviderStateMixin {
  // Apple HIG & Figma UI3 Dark Palette
  static const Color _bgDark = Colors.black;
  static const Color _cardBg = AppTheme.primaryLightGray;
  static const Color _cardBgAlt = Color(0xFF1E1E22);
  static const Color _neonCyan = Color(0xFF38BDF8);
  static const Color _neonSky = Color(0xFF38BDF8);
  static const Color _neonGold = Color(0xFFFFD60A);
  static const Color _neonGreen = Color(0xFF30D158);
  static const Color _neonAmber = Color(0xFFFF9F0A);
  static const Color _neonRed = Color(0xFFFF453A);

  late List<RaceRoutePreset> _presets;
  late RaceRoutePreset _selectedPreset;

  // Weather & Simulation State
  double _windSpeedMps = 5.2; // ~18.7 km/h moderate wind
  late final ValueNotifier<double> _windSpeedDraft = ValueNotifier<double>(
    _windSpeedMps,
  );
  double _windDirectionDeg = 315.0; // NW wind common in Czechia
  late final ValueNotifier<double> _windDirectionDraft = ValueNotifier<double>(
    _windDirectionDeg,
  );
  double _temperatureC = 16.0;
  bool _isGustActive = false;

  // Athlete Aero Profile
  double _athleteCdA = 0.24; // Standard road running drag area
  double _athleteWeightKg = 70.0;
  late final ValueNotifier<double> _athleteWeightDraft = ValueNotifier<double>(
    _athleteWeightKg,
  );
  bool _showAdvancedPhysics = false;

  // Active kilometer inspection
  int? _selectedKm;
  final ValueNotifier<int> _selectedKmTick = ValueNotifier<int>(0);

  // AI Insights filter: 'all', 'headwind', 'drafting', 'tailwind'
  String _selectedAiFilter = 'all';

  // Radar animation controller for sweep beam
  late AnimationController _sweepController;

  // Course auto-tour playback
  Timer? _tourTimer;
  bool _isTourPlaying = false;

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitsChanged,
    );
    _presets = RaceRoutePreset.defaultPresets;
    _selectedPreset = widget.initialPreset ?? _presets.first;

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isRunningInTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('Test');
    if (AppMotion.reduced(context) ||
        !widget.autoAnimateRadar ||
        isRunningInTest) {
      _sweepController.stop();
    } else if (!_sweepController.isAnimating) {
      _sweepController.repeat();
    }
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitsChanged,
    );
    _tourTimer?.cancel();
    _selectedKmTick.dispose();
    _windSpeedDraft.dispose();
    _windDirectionDraft.dispose();
    _athleteWeightDraft.dispose();
    _sweepController.dispose();
    super.dispose();
  }

  void _onPresetChanged(RaceRoutePreset preset) {
    HapticService.selection();
    _stopTour();
    setState(() {
      _selectedPreset = preset;
      _selectedKm = null;
    });
  }

  void _applyWeatherPreset(WeatherSimulationPreset preset) {
    HapticService.medium();
    setState(() {
      _windSpeedMps = preset.windSpeedMps;
      _windSpeedDraft.value = preset.windSpeedMps;
      _windDirectionDeg = preset.windDirectionDegrees;
      _windDirectionDraft.value = preset.windDirectionDegrees;
      _temperatureC = preset.temperatureC;
    });
  }

  void _toggleTour() {
    HapticService.light();
    if (_isTourPlaying) {
      _stopTour();
    } else {
      _startTour();
    }
  }

  void _startTour() {
    final totalKm = _selectedPreset.distanceKm.ceil();
    setState(() {
      _isTourPlaying = true;
      _selectedKm ??= 1;
    });

    _tourTimer?.cancel();
    _tourTimer = Timer.periodic(const Duration(milliseconds: 1400), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final route = ModalRoute.of(context);
      if ((route != null && !route.isCurrent) ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      final nextKm = (_selectedKm ?? 1) + 1;
      _selectedKm = nextKm > totalKm ? 1 : nextKm;
      _selectedKmTick.value++;
      HapticService.selection();
    });
  }

  void _stopTour() {
    _tourTimer?.cancel();
    _tourTimer = null;
    if (_isTourPlaying) {
      setState(() => _isTourPlaying = false);
    }
  }

  Duration _getDefaultTargetDuration(double distanceKm) {
    if (distanceKm >= 40.0) return const Duration(hours: 3, minutes: 30);
    if (distanceKm >= 20.0) return const Duration(hours: 1, minutes: 40);
    if (distanceKm >= 9.0) return const Duration(minutes: 45);
    return const Duration(minutes: 21);
  }

  AeroCourseAnalysis? _cachedAnalysis;
  String? _cachedAnalysisKey;

  AeroCourseAnalysis _getOrComputeAnalysis(WindWeatherConditions conditions) {
    final key =
        '${_selectedPreset.id}|${conditions.windSpeedMps}|${conditions.windDirectionDegrees}|${conditions.temperatureCelsius}|$_athleteCdA|$_athleteWeightKg';
    if (_cachedAnalysis != null && _cachedAnalysisKey == key) {
      return _cachedAnalysis!;
    }
    final targetTime = _getDefaultTargetDuration(_selectedPreset.distanceKm);
    final computed = AeroCourseAnalysis.evaluate(
      preset: _selectedPreset,
      conditions: conditions,
      targetTime: targetTime,
      athleteCdA: _athleteCdA,
      athleteWeightKg: _athleteWeightKg,
    );
    _cachedAnalysis = computed;
    _cachedAnalysisKey = key;
    return computed;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveWindSpeed = _isGustActive
        ? _windSpeedMps * 1.35
        : _windSpeedMps;

    final conditions = WindWeatherConditions(
      windSpeedMps: effectiveWindSpeed,
      windDirectionDegrees: _windDirectionDeg,
      gustSpeedMps: effectiveWindSpeed * 1.45,
      temperatureCelsius: _temperatureC,
      barometricPressureHpa: 1013.25,
      relativeHumidityPercent: 62.0,
    );

    final analysis = _getOrComputeAnalysis(conditions);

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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _neonGold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _neonGold.withValues(alpha: 0.4)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.air_rounded, color: _neonGold, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'AERO RADAR',
                    style: TextStyle(
                      color: _neonGold,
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
                  'Course Wind Aero-Vector'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: (_isTourPlaying ? 'Pause course tour' : 'Play course tour')
                .tr(),
            icon: Icon(
              _isTourPlaying
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_outline_rounded,
              color: _isTourPlaying ? _neonGreen : Colors.white70,
              size: 24,
            ),
            onPressed: _toggleTour,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Race Route Preset Selector
              _buildPresetSelector(),

              const SizedBox(height: 16),

              // 2. Net Aerodynamic Impact Hero Summary
              _buildNetAeroSummaryCard(analysis),

              const SizedBox(height: 16),

              // 3. 360° Aero-Compass & Wind Vector Rose
              ValueListenableBuilder<int>(
                valueListenable: _selectedKmTick,
                builder: (context, _, _) {
                  final activeSegment =
                      _selectedKm != null &&
                          _selectedKm! <= analysis.segments.length
                      ? analysis.segments[_selectedKm! - 1]
                      : analysis.segments.first;
                  return _buildAeroCompassCard(conditions, activeSegment);
                },
              ),

              const SizedBox(height: 16),

              // 4. Interactive Course Scrubber & Wind Impact Bar
              ValueListenableBuilder<int>(
                valueListenable: _selectedKmTick,
                builder: (context, _, _) => _buildCourseScrubber(analysis),
              ),

              const SizedBox(height: 16),

              // 5. AI Tactical Aero Strategist Directives
              _buildAiTacticalCoPilotCard(analysis),

              const SizedBox(height: 16),

              // 6. Live Weather Condition & Physics Lab Sliders
              _buildWeatherConfigCard(conditions),

              const SizedBox(height: 16),

              // 7. Pack Drafting Benefit & Aero-Watts Card
              _buildDraftingCard(analysis),

              const SizedBox(height: 16),

              // 8. Kilometer-by-Kilometer Aero Timeline
              ValueListenableBuilder<int>(
                valueListenable: _selectedKmTick,
                builder: (context, _, _) => _buildKilometerTimeline(analysis),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetSelector() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final p = _presets[i];
          final isSelected = p.id == _selectedPreset.id;

          return ChoiceChip(
            label: Text(
              '${p.name} (${UnitPreferencesService.instance.formatDistance(p.distanceKm, decimals: 1)})',
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white70,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                fontSize: 11.5,
              ),
            ),
            selected: isSelected,
            selectedColor: _neonCyan,
            backgroundColor: _cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isSelected
                    ? _neonCyan
                    : Colors.white.withValues(alpha: 0.08),
              ),
            ),
            onSelected: (_) => _onPresetChanged(p),
          );
        },
      ),
    );
  }

  Widget _buildNetAeroSummaryCard(AeroCourseAnalysis analysis) {
    final netSec = analysis.totalNetTimePenaltySeconds;
    final isPenalty = netSec > 0;
    final accentColor = isPenalty ? _neonRed : _neonGreen;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardBg, accentColor.withValues(alpha: 0.08)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'NET WIND TIME IMPACT'.tr(),
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (isPenalty ? 'TIME PENALTY' : 'TIME GAIN').tr(),
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${isPenalty ? '+' : ''}${netSec.toStringAsFixed(1)}s',
                style: TextStyle(
                  color: accentColor,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'across full course ({distance})'.trWith({
                    'distance': UnitPreferencesService.instance.formatDistance(
                      analysis.preset.distanceKm,
                      decimals: 1,
                    ),
                  }),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMiniMetric(
                label: 'HEADWIND'.tr(),
                value: UnitPreferencesService.instance.formatDistance(
                  analysis.headwindKilometersCount.toDouble(),
                  decimals: 0,
                ),
                color: _neonRed,
              ),
              _buildMiniMetric(
                label: 'TAILWIND'.tr(),
                value: UnitPreferencesService.instance.formatDistance(
                  analysis.tailwindKilometersCount.toDouble(),
                  decimals: 0,
                ),
                color: _neonGreen,
              ),
              _buildMiniMetric(
                label: 'MAX HEADWIND'.tr(),
                value: '${analysis.maxHeadwindMps.toStringAsFixed(1)} m/s',
                color: _neonAmber,
              ),
              _buildMiniMetric(
                label: 'AERO DRAG'.tr(),
                value: '${analysis.avgAeroWatts.round()} W',
                color: _neonCyan,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.groups_rounded, color: _neonGreen, size: 14),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pack drafting saves up to -{seconds}s and ~{carbs} g glycogen'
                        .trWith({
                          'seconds':
                              '${analysis.totalDraftingTimeSavedSeconds.round()}',
                          'carbs': analysis.totalCarbsSavedGrams
                              .toStringAsFixed(0),
                        }),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetric({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildAeroCompassCard(
    WindWeatherConditions conditions,
    SegmentAeroVector selectedSegment,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 18,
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
              Row(
                children: [
                  const Icon(Icons.explore_rounded, color: _neonCyan, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    '360° WIND VECTOR ROSE'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _neonCyan.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _neonCyan.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'KM ${selectedSegment.kmNumber}',
                  style: const TextStyle(
                    color: _neonCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Animated 360° Compass Dial
          Center(
            child: SizedBox(
              width: 220,
              height: 220,
              child: AnimatedBuilder(
                animation: _sweepController,
                builder: (context, _) {
                  return RepaintBoundary(
                    child: Semantics(
                      image: true,
                      label:
                          'Wind vector compass chart for segment ${selectedSegment.kmNumber}',
                      child: CustomPaint(
                        painter: WindVectorCompassPainter(
                          conditions: conditions,
                          courseHeadingDegrees:
                              selectedSegment.courseHeadingDegrees,
                          activeSegment: selectedSegment,
                          sweepAngle: _sweepController.value * 2 * 3.1415926535,
                          isGusting: _isGustActive,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Legend of arrows (color + stroke pattern, WCAG 2.2 SC 1.4.1)
          Center(
            child: AccessibleMultiSeriesLegend(
              swatchMode: AccessibleLegendSwatchMode.stroke,
              alignment: WrapAlignment.center,
              spacing: 14,
              textStyle: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              entries: [
                AccessibleLegendEntry(
                  label: 'Course heading ({deg}°)'.trWith({
                    'deg': '${selectedSegment.courseHeadingDegrees.round()}',
                  }),
                  style: AccessibleChartSeriesStyle.forIndex(
                    0,
                    color: _neonCyan,
                  ),
                ),
                AccessibleLegendEntry(
                  label: 'Wind direction ({deg}° {dir})'.trWith({
                    'deg': '${conditions.windDirectionDegrees.round()}',
                    'dir': conditions.cardinalDirection.split(' ').first,
                  }),
                  style: AccessibleChartSeriesStyle.forIndex(
                    1,
                    color: _neonGold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Tactical Status badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: (selectedSegment.isHeadwind ? _neonRed : _neonGreen)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (selectedSegment.isHeadwind ? _neonRed : _neonGreen)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                selectedSegment.tacticalStatusLabel,
                style: TextStyle(
                  color: selectedSegment.isHeadwind ? _neonRed : _neonGreen,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Telemetry Pills Row (Apparent Wind, Yaw, Pacing Offset)
          Row(
            children: [
              Expanded(
                child: _buildTelemetryPill(
                  label: 'APPARENT WIND'.tr(),
                  value:
                      '${selectedSegment.apparentAirspeedMps.toStringAsFixed(1)} m/s',
                  color: _neonSky,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTelemetryPill(
                  label: 'YAW ANGLE'.tr(),
                  value: '${selectedSegment.yawAngleDegrees.round()}°',
                  color: _neonAmber,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildTelemetryPill(
                  label: 'PACE OFFSET'.tr(),
                  value:
                      '${selectedSegment.recommendedPaceOffsetSeconds > 0 ? '+' : ''}${selectedSegment.recommendedPaceOffsetSeconds.toStringAsFixed(1)}s',
                  color: selectedSegment.recommendedPaceOffsetSeconds > 0
                      ? _neonRed
                      : _neonGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryPill({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 8,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourseScrubber(AeroCourseAnalysis analysis) {
    final segments = analysis.segments;
    final totalKm = segments.length;
    final activeKm = _selectedKm ?? 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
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
                    Icons.linear_scale_rounded,
                    color: _neonSky,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'COURSE WIND RESISTANCE PROFILE'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              CyraFocusableTap(
                onTap: _toggleTour,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isTourPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: _neonSky,
                        size: 14,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        (_isTourPlaying ? 'PAUSE' : 'TOUR').tr(),
                        style: const TextStyle(
                          color: _neonSky,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Horizontal mini-bar chart representation of course segments
          SizedBox(
            height: 48,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(totalKm, (index) {
                final s = segments[index];
                final isSelected = activeKm == s.kmNumber;

                // Color based on wind direction impact
                Color barColor;
                if (s.headwindComponentMps > 2.5) {
                  barColor = _neonRed;
                } else if (s.headwindComponentMps > 0.5) {
                  barColor = _neonAmber;
                } else if (s.headwindComponentMps < -0.5) {
                  barColor = _neonGreen;
                } else {
                  barColor = Colors.white38;
                }

                // Height normalized (12 to 44 px)
                final normalizedHeight = (s.headwindComponentMps.abs() * 4.5)
                    .clamp(12.0, 44.0);

                return Expanded(
                  child: CyraFocusableTap(
                    selected: isSelected,
                    inMutuallyExclusiveGroup: true,
                    onTap: () {
                      _stopTour();
                      HapticService.selection();
                      setState(() => _selectedKm = s.kmNumber);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isSelected)
                            Container(
                              width: 4,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 2),
                              decoration: const BoxDecoration(
                                color: _neonCyan,
                                shape: BoxShape.circle,
                              ),
                            ),
                          Container(
                            height: normalizedHeight,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? barColor
                                  : barColor.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(2),
                              border: isSelected
                                  ? Border.all(color: Colors.white, width: 1.0)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Start (KM 1)'.tr(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 9,
                ),
              ),
              Text(
                'Active: KM {km}'.trWith({'km': '$activeKm'}),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Finish (KM {km})'.trWith({'km': '$totalKm'}),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiTacticalCoPilotCard(AeroCourseAnalysis analysis) {
    final allInsights = analysis.aiStrategicInsights;

    // Filtered insights based on selected filter tab
    final filteredInsights = allInsights.where((ins) {
      if (_selectedAiFilter == 'headwind') {
        return ins.category == AiAeroInsightCategory.headwindWarning;
      }
      if (_selectedAiFilter == 'drafting') {
        return ins.category == AiAeroInsightCategory.draftingOpportunity;
      }
      if (_selectedAiFilter == 'tailwind') {
        return ins.category == AiAeroInsightCategory.tailwindBoost;
      }
      return true;
    }).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_cardBg, _neonSky.withValues(alpha: 0.06)],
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
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: _neonSky.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: _neonSky,
                      size: 15,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AI TACTICAL ADVISOR (CO-PILOT)'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '{count} insights'.trWith({'count': '${allInsights.length}'}),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterChip('All'.tr(), 'all'),
                const SizedBox(width: 6),
                _buildFilterChip('Headwind'.tr(), 'headwind'),
                const SizedBox(width: 6),
                _buildFilterChip('Pack & Drafting'.tr(), 'drafting'),
                const SizedBox(width: 6),
                _buildFilterChip('Tailwind'.tr(), 'tailwind'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // List of insights
          if (filteredInsights.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  child: Text(
                    'No critical risks found for this filter.'.tr(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int idx = 0; idx < filteredInsights.length; idx++) ...[
                  if (idx > 0) const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final ins = filteredInsights[idx];
                      Color badgeColor;
                      IconData badgeIcon;

                      switch (ins.category) {
                        case AiAeroInsightCategory.headwindWarning:
                          badgeColor = _neonRed;
                          badgeIcon = Icons.warning_amber_rounded;
                          break;
                        case AiAeroInsightCategory.draftingOpportunity:
                          badgeColor = _neonGreen;
                          badgeIcon = Icons.groups_rounded;
                          break;
                        case AiAeroInsightCategory.tailwindBoost:
                          badgeColor = _neonSky;
                          badgeIcon = Icons.speed_rounded;
                          break;
                        case AiAeroInsightCategory.crosswindStability:
                          badgeColor = _neonAmber;
                          badgeIcon = Icons.swap_horiz_rounded;
                          break;
                        case AiAeroInsightCategory.gearAndPosture:
                          badgeColor = _neonGold;
                          badgeIcon = Icons.accessibility_new_rounded;
                          break;
                      }

                      return InkWell(
                        onTap: () {
                          if (ins.startKm != null) {
                            _stopTour();
                            HapticService.selection();
                            setState(() => _selectedKm = ins.startKm);
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _cardBgAlt,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: badgeColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(badgeIcon, color: badgeColor, size: 14),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      ins.title,
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (ins.timeImpactSeconds != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: badgeColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '${ins.timeImpactSeconds! > 0 ? '+' : ''}${ins.timeImpactSeconds!.toStringAsFixed(1)}s',
                                        style: TextStyle(
                                          color: badgeColor,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                ins.description,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  fontSize: 10.5,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '💡 TIP: '.tr(),
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        ins.actionTip,
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                          fontSize: 9.5,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String key) {
    final isSelected = _selectedAiFilter == key;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() => _selectedAiFilter = key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? _neonSky.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _neonSky : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? _neonSky : Colors.white60,
            fontSize: 10,
            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherConfigCard(WindWeatherConditions conditions) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.tune_rounded, color: _neonCyan, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'WEATHER CONDITIONS SIMULATION'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Text(
                'Density: {density} kg/m³'.trWith({
                  'density': conditions.airDensityKgM3.toStringAsFixed(3),
                }),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Quick Weather Presets
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: WeatherSimulationPreset.defaults.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final preset = WeatherSimulationPreset.defaults[i];
                return InkWell(
                  onTap: () => _applyWeatherPreset(preset),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        preset.name,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          // Wind Speed Slider
          ValueListenableBuilder<double>(
            valueListenable: _windSpeedDraft,
            builder: (context, draftWind, _) {
              final effectiveDraftKmh =
                  ((_isGustActive ? draftWind * 1.35 : draftWind) * 3.6)
                      .round();
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Wind speed:'.tr(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        '${draftWind.toStringAsFixed(1)} m/s (${UnitPreferencesService.instance.speedInPreferredUnit(effectiveDraftKmh.toDouble()).round()} ${UnitPreferencesService.instance.speedUnit})',
                        style: const TextStyle(
                          color: _neonGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: _neonGold,
                      thumbColor: _neonGold,
                      overlayColor: _neonGold.withValues(alpha: 0.2),
                      trackHeight: 3,
                    ),
                    child: Semantics(
                      label: 'Wind speed',
                      child: Slider(
                        semanticFormatterCallback: (double v) =>
                            v == v.roundToDouble()
                            ? '${v.round()}'
                            : v.toStringAsFixed(1),
                        value: draftWind,
                        min: 0.5,
                        max: 15.0,
                        divisions: 29,
                        onChanged: (val) => _windSpeedDraft.value = val,
                        onChangeEnd: (val) {
                          HapticService.selection();
                          setState(() => _windSpeedMps = val);
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // Wind Direction Slider
          ValueListenableBuilder<double>(
            valueListenable: _windDirectionDraft,
            builder: (context, draftDir, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Wind direction from:'.tr(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                    Text(
                      '${draftDir.round()}° - ${WindWeatherConditions(windSpeedMps: _windSpeedMps, windDirectionDegrees: draftDir, gustSpeedMps: _windSpeedMps, temperatureCelsius: _temperatureC, barometricPressureHpa: 1013.25, relativeHumidityPercent: 62.0).cardinalDirection}',
                      style: const TextStyle(
                        color: _neonCyan,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _neonCyan,
                    thumbColor: _neonCyan,
                    overlayColor: _neonCyan.withValues(alpha: 0.2),
                    trackHeight: 3,
                  ),
                  child: Semantics(
                    label: 'Wind direction',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          v == v.roundToDouble()
                          ? '${v.round()}'
                          : v.toStringAsFixed(1),
                      value: draftDir,
                      min: 0.0,
                      max: 360.0,
                      divisions: 72,
                      onChanged: (val) => _windDirectionDraft.value = val,
                      onChangeEnd: (val) {
                        HapticService.selection();
                        setState(() => _windDirectionDeg = val);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Gust switch & expandable advanced section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.waves_rounded, color: _neonAmber, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Wind gusts (+35% turbulence)'.tr(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              Semantics(
                label: 'Wind gusts (+35% turbulence)'.tr(),
                child: Switch.adaptive(
                  value: _isGustActive,
                  activeTrackColor: _neonAmber,
                  onChanged: (val) {
                    HapticService.selection();
                    setState(() => _isGustActive = val);
                  },
                ),
              ),
            ],
          ),

          // Expandable advanced physics toggle
          CyraFocusableTap(
            expanded: _showAdvancedPhysics,
            onTap: () {
              HapticService.light();
              setState(() => _showAdvancedPhysics = !_showAdvancedPhysics);
            },
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(
                    _showAdvancedPhysics
                        ? Icons.expand_less
                        : Icons.expand_more,
                    color: _neonSky,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    (_showAdvancedPhysics
                            ? 'Hide CdA physics parameters'
                            : 'Advanced body aerodynamics & CdA')
                        .tr(),
                    style: const TextStyle(
                      color: _neonSky,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_showAdvancedPhysics) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white10),
            const SizedBox(height: 8),
            Text(
              'RUNNER AERO PROFILE (CdA)'.tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: AthleteAeroProfile.defaults.map((p) {
                final isSelected = (_athleteCdA - p.cdA).abs() < 0.005;
                return ChoiceChip(
                  label: Text(
                    p.name,
                    style: TextStyle(
                      color: isSelected ? Colors.black : Colors.white70,
                      fontSize: 10,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: _neonSky,
                  backgroundColor: Colors.white.withValues(alpha: 0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: isSelected ? _neonSky : Colors.white12,
                    ),
                  ),
                  onSelected: (_) {
                    HapticService.selection();
                    setState(() => _athleteCdA = p.cdA);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<double>(
              valueListenable: _athleteWeightDraft,
              builder: (context, draftWeight, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Runner weight:'.tr(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10.5,
                        ),
                      ),
                      Text(
                        UnitPreferencesService.instance.formatWeight(
                          draftWeight,
                          decimals: 0,
                        ),
                        style: const TextStyle(
                          color: _neonSky,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: _neonSky,
                      thumbColor: _neonSky,
                      trackHeight: 2,
                    ),
                    child: Semantics(
                      label: 'Athlete weight',
                      child: Slider(
                        semanticFormatterCallback: (double v) =>
                            v.toStringAsFixed(1),
                        value: draftWeight,
                        min: 45.0,
                        max: 105.0,
                        divisions: 12,
                        onChanged: (val) => _athleteWeightDraft.value = val,
                        onChangeEnd: (val) {
                          HapticService.selection();
                          setState(() => _athleteWeightKg = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDraftingCard(AeroCourseAnalysis analysis) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: _neonGreen, size: 18),
              const SizedBox(width: 8),
              Text(
                'DRAFTING TACTICS (DRAFTING EFFECT)'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _neonGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _neonGreen.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    Text(
                      '-${analysis.avgDraftingSavingsWatts.round()} W',
                      style: const TextStyle(
                        color: _neonGreen,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'PACK SAVINGS'.tr(),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 8.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Running 1 meter behind a pack reduces aerodynamic drag by 55–65%, saving roughly 3–5 seconds per kilometer into a headwind.'
                      .tr(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 11,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKilometerTimeline(AeroCourseAnalysis analysis) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KILOMETER-BY-KILOMETER AERO TIMELINE'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < analysis.segments.length; i++) ...[
                if (i > 0) const Divider(color: Colors.white10, height: 12),
                Builder(
                  builder: (context) {
                    final s = analysis.segments[i];
                    final isSelected = _selectedKm == s.kmNumber;
                    final isPenalty = s.timeDeltaSeconds > 0;
                    final color = isPenalty ? _neonRed : _neonGreen;

                    return Semantics(
                      button: false,
                      selected: isSelected,
                      checked: isSelected,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        onTap: () {
                          _stopTour();
                          HapticService.selection();
                          setState(() => _selectedKm = s.kmNumber);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.08)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: isSelected
                                ? Border.all(
                                    color: _neonCyan.withValues(alpha: 0.3),
                                  )
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? _neonCyan.withValues(alpha: 0.15)
                                      : Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${s.kmNumber}k',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isSelected
                                        ? _neonCyan
                                        : Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.tacticalStatusLabel,
                                      style: TextStyle(
                                        color: color,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'Heading: {deg}° • Headwind: {wind} m/s'
                                          .trWith({
                                            'deg':
                                                '${s.courseHeadingDegrees.round()}',
                                            'wind': s.headwindComponentMps
                                                .toStringAsFixed(1),
                                          }),
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.5,
                                        ),
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${isPenalty ? '+' : ''}${(UnitPreferencesService.instance.isImperial ? s.timeDeltaSeconds / UnitPreferencesService.kmToMiles : s.timeDeltaSeconds).toStringAsFixed(1)}s/${UnitPreferencesService.instance.distanceUnit}',
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    '${s.aeroDragPowerWatts.round()} W',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.4,
                                      ),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
