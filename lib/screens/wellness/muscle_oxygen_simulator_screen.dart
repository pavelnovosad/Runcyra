import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/wellness/muscle_oxygenation_service.dart';
import '../../services/audio/audio_ar_pacing_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/common/single_pointer_orbit_controls.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../localization/app_strings.dart';

class MuscleOxygenSimulatorScreen extends StatefulWidget {
  const MuscleOxygenSimulatorScreen({super.key});

  @override
  State<MuscleOxygenSimulatorScreen> createState() =>
      _MuscleOxygenSimulatorScreenState();
}

class _MuscleOxygenSimulatorScreenState
    extends State<MuscleOxygenSimulatorScreen> {
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isSprinting = false;
  final ValueNotifier<int> _simTick = ValueNotifier<int>(0);
  String? _cachedDerivedKey;
  MuscleOxygenSnapshot? _cachedMuscleSnapshot;
  Map<String, double>? _cachedCoRunnerCoords;
  String? _cachedCoRunnerFeedback;

  // Feature 91 & 96: Multi-Muscle SmO2 Sync & Svalová Asymetrie
  double _currentSmO2Left = 76.5;
  double _currentSmO2Right = 75.2;
  double _currentTHbLeft = 12.1;
  double _currentTHbRight = 11.9;
  double _asymmetryPercent = 1.3;

  // Global aggregate values for older integrations
  double _currentSmO2 = 76.5;
  double _currentTHb = 12.1;

  int _heartRate = 110;
  final int _maxHeartRate = 192;
  double _coRunnerDistanceDelta = 0.0; // meters

  // Feature 93: Vasodilation Efficiency Index
  double _vasodilationEfficiency = 88.0; // %

  // Feature 94: Muscle Oxygenation Recovery Rate
  double _recoveryRatePercentPerMin = 0.0; // %/min

  // Feature 95: SmO2/HR Cross-Correlation Lag
  int _correlationLagSeconds = 12; // seconds

  // Feature 98: Interval Coach state
  bool _intervalReadyAlertFlashed = false;

  // RPG State (Feature 100)
  bool _overdriveUnlocked = false;

  // Historical streams for graphing
  final List<double> _smo2History = [];
  final List<double> _thbHistory = [];
  final List<double> _smo2RightHistory = [];

  // 3D Muscle Fatigue Map state variables
  bool _is3DView = true;
  double _rotationX = -0.3;
  double _rotationY = 0.3;
  final ValueNotifier<({double rx, double ry})> _rotationNotifier =
      ValueNotifier<({double rx, double ry})>((rx: -0.3, ry: 0.3));
  String _selectedMuscle = '';
  double _selectedMuscleSmO2 = 0.0;
  double _selectedMuscleTHb = 0.0;
  bool _map3DFocused = false;
  bool _map2DFrontFocused = false;
  bool _map2DBackFocused = false;
  int _keyboardMuscleIndex = -1;
  static const List<String> _keyboardMuscles = <String>[
    'left_quad',
    'right_quad',
    'left_hamstring',
    'right_hamstring',
    'left_calf',
    'right_calf',
    'left_glute',
    'right_glute',
  ];

  // Aesthetics (Apple Fitness+ × WHOOP 4.0 functional palette)
  static const Color _neonCyan = Color(0xFF0A84FF); // SmO2 L
  static const Color _neonGreen = Color(0xFF30D158); // SmO2 R / Recovery
  static const Color _neonPink = Color(0xFFFF2D55); // Heart Rate
  static const Color _neonPurple = Color(0xFFBF5AF2); // tHb
  static const Color _neonRed = Color(0xFFFF453A); // Sprint / Hypoxia
  static const Color _neonAmber = Color(0xFFFF9F0A); // Warning/Transition
  static const Color _textWhite = Color(0xFFFFFFFF);
  static const Color _textMuted = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    // Pre-fill history with nice baseline values
    for (int i = 0; i < 40; i++) {
      _smo2History.add(75.0 + math.sin(i / 3.0) * 1.2);
      _smo2RightHistory.add(74.0 + math.cos(i / 3.0) * 1.0);
      _thbHistory.add(12.0 + math.cos(i / 4.0) * 0.1);
    }
    _startSimulation();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _simTick.dispose();
    _rotationNotifier.dispose();
    super.dispose();
  }

  void _startSimulation() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (AppMotion.pauseLiveUpdates.value ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }

      _elapsedSeconds++;

      // Simulating physiological streams based on active interval mode
      if (_isSprinting) {
        if (_heartRate < 182) _heartRate += 3;

        // SmO2 left/right drop differently representing biomechanical load difference
        _currentSmO2Left = math.max(
          34.0,
          _currentSmO2Left - 2.1 + math.sin(_elapsedSeconds) * 0.3,
        );
        _currentSmO2Right = math.max(
          36.0,
          _currentSmO2Right - 1.8 + math.cos(_elapsedSeconds) * 0.4,
        );

        _currentTHbLeft = math.min(14.2, _currentTHbLeft + 0.11);
        _currentTHbRight = math.min(13.6, _currentTHbRight + 0.08);

        _coRunnerDistanceDelta += 0.8;
        _recoveryRatePercentPerMin = 0.0;
        _intervalReadyAlertFlashed = false;

        // Vasodilation drop slightly due to dynamic vasoconstriction spikes during extreme sprint peaks
        _vasodilationEfficiency = math.max(50.0, _vasodilationEfficiency - 1.2);
      } else {
        if (_heartRate > 115) _heartRate -= 2;

        // Recovery: saturating muscles back to baseline
        _currentSmO2Left = math.min(
          79.5,
          _currentSmO2Left + 1.6 + math.sin(_elapsedSeconds) * 0.2,
        );
        _currentSmO2Right = math.min(
          78.0,
          _currentSmO2Right + 1.4 + math.cos(_elapsedSeconds) * 0.25,
        );

        _currentTHbLeft = math.max(12.1, _currentTHbLeft - 0.07);
        _currentTHbRight = math.max(11.9, _currentTHbRight - 0.06);

        _coRunnerDistanceDelta = math.max(-18.0, _coRunnerDistanceDelta - 0.6);

        // Calculate recovery rate (Feature 94)
        _recoveryRatePercentPerMin =
            22.5 + math.sin(_elapsedSeconds * 0.2) * 1.5;

        // Vasodilation expands during recovery
        _vasodilationEfficiency = math.min(96.0, _vasodilationEfficiency + 1.8);
      }

      // Global values for older widgets
      _currentSmO2 = _currentSmO2Left;
      _currentTHb = _currentTHbLeft;

      // Calculate asymmetry (Feature 96)
      _asymmetryPercent = (_currentSmO2Left - _currentSmO2Right).abs();

      // Calculate dynamic vascular delay (Feature 95)
      _correlationLagSeconds =
          10 + (_heartRate > 150 ? (_heartRate - 150) ~/ 8 : 0);

      // Add to historical lists & trim
      _smo2History.add(_currentSmO2Left);
      if (_smo2History.length > 40) _smo2History.removeAt(0);

      _smo2RightHistory.add(_currentSmO2Right);
      if (_smo2RightHistory.length > 40) _smo2RightHistory.removeAt(0);

      _thbHistory.add(_currentTHbLeft);
      if (_thbHistory.length > 40) _thbHistory.removeAt(0);

      _simTick.value++;
    });
  }

  void _toggleSprint(bool sprint) {
    setState(() {
      _isSprinting = sprint;
    });
  }

  void _refreshDerivedTelemetry() {
    final key =
        '${_currentSmO2.toStringAsFixed(2)}|${_currentTHb.toStringAsFixed(2)}|$_heartRate|$_isSprinting|${_coRunnerDistanceDelta.toStringAsFixed(2)}';
    if (_cachedDerivedKey == key &&
        _cachedMuscleSnapshot != null &&
        _cachedCoRunnerCoords != null &&
        _cachedCoRunnerFeedback != null) {
      return;
    }
    _cachedDerivedKey = key;
    _cachedMuscleSnapshot = MuscleOxygenationService.instance
        .analyzeMuscleState(
          smo2: _currentSmO2,
          thb: _currentTHb,
          currentHeartRate: _heartRate,
          maxHeartRate: _maxHeartRate,
        );
    _cachedCoRunnerCoords = AudioArPacingService.instance
        .calculateSpatialCoordinates(
          currentPaceMinKm: _isSprinting ? 3.8 : 5.8,
          targetPaceMinKm: 4.5,
          distanceDeltaMeters: _coRunnerDistanceDelta,
        );
    _cachedCoRunnerFeedback = AudioArPacingService.instance
        .generateCoRunnerAudioFeedback(_coRunnerDistanceDelta);
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.cardio,
      hueShift: 0.67,
      title: Text(
        'Muscle Oxygen Telemetry'.tr(),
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
              const SimulatedLabBanner(),
              const SizedBox(height: 12),
              // Header description
              Text(
                'LIVE MUSCLE OXYGEN & 3D pacing TELEMETRY'.tr(),
                style: TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Real-time optical reading of muscle oxygen saturation (SmO2) and hemoglobin (tHb) with synchronized 3D audio pacing cues.'
                    .tr(),
                style: TextStyle(color: _textMuted, fontSize: 12, height: 1.45),
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<int>(
                valueListenable: _simTick,
                builder: (context, _, _) {
                  _refreshDerivedTelemetry();
                  final muscleSnapshot = _cachedMuscleSnapshot!;
                  final coRunnerCoords = _cachedCoRunnerCoords!;
                  final coRunnerFeedback = _cachedCoRunnerFeedback!;

                  // Feature 92: Hypoxia alerts
                  final bool leftHypoxia = _currentSmO2Left < 42.0;
                  final bool rightHypoxia = _currentSmO2Right < 42.0;
                  final bool localHypoxiaWarning = leftHypoxia || rightHypoxia;

                  // Feature 97: Svalový anaerobní zlom limit check
                  final bool anaerobicBreakLeft = _currentSmO2Left < 46.0;
                  final bool anaerobicBreakRight = _currentSmO2Right < 46.0;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildMuscleMapSection(),
                      const SizedBox(height: 16),
                      _buildMultiMuscleSyncCard(localHypoxiaWarning),
                      const SizedBox(height: 16),

                      // FEATURE 98: SmO2 Guided Interval Coach
                      _buildIntervalCoachCard(),
                      const SizedBox(height: 16),

                      // 1. Live Physiological Dashboard Card (Upgraded with Dual Graph)
                      CyraCard(
                        radius: 24,
                        padding: const EdgeInsets.all(18),
                        glow: _isSprinting
                            ? _neonRed.withValues(alpha: 0.15)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.query_stats,
                                      color: _neonCyan,
                                      size: 18,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'PHYSIOLOGY DECK'.tr(),
                                      style: TextStyle(
                                        color: _textWhite,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _isSprinting
                                        ? _neonRed.withValues(alpha: 0.15)
                                        : _neonGreen.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: _isSprinting
                                          ? _neonRed.withValues(alpha: 0.4)
                                          : _neonGreen.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    _isSprinting
                                        ? 'SPRINT INTERVAL'
                                        : 'ACTIVE RECOVERY'.tr(),
                                    style: TextStyle(
                                      color: _isSprinting
                                          ? _neonRed
                                          : _neonGreen,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),

                            // Metrics Grid (SmO2 Left, SmO2 Right, HR bpm)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildMetricStat(
                                  'SmO2 Left'.tr(),
                                  '${_currentSmO2Left.toStringAsFixed(1)}%',
                                  _neonCyan,
                                ),
                                _buildMetricStat(
                                  'SmO2 Right'.tr(),
                                  '${_currentSmO2Right.toStringAsFixed(1)}%',
                                  _neonGreen,
                                ),
                                _buildMetricStat(
                                  'Heart Rate'.tr(),
                                  '$_heartRate bpm',
                                  _isSprinting ? _neonRed : _neonGreen,
                                ),
                              ],
                            ),
                            const Divider(color: Colors.white10, height: 28),

                            // Live SmO2 Neon Graph
                            Text(
                              'DUAL MUSCLE OSCILLOSCOPE (SmO2 LEFT vs RIGHT %)'
                                  .tr(),
                              style: TextStyle(
                                color: _textWhite,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 10),

                            SizedBox(
                              height: 130,
                              width: double.infinity,
                              child: RepaintBoundary(
                                child: Semantics(
                                  image: true,
                                  label:
                                      'Live muscle oxygen SmO2 and hemoglobin tHb dual graph',
                                  child: ExcludeSemantics(
                                    child: CustomPaint(
                                      painter: _LivePhysioDualGraphPainter(
                                        smo2LeftHistory: _smo2History,
                                        smo2RightHistory: _smo2RightHistory,
                                        thbHistory: _thbHistory,
                                        colorCyan: _neonCyan,
                                        colorGreen: _neonGreen,
                                        colorPurple: _neonPurple,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Legend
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
                                Text(
                                  'Left Quad'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: _neonGreen,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Right Quad'.tr(),
                                  style: TextStyle(
                                    color: _textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // FEATURE 95 & 93: Cross-Correlation Lag & Vasodilation
                      _buildVascularDynamicsCard(),
                      const SizedBox(height: 16),

                      // FEATURE 99: Local Fatigue Profile Diagnostic
                      _buildFatigueProfileCard(
                        anaerobicBreakLeft,
                        anaerobicBreakRight,
                      ),
                      const SizedBox(height: 16),

                      // FEATURE 100: RPG Overdrive Hub
                      _buildRpgOverdriveCard(),
                      const SizedBox(height: 16),

                      // 2. Metabolic State & Czech Advice Card (Upgraded)
                      CyraCard(
                        radius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.bolt,
                                  color: _neonAmber,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'MUSCLE METABOLIC STATE'.tr(),
                                  style: TextStyle(
                                    color: _neonAmber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  muscleSnapshot.metabolicState.toUpperCase(),
                                  style: TextStyle(
                                    color: _currentSmO2Left < 48
                                        ? _neonRed
                                        : (_currentSmO2Left < 60
                                              ? _neonAmber
                                              : _neonCyan),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              muscleSnapshot.czechAdvice,
                              style: const TextStyle(
                                color: _textWhite,
                                fontSize: 12,
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Spatial Audio Co-Runner HUD (Upgraded)
                      CyraCard(
                        radius: 24,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.spatial_audio_off_rounded,
                                  color: _neonCyan,
                                  size: 20,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  '3D SPATIAL AUDIO CO-RUNNER HUD'.tr(),
                                  style: TextStyle(
                                    color: _neonCyan,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Acoustic Coordinates Indicator
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildCoordBadge(
                                  'X (Levo/Pravo)',
                                  '${coRunnerCoords['x']!.toStringAsFixed(1)}m',
                                ),
                                _buildCoordBadge(
                                  'Y (Step height)'.tr(),
                                  '${coRunnerCoords['y']!.toStringAsFixed(2)}m',
                                ),
                                _buildCoordBadge(
                                  'Z (Distance)'.tr(),
                                  '${coRunnerCoords['z']!.toStringAsFixed(1)}m',
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // Czech Speech Feedback Box
                            CyraCard(
                              radius: 16,
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.volume_up_rounded,
                                    color: _neonCyan,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'SPATIAL AUDIO NAVIGATION (TTS)'.tr(),
                                          style: TextStyle(
                                            color: _neonCyan,
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '"$coRunnerFeedback"',
                                          style: const TextStyle(
                                            color: _textWhite,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            fontStyle: FontStyle.italic,
                                            height: 1.4,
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
                      const SizedBox(height: 24),

                      // 4. Heavy Simulation Controllers (Sprint / Recovery)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _neonGreen,
                                side: const BorderSide(
                                  color: _neonGreen,
                                  width: 1.5,
                                ),
                                minimumSize: const Size.fromHeight(56),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              onPressed: _isSprinting
                                  ? () => _toggleSprint(false)
                                  : null,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.directions_walk_rounded, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'REGENERACE'.tr(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _neonRed,
                                foregroundColor: _textWhite,
                                minimumSize: const Size.fromHeight(56),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                elevation: 10,
                                shadowColor: _neonRed.withValues(alpha: 0.4),
                              ),
                              onPressed: !_isSprinting
                                  ? () => _toggleSprint(true)
                                  : null,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.bolt_rounded, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'START SPRINT'.tr(),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 36),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Feature 91 & 96: Multi-Muscle Sync & Svalová asymetrie card
  Widget _buildMultiMuscleSyncCard(bool localHypoxiaWarning) {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: localHypoxiaWarning ? _neonRed.withValues(alpha: 0.2) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sync_alt_rounded, color: _neonCyan, size: 20),
              const SizedBox(width: 8),
              Text(
                'QUADRICEPS DUAL SYNC (91)'.tr(),
                style: TextStyle(
                  color: _textWhite,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (localHypoxiaWarning)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _neonRed,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'HYPOXIE 🚨'.tr(),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LEFT QUADRICEPS'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: _currentSmO2Left / 100.0,
                      color: _currentSmO2Left < 42.0 ? _neonRed : _neonCyan,
                      backgroundColor: Colors.white10,
                      semanticsLabel: 'Left quadriceps SmO2',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_currentSmO2Left.toStringAsFixed(1)}% SmO2',
                      style: TextStyle(
                        color: _currentSmO2Left < 42.0
                            ? _neonRed
                            : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RIGHT QUADRICEPS'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: _currentSmO2Right / 100.0,
                      color: _currentSmO2Right < 42.0 ? _neonRed : _neonGreen,
                      backgroundColor: Colors.white10,
                      semanticsLabel: 'Right quadriceps SmO2',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_currentSmO2Right.toStringAsFixed(1)}% SmO2',
                      style: TextStyle(
                        color: _currentSmO2Right < 42.0
                            ? _neonRed
                            : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Feature 96: Asymmetry calculation display
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Muscle asymmetry (96):'.tr(),
                style: TextStyle(color: _textMuted, fontSize: 10),
              ),
              Builder(
                builder: (_) {
                  final asymmetryStatus =
                      (_asymmetryPercent > 4.5 ? 'HIGH' : 'Optimal').tr();
                  return Text(
                    '{pct}% {status}'.trWith({
                      'pct': _asymmetryPercent.toStringAsFixed(1),
                      'status': asymmetryStatus,
                    }),
                    style: TextStyle(
                      color: _asymmetryPercent > 4.5 ? _neonAmber : _neonGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
            ],
          ),
          if (localHypoxiaWarning) ...[
            const SizedBox(height: 8),
            Text(
              'Risk of myofibril microtears detected due to muscle hypoxia. Lower sprint intensity.'
                  .tr(),
              style: TextStyle(
                color: _neonRed,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Feature 98: Guided Interval Coach Card
  Widget _buildIntervalCoachCard() {
    final bool ready = _currentSmO2Left >= 70.0 && _currentSmO2Right >= 70.0;

    // Automatically trigger notification once
    if (ready && !_isSprinting && !_intervalReadyAlertFlashed) {
      _intervalReadyAlertFlashed = true;
    }

    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: ready ? _neonGreen.withValues(alpha: 0.15) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined, color: _neonGreen, size: 20),
              const SizedBox(width: 8),
              Text(
                'SmO2 INTENSITY COACH (98)'.tr(),
                style: TextStyle(
                  color: _textWhite,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ready
                      ? _neonGreen.withValues(alpha: 0.15)
                      : _neonAmber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ready ? 'READY TO BLAST' : 'RECOVERING',
                  style: TextStyle(
                    color: ready ? _neonGreen : _neonAmber,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _isSprinting
                ? 'Interval active. Hold until planned finish while monitoring deoxygenation.'
                      .tr()
                : (ready
                      ? 'Muscles fully re-oxygenated (>70% both quads). Ready for the next explosive interval.'
                            .tr()
                      : 'Wait. Oxygenation is still recovering (L: {left}% / R: {right}%). Wait for 70% before starting the next rep.'
                            .trWith({
                              'left': _currentSmO2Left.toStringAsFixed(0),
                              'right': _currentSmO2Right.toStringAsFixed(0),
                            })),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          if (!_isSprinting && !ready) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value:
                          (math.min(_currentSmO2Left, _currentSmO2Right) -
                              40.0) /
                          30.0,
                      color: _neonAmber,
                      backgroundColor: Colors.white10,
                      minHeight: 6,
                      semanticsLabel: 'Muscle oxygen recovery progress',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Recovery rate: +{rate}%/min'.trWith({
                    'rate': _recoveryRatePercentPerMin.toStringAsFixed(1),
                  }),
                  style: const TextStyle(
                    color: _neonGreen,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // Feature 95 & 93: Vascular Dynamics (Cross-correlation & Vasodilation)
  Widget _buildVascularDynamicsCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'VASCULAR VASODILATION DYNAMICS (93 & 95)'.tr(),
            style: TextStyle(
              color: _textWhite,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'INDEX VAZODILATACE (93)'.tr(),
                    style: TextStyle(color: _textMuted, fontSize: 9),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '{value}% efektivita'.trWith({
                      'value': _vasodilationEfficiency.toStringAsFixed(0),
                    }),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'O2 DELIVERY LAG (95)'.tr(),
                    style: TextStyle(color: _textMuted, fontSize: 9),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '{n} sekunda lag|{n} sekundy lag|{n} sekund lag'.trPlural(
                      _correlationLagSeconds,
                    ),
                    style: const TextStyle(
                      color: _neonPurple,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Cross-correlation (SmO2 vs HR) shows how quickly blood flow responds to cardiac demand. Lower lag indicates strong capillarization.'
                .tr(),
            style: TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontStyle: FontStyle.italic,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // Feature 99: Local Fatigue Profile Card
  Widget _buildFatigueProfileCard(bool leftBreak, bool rightBreak) {
    final double cardLimitVal = _heartRate > 165 ? 0.85 : 0.4;
    final double muscleLimitVal = _currentSmO2Left < 50.0 ? 0.9 : 0.35;

    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LOCAL FATIGUE DIAGNOSTICS (99 & 97)'.tr(),
            style: TextStyle(
              color: _textWhite,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'CARDIOVASCULAR LIMIT'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 10,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: cardLimitVal,
                          color: _neonPink,
                          backgroundColor: Colors.white10,
                          semanticsLabel: 'Cardiovascular limit',
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '{pct}% load'.trWith({
                        'pct': (cardLimitVal * 100).toStringAsFixed(0),
                      }),
                      style: const TextStyle(color: Colors.white, fontSize: 9),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'LOCAL MUSCLE LIMIT'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 10,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: muscleLimitVal,
                          color: _neonCyan,
                          backgroundColor: Colors.white10,
                          semanticsLabel: 'Local muscular limit',
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '{pct}% load'.trWith({
                        'pct': (muscleLimitVal * 100).toStringAsFixed(0),
                      }),
                      style: const TextStyle(color: Colors.white, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (leftBreak || rightBreak) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: _neonRed, size: 14),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'MUSCLE ANAEROBIC BREAKPOINT (97): Muscle shifted anaerobic and lactate accumulation is spiking.'
                        .tr(),
                    style: TextStyle(
                      color: _neonRed,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // Feature 100: RPG Overdrive bonus card
  Widget _buildRpgOverdriveCard() {
    // Condition: SmO2 left & right are stable above 50% during simulator sprint, or overall recovery is active
    final bool stableCondition =
        _currentSmO2Left > 52.0 && _currentSmO2Right > 52.0;
    final Color activeColor = stableCondition ? _neonCyan : _textMuted;

    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      glow: stableCondition ? _neonCyan.withValues(alpha: 0.15) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_rounded, color: activeColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GUILD OXYGEN OVERDRIVE (100)'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stableCondition
                          ? 'ACTIVE: OXYGEN OVERDRIVE (+10% guild boost)'.tr()
                          : 'LOCKED (SmO2 below threshold)'.tr(),
                      style: TextStyle(
                        color: activeColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (stableCondition && !_overdriveUnlocked)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _neonCyan,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: const Size(64, 44),
                  ),
                  onPressed: () {
                    setState(() {
                      _overdriveUnlocked = true;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Guild bonus "Oxygen Overdrive" activated! Guild recovery speed increased by 10%.'
                              .tr(),
                        ),
                        backgroundColor: Colors.indigo,
                      ),
                    );
                  },
                  child: Text(
                    'ZAPNOUT'.tr(),
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
                  ),
                )
              else if (_overdriveUnlocked && stableCondition)
                const Icon(Icons.check_box_rounded, color: _neonCyan, size: 20),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            stableCondition
                ? 'Stable SmO2 above 52% under climb load triggers Guild Overdrive for an instant team buff.'
                      .tr()
                : 'Keep both quads above 52% SmO2 under load to unlock the guild buff while recovering.'
                      .tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassmorphicCard({required Widget child}) {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildMetricStat(String label, String value, Color accentColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.tr(),
          style: const TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: accentColor,
            fontSize: 20,
            fontWeight: FontWeight.w900,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildCoordBadge(String axis, String value) {
    return CyraCard(
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        children: [
          Text(
            axis.tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: _textWhite,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // ── 3D MUSCLE FATIGUE MAP CONSTANTS & METHODS ──────────────────────────────
  static const List<Vector3D> _vertices = [
    // Torso / Pelvis (indices 0 to 9)
    Vector3D(0.0, -0.6, 0.0), // 0: Waist center
    Vector3D(-0.2, -0.6, 0.1), // 1: Waist front-left
    Vector3D(0.2, -0.6, 0.1), // 2: Waist front-right
    Vector3D(-0.2, -0.6, -0.1), // 3: Waist back-left
    Vector3D(0.2, -0.6, -0.1), // 4: Waist back-right
    Vector3D(-0.25, -0.2, 0.15), // 5: Hips front-left
    Vector3D(0.25, -0.2, 0.15), // 6: Hips front-right
    Vector3D(-0.25, -0.2, -0.15), // 7: Hips back-left
    Vector3D(0.25, -0.2, -0.15), // 8: Hips back-right
    Vector3D(0.0, -0.1, 0.0), // 9: Pelvis bottom center
    // Left Thigh / Upper Leg (indices 10 to 17)
    Vector3D(-0.22, -0.1, 0.14), // 10: L hip front-outer
    Vector3D(-0.08, -0.1, 0.12), // 11: L hip front-inner
    Vector3D(-0.08, -0.1, -0.12), // 12: L hip back-inner
    Vector3D(-0.22, -0.1, -0.14), // 13: L hip back-outer

    Vector3D(-0.20, 0.5, 0.08), // 14: L knee front-outer
    Vector3D(-0.10, 0.5, 0.08), // 15: L knee front-inner
    Vector3D(-0.10, 0.5, -0.08), // 16: L knee back-inner
    Vector3D(-0.20, 0.5, -0.08), // 17: L knee back-outer
    // Right Thigh / Upper Leg (indices 18 to 25)
    Vector3D(0.08, -0.1, 0.12), // 18: R hip front-inner
    Vector3D(0.22, -0.1, 0.14), // 19: R hip front-outer
    Vector3D(0.22, -0.1, -0.14), // 20: R hip back-outer
    Vector3D(0.08, -0.1, -0.12), // 21: R hip back-inner

    Vector3D(0.10, 0.5, 0.08), // 22: R knee front-inner
    Vector3D(0.20, 0.5, 0.08), // 23: R knee front-outer
    Vector3D(0.20, 0.5, -0.08), // 24: R knee back-outer
    Vector3D(0.10, 0.5, -0.08), // 25: R knee back-inner
    // Left Lower Leg / Calf (indices 26 to 33)
    Vector3D(-0.18, 0.5, 0.08), // 26: L shin front-outer
    Vector3D(-0.12, 0.5, 0.08), // 27: L shin front-inner
    Vector3D(-0.12, 0.5, -0.08), // 28: L shin back-inner
    Vector3D(-0.18, 0.5, -0.08), // 29: L shin back-outer

    Vector3D(-0.17, 1.1, 0.04), // 30: L ankle front-outer
    Vector3D(-0.13, 1.1, 0.04), // 31: L ankle front-inner
    Vector3D(-0.13, 1.1, -0.04), // 32: L ankle back-inner
    Vector3D(-0.17, 1.1, -0.04), // 33: L ankle back-outer
    // Right Lower Leg / Calf (indices 34 to 41)
    Vector3D(0.12, 0.5, 0.08), // 34: R shin front-inner
    Vector3D(0.18, 0.5, 0.08), // 35: R shin front-outer
    Vector3D(0.18, 0.5, -0.08), // 36: R shin back-outer
    Vector3D(0.12, 0.5, -0.08), // 37: R shin back-inner

    Vector3D(0.13, 1.1, 0.04), // 38: R ankle front-inner
    Vector3D(0.17, 1.1, 0.04), // 39: R ankle front-outer
    Vector3D(0.17, 1.1, -0.04), // 40: R ankle back-outer
    Vector3D(0.13, 1.1, -0.04), // 41: R ankle back-inner
  ];

  static const List<Face3D> _faces = [
    // Torso / Hips
    Face3D([1, 2, 6, 5], 'torso'),
    Face3D([3, 4, 8, 7], 'torso'),
    Face3D([1, 5, 7, 3], 'torso'),
    Face3D([2, 6, 8, 4], 'torso'),

    // Left Quad
    Face3D([10, 11, 15, 14], 'left_quad'),
    Face3D([13, 10, 14, 17], 'left_quad'),

    // Left Hamstrings & Glutes
    Face3D([7, 9, 12, 13], 'left_glute'),
    Face3D([12, 13, 17, 16], 'left_hamstring'),
    Face3D([11, 12, 16, 15], 'left_hamstring'),

    // Right Quad
    Face3D([18, 19, 23, 22], 'right_quad'),
    Face3D([19, 20, 24, 23], 'right_quad'),

    // Right Hamstrings & Glutes
    Face3D([8, 9, 21, 20], 'right_glute'),
    Face3D([20, 21, 25, 24], 'right_hamstring'),
    Face3D([18, 21, 25, 22], 'right_hamstring'),

    // Left Lower Leg (Shin/Calf)
    Face3D([26, 27, 31, 30], 'left_shin'),
    Face3D([28, 29, 33, 32], 'left_calf'),
    Face3D([29, 26, 30, 33], 'left_calf'),
    Face3D([27, 28, 32, 31], 'left_calf'),

    // Right Lower Leg (Shin/Calf)
    Face3D([34, 35, 39, 38], 'right_shin'),
    Face3D([36, 37, 41, 40], 'right_calf'),
    Face3D([35, 36, 40, 39], 'right_calf'),
    Face3D([37, 34, 38, 41], 'right_calf'),
  ];

  String _getMuscleAtOffsetForRotation(
    Offset localPos,
    Size size,
    double rotX,
    double rotY,
  ) {
    final double scale = size.height * 0.42;
    final Offset center = Offset(size.width / 2, size.height * 0.42);

    final projected = <Offset>[];
    final rotatedZ = <double>[];

    final cosY = math.cos(rotY);
    final sinY = math.sin(rotY);
    final cosX = math.cos(rotX);
    final sinX = math.sin(rotX);

    for (final v in _vertices) {
      final rx = v.x * cosY + v.z * sinY;
      final rz = -v.x * sinY + v.z * cosY;
      final ry = v.y * cosX - rz * sinX;
      final rzFinal = v.y * sinX + rz * cosX;

      projected.add(Offset(rx * scale + center.dx, ry * scale + center.dy));
      rotatedZ.add(rzFinal);
    }

    final faceDepths = <MapEntry<int, double>>[];
    for (int i = 0; i < _faces.length; i++) {
      final face = _faces[i];
      double sumZ = 0.0;
      for (final idx in face.vertexIndices) {
        sumZ += rotatedZ[idx];
      }
      faceDepths.add(MapEntry(i, sumZ / face.vertexIndices.length));
    }

    // Sort: smallest Z first (closest to viewer)
    faceDepths.sort((a, b) => a.value.compareTo(b.value));

    for (final entry in faceDepths) {
      final faceIndex = entry.key;
      final face = _faces[faceIndex];

      final path = Path();
      if (face.vertexIndices.isNotEmpty) {
        path.moveTo(
          projected[face.vertexIndices[0]].dx,
          projected[face.vertexIndices[0]].dy,
        );
        for (int j = 1; j < face.vertexIndices.length; j++) {
          path.lineTo(
            projected[face.vertexIndices[j]].dx,
            projected[face.vertexIndices[j]].dy,
          );
        }
        path.close();
      }

      if (path.contains(localPos)) {
        return face.muscleGroup;
      }
    }
    return '';
  }

  void _selectMuscle(String muscle) {
    if (muscle == '' || muscle == 'torso') return;

    String normMuscle = muscle;
    if (muscle.contains('quad')) {
      normMuscle = muscle.contains('left') ? 'left_quad' : 'right_quad';
    } else if (muscle.contains('hamstring')) {
      normMuscle = muscle.contains('left')
          ? 'left_hamstring'
          : 'right_hamstring';
    } else if (muscle.contains('calf') || muscle.contains('shin')) {
      normMuscle = muscle.contains('left') ? 'left_calf' : 'right_calf';
    } else if (muscle.contains('glute')) {
      normMuscle = muscle.contains('left') ? 'left_glute' : 'right_glute';
    }

    double smo2 = normMuscle.contains('left')
        ? _currentSmO2Left
        : _currentSmO2Right;
    double thb = normMuscle.contains('left')
        ? _currentTHbLeft
        : _currentTHbRight;

    if (normMuscle.contains('calf')) {
      smo2 -= 2.5;
      thb *= 0.9;
    } else if (normMuscle.contains('hamstring')) {
      smo2 -= 1.0;
      thb *= 0.95;
    } else if (normMuscle.contains('glute')) {
      smo2 += 1.5;
      thb *= 1.05;
    }

    setState(() {
      _selectedMuscle = normMuscle;
      _selectedMuscleSmO2 = smo2;
      _selectedMuscleTHb = thb;
    });

    _showMuscleDiagnosticsSheet();
  }

  void _showMuscleDiagnosticsSheet() {
    String czechName = '';
    String description = '';
    String recoveryAdvice = '';

    if (_selectedMuscle.contains('quad')) {
      czechName = 'Quadriceps'.tr();
      description =
          'Primary propulsion muscle for push-off and climbing. Shows high oxygen demand during sprints.'
              .tr();
      recoveryAdvice =
          '• Foam rolling 3×45 s per side.\n• Easy recovery jog (HR < 120 bpm).\n• Replenish magnesium and potassium to prevent cramps.'
              .tr();
    } else if (_selectedMuscle.contains('hamstring')) {
      czechName = 'Hamstring'.tr();
      description =
          'Key for braking and rear-leg drive. Tightness raises knee strain risk.'
              .tr();
      recoveryAdvice =
          '• Static stretching 30 s (3 sets post-run).\n• Warm bath or roller to ease tension.\n• Extra amino acids for fiber repair.'
              .tr();
    } else if (_selectedMuscle.contains('calf')) {
      czechName = 'Calf'.tr();
      description =
          'Powers ground push-off and absorbs impact. Frequently overloaded during fast forefoot running.'
              .tr();
      recoveryAdvice =
          '• Compression sleeves for 2 h post-session.\n• Wall or step calf stretches.\n• Hydrate well and replace sodium.'
              .tr();
    } else if (_selectedMuscle.contains('glute')) {
      czechName = 'Gluteus Maximus'.tr();
      description =
          'Primary hip and pelvis stabilizer. Essential for strong running posture.'
              .tr();
      recoveryAdvice =
          '• Pigeon stretch 60 s per side.\n• Glute bridges 3×15 reps.\n• Focused trigger-point release.'
              .tr();
    }

    final String legSide = _selectedMuscle.contains('left')
        ? 'Left leg'.tr()
        : 'Right leg'.tr();

    showCyraModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      isScrollControlled: true,
      builder: (context) {
        return CyraCard(
          radius: 30,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          legSide.toUpperCase(),
                          style: const TextStyle(
                            color: _neonCyan,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: Text(
                            czechName,
                            style: const TextStyle(
                              color: _textWhite,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedMuscleSmO2 < 52.0
                          ? _neonRed.withValues(alpha: 0.15)
                          : (_selectedMuscleSmO2 < 70.0
                                ? _neonAmber.withValues(alpha: 0.15)
                                : _neonCyan.withValues(alpha: 0.15)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _selectedMuscleSmO2 < 52.0
                            ? _neonRed
                            : (_selectedMuscleSmO2 < 70.0
                                  ? _neonAmber
                                  : _neonCyan),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_selectedMuscleSmO2.toStringAsFixed(1)}% SmO2',
                          style: TextStyle(
                            color: _selectedMuscleSmO2 < 52.0
                                ? _neonRed
                                : (_selectedMuscleSmO2 < 70.0
                                      ? _neonAmber
                                      : _neonCyan),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'tHb: ${_selectedMuscleTHb.toStringAsFixed(1)} g/dL',
                          style: const TextStyle(
                            color: _neonPurple,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white10, height: 24),
              Text(
                'PHYSIOLOGICAL DIAGNOSTICS'.tr(),
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'COACH RECOVERY PROTOCOL'.tr(),
                style: TextStyle(
                  color: _neonGreen,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                recoveryAdvice,
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _textWhite,
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        minimumSize: const Size.fromHeight(50),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text('CLOSE'.tr()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _neonCyan,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        minimumSize: const Size.fromHeight(50),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Recovery check-in logged for {muscle}. Moved to recovery zone.'
                                  .trWith({'muscle': czechName}),
                            ),
                            backgroundColor: Colors.teal,
                          ),
                        );
                      },
                      child: Text(
                        'POTVRDIT PROTOKOL'.tr(),
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMuscleMapSection() {
    return CyraCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.accessibility_new_rounded,
                    color: _neonCyan,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'MUSCLE FATIGUE TELEMETRY MAP'.tr(),
                    style: TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  children: [
                    CyraFocusableTap(
                      onTap: () => setState(() => _is3DView = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: !_is3DView
                              ? _neonCyan.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '2D',
                          style: TextStyle(
                            color: !_is3DView ? _neonCyan : _textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    CyraFocusableTap(
                      onTap: () => setState(() => _is3DView = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _is3DView
                              ? _neonCyan.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '3D',
                          style: TextStyle(
                            color: _is3DView ? _neonCyan : _textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _is3DView
                ? 'Drag to orbit the 3D anatomy model. Double-tap to reset. Tap a muscle to view its recovery protocol.'
                      .tr()
                : 'Front and back muscle load views. Tap a muscle to view its recovery protocol.'
                      .tr(),
            style: const TextStyle(
              color: _textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (_is3DView)
            LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, 280);
                return FocusableActionDetector(
                  onShowFocusHighlight: (focused) {
                    if (_map3DFocused != focused && mounted) {
                      setState(() => _map3DFocused = focused);
                    }
                  },
                  shortcuts: const <ShortcutActivator, Intent>{
                    SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
                    SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
                    SingleActivator(LogicalKeyboardKey.arrowLeft):
                        DirectionalFocusIntent(TraversalDirection.left),
                    SingleActivator(LogicalKeyboardKey.arrowRight):
                        DirectionalFocusIntent(TraversalDirection.right),
                    SingleActivator(LogicalKeyboardKey.arrowUp):
                        DirectionalFocusIntent(TraversalDirection.up),
                    SingleActivator(LogicalKeyboardKey.arrowDown):
                        DirectionalFocusIntent(TraversalDirection.down),
                    SingleActivator(LogicalKeyboardKey.keyR):
                        _ResetMuscleMapIntent(),
                  },
                  actions: <Type, Action<Intent>>{
                    ActivateIntent: CallbackAction<ActivateIntent>(
                      onInvoke: (_) {
                        _keyboardMuscleIndex =
                            (_keyboardMuscleIndex + 1) %
                            _keyboardMuscles.length;
                        _selectMuscle(_keyboardMuscles[_keyboardMuscleIndex]);
                        return null;
                      },
                    ),
                    DirectionalFocusIntent:
                        CallbackAction<DirectionalFocusIntent>(
                          onInvoke: (intent) {
                            switch (intent.direction) {
                              case TraversalDirection.left:
                                _rotationY -= 0.25;
                              case TraversalDirection.right:
                                _rotationY += 0.25;
                              case TraversalDirection.up:
                                _rotationX -= 0.25;
                              case TraversalDirection.down:
                                _rotationX += 0.25;
                            }
                            _rotationNotifier.value = (
                              rx: _rotationX,
                              ry: _rotationY,
                            );
                            return null;
                          },
                        ),
                    _ResetMuscleMapIntent:
                        CallbackAction<_ResetMuscleMapIntent>(
                          onInvoke: (_) {
                            _rotationX = -0.3;
                            _rotationY = 0.3;
                            _rotationNotifier.value = (
                              rx: _rotationX,
                              ry: _rotationY,
                            );
                            return null;
                          },
                        ),
                  },
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: _map3DFocused
                          ? Border.all(
                              color: const Color(0xFF0055CC),
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: Stack(
                      children: [
                        GestureDetector(
                          onPanUpdate: (details) {
                            _rotationY += details.delta.dx * 0.01;
                            _rotationX += details.delta.dy * 0.01;
                            _rotationNotifier.value = (
                              rx: _rotationX,
                              ry: _rotationY,
                            );
                          },
                          onDoubleTap: () {
                            _rotationX = -0.3;
                            _rotationY = 0.3;
                            _rotationNotifier.value = (
                              rx: _rotationX,
                              ry: _rotationY,
                            );
                          },
                          onTapUp: (details) {
                            final muscle = _getMuscleAtOffsetForRotation(
                              details.localPosition,
                              size,
                              _rotationX,
                              _rotationY,
                            );
                            _selectMuscle(muscle);
                          },
                          child: RepaintBoundary(
                            child: ValueListenableBuilder<({double rx, double ry})>(
                              valueListenable: _rotationNotifier,
                              builder: (context, rot, _) => Semantics(
                                button: true,
                                image: true,
                                label:
                                    '3D muscle oxygenation map, left ${_currentSmO2Left.round()}%, right ${_currentSmO2Right.round()}%. Use arrows to rotate, R to reset, Enter to inspect next muscle.',
                                child: ExcludeSemantics(
                                  child: CustomPaint(
                                    size: size,
                                    painter: _MuscleFatigue3DMapPainter(
                                      vertices: _vertices,
                                      faces: _faces,
                                      rotationX: rot.rx,
                                      rotationY: rot.ry,
                                      smo2Left: _currentSmO2Left,
                                      smo2Right: _currentSmO2Right,
                                      selectedMuscle: _selectedMuscle,
                                      neonCyan: _neonCyan,
                                      neonGreen: _neonGreen,
                                      neonRed: _neonRed,
                                      neonAmber: _neonAmber,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: SinglePointerOrbitControls(
                            visualSize: 28,
                            minTargetSize: 44,
                            onRotateLeft: () {
                              _rotationY -= 0.28;
                              _rotationNotifier.value = (
                                rx: _rotationX,
                                ry: _rotationY,
                              );
                            },
                            onRotateRight: () {
                              _rotationY += 0.28;
                              _rotationNotifier.value = (
                                rx: _rotationX,
                                ry: _rotationY,
                              );
                            },
                            onTiltUp: () {
                              _rotationX = (_rotationX - 0.20).clamp(-1.2, 1.2);
                              _rotationNotifier.value = (
                                rx: _rotationX,
                                ry: _rotationY,
                              );
                            },
                            onTiltDown: () {
                              _rotationX = (_rotationX + 0.20).clamp(-1.2, 1.2);
                              _rotationNotifier.value = (
                                rx: _rotationX,
                                ry: _rotationY,
                              );
                            },
                            onReset: () {
                              _rotationX = -0.3;
                              _rotationY = 0.3;
                              _rotationNotifier.value = (
                                rx: _rotationX,
                                ry: _rotationY,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          else
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'FRONT'.tr(),
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(constraints.maxWidth, 240);
                          return FocusableActionDetector(
                            onShowFocusHighlight: (focused) {
                              if (_map2DFrontFocused != focused && mounted) {
                                setState(() => _map2DFrontFocused = focused);
                              }
                            },
                            shortcuts: const <ShortcutActivator, Intent>{
                              SingleActivator(LogicalKeyboardKey.enter):
                                  ActivateIntent(),
                              SingleActivator(LogicalKeyboardKey.space):
                                  ActivateIntent(),
                            },
                            actions: <Type, Action<Intent>>{
                              ActivateIntent: CallbackAction<ActivateIntent>(
                                onInvoke: (_) {
                                  _keyboardMuscleIndex =
                                      (_keyboardMuscleIndex + 1) %
                                      _keyboardMuscles.length;
                                  _selectMuscle(
                                    _keyboardMuscles[_keyboardMuscleIndex],
                                  );
                                  return null;
                                },
                              ),
                            },
                            child: DecoratedBox(
                              position: DecorationPosition.foreground,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: _map2DFrontFocused
                                    ? Border.all(
                                        color: const Color(0xFF0055CC),
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: GestureDetector(
                                onTapUp: (details) {
                                  final muscle = _getMuscleAtOffsetForRotation(
                                    details.localPosition,
                                    size,
                                    -0.05,
                                    0.0,
                                  );
                                  _selectMuscle(muscle);
                                },
                                child: RepaintBoundary(
                                  child: Semantics(
                                    image: true,
                                    label:
                                        'Front muscle oxygenation map, left ${_currentSmO2Left.round()}%, right ${_currentSmO2Right.round()}%',
                                    child: ExcludeSemantics(
                                      child: CustomPaint(
                                        size: size,
                                        painter: _MuscleFatigue3DMapPainter(
                                          vertices: _vertices,
                                          faces: _faces,
                                          rotationX: -0.05,
                                          rotationY: 0.0,
                                          smo2Left: _currentSmO2Left,
                                          smo2Right: _currentSmO2Right,
                                          selectedMuscle: _selectedMuscle,
                                          neonCyan: _neonCyan,
                                          neonGreen: _neonGreen,
                                          neonRed: _neonRed,
                                          neonAmber: _neonAmber,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 200, color: Colors.white10),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'BACK'.tr(),
                        style: TextStyle(
                          color: _textMuted,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(constraints.maxWidth, 240);
                          return FocusableActionDetector(
                            onShowFocusHighlight: (focused) {
                              if (_map2DBackFocused != focused && mounted) {
                                setState(() => _map2DBackFocused = focused);
                              }
                            },
                            shortcuts: const <ShortcutActivator, Intent>{
                              SingleActivator(LogicalKeyboardKey.enter):
                                  ActivateIntent(),
                              SingleActivator(LogicalKeyboardKey.space):
                                  ActivateIntent(),
                            },
                            actions: <Type, Action<Intent>>{
                              ActivateIntent: CallbackAction<ActivateIntent>(
                                onInvoke: (_) {
                                  _keyboardMuscleIndex =
                                      (_keyboardMuscleIndex + 1) %
                                      _keyboardMuscles.length;
                                  _selectMuscle(
                                    _keyboardMuscles[_keyboardMuscleIndex],
                                  );
                                  return null;
                                },
                              ),
                            },
                            child: DecoratedBox(
                              position: DecorationPosition.foreground,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: _map2DBackFocused
                                    ? Border.all(
                                        color: const Color(0xFF0055CC),
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: GestureDetector(
                                onTapUp: (details) {
                                  final muscle = _getMuscleAtOffsetForRotation(
                                    details.localPosition,
                                    size,
                                    -0.05,
                                    math.pi,
                                  );
                                  _selectMuscle(muscle);
                                },
                                child: RepaintBoundary(
                                  child: Semantics(
                                    image: true,
                                    label:
                                        'Back muscle oxygenation map, left ${_currentSmO2Left.round()}%, right ${_currentSmO2Right.round()}%',
                                    child: ExcludeSemantics(
                                      child: CustomPaint(
                                        size: size,
                                        painter: _MuscleFatigue3DMapPainter(
                                          vertices: _vertices,
                                          faces: _faces,
                                          rotationX: -0.05,
                                          rotationY: math.pi,
                                          smo2Left: _currentSmO2Left,
                                          smo2Right: _currentSmO2Right,
                                          selectedMuscle: _selectedMuscle,
                                          neonCyan: _neonCyan,
                                          neonGreen: _neonGreen,
                                          neonRed: _neonRed,
                                          neonAmber: _neonAmber,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ── HIGH-FIDELITY DUAL GRAPH PAINTER ──────────────────────────────────────────
class _LivePhysioDualGraphPainter extends CustomPainter {
  final List<double> smo2LeftHistory;
  final List<double> smo2RightHistory;
  final List<double> thbHistory;
  final Color colorCyan; // Left Quad
  final Color colorGreen; // Right Quad
  final Color colorPurple; // tHb

  _LivePhysioDualGraphPainter({
    required this.smo2LeftHistory,
    required this.smo2RightHistory,
    required this.thbHistory,
    required this.colorCyan,
    required this.colorGreen,
    required this.colorPurple,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (smo2LeftHistory.isEmpty || smo2RightHistory.isEmpty) return;

    final width = size.width;
    final height = size.height;

    // Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double i = 0.25; i < 1.0; i += 0.25) {
      canvas.drawLine(
        Offset(0, height * i),
        Offset(width, height * i),
        gridPaint,
      );
    }
    for (int i = 1; i < 5; i++) {
      final double xVal = (i / 5.0) * width;
      canvas.drawLine(Offset(xVal, 0), Offset(xVal, height), gridPaint);
    }

    final double stepX = width / (smo2LeftHistory.length - 1);

    double normalizeSmO2(double val) {
      final double ratio = (val - 30.0) / 55.0; // range 30% - 85%
      return height - (ratio * height).clamp(0.0, height);
    }

    // Left Quad curve paths
    final leftPath = Path();
    leftPath.moveTo(0, normalizeSmO2(smo2LeftHistory.first));
    for (int i = 1; i < smo2LeftHistory.length; i++) {
      leftPath.lineTo(i * stepX, normalizeSmO2(smo2LeftHistory[i]));
    }

    // Right Quad curve paths
    final rightPath = Path();
    rightPath.moveTo(0, normalizeSmO2(smo2RightHistory.first));
    for (int i = 1; i < smo2RightHistory.length; i++) {
      rightPath.lineTo(i * stepX, normalizeSmO2(smo2RightHistory[i]));
    }

    // Gradient fills
    final leftAreaPath = Path.from(leftPath)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    final leftAreaPaint = Paint()
      ..shader = _leftAreaShaderFor(width, height, colorCyan);
    canvas.drawPath(leftAreaPath, leftAreaPaint);

    final rightAreaPath = Path.from(rightPath)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    final rightAreaPaint = Paint()
      ..shader = _rightAreaShaderFor(width, height, colorGreen);
    canvas.drawPath(rightAreaPath, rightAreaPaint);

    // Layered translucent glow lines underneath (zero MaskFilter.blur)
    final outerGlowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;
    final innerGlowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    outerGlowPaint.color = colorCyan.withValues(alpha: 0.09);
    innerGlowPaint.color = colorCyan.withValues(alpha: 0.18);
    canvas.drawPath(leftPath, outerGlowPaint);
    canvas.drawPath(leftPath, innerGlowPaint);

    outerGlowPaint.color = colorGreen.withValues(alpha: 0.07);
    innerGlowPaint.color = colorGreen.withValues(alpha: 0.14);
    canvas.drawPath(rightPath, outerGlowPaint);
    canvas.drawPath(rightPath, innerGlowPaint);

    // Fine lines foreground
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    linePaint.color = colorCyan;
    canvas.drawPath(leftPath, linePaint);

    linePaint.color = colorGreen;
    canvas.drawPath(rightPath, linePaint);

    // Latest points dots
    final Offset leftPt = Offset(width, normalizeSmO2(smo2LeftHistory.last));
    canvas.drawCircle(leftPt, 5, Paint()..color = colorCyan);
    canvas.drawCircle(leftPt, 2, Paint()..color = Colors.white);

    final Offset rightPt = Offset(width, normalizeSmO2(smo2RightHistory.last));
    canvas.drawCircle(rightPt, 5, Paint()..color = colorGreen);
    canvas.drawCircle(rightPt, 2, Paint()..color = Colors.white);
  }

  static Size? _cachedLeftSize;
  static int? _cachedLeftColorKey;
  static Shader? _cachedLeftShader;
  static Size? _cachedRightSize;
  static int? _cachedRightColorKey;
  static Shader? _cachedRightShader;

  static Shader _leftAreaShaderFor(double width, double height, Color color) {
    final size = Size(width, height);
    final key = color.toARGB32();
    if (_cachedLeftShader == null ||
        _cachedLeftSize != size ||
        _cachedLeftColorKey != key) {
      _cachedLeftSize = size;
      _cachedLeftColorKey = key;
      _cachedLeftShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.1), Colors.transparent],
      ).createShader(Rect.fromLTRB(0, 0, width, height));
    }
    return _cachedLeftShader!;
  }

  static Shader _rightAreaShaderFor(double width, double height, Color color) {
    final size = Size(width, height);
    final key = color.toARGB32();
    if (_cachedRightShader == null ||
        _cachedRightSize != size ||
        _cachedRightColorKey != key) {
      _cachedRightSize = size;
      _cachedRightColorKey = key;
      _cachedRightShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.08), Colors.transparent],
      ).createShader(Rect.fromLTRB(0, 0, width, height));
    }
    return _cachedRightShader!;
  }

  @override
  bool shouldRepaint(covariant _LivePhysioDualGraphPainter oldDelegate) {
    return oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorGreen != colorGreen ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.smo2LeftHistory.length != smo2LeftHistory.length ||
        oldDelegate.smo2RightHistory.length != smo2RightHistory.length ||
        oldDelegate.thbHistory.length != thbHistory.length ||
        (smo2LeftHistory.isNotEmpty &&
            oldDelegate.smo2LeftHistory.last != smo2LeftHistory.last) ||
        (smo2RightHistory.isNotEmpty &&
            oldDelegate.smo2RightHistory.last != smo2RightHistory.last) ||
        (thbHistory.isNotEmpty &&
            oldDelegate.thbHistory.last != thbHistory.last);
  }
}

// ── 3D VECTOR MATH & MESH DATA STRUCTURES ────────────────────────────────────
class Vector3D {
  final double x, y, z;
  const Vector3D(this.x, this.y, this.z);
}

class Face3D {
  final List<int> vertexIndices;
  final String muscleGroup;

  const Face3D(this.vertexIndices, this.muscleGroup);
}

// ── 3D MUSCLE FATIGUE MAP CUSTOM PAINTER ──────────────────────────────────────
class _MuscleFatigue3DMapPainter extends CustomPainter {
  final List<Vector3D> vertices;
  final List<Face3D> faces;
  final double rotationX;
  final double rotationY;
  final double smo2Left;
  final double smo2Right;
  final String selectedMuscle;
  final Color neonCyan;
  final Color neonGreen;
  final Color neonRed;
  final Color neonAmber;

  _MuscleFatigue3DMapPainter({
    required this.vertices,
    required this.faces,
    required this.rotationX,
    required this.rotationY,
    required this.smo2Left,
    required this.smo2Right,
    required this.selectedMuscle,
    required this.neonCyan,
    required this.neonGreen,
    required this.neonRed,
    required this.neonAmber,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.height * 0.42;
    final Offset center = Offset(size.width / 2, size.height * 0.42);

    // 1. Rotate and project vertices
    final projected = <Offset>[];
    final rotatedZ = <double>[];

    final cosY = math.cos(rotationY);
    final sinY = math.sin(rotationY);
    final cosX = math.cos(rotationX);
    final sinX = math.sin(rotationX);

    for (final v in vertices) {
      // Rotate Y (yaw)
      final rx = v.x * cosY + v.z * sinY;
      final rz = -v.x * sinY + v.z * cosY;
      // Rotate X (pitch)
      final ry = v.y * cosX - rz * sinX;
      final rzFinal = v.y * sinX + rz * cosX;

      // Project
      projected.add(Offset(rx * scale + center.dx, ry * scale + center.dy));
      rotatedZ.add(rzFinal);
    }

    // 2. Build faces with average depth
    final faceDepths = <MapEntry<int, double>>[];
    for (int i = 0; i < faces.length; i++) {
      final face = faces[i];
      double sumZ = 0.0;
      for (final idx in face.vertexIndices) {
        sumZ += rotatedZ[idx];
      }
      faceDepths.add(MapEntry(i, sumZ / face.vertexIndices.length));
    }

    // Sort: Painter's algorithm from back to front (largest z first)
    faceDepths.sort((a, b) => b.value.compareTo(a.value));

    // Light direction (front-top-right)
    final Vector3D light = _normalize(const Vector3D(0.3, -0.6, 0.74));

    for (final entry in faceDepths) {
      final faceIndex = entry.key;
      final face = faces[faceIndex];

      // Calculate 3D normal before projection to do correct shading
      if (face.vertexIndices.length < 3) continue;
      final v0 = vertices[face.vertexIndices[0]];
      final v1 = vertices[face.vertexIndices[1]];
      final v2 = vertices[face.vertexIndices[2]];

      // Vectors
      final ux = v1.x - v0.x;
      final uy = v1.y - v0.y;
      final uz = v1.z - v0.z;

      final vx = v2.x - v0.x;
      final vy = v2.y - v0.y;
      final vz = v2.z - v0.z;

      // Cross product
      final nx = uy * vz - uz * vy;
      final ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;

      final Vector3D normal = _normalize(Vector3D(nx, ny, nz));

      // Rotate normal too to stay consistent with lighting
      final rnx = normal.x * cosY + normal.z * sinY;
      final rnz = -normal.x * sinY + normal.z * cosY;
      final rny = normal.y * cosX - rnz * sinX;
      final rnzFinal = normal.y * sinX + rnz * cosX;
      final Vector3D rotatedNormal = Vector3D(rnx, rny, rnzFinal);

      // Shading dot product
      final double dot =
          rotatedNormal.x * light.x +
          rotatedNormal.y * light.y +
          rotatedNormal.z * light.z;
      final double intensity = math.max(0.12, dot);

      // Get color based on muscle group and fatigue
      Color baseColor = Colors.grey;
      bool isLeft = face.muscleGroup.contains('left');
      bool isRight = face.muscleGroup.contains('right');
      double smo2 = isLeft ? smo2Left : (isRight ? smo2Right : 100.0);

      // Apply simulated variance for different muscles to feel realistic
      if (face.muscleGroup.contains('calf')) {
        smo2 -= 3.0;
      } else if (face.muscleGroup.contains('hamstring')) {
        smo2 -= 1.5;
      } else if (face.muscleGroup.contains('glute')) {
        smo2 += 2.0;
      }

      if (face.muscleGroup == 'torso') {
        baseColor = const Color(0xFF1E293B);
      } else {
        if (smo2 > 70.0) {
          baseColor = isLeft ? neonCyan : neonGreen;
        } else if (smo2 > 52.0) {
          baseColor = neonAmber;
        } else {
          baseColor = neonRed;
        }
      }

      // If this face is selected, highlight it!
      final bool isSelected =
          selectedMuscle != '' &&
          (face.muscleGroup == selectedMuscle ||
              (selectedMuscle == 'left_quad' &&
                  face.muscleGroup == 'left_quad') ||
              (selectedMuscle == 'right_quad' &&
                  face.muscleGroup == 'right_quad') ||
              (selectedMuscle == 'left_hamstring' &&
                  face.muscleGroup == 'left_hamstring') ||
              (selectedMuscle == 'right_hamstring' &&
                  face.muscleGroup == 'right_hamstring') ||
              (selectedMuscle == 'left_calf' &&
                  (face.muscleGroup == 'left_calf' ||
                      face.muscleGroup == 'left_shin')) ||
              (selectedMuscle == 'right_calf' &&
                  (face.muscleGroup == 'right_calf' ||
                      face.muscleGroup == 'right_shin')) ||
              (selectedMuscle == 'left_glute' &&
                  face.muscleGroup == 'left_glute') ||
              (selectedMuscle == 'right_glute' &&
                  face.muscleGroup == 'right_glute'));

      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = isSelected
            ? baseColor.withValues(alpha: 0.35 + 0.55 * intensity)
            : baseColor.withValues(alpha: 0.12 + 0.58 * intensity);

      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.0 : 0.8
        ..color = isSelected ? baseColor : baseColor.withValues(alpha: 0.45);

      final path = Path();
      path.moveTo(
        projected[face.vertexIndices[0]].dx,
        projected[face.vertexIndices[0]].dy,
      );
      for (int j = 1; j < face.vertexIndices.length; j++) {
        path.lineTo(
          projected[face.vertexIndices[j]].dx,
          projected[face.vertexIndices[j]].dy,
        );
      }
      path.close();

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
  }

  Vector3D _normalize(Vector3D v) {
    final double len = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
    if (len == 0.0) return const Vector3D(0.0, 0.0, 0.0);
    return Vector3D(v.x / len, v.y / len, v.z / len);
  }

  @override
  bool shouldRepaint(covariant _MuscleFatigue3DMapPainter oldDelegate) {
    return oldDelegate.rotationX != rotationX ||
        oldDelegate.rotationY != rotationY ||
        oldDelegate.smo2Left != smo2Left ||
        oldDelegate.smo2Right != smo2Right ||
        oldDelegate.selectedMuscle != selectedMuscle ||
        oldDelegate.vertices.length != vertices.length ||
        oldDelegate.faces.length != faces.length;
  }
}

class _ResetMuscleMapIntent extends Intent {
  const _ResetMuscleMapIntent();
}
