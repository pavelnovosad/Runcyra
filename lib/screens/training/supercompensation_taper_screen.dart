import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/common/accessible_visual_encoding.dart';
import '../../models/training_session.dart';
import '../../models/user_profile.dart';
import '../../models/user_zones.dart';
import '../../services/training/training_load_model.dart';
import '../../services/training/training_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

TrainingLoadSnapshot _buildTaperLoadIsolate(
  ({List<TrainingSession> sessions, UserZoneConfig zoneConfig}) args,
) {
  return TrainingLoadModel.build(
    sessions: args.sessions,
    zoneConfig: args.zoneConfig,
  );
}

class SupercompensationTaperScreen extends StatefulWidget {
  const SupercompensationTaperScreen({super.key});

  @override
  State<SupercompensationTaperScreen> createState() =>
      _SupercompensationTaperScreenState();
}

class _SupercompensationTaperScreenState
    extends State<SupercompensationTaperScreen> {
  final TrainingService _trainingService = TrainingService();
  final ValueNotifier<int> _controlsTick = ValueNotifier<int>(0);

  /// Whether the starting fitness/fatigue came from the athlete's own log.
  ///
  /// Without this the taper plan was projected from placeholder numbers, so
  /// the "you are 100% ready" verdict described a fictional athlete.
  TrainingLoadSnapshot? _loadSnapshot;
  bool _isLoadingSnapshot = true;
  bool _startValuesOverridden = false;

  // Inputs
  double _daysUntilRace = 10.0; // days until race (1 to 21)
  double _currentCtl = 65.0; // current fitness (20 to 120)
  double _currentAtl = 85.0; // current fatigue (20 to 150)
  int _selectedStrategy = 0; // 0 = Exponential, 1 = Linear, 2 = Step

  // Calculations
  double _projectedTsb = 0.0;
  double _projectedCtl = 0.0;
  double _projectedAtl = 0.0;
  String _tsbZone = 'Superkompenzace';
  String _aiAdvice = '';
  Color _tsbColor = _neonGold;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF38BDF8); // CTL / Fitness
  static const Color _neonPink = Color(0xFFFF2A85); // ATL / Fatigue
  static const Color _neonGold = Color(
    0xFFFFD700,
  ); // TSB / Form / Supercompensation
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _recalculateTaperMetrics(notifyRoot: false);
    _loadStartingState();
  }

  @override
  void dispose() {
    _controlsTick.dispose();
    super.dispose();
  }

  Future<void> _loadStartingState() async {
    try {
      final sessionsFuture = _trainingService.getAllTrainingSessions();
      final zoneConfigFuture = UserProfileService()
          .getProfile()
          .then((profile) => profile.zoneConfig)
          .catchError((_) => UserZoneConfig.withDefaults());
      final results = await Future.wait<Object>([
        sessionsFuture,
        zoneConfigFuture,
      ]);
      final sessions = results[0] as List<TrainingSession>;
      final zoneConfig = results[1] as UserZoneConfig;

      final snapshot = await compute(_buildTaperLoadIsolate, (
        sessions: List<TrainingSession>.unmodifiable(sessions),
        zoneConfig: zoneConfig,
      ));

      if (!mounted) return;
      setState(() {
        _loadSnapshot = snapshot;
        _isLoadingSnapshot = false;
        if (snapshot.hasAnyData && !_startValuesOverridden) {
          _currentCtl = snapshot.ctl.clamp(20.0, 120.0);
          _currentAtl = snapshot.atl.clamp(20.0, 150.0);
        }
        _recalculateTaperMetrics(notifyRoot: false);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingSnapshot = false);
    }
  }

  /// One line telling the athlete whether the projection starts from real data.
  String _startingStateProvenance() {
    if (_isLoadingSnapshot) {
      return 'Loading your current fitness and fatigue…'.tr(context);
    }

    final snapshot = _loadSnapshot;
    if (snapshot == null || !snapshot.hasAnyData) {
      return 'No workouts yet, so set starting CTL/ATL manually — the projection is model-only.'
          .tr(context);
    }
    if (_startValuesOverridden) {
      return 'You adjusted the starting values manually. Actual: CTL {ctl}, ATL {atl}.'
          .trWith({
            'ctl': snapshot.ctl.toStringAsFixed(1),
            'atl': snapshot.atl.toStringAsFixed(1),
          });
    }
    if (!snapshot.isFitnessReliable) {
      return 'Loaded from your {count} workouts, but history is still short ({days} days) — CTL is underestimated.'
          .trWith({
            'count': '${snapshot.sessionCount}',
            'days': '${snapshot.historyDays}',
          });
    }
    return 'Loaded from your training log: CTL {ctl}, ATL {atl}.'.trWith({
      'ctl': snapshot.ctl.toStringAsFixed(1),
      'atl': snapshot.atl.toStringAsFixed(1),
    });
  }

  void _recalculateTaperMetrics({bool notifyRoot = true}) {
    void updateValues() {
      final days = _daysUntilRace.toInt();

      // Banister decay coefficients (typical athletic constants: fitness decay tau1=15 days, fatigue decay tau2=7 days)
      const double tau1 = 15.0; // Fitness decay constant
      const double tau2 = 7.0; // Fatigue decay constant

      double ctl = _currentCtl;
      double atl = _currentAtl;

      // Project CTL and ATL over the days based on chosen strategy
      for (int i = 1; i <= days; i++) {
        // Daily training load multiplier depending on strategy
        double dailyLoadFactor = 1.0;
        final double ratio = i / days;

        if (_selectedStrategy == 0) {
          // Exponential fast taper: drop load quickly early on, keeping intensity
          dailyLoadFactor = 0.15 + 0.85 * math.pow(2.718, -3.0 * ratio);
        } else if (_selectedStrategy == 1) {
          // Linear taper: steady straight decrease
          dailyLoadFactor = 1.0 - 0.70 * ratio;
        } else {
          // Step taper: sudden drop to 40% volume and hold
          dailyLoadFactor = 0.40;
        }

        // Project next day load (relative to base CTL)
        final double projectedDayLoad = _currentCtl * dailyLoadFactor;

        // Banister recursive formula
        ctl =
            ctl * math.pow(2.718, -1.0 / tau1) +
            projectedDayLoad * (1.0 - math.pow(2.718, -1.0 / tau1));
        atl =
            atl * math.pow(2.718, -1.0 / tau2) +
            projectedDayLoad * (1.0 - math.pow(2.718, -1.0 / tau2));
      }

      _projectedCtl = ctl;
      _projectedAtl = atl;
      _projectedTsb = ctl - atl;

      // Classify TSB (Training Stress Balance)
      if (_projectedTsb < 0.0) {
        _tsbZone = 'Overload / Fatigue Zone'.tr();
        _tsbColor = _neonPink;
        _aiAdvice =
            'Caution! Your taper is too short or intense. On race day you will start with accumulated muscle fatigue, limiting full neuromuscular recruitment. Consider reducing total volume by another 20%.'
                .tr();
      } else if (_projectedTsb < 15.0) {
        _tsbZone = 'Transitional Recovery Zone'.tr();
        _tsbColor = _neonCyan;
        _aiAdvice =
            'Your fatigue is dropping, though peak form is not quite there yet. You are on the right track — consider extra sleep and capping longer runs at 30 minutes.'
                .tr();
      } else if (_projectedTsb <= 25.0) {
        _tsbZone = 'SUPERCOMPENSATION ZONE'.tr();
        _tsbColor = _neonGold;
        _aiAdvice =
            'Spot on! You found the ideal balance: fatigue is near its minimum while fitness stays high. Muscle glycogen is topped up and ready for explosive stride power — prime race readiness!'
                .tr();
      } else if (_projectedTsb <= 30.0) {
        _tsbZone = 'High Freshness Zone'.tr();
        _tsbColor = _neonCyan;
        _aiAdvice =
            'You are very well rested, though muscle tone may start softening slightly. Add 2–3 short strides at race pace to awaken fast-twitch fibers.'
                .tr();
      } else {
        _tsbZone = 'Detraining Zone'.tr();
        _tsbColor = _neonPink;
        _aiAdvice =
            'Your rest period is too long or complete. Fitness (CTL) has dropped enough to lose aerobic enzymes and cardiovascular sharpness. Add a light tempo run soon!'
                .tr();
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
          'AI Supercompensation'.tr(),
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
              // Header description
              Text(
                'BANISTER TAPER & SUPERCOMPENSATION MODEL'.tr(),
                style: const TextStyle(
                  color: AppTheme.accessibleAmber,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mathematical projection of race-day peaking. The Banister model relates fitness (CTL), fatigue (ATL), and form (TSB) to find your ideal supercompensation window.'
                    .tr(context),
                style: const TextStyle(
                  color: AppTheme.shellMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 1. Banister Curves Graphic Card
              ValueListenableBuilder<int>(
                valueListenable: _controlsTick,
                builder: (context, _, _) => CyraCard(
                  tone: CyraCardTone.dark,
                  elevation: CyraElevation.e2,
                  glow: _tsbColor.withValues(alpha: 0.12),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _tsbZone.toUpperCase(),
                                  style: TextStyle(
                                    color: _tsbColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Projected race-day form: TSB {tsb}'.trWith({
                                    'tsb': _projectedTsb.toStringAsFixed(1),
                                  }),
                                  style: const TextStyle(
                                    color: _textWhite,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    fontFeatures: [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          CyraBadge(
                            label: _selectedStrategy == 0
                                ? 'EXPONENTIAL TAPER'.tr()
                                : (_selectedStrategy == 1
                                      ? 'LINEAR TAPER'.tr()
                                      : 'STEP TAPER'.tr()),
                            accent: _tsbColor,
                            variant: CyraBadgeVariant.subtle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Banister Curves Painter
                      SizedBox(
                        height: 160,
                        width: double.infinity,
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label:
                                'Banister taper curves chart: CTL ${_currentCtl.round()}, ATL ${_currentAtl.round()}, $_daysUntilRace days until race',
                            child: CustomPaint(
                              painter: _BanisterCurvesPainter(
                                daysUntilRace: _daysUntilRace,
                                currentCtl: _currentCtl,
                                currentAtl: _currentAtl,
                                strategy: _selectedStrategy,
                                colorCyan: _neonCyan,
                                colorPink: _neonPink,
                                colorGold: _neonGold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Non-color stroke + marker legend (WCAG 2.2 SC 1.4.1)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          AccessibleLegendItem(
                            swatch: const VisualStrokeSwatch(
                              color: _neonCyan,
                              pattern: VisualStrokePattern.solid,
                              glyph: VisualGlyphShape.hollowSquare,
                              width: 22,
                              height: 10,
                              strokeWidth: 2.0,
                            ),
                            label: 'Kondice (CTL)'.tr(),
                            textStyle: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                            ),
                          ),
                          AccessibleLegendItem(
                            swatch: const VisualStrokeSwatch(
                              color: _neonPink,
                              pattern: VisualStrokePattern.dashed,
                              glyph: VisualGlyphShape.triangle,
                              width: 22,
                              height: 10,
                              strokeWidth: 2.0,
                            ),
                            label: 'Fatigue (ATL)'.tr(context),
                            textStyle: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                            ),
                          ),
                          AccessibleLegendItem(
                            swatch: const VisualStrokeSwatch(
                              color: _neonGold,
                              pattern: VisualStrokePattern.dotted,
                              glyph: VisualGlyphShape.diamond,
                              width: 22,
                              height: 10,
                              strokeWidth: 2.0,
                            ),
                            label: 'Forma (TSB)'.tr(),
                            textStyle: TextStyle(
                              color: _textMuted,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Tapering Strategy Selector
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e1,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TAPERING STRATEGY:'.tr(context),
                      style: const TextStyle(
                        color: _textWhite,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      role: SemanticsRole.radioGroup,
                      container: true,
                      explicitChildNodes: true,
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildStrategyButton(
                              0,
                              'EXPONENTIAL\n(Scientific)',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildStrategyButton(1, 'LINEAR\n(Classic)'),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _buildStrategyButton(2, 'STEP\n(Drop)'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Input Sliders
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e1,
                padding: const EdgeInsets.all(18),
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'DAYS UNTIL RACE'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '{days} days'.trWith({
                              'days': '${_daysUntilRace.toInt()}',
                            }),
                            style: const TextStyle(
                              color: _neonGold,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Days until race',
                        child: AccessibleAdaptiveSlider(
                          label: 'Days until race',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} d',
                          activeColor: _neonGold,
                          inactiveColor: AppTheme.progressTrack,
                          min: 1.0,
                          max: 21.0,
                          divisions: 20,
                          value: _daysUntilRace,
                          onChanged: (val) {
                            _daysUntilRace = val;
                            _recalculateTaperMetrics(notifyRoot: false);
                          },
                        ),
                      ),
                      const Divider(color: Colors.white10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'CURRENT FITNESS (CTL)'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_currentCtl.toInt()} TSS/d',
                            style: const TextStyle(
                              color: _neonCyan,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Current fitness CTL',
                        child: AccessibleAdaptiveSlider(
                          label: 'Current fitness CTL',
                          semanticFormatterCallback: (double v) =>
                              v == v.roundToDouble()
                              ? '${v.round()}'
                              : v.toStringAsFixed(1),
                          activeColor: _neonCyan,
                          inactiveColor: AppTheme.progressTrack,
                          min: 20.0,
                          max: 120.0,
                          divisions: 100,
                          value: _currentCtl,
                          onChanged: (val) {
                            _currentCtl = val;
                            _startValuesOverridden = true;
                            _recalculateTaperMetrics(notifyRoot: false);
                          },
                        ),
                      ),
                      const Divider(color: Colors.white10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'CURRENT FATIGUE (ATL)'.tr(),
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${_currentAtl.toInt()} TSS/d',
                            style: const TextStyle(
                              color: _neonPink,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Semantics(
                        label: 'Current fatigue ATL',
                        child: AccessibleAdaptiveSlider(
                          label: 'Current fatigue ATL',
                          semanticFormatterCallback: (double v) =>
                              '${v.round()} TSS/d',
                          activeColor: _neonPink,
                          inactiveColor: AppTheme.progressTrack,
                          min: 20.0,
                          max: 150.0,
                          divisions: 130,
                          value: _currentAtl,
                          onChanged: (val) {
                            _currentAtl = val;
                            _startValuesOverridden = true;
                            _recalculateTaperMetrics(notifyRoot: false);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _startingStateProvenance(),
                        style: const TextStyle(
                          color: _textMuted,
                          fontSize: 10,
                          height: 1.4,
                        ),
                      ),
                      if (_startValuesOverridden &&
                          (_loadSnapshot?.hasAnyData ?? false))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () {
                              HapticService.selection();
                              final snapshot = _loadSnapshot;
                              if (snapshot == null) return;
                              _startValuesOverridden = false;
                              _currentCtl = snapshot.ctl.clamp(20.0, 120.0);
                              _currentAtl = snapshot.atl.clamp(20.0, 150.0);
                              _recalculateTaperMetrics(notifyRoot: false);
                            },
                            child: Text(
                              'Reset to my actual data'.tr(),
                              style: const TextStyle(
                                color: _neonCyan,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 4. Biomarker metrics panel
              SemanticHeading(
                level: 2,
                child: Text(
                  'PROJECTED FITNESS BIOMETRICS'.tr(),
                  style: const TextStyle(
                    color: _neonGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e2,
                padding: const EdgeInsets.all(18),
                child: ValueListenableBuilder<int>(
                  valueListenable: _controlsTick,
                  builder: (context, _, _) => Column(
                    children: [
                      _buildMetricRow(
                        title: 'Projected form (TSB)'.tr(context),
                        value: '${_projectedTsb.toStringAsFixed(1)} TSB',
                        color: _tsbColor,
                        subtitle: 'Your net muscular freshness'.tr(context),
                      ),
                      const Divider(color: Colors.white10),
                      _buildMetricRow(
                        title: 'Projected fitness (CTL)'.tr(context),
                        value: '${_projectedCtl.toStringAsFixed(1)} ctl',
                        color: _neonCyan,
                        subtitle: 'Remaining aerobic capacity'.tr(context),
                      ),
                      const Divider(color: Colors.white10),
                      _buildMetricRow(
                        title: 'Projected fatigue (ATL)'.tr(context),
                        value: '${_projectedAtl.toStringAsFixed(1)} atl',
                        color: _neonPink,
                        subtitle: 'Dissipated metabolic stress'.tr(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 5. Detailed AI Strategy
              SemanticHeading(
                level: 2,
                child: Text(
                  'AI TAPERING RECOMMENDATIONS'.tr(),
                  style: const TextStyle(
                    color: _neonGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              CyraCard(
                tone: CyraCardTone.dark,
                elevation: CyraElevation.e2,
                glow: _neonGold.withValues(alpha: 0.1),
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: _neonGold,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ANALYSIS AND RECOMMENDED PROTOCOL'.tr(),
                          style: const TextStyle(
                            color: _neonGold,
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
                      builder: (context, _, _) => Text(
                        _aiAdvice,
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    Text(
                      'METODIKA PRO TAPER:'.tr(),
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cut volume (running distance) by 40–60%, while keeping intensity (speed)! Research shows race-pace efforts at low volume preserve muscle tone without accumulating fatigue.'
                          .tr(context),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 11,
                        height: 1.4,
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

  Widget _buildStrategyButton(int index, String label) {
    final isSelected = _selectedStrategy == index;
    return CyraFocusableTap(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      onTap: () {
        HapticService.selection();
        setState(() {
          _selectedStrategy = index;
          _recalculateTaperMetrics(notifyRoot: false);
        });
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? _neonGold.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? _neonGold.withValues(alpha: 0.4)
                : Colors.white10,
          ),
        ),
        child: Text(
          label.tr(),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? _neonGold : _textMuted,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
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
              fontSize: 13,
              fontWeight: FontWeight.w900,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _BanisterCurvesPainter extends CustomPainter {
  final double daysUntilRace;
  final double currentCtl;
  final double currentAtl;
  final int strategy;
  final Color colorCyan; // CTL
  final Color colorPink; // ATL
  final Color colorGold; // TSB

  _BanisterCurvesPainter({
    required this.daysUntilRace,
    required this.currentCtl,
    required this.currentAtl,
    required this.strategy,
    required this.colorCyan,
    required this.colorPink,
    required this.colorGold,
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

    canvas.drawLine(
      Offset(0, height * 0.6),
      Offset(width, height * 0.6),
      axisPaint,
    );

    final int days = daysUntilRace.toInt();
    const double tau1 = 15.0;
    const double tau2 = 7.0;

    // Calculate curve points over 21 projected days
    final ctlPoints = <Offset>[];
    final atlPoints = <Offset>[];
    final tsbPoints = <Offset>[];

    double ctl = currentCtl;
    double atl = currentAtl;

    for (int i = 0; i <= 21; i++) {
      final double x = (i / 21) * width;

      if (i > 0) {
        // Project daily load factor
        double dailyLoadFactor = 1.0;
        final double ratio = i / 21;

        if (strategy == 0) {
          dailyLoadFactor = 0.15 + 0.85 * math.pow(2.718, -3.0 * ratio);
        } else if (strategy == 1) {
          dailyLoadFactor = 1.0 - 0.70 * ratio;
        } else {
          dailyLoadFactor = 0.40;
        }

        final double projectedDayLoad = currentCtl * dailyLoadFactor;

        ctl =
            ctl * math.pow(2.718, -1.0 / tau1) +
            projectedDayLoad * (1.0 - math.pow(2.718, -1.0 / tau1));
        atl =
            atl * math.pow(2.718, -1.0 / tau2) +
            projectedDayLoad * (1.0 - math.pow(2.718, -1.0 / tau2));
      }

      final double tsb = ctl - atl;

      // Map CTL to height (range 0 to 120)
      final double ctlY = height * (1.0 - (ctl / 150.0).clamp(0.0, 1.0) * 0.8);
      // Map ATL to height (range 0 to 150)
      final double atlY = height * (1.0 - (atl / 180.0).clamp(0.0, 1.0) * 0.8);
      // Map TSB to height (range -60 to 60, zero line is at 60% height)
      final double tsbY =
          height * 0.6 - (tsb / 60.0).clamp(-1.0, 1.0) * height * 0.45;

      ctlPoints.add(Offset(x, ctlY));
      atlPoints.add(Offset(x, atlY));
      tsbPoints.add(Offset(x, tsbY));
    }

    // Draw lines with distinct dash patterns + markers + inline tags (SC 1.4.1)
    final Paint linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    void drawMarkers(List<Offset> pts, VisualGlyphShape shape, Color color) {
      if (pts.isEmpty) return;
      final step = (pts.length / 4).ceil().clamp(1, pts.length);
      for (var i = 0; i < pts.length; i += step) {
        drawVisualGlyph(canvas, pts[i], 3.0, shape, color, strokeWidth: 1.2);
      }
      drawVisualGlyph(canvas, pts.last, 3.2, shape, color, strokeWidth: 1.2);
    }

    // 1. Fitness / CTL (Solid + Hollow Square)
    final ctlPath = Path()..moveTo(ctlPoints.first.dx, ctlPoints.first.dy);
    for (var pt in ctlPoints) {
      ctlPath.lineTo(pt.dx, pt.dy);
    }
    linePaint.color = colorCyan.withValues(alpha: 0.85);
    drawPatternedPath(canvas, ctlPath, linePaint, VisualStrokePattern.solid);
    drawMarkers(ctlPoints, VisualGlyphShape.hollowSquare, colorCyan);

    // 2. Fatigue / ATL (Dashed + Triangle)
    final atlPath = Path()..moveTo(atlPoints.first.dx, atlPoints.first.dy);
    for (var pt in atlPoints) {
      atlPath.lineTo(pt.dx, pt.dy);
    }
    linePaint.color = colorPink.withValues(alpha: 0.85);
    drawPatternedPath(canvas, atlPath, linePaint, VisualStrokePattern.dashed);
    drawMarkers(atlPoints, VisualGlyphShape.triangle, colorPink);

    // 3. Form / TSB (Dotted + Diamond)
    final tsbPath = Path()..moveTo(tsbPoints.first.dx, tsbPoints.first.dy);
    for (var pt in tsbPoints) {
      tsbPath.lineTo(pt.dx, pt.dy);
    }
    linePaint.color = colorGold;
    linePaint.strokeWidth = 2.4;
    drawPatternedPath(
      canvas,
      tsbPath,
      linePaint,
      VisualStrokePattern.dotted,
      gapLength: 4.0,
    );
    drawMarkers(tsbPoints, VisualGlyphShape.diamond, colorGold);

    // Inline right-edge curve tags
    final double tagX = (width - 18).clamp(20.0, width);
    drawLabelPill(
      canvas,
      Offset(tagX, ctlPoints.last.dy.clamp(8.0, height - 8.0)),
      'CTL',
      backgroundColor: colorCyan.withValues(alpha: 0.88),
      textColor: const Color(0xFF06111F),
      fontSize: 7.5,
    );
    drawLabelPill(
      canvas,
      Offset(tagX, atlPoints.last.dy.clamp(8.0, height - 8.0)),
      'ATL',
      backgroundColor: colorPink.withValues(alpha: 0.88),
      textColor: Colors.white,
      fontSize: 7.5,
    );
    drawLabelPill(
      canvas,
      Offset(tagX, tsbPoints.last.dy.clamp(8.0, height - 8.0)),
      'TSB',
      backgroundColor: colorGold.withValues(alpha: 0.92),
      textColor: const Color(0xFF06111F),
      fontSize: 7.5,
    );

    // Highlight projected day indicator
    final double indicatorX = (daysUntilRace / 21) * width;

    final Paint indicatorPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(indicatorX, 0),
      Offset(indicatorX, height),
      indicatorPaint,
    );

    // Golden dot in intersection of Form (TSB)
    final int idx = days.clamp(0, 21);
    final targetOffset = tsbPoints[idx];

    final dotOuterPaint = Paint()
      ..color = colorGold.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(targetOffset, 8.0, dotOuterPaint);

    final dotInnerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(targetOffset, 3.0, dotInnerPaint);
  }

  @override
  bool shouldRepaint(covariant _BanisterCurvesPainter oldDelegate) =>
      oldDelegate.daysUntilRace != daysUntilRace ||
      oldDelegate.currentCtl != currentCtl ||
      oldDelegate.currentAtl != currentAtl ||
      oldDelegate.strategy != strategy ||
      oldDelegate.colorCyan != colorCyan ||
      oldDelegate.colorPink != colorPink ||
      oldDelegate.colorGold != colorGold;
}
