import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../localization/app_strings.dart';
import '../../services/training/aerobic_decoupling_service.dart';
import '../../services/training/training_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/effects/effects.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';
import '../../widgets/common/accessible_visual_encoding.dart';

class CardioDriftScreen extends StatefulWidget {
  const CardioDriftScreen({super.key});

  @override
  State<CardioDriftScreen> createState() => _CardioDriftScreenState();
}

class _CardioDriftScreenState extends State<CardioDriftScreen> {
  final TrainingService _trainingService = TrainingService();
  static const AerobicDecouplingService _decouplingService =
      AerobicDecouplingService();
  static final DateFormat _dfMeasuredDate = DateFormat('d. M. yyyy');
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  /// Drift actually measured in the athlete's latest usable long session.
  ///
  /// This screen used to be a pure what-if slider, even though decoupling is
  /// something the app can measure directly from the heart-rate and speed
  /// streams it already stores.
  AerobicDecouplingResult? _measured;
  bool _isMeasuring = true;
  bool _driftOverriddenByUser = false;

  // Inputs
  double _heartRateDriftBpm = 4.0; // BPM drift (0 to 20)
  bool _show3DCardio = false;

  // Calculations
  double _decouplingIndex = 2.4; // % decoupling PW:HR
  double _plasmaVolumePct = 98.0; // % remaining plasma
  double _glycogenReservePct = 85.0; // % remaining glycogen
  String _efficiencyStatus = 'AEROBICALLY STABLE (EFFICIENT)';

  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _recalculateDriftMetrics(notifyRoot: false);
    _loadMeasuredDrift();
  }

  @override
  void dispose() {
    _controlsTick.dispose();
    super.dispose();
  }

  Future<void> _loadMeasuredDrift() async {
    try {
      final sessions = await _trainingService.getAllTrainingSessions();
      final result = _decouplingService.latestFor(sessions);
      if (!mounted) return;
      setState(() {
        _measured = result;
        _isMeasuring = false;
        if (result != null && !_driftOverriddenByUser) {
          _heartRateDriftBpm = result.heartRateDriftBpm.clamp(0.0, 20.0);
          _recalculateDriftMetrics(notifyRoot: false);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isMeasuring = false);
    }
  }

  /// One line saying whether the number on screen was measured or dialled in.
  String _measurementProvenance() {
    if (_isMeasuring) {
      return 'Finding your latest long run with heart rate…'.tr(context);
    }

    final measured = _measured;
    if (measured == null) {
      return 'No long run (20+ minutes) with heart rate and pace yet to measure drift. The slider is model-only.'
          .tr(context);
    }

    final date = _dfMeasuredDate.format(measured.session.dateTime);
    final minutes = measured.analysedDuration.inMinutes;
    final decoupling = measured.decouplingPercent.toStringAsFixed(1);
    final hr1 = measured.firstHalfHeartRate.toStringAsFixed(0);
    final hr2 = measured.secondHalfHeartRate.toStringAsFixed(0);
    final base =
        'Measured from run on {date} ({minutes} min analyzed): HR rose from {hr1} to {hr2} bpm, measured decoupling {decoupling}%.'
            .trWith({
              'date': date,
              'minutes': '$minutes',
              'hr1': hr1,
              'hr2': hr2,
              'decoupling': decoupling,
            });

    return _driftOverriddenByUser
        ? '$base ${'You moved the slider manually.'.tr(context)}'
        : base;
  }

  void _recalculateDriftMetrics({bool notifyRoot = true}) {
    void updateValues() {
      final double drift = _heartRateDriftBpm;

      // Decoupling Index PW:HR = (drift / baseline HR) * 100
      // Assuming a baseline aerobic HR of 140 BPM
      _decouplingIndex = (drift / 140.0) * 100.0;

      // High drift correlates with fluid loss (plasma drop) and glycogen depletion
      _plasmaVolumePct = (100.0 - drift * 0.8).clamp(80.0, 100.0);
      _glycogenReservePct = (95.0 - drift * 2.2).clamp(40.0, 100.0);

      // Decoupling threshold: <5.0% is Aerobic coupling, >=5.0% is Aerobic decoupling
      if (_decouplingIndex < 5.0) {
        _efficiencyStatus = 'AEROBICALLY STABLE (EFFICIENT)'.tr();
      } else if (_decouplingIndex <= 8.5) {
        _efficiencyStatus = 'MILD CARDIOVASCULAR DRIFT'.tr();
      } else {
        _efficiencyStatus = 'METABOLIC DECOUPLING (FATIGUE)'.tr();
      }
    }

    if (notifyRoot && mounted) {
      setState(updateValues);
    } else {
      updateValues();
    }
    _controlsTick.value++;
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Cardiovascular Drift (PW:HR)'.tr(),
          style: const TextStyle(
            color: AppTheme.shellText,
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: 0.5,
          ),
        ),
      ),
      extendBodyBehindAppBar: false,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header title
              Text(
                'CARDIOVASCULAR DRIFT & AEROBIC EFFICIENCY'.tr(),
                style: const TextStyle(
                  color: AppTheme.accessibleCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track aerobic decoupling between heart rate and pace. When heart rate rises at steady pace (drift), cardiac stroke volume drops.'
                    .tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Decoupling Graph Card
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) => CyraCard(
                  tone: CyraCardTone.dark,
                  elevation: CyraElevation.e2,
                  glow: _decouplingIndex < 5.0
                      ? _neonCyan.withValues(alpha: 0.15)
                      : _neonPink.withValues(alpha: 0.15),
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SemanticHeading(
                            level: 2,
                            child: Text(
                              'DECOUPLING HR vs. PACE CURVE'.tr(),
                              style: const TextStyle(
                                color: _textWhite,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          CyraBadge(
                            label: _efficiencyStatus,
                            variant: CyraBadgeVariant.subtle,
                            accent: _decouplingIndex < 5.0
                                ? _neonCyan
                                : _neonPink,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Decoupling Split Curve Painter
                      SizedBox(
                        height: 180,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label:
                                'Cardiac drift decoupling curve, drift ${_heartRateDriftBpm.toStringAsFixed(1)} bpm',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: _DecouplingSplitPainter(
                                  driftBpm: _heartRateDriftBpm,
                                  colorCyan: _neonCyan,
                                  colorPink: _neonPink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      AccessibleMultiSeriesLegend(
                        swatchMode: AccessibleLegendSwatchMode.stroke,
                        spacing: 16,
                        textStyle: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        entries: [
                          AccessibleLegendEntry(
                            label: 'Pace'.tr(context),
                            style: AccessibleChartSeriesStyle.forIndex(
                              0,
                              color: _neonCyan,
                              strokeWidth: 2.5,
                            ),
                          ),
                          AccessibleLegendEntry(
                            label: 'Heart Rate'.tr(context),
                            style: AccessibleChartSeriesStyle.forIndex(
                              1,
                              color: _neonPink,
                              strokeWidth: 2.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Heart Rate Drift Slider
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e2,
                radius: 24,
                padding: const EdgeInsets.all(20),
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _measured != null && !_driftOverriddenByUser
                                ? 'MEASURED HR DRIFT (BPM)'.tr()
                                : 'TEST HR DRIFT (BPM)'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            '+${_heartRateDriftBpm.toStringAsFixed(0)} BPM',
                            style: TextStyle(
                              color: _decouplingIndex < 5.0
                                  ? _neonCyan
                                  : _neonPink,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Semantics(
                        label: 'Heart rate drift',
                        child: AccessibleAdaptiveSlider(
                          label: 'Heart rate drift',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} BPM',
                          activeColor: _decouplingIndex < 5.0
                              ? _neonCyan
                              : _neonPink,
                          inactiveColor: AppTheme.progressTrack,
                          min: 0.0,
                          max: 20.0,
                          value: _heartRateDriftBpm,
                          onChanged: (val) {
                            _heartRateDriftBpm = val;
                            _driftOverriddenByUser = true;
                            _recalculateDriftMetrics(notifyRoot: false);
                          },
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _measurementProvenance(),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                      if (_measured != null && _driftOverriddenByUser)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: CyraButton(
                            label: 'Reset to measured value'.tr(),
                            variant: CyraButtonVariant.ghost,
                            compact: true,
                            accent: _neonCyan,
                            onPressed: () {
                              HapticService.selection();
                              final measured = _measured;
                              if (measured == null) return;
                              _driftOverriddenByUser = false;
                              _heartRateDriftBpm = measured.heartRateDriftBpm
                                  .clamp(0.0, 20.0);
                              _recalculateDriftMetrics(notifyRoot: false);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 3. Calculated Indicators grid
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) => Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: CyraCard(
                            tone: CyraCardTone.dark,
                            elevation: CyraElevation.e1,
                            radius: 20,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DECOUPLING INDEX (PW:HR)'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${_decouplingIndex.toStringAsFixed(1)} %',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _decouplingIndex < 5.0
                                      ? 'Coupling normal'.tr(context)
                                      : 'Aerobic decoupling'.tr(context),
                                  style: TextStyle(
                                    color: _decouplingIndex < 5.0
                                        ? _neonCyan
                                        : _neonPink,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CyraCard(
                            tone: CyraCardTone.dark,
                            elevation: CyraElevation.e1,
                            radius: 20,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'BLOOD PLASMA'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${_plasmaVolumePct.toStringAsFixed(0)} %',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Blood thickening from dehydration'.tr(
                                    context,
                                  ),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: CyraCard(
                            tone: CyraCardTone.dark,
                            elevation: CyraElevation.e1,
                            radius: 20,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'GLYCOGEN RESERVE'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${_glycogenReservePct.toStringAsFixed(0)} %',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Muscle glycogen depletion'.tr(context),
                                  style: const TextStyle(
                                    color: _neonGold,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CyraCard(
                            tone: CyraCardTone.dark,
                            elevation: CyraElevation.e1,
                            radius: 20,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'CARDIAC STROKE VOLUME'.tr(),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${(100.0 - _heartRateDriftBpm * 1.1).toStringAsFixed(0)} %',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Stroke volume (per beat)'.tr(context),
                                  style: const TextStyle(
                                    color: _neonCyan,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3.5 3D Cardio Chamber & Myocardial Matrix Visualizer
              _build3DCardioSection(),
              const SizedBox(height: 16),

              // 4. Clinical cardiovascular review
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e2,
                glow: _neonCyan.withValues(alpha: 0.12),
                radius: 24,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.heart_broken_rounded,
                          color: _neonCyan,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'CARDIOVASCULAR AI ASSESSMENT'.tr(context),
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Decoupling and circulation:'.tr(context),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<int>(
                      valueListenable: _controlsTick,
                      builder: (context, _, _) {
                        final decoupling = _decouplingIndex.toStringAsFixed(1);
                        final driftBpm = _heartRateDriftBpm.toStringAsFixed(0);
                        final plasmaPct = _plasmaVolumePct.toStringAsFixed(0);
                        final glycogenPct = _glycogenReservePct.toStringAsFixed(
                          0,
                        );
                        return Text(
                          _decouplingIndex >= 5.0
                              ? 'Aerobic decoupling detected! Your decoupling index reached {decoupling}% (above the 5.0% physiological threshold). Heart rate rose by {driftBpm} BPM while pace stayed constant. This signals lower stroke volume from thermoregulatory blood shift to the skin (sweating) and plasma concentration (dehydration at {plasmaPct}%). To maintain cardiac output, heart rate climbs, aerobic efficiency drops, and muscles lean more on glycolysis (glycogen at {glycogenPct}%).'
                                    .trWith({
                                      'decoupling': decoupling,
                                      'driftBpm': driftBpm,
                                      'plasmaPct': plasmaPct,
                                      'glycogenPct': glycogenPct,
                                    })
                              : 'Excellent aerobic efficiency! Your decoupling index is {decoupling}% (safely under 5.0%). Circulation and stroke volume stay stable, indicating strong mitochondrial density, solid hydration, and pace adaptation. Your body burns fat efficiently and spares glycogen stores.'
                                    .trWith({'decoupling': decoupling}),
                          style: const TextStyle(
                            color: _textMuted,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        );
                      },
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

  Widget _build3DCardioSection() {
    return CyraCard(
      tone: CyraCardTone.dark,
      elevation: CyraElevation.e2,
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: _neonPink.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: _neonPink,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '3D HEART CHAMBER & CARDIOMATRIX'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            'Ventricular pulsation, systolic contraction & stress zones'
                                .tr(),
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              CyraDisclosureToggle(
                isExpanded: _show3DCardio,
                child: TextButton(
                  onPressed: () {
                    HapticService.selection();
                    setState(() => _show3DCardio = !_show3DCardio);
                  },
                  child: Text(
                    _show3DCardio ? 'HIDE 3D'.tr() : 'SHOW 3D'.tr(),
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_show3DCardio) ...[
            const SizedBox(height: 12),
            ValueListenableBuilder<int>(
              valueListenable: _controlsTick,
              builder: (context, _, _) => Spatial3DCardioMatrix(
                initialBpm: (142 + _heartRateDriftBpm).round(),
                height: 340,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DecouplingSplitPainter extends CustomPainter {
  final double driftBpm;
  final Color colorCyan;
  final Color colorPink;

  _DecouplingSplitPainter({
    required this.driftBpm,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Axis lines
    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawLine(Offset(0, height), Offset(width, height), axisPaint);
    canvas.drawLine(Offset(0, 0), Offset(0, height), axisPaint);

    // Grid reference lines
    for (int i = 1; i <= 3; i++) {
      final double y = height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(width, y), axisPaint);
    }

    final paceStyle = AccessibleChartSeriesStyle.forIndex(
      0,
      color: colorCyan,
      strokeWidth: 2.5,
    );
    final hrStyle = AccessibleChartSeriesStyle.forIndex(
      1,
      color: colorPink,
      strokeWidth: 2.5,
    );

    // 1. Draw Pace Curve (flat / constant - cyan, solid + circle marker)
    final pacePath = Path();
    pacePath.moveTo(0, height * 0.5);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      // Slight decay at the very end
      final double decay = relativeX > 0.6 ? (relativeX - 0.6) * 12.0 : 0.0;
      pacePath.lineTo(x, height * 0.5 + decay);
    }
    final pacePaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    paceStyle.drawPath(canvas, pacePath, pacePaint);

    // 2. Draw Heart Rate Curve (starts coupled, drifts upwards past x = 40% - pink, dashed + diamond marker)
    final hrPath = Path();
    hrPath.moveTo(0, height * 0.52);
    for (double x = 0; x <= width; x++) {
      final double relativeX = x / width;
      // Drift math: rises past the middle based on driftBpm input
      final double driftFactor = relativeX > 0.4
          ? (relativeX - 0.4) * driftBpm * 3.5
          : 0.0;
      hrPath.lineTo(x, height * 0.52 - driftFactor);
    }
    final hrPaint = Paint()
      ..color = colorPink.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    hrStyle.drawPath(canvas, hrPath, hrPaint);

    // Distinct endpoint geometric markers (SC 1.4.1 non-color cue).
    const double endRel = 1.0;
    final double endPaceY = height * 0.5 + (endRel - 0.6) * 12.0;
    final double endHrY = height * 0.52 - (endRel - 0.4) * driftBpm * 3.5;
    paceStyle.drawMarker(canvas, Offset(width - 4, endPaceY), radius: 3.8);
    hrStyle.drawMarker(
      canvas,
      Offset(width - 4, endHrY.clamp(4.0, height - 4.0)),
      radius: 4.0,
    );

    // Decoupling gap shaded area at the end of workout
    if (driftBpm > 2.0) {
      final gapPath = Path();
      final double startDecoupleX = width * 0.4;
      gapPath.moveTo(startDecoupleX, height * 0.5);

      for (double x = startDecoupleX; x <= width; x++) {
        final double relativeX = x / width;
        final double driftFactor = (relativeX - 0.4) * driftBpm * 3.5;
        gapPath.lineTo(x, height * 0.52 - driftFactor);
      }
      for (double x = width; x >= startDecoupleX; x--) {
        final double relativeX = x / width;
        final double decay = relativeX > 0.6 ? (relativeX - 0.6) * 12.0 : 0.0;
        gapPath.lineTo(x, height * 0.5 + decay);
      }
      gapPath.close();

      final gapPaint = Paint()
        ..color = colorPink.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill;
      canvas.drawPath(gapPath, gapPaint);
    }

    // Shading/Labels text references
    final referenceLinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(width * 0.4, 0),
      Offset(width * 0.4, height),
      referenceLinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DecouplingSplitPainter oldDelegate) =>
      oldDelegate.driftBpm != driftBpm ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPink != colorPink;
}
