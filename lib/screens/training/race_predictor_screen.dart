import 'dart:math' as math;
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import 'package:intl/intl.dart';
import '../../services/haptic_service.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../services/training/race_benchmark_service.dart';
import '../../services/training/race_pacing_strategizer_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../localization/app_strings.dart';
import 'activity_recording_screen.dart';
import '../../widgets/cyra/cyra_route_title.dart';

class RacePredictorScreen extends StatefulWidget {
  const RacePredictorScreen({super.key});

  @override
  State<RacePredictorScreen> createState() => _RacePredictorScreenState();
}

class _RacePredictorScreenState extends State<RacePredictorScreen> {
  final RaceBenchmarkService _benchmarkService = RaceBenchmarkService();
  static final DateFormat _dfBenchmarkDate = DateFormat('d. M. yyyy');
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  RaceBenchmark? _resolvedBenchmark;
  bool _isResolvingBenchmark = true;
  bool _benchmarkOverriddenByUser = false;

  // Inputs
  double _benchmark5kMinutes = 24.0;
  double _temperatureC = 20.0;
  double _altitudeMeters = 0.0;

  // Calculations
  double _vdot = 40.0;
  double _climatePenaltyFactor = 1.0;

  // Training Paces (baseline in seconds per km)
  double _easyPaceSec = 380.0;
  double _marathonPaceSec = 330.0;
  double _thresholdPaceSec = 300.0;
  double _intervalPaceSec = 270.0;
  double _repetitionPaceSec = 250.0;

  // Race predictions (baseline times in seconds)
  double _time1500mSec = 360.0;
  double _time3kSec = 780.0;
  double _time5kSec = 1440.0;
  double _time10kSec = 3000.0;
  double _timeHalfSec = 6700.0;
  double _timeMarathonSec = 14200.0;

  // Clean Apple Light Design Palette
  static const Color _cardBg = AppTheme.shellSurface;
  static const Color _cardSubtle = AppTheme.shellBackground;
  static const Color _accentBlue = AppTheme.accessibleBlue;
  static const Color _accentGreen = AppTheme.accessibleGreen;
  static const Color _accentAmber = Color(0xFFB45309);
  static const Color _accentCoral = Color(0xFFE11D48);

  @override
  void initState() {
    super.initState();
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _recalculatePaces(notifyRoot: false);
    _resolveBenchmark();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    _controlsTick.dispose();
    super.dispose();
  }

  Future<void> _resolveBenchmark() async {
    try {
      final benchmark = await _benchmarkService.resolve();
      if (!mounted) return;
      setState(() {
        _resolvedBenchmark = benchmark;
        _isResolvingBenchmark = false;
        if (benchmark != null && !_benchmarkOverriddenByUser) {
          _benchmark5kMinutes = benchmark.fiveKMinutes.clamp(15.0, 40.0);
        }
        _recalculatePaces(notifyRoot: false);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isResolvingBenchmark = false);
    }
  }

  String _benchmarkProvenance() {
    if (_isResolvingBenchmark) {
      return 'Loading your benchmark performance…'.tr(context);
    }

    final benchmark = _resolvedBenchmark;
    if (benchmark == null) {
      return 'No measured 5 km run or VO2max estimate yet — set your benchmark time manually.'
          .tr(context);
    }

    final dateLabel = benchmark.date == null
        ? null
        : _dfBenchmarkDate.format(benchmark.date!);

    final origin = switch (benchmark.source) {
      RaceBenchmarkSource.race => 'from your race'.tr(context),
      RaceBenchmarkSource.measuredEffort =>
        'from the fastest 5 km segment of your training'.tr(context),
      RaceBenchmarkSource.vo2maxEstimate => 'estimated from your VO2max'.tr(
        context,
      ),
    };

    final suffix = _benchmarkOverriddenByUser
        ? ' ${'You adjusted the value manually, so predictions follow your setting.'.tr(context)}'
        : '';

    final measuredValue =
        '${benchmark.fiveKMinutes.floor()}:${((benchmark.fiveKMinutes - benchmark.fiveKMinutes.floor()) * 60).round().toString().padLeft(2, '0')}';

    final originWithDate = dateLabel != null ? '$origin ($dateLabel)' : origin;
    return 'Prefilled {origin}: {value} for 5 km.{suffix}'.trWith({
      'origin': originWithDate,
      'value': measuredValue,
      'suffix': suffix,
    });
  }

  void _recalculatePaces({bool notifyRoot = true}) {
    void updateValues() {
      final double min5k = _benchmark5kMinutes;
      final double temp = _temperatureC;
      final double alt = _altitudeMeters;

      // 1. Calculate VDOT index based on Jack Daniels formulas (approximation)
      _vdot = 85.89 - 1.91 * min5k + 0.012 * math.pow(min5k, 2);
      _vdot = _vdot.clamp(25.0, 85.0);

      // 2. Calculate Environmental Penalty Factor (USATF approximation)
      double heatFactor = 1.0;
      if (temp > 15.0) {
        heatFactor += (temp - 15.0) * 0.0035;
        if (temp > 28.0) {
          heatFactor += (temp - 28.0) * 0.006;
        }
      }

      double altitudeFactor = 1.0;
      if (alt > 0.0) {
        altitudeFactor += (alt / 1000.0) * 0.016;
        if (alt > 1500.0) {
          altitudeFactor += ((alt - 1500.0) / 1000.0) * 0.024;
        }
      }

      _climatePenaltyFactor = heatFactor * altitudeFactor;

      // 3. Calculate baseline paces (seconds per km) based on VDOT
      _easyPaceSec = 620.0 - (_vdot - 30.0) * 8.5;
      _marathonPaceSec = 520.0 - (_vdot - 30.0) * 7.5;
      _thresholdPaceSec = 470.0 - (_vdot - 30.0) * 6.8;
      _intervalPaceSec = 420.0 - (_vdot - 30.0) * 6.2;
      _repetitionPaceSec = 390.0 - (_vdot - 30.0) * 5.8;

      // Clamp baseline paces to physiological ranges
      _easyPaceSec = _easyPaceSec.clamp(200.0, 600.0);
      _marathonPaceSec = _marathonPaceSec.clamp(170.0, 520.0);
      _thresholdPaceSec = _thresholdPaceSec.clamp(150.0, 470.0);
      _intervalPaceSec = _intervalPaceSec.clamp(130.0, 420.0);
      _repetitionPaceSec = _repetitionPaceSec.clamp(110.0, 390.0);

      // 4. Calculate baseline race predictions (Riegel formula: T2 = T1 * (D2/D1)^1.06)
      final double t5k = min5k * 60.0;
      _time1500mSec = t5k * math.pow(1.5 / 5.0, 1.06);
      _time3kSec = t5k * math.pow(3.0 / 5.0, 1.06);
      _time5kSec = t5k;
      _time10kSec = t5k * math.pow(10.0 / 5.0, 1.06);
      _timeHalfSec = t5k * math.pow(21.0975 / 5.0, 1.06);
      _timeMarathonSec = t5k * math.pow(42.195 / 5.0, 1.06);
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  String _formatDuration(double totalSeconds) =>
      RunCyraFormatters.formatDuration(Duration(seconds: totalSeconds.round()));

  String _formatPace(double secondsPerKm) =>
      RunCyraFormatters.formatPaceSeconds(secondsPerKm, includeUnit: true);

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Running Calculator & Zones'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w700,
              fontSize: 17,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            'Jack Daniels VDOT & climate adjustment'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Shift Curve Graph Card
              _buildAppleCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'ENVIRONMENTAL PACE ADJUSTMENT'.tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable: _controlsTick,
                          builder: (context, _, _) {
                            final double adjustedPenaltyPct =
                                (_climatePenaltyFactor - 1.0) * 100.0;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: adjustedPenaltyPct < 0.5
                                    ? _accentGreen.withValues(alpha: 0.12)
                                    : _accentCoral.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: adjustedPenaltyPct < 0.5
                                      ? _accentGreen.withValues(alpha: 0.25)
                                      : _accentCoral.withValues(alpha: 0.25),
                                  width: 0.5,
                                ),
                              ),
                              child: Text(
                                adjustedPenaltyPct < 0.5
                                    ? 'OPTIMAL CLIMATE'.tr(context)
                                    : '+{pct}% ADJUSTMENT'.trWith({
                                        'pct': adjustedPenaltyPct
                                            .toStringAsFixed(1),
                                      }),
                                style: TextStyle(
                                  color: adjustedPenaltyPct < 0.5
                                      ? _accentGreen
                                      : _accentCoral,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Environmental Pace Shift Painter
                    Container(
                      height: 140,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppTheme.shellBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.shellBorder,
                          width: 0.8,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<int>(
                            valueListenable: _controlsTick,
                            builder: (context, _, _) => Semantics(
                              image: true,
                              label:
                                  'Environmental pace shift chart, climate penalty ${(_climatePenaltyFactor * 100).toStringAsFixed(1)}%',
                              child: ExcludeSemantics(
                                child: CustomPaint(
                                  painter: _EnvironmentalPaceShiftPainter(
                                    penaltyFactor: _climatePenaltyFactor,
                                    colorBlue: _accentBlue,
                                    colorCoral: _accentCoral,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    AccessibleMultiSeriesLegend(
                      swatchMode: AccessibleLegendSwatchMode.stroke,
                      spacing: 14,
                      textStyle: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                      entries: [
                        AccessibleLegendEntry(
                          label: 'Baseline tempo',
                          style: AccessibleChartSeriesStyle.forIndex(
                            0,
                            color: _accentBlue,
                          ),
                        ),
                        AccessibleLegendEntry(
                          label: 'Climate shift'.tr(context),
                          style: AccessibleChartSeriesStyle.forIndex(
                            1,
                            color: _accentCoral,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 2. Input sliders
              _buildAppleCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '5 km benchmark time'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${_benchmark5kMinutes.floor()}:${((_benchmark5kMinutes - _benchmark5kMinutes.floor()) * 60).toInt().toString().padLeft(2, '0')} min',
                            style: const TextStyle(
                              color: _accentBlue,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildCustomSlider(
                        value: _benchmark5kMinutes,
                        min: 15.0,
                        max: 40.0,
                        divisions: 100,
                        activeColor: _accentBlue,
                        onChanged: (val) {
                          _benchmark5kMinutes = val;
                          _benchmarkOverriddenByUser = true;
                          _recalculatePaces(notifyRoot: false);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          _benchmarkProvenance(),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (_resolvedBenchmark != null &&
                          _benchmarkOverriddenByUser)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () {
                              HapticService.selection();
                              _benchmarkOverriddenByUser = false;
                              _benchmark5kMinutes = _resolvedBenchmark!
                                  .fiveKMinutes
                                  .clamp(15.0, 40.0);
                              _recalculatePaces(notifyRoot: false);
                            },
                            child: Text(
                              'Restore my measured performance'.tr(context),
                              style: const TextStyle(
                                color: _accentBlue,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      const Divider(color: AppTheme.hairline, height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Air temperature ({unit})'.trWith({
                              'unit': UnitPreferencesService
                                  .instance
                                  .temperatureUnit,
                            }),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            UnitPreferencesService.instance.formatTemperature(
                              _temperatureC,
                            ),
                            style: const TextStyle(
                              color: _accentCoral,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildCustomSlider(
                        value: _temperatureC,
                        min: 10.0,
                        max: 40.0,
                        divisions: 30,
                        activeColor: _accentCoral,
                        onChanged: (val) {
                          _temperatureC = val;
                          _recalculatePaces(notifyRoot: false);
                        },
                      ),
                      const Divider(color: AppTheme.hairline, height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Altitude (m)'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${_altitudeMeters.toStringAsFixed(0)} m',
                            style: const TextStyle(
                              color: _accentAmber,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildCustomSlider(
                        value: _altitudeMeters,
                        min: 0.0,
                        max: 3000.0,
                        divisions: 60,
                        activeColor: _accentAmber,
                        onChanged: (val) {
                          _altitudeMeters = val;
                          _recalculatePaces(notifyRoot: false);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // VDOT indicator
              _buildAppleCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'JACK DANIELS VDOT INDEX',
                          style: TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'High correlation with lab VO2max'.tr(context),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Text(
                        _vdot.toStringAsFixed(1),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 3. Jack Daniels Training paces table
              _buildAppleCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TRAINING PACES AND ZONES'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        children: [
                          _buildPaceRow(
                            'Easy Pace (Recovery runs)'.tr(context),
                            _easyPaceSec,
                            _easyPaceSec * _climatePenaltyFactor,
                            _accentGreen,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPaceRow(
                            'Marathon Pace'.tr(context),
                            _marathonPaceSec,
                            _marathonPaceSec * _climatePenaltyFactor,
                            _accentBlue,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPaceRow(
                            'Threshold Pace'.tr(context),
                            _thresholdPaceSec,
                            _thresholdPaceSec * _climatePenaltyFactor,
                            _accentAmber,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPaceRow(
                            'Interval Pace (VO2max intervals)'.tr(context),
                            _intervalPaceSec,
                            _intervalPaceSec * _climatePenaltyFactor,
                            _accentCoral,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPaceRow(
                            'Repetition (Neuromuscular speed)'.tr(context),
                            _repetitionPaceSec,
                            _repetitionPaceSec * _climatePenaltyFactor,
                            AppTheme.shellText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 4. Riegel Race predictions table
              _buildAppleCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RACE TIME PREDICTIONS (RIEGEL)'.tr(context),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) => Column(
                        children: [
                          _buildPredictionRow(
                            '1500 meters'.tr(context),
                            1.5,
                            _time1500mSec,
                            _time1500mSec * _climatePenaltyFactor,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPredictionRow(
                            '3,000 meters (3K)'.tr(context),
                            3.0,
                            _time3kSec,
                            _time3kSec * _climatePenaltyFactor,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPredictionRow(
                            '5,000 meters (5K)'.tr(context),
                            5.0,
                            _time5kSec,
                            _time5kSec * _climatePenaltyFactor,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPredictionRow(
                            '10 kilometers (10K)'.tr(context),
                            10.0,
                            _time10kSec,
                            _time10kSec * _climatePenaltyFactor,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPredictionRow(
                            'Half Marathon'.tr(context),
                            21.0975,
                            _timeHalfSec,
                            _timeHalfSec * _climatePenaltyFactor,
                          ),
                          const Divider(color: AppTheme.hairline, height: 16),
                          _buildPredictionRow(
                            'Marathon'.tr(context),
                            42.195,
                            _timeMarathonSec,
                            _timeMarathonSec * _climatePenaltyFactor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 5. Climate Recommendation Card
              _buildAppleCard(
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) {
                    final double adjustedPenaltyPct =
                        (_climatePenaltyFactor - 1.0) * 100.0;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.thermostat_rounded,
                              color: adjustedPenaltyPct < 0.5
                                  ? _accentGreen
                                  : _accentAmber,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'COACH CLIMATE RECOMMENDATION'.tr(context),
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _temperatureC > 25.0 || _altitudeMeters > 800.0
                              ? 'Watch for high climate stress! Running at {temp} and {alt} requires shifting muscular and cardiovascular thresholds by +{pct}% (factor: {factor}x). Running your standard threshold pace ({baseline}) would feel like a VO2max interval effort, risking rapid acidosis and overload. Shift your threshold pace to {adjusted}.'
                                    .trWith({
                                      'temp': UnitPreferencesService.instance
                                          .formatTemperature(_temperatureC),
                                      'alt': UnitPreferencesService.instance
                                          .formatElevation(_altitudeMeters),
                                      'pct': adjustedPenaltyPct.toStringAsFixed(
                                        1,
                                      ),
                                      'factor': _climatePenaltyFactor
                                          .toStringAsFixed(3),
                                      'baseline': _formatPace(
                                        _thresholdPaceSec,
                                      ),
                                      'adjusted': _formatPace(
                                        _thresholdPaceSec *
                                            _climatePenaltyFactor,
                                      ),
                                    })
                              : 'Optimal climate conditions for training. Temperature {temp} and low altitude let you use your baseline pace zones with no penalty. Enjoy full oxygen delivery and cardiovascular stability.'
                                    .trWith({
                                      'temp': UnitPreferencesService.instance
                                          .formatTemperature(_temperatureC),
                                    }),
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppleCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.shellBorder, width: 0.8),
      ),
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _buildCustomSlider({
    required double value,
    required double min,
    required double max,
    int? divisions,
    required Color activeColor,
    required ValueChanged<double> onChanged,
  }) {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        activeTrackColor: AppTheme.resolveLightForeground(
          activeColor,
          AppTheme.shellSurface,
          minRatio: 3.0,
        ),
        inactiveTrackColor: AppTheme.shellSurfaceAlt,
        thumbColor: AppTheme.resolveLightForeground(
          activeColor,
          AppTheme.shellSurface,
          minRatio: 3.0,
        ),
        overlayColor: activeColor.withValues(alpha: 0.15),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      ),
      child: Semantics(
        label: 'Race predictor parameter',
        child: Slider(
          semanticFormatterCallback: (double v) =>
              v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
          min: min,
          max: max,
          divisions: divisions,
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildPaceRow(
    String title,
    double baselinePace,
    double adjustedPace,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Optimal: {value}'.trWith({
                    'value': _formatPace(baselinePace),
                  }),
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 11,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              _formatPace(adjustedPace),
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPredictionRow(
    String distanceLabel,
    double distanceKm,
    double baselineTime,
    double adjustedTime,
  ) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: () => _openTacticalRaceStrategizer(
        distanceKm: distanceKm,
        distanceLabel: distanceLabel,
        adjustedTimeSec: adjustedTime,
      ),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5.0, horizontal: 2.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    distanceLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Optimal: {value}'.trWith({
                      'value': _formatDuration(baselineTime),
                    }),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 11,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Text(
                  _formatDuration(adjustedTime),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppTheme.shellMuted,
                  size: 11,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openTacticalRaceStrategizer({
    required double distanceKm,
    required String distanceLabel,
    required double adjustedTimeSec,
  }) {
    HapticService.selection();
    final strategizer = const RacePacingStrategizerService();
    var selectedStrategy = RacePacingStrategyType.evenPacing;

    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Race strategy'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final targetDuration = Duration(seconds: adjustedTimeSec.round());
            final plan = strategizer.generatePlan(
              raceDistanceKm: distanceKm,
              targetTime: targetDuration,
              strategy: selectedStrategy,
            );

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: AppTheme.shellBorder, width: 0.8),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    // Handle & Header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'RACE TACTICS & GHOST RUNNER'.tr(context),
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Semantics(
                                  header: true,
                                  headingLevel: 2,
                                  child: Text(
                                    distanceLabel,
                                    style: const TextStyle(
                                      color: AppTheme.shellText,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Close tactics'.tr(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.shellMuted,
                            ),
                            onPressed: () {
                              HapticService.selection();
                              Navigator.of(context).pop();
                            },
                          ),
                        ],
                      ),
                    ),
                    const Divider(color: AppTheme.hairline, height: 1),

                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        children: [
                          // Strategy pills
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: RacePacingStrategyType.values.map((
                                type,
                              ) {
                                final isSelected = selectedStrategy == type;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(switch (type) {
                                      RacePacingStrategyType.evenPacing =>
                                        'Even Pace'.tr(context),
                                      RacePacingStrategyType.negativeSplit =>
                                        'Negative Split'.tr(context),
                                      RacePacingStrategyType.gradeAdjusted =>
                                        'Course profile'.tr(context),
                                    }),
                                    selected: isSelected,
                                    selectedColor: AppTheme.accessibleBlue,
                                    backgroundColor: _cardSubtle,
                                    labelStyle: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : AppTheme.shellText,
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                    onSelected: (val) {
                                      if (val) {
                                        HapticService.selection();
                                        setModalState(
                                          () => selectedStrategy = type,
                                        );
                                      }
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Strategy Description
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _cardSubtle,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppTheme.shellBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              plan.strategyType.description,
                              style: const TextStyle(
                                color: AppTheme.shellText,
                                fontSize: 11.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Target summary
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _cardSubtle,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppTheme.shellBorder,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildStatMetric(
                                  label: 'TARGET TIME'.tr(context),
                                  value: _formatDuration(adjustedTimeSec),
                                  color: AppTheme.shellText,
                                ),
                                _buildStatMetric(
                                  label: 'AVERAGE PACE'.tr(context),
                                  value: _formatPace(
                                    plan.averagePaceSecondsPerKm,
                                  ),
                                  color: _accentBlue,
                                ),
                                _buildStatMetric(
                                  label: 'SPLITS'.tr(context),
                                  value:
                                      '${plan.splits.length} ${UnitPreferencesService.instance.distanceUnit}',
                                  color: _accentGreen,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Distance Splits List
                          Text(
                            UnitPreferencesService.instance.isImperial
                                ? 'MILE SPLIT BREAKDOWN'.tr(context)
                                : 'KILOMETER BREAKDOWN'.tr(context),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),

                          for (final split in plan.splits)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _cardSubtle,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppTheme.shellBorder,
                                  width: 0.6,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.shellSurface,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppTheme.shellBorder,
                                      ),
                                    ),
                                    child: Text(
                                      UnitPreferencesService.instance.isImperial
                                          ? 'mi ${split.kmNumber}'
                                          : 'km ${split.kmNumber}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppTheme.shellText,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          ui.FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    split.formattedPace,
                                    style: const TextStyle(
                                      color: AppTheme.shellText,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    'Z${split.targetHeartRateZone}',
                                    style: const TextStyle(
                                      color: AppTheme.shellMuted,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    split.formattedCumulativeTime,
                                    style: const TextStyle(
                                      color: _accentBlue,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        ui.FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),

                    // Launch Ghost Runner button
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: double.infinity,
                          minHeight: 48,
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            HapticService.success();
                            Navigator.of(context).pop();
                            Navigator.of(context).push(
                              cyraPageRoute(
                                routeName: '/activity_recording_screen',
                                title: 'Activity Recording',
                                builder: (_) => ActivityRecordingScreen(
                                  initialTargetPace:
                                      plan.averagePaceSecondsPerKm,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.directions_run_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          label: Text(
                            'Spustit Ghost Runner (${_formatPace(plan.averagePaceSecondsPerKm)})',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accessibleBlue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ).withDualContrastFocus(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatMetric({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _EnvironmentalPaceShiftPainter extends CustomPainter {
  final double penaltyFactor;
  final Color colorBlue;
  final Color colorCoral;

  _EnvironmentalPaceShiftPainter({
    required this.penaltyFactor,
    required this.colorBlue,
    required this.colorCoral,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Grid lines
    final gridPaint = Paint()
      ..color = AppTheme.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    for (double y = height * 0.25; y < height; y += height * 0.25) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    final baselineStyle = AccessibleChartSeriesStyle.forIndex(
      0,
      color: colorBlue,
      strokeWidth: 2.0,
    );
    final shiftedStyle = AccessibleChartSeriesStyle.forIndex(
      1,
      color: colorCoral,
      strokeWidth: 2.0,
    );

    // 1. Draw baseline pace curve (Blue, solid)
    final baselinePath = Path();
    baselinePath.moveTo(0, height * 0.25);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      final double y =
          height * 0.25 + (relativeX * relativeX) * (height * 0.60);
      baselinePath.lineTo(x, y);
    }
    final baselinePaint = Paint()
      ..color = colorBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    baselineStyle.drawPath(canvas, baselinePath, baselinePaint);

    // 2. Draw shifted pace curve (Coral, dashed — matching legend swatch)
    final shiftedPath = Path();
    shiftedPath.moveTo(0, height * 0.25 * penaltyFactor);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      final double base =
          height * 0.25 + (relativeX * relativeX) * (height * 0.60);
      final double y = base * penaltyFactor;
      shiftedPath.lineTo(x, y.clamp(0.0, height));
    }
    final shiftedPaint = Paint()
      ..color = colorCoral
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    shiftedStyle.drawPath(canvas, shiftedPath, shiftedPaint);

    // Shaded gap between curves
    final gapPath = Path();
    gapPath.moveTo(0, height * 0.25);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      final double y =
          height * 0.25 + (relativeX * relativeX) * (height * 0.60);
      gapPath.lineTo(x, y);
    }
    for (double x = width; x >= 0; x--) {
      final double relativeX = x / width;
      final double base =
          height * 0.25 + (relativeX * relativeX) * (height * 0.60);
      final double y = base * penaltyFactor;
      gapPath.lineTo(x, y.clamp(0.0, height));
    }
    gapPath.close();

    final gapPaint = Paint()
      ..color = colorCoral.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawPath(gapPath, gapPaint);
  }

  @override
  bool shouldRepaint(covariant _EnvironmentalPaceShiftPainter oldDelegate) {
    return oldDelegate.penaltyFactor != penaltyFactor ||
        oldDelegate.colorBlue != colorBlue ||
        oldDelegate.colorCoral != colorCoral;
  }
}
