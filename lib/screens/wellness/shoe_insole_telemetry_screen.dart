import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../localization/app_strings.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/wellness/simulated_lab_banner.dart';
import '../../widgets/common/accessible_adaptive_slider.dart';

class ShoeInsoleTelemetryScreen extends StatefulWidget {
  const ShoeInsoleTelemetryScreen({super.key});

  @override
  State<ShoeInsoleTelemetryScreen> createState() =>
      _ShoeInsoleTelemetryScreenState();
}

class _ShoeInsoleTelemetryScreenState extends State<ShoeInsoleTelemetryScreen>
    with TickerProviderStateMixin {
  // Telemetry state
  String _strikePattern = 'MIDFOOT'; // HEEL, MIDFOOT, FOREFOOT
  double _pronationLeft = 0.05; // -1.0 (supination) to 1.0 (pronation)
  double _pronationRight = -0.02;
  double _footstrikeAngle = 12.0; // degrees pitch angle
  final ValueNotifier<double> _pronationLeftDraft = ValueNotifier<double>(0.05);
  final ValueNotifier<double> _pronationRightDraft = ValueNotifier<double>(
    -0.02,
  );
  final ValueNotifier<double> _footstrikeAngleDraft = ValueNotifier<double>(
    12.0,
  );

  // Simulated stats
  int _groundContactTime = 224; // ms
  double _flightTime = 80.0; // ms
  double _flightTimeRatio = 26.0; // %
  double _leftRightBalance = 50.0; // % left
  bool _balanceDriftWarning = false;

  // Real-time L/R Contact Times (Feature 414)
  int _gctLeft = 220;
  int _gctRight = 224;

  // New premium biophysical fields
  double _simulatedDistance = 0.0; // km
  double _archStability = 98.0; // % stability
  double _shockWaveGLeft = 1.6; // G-force impact Left
  double _shockWaveGRight = 1.7; // G-force impact Right
  double _strideLength = 1.25; // meters

  // Calibration Wizard State (Feature 419)
  int _calibrationStep =
      0; // 0: Not started, 1: Pairing, 2: Zeroing, 3: Completed
  bool _isZeroing = false;
  double _zeroingProgress = 0.0;
  final ValueNotifier<double> _zeroingProgressNotifier = ValueNotifier<double>(
    0.0,
  );
  Timer? _zeroingTimer;

  // Simulation controls
  final bool _isLiveSimulating = true;
  Timer? _simulationTimer;
  double _pulseWave = 0.0;
  final ValueNotifier<int> _telemetryTickNotifier = ValueNotifier<int>(0);

  // RPG state (Feature 420)
  bool _rpgBonusClaimed = false;

  // Aesthetics
  static const Color _neonCyan = Color(0xFF5AC8FA);
  static const Color _neonPurple = Color(0xFFBD00FF);
  static const Color _neonGold = Color(0xFFFFD700);
  static const Color _neonPink = Color(0xFFFF2A85);
  static const Color _neonGreen = Color(0xFF39FF14);
  static const Color _textWhite = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _startLiveSimulation();
  }

  void _startLiveSimulation() {
    _simulationTimer?.cancel();
    _simulationTimer = Timer.periodic(const Duration(milliseconds: 250), (
      timer,
    ) {
      if (!mounted ||
          (ModalRoute.of(context)?.isCurrent == false) ||
          AppMotion.pauseLiveUpdates.value) {
        return;
      }
      if (_isLiveSimulating && _calibrationStep == 3) {
        _pulseWave += 0.15;
        if (_pulseWave >= math.pi * 2) {
          _pulseWave = 0.0;
        }
        // Dynamic simulation of metrics
        _simulatedDistance +=
            0.003; // Slowly increment distance to trigger fatigue

        // Arch stability decays slowly with distance (Feature 417)
        _archStability = math.max(
          65.0,
          98.0 - (_simulatedDistance * 4.5) + math.sin(_pulseWave) * 0.5,
        );

        // Stride length progression drops slightly as fatigue sets in (Feature 418)
        final fatigueFactor = (_simulatedDistance / 10.0).clamp(0.0, 0.15);
        _strideLength =
            1.25 * (1.0 - fatigueFactor) + math.cos(_pulseWave * 0.5) * 0.02;

        // Ground Contact Times (Feature 414)
        final baseGct = _strikePattern == 'HEEL'
            ? 240
            : (_strikePattern == 'FOREFOOT' ? 195 : 215);
        _gctLeft =
            (baseGct + math.sin(_pulseWave) * 12 + math.Random().nextInt(4))
                .toInt();
        _gctRight =
            (baseGct +
                    math.cos(_pulseWave * 0.8) * 10 +
                    (_pronationRight - _pronationLeft) * 15 +
                    math.Random().nextInt(4))
                .toInt();
        _groundContactTime = ((_gctLeft + _gctRight) / 2).toInt();

        // Flight Time & Flight Time Ratio (Feature 415)
        _flightTime =
            88.0 - math.sin(_pulseWave) * 6 - math.Random().nextInt(3);
        final double totalStepTime = _groundContactTime + _flightTime;
        _flightTimeRatio = totalStepTime > 0
            ? (_flightTime / totalStepTime) * 100.0
            : 0.0;

        // L/R Gait Balance (Feature 414)
        _leftRightBalance =
            50.0 +
            math.sin(_pulseWave * 1.2) * 1.2 +
            (_pronationLeft - _pronationRight) * 4.0;
        _leftRightBalance = _leftRightBalance.clamp(42.0, 58.0);
        _balanceDriftWarning = (_leftRightBalance - 50.0).abs() > 2.5;

        // Impact Shock Waves in G (Feature 416)
        final patternFactor = _strikePattern == 'HEEL'
            ? 2.5
            : (_strikePattern == 'FOREFOOT' ? 1.8 : 1.4);
        _shockWaveGLeft =
            patternFactor +
            (math.sin(_pulseWave * 1.5).abs() * 0.3) +
            (_pronationLeft.abs() * 0.8);
        _shockWaveGRight =
            patternFactor +
            (math.cos(_pulseWave * 1.3).abs() * 0.25) +
            (_pronationRight.abs() * 0.7);
        _telemetryTickNotifier.value++;
      }
    });
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    _zeroingTimer?.cancel();
    _zeroingProgressNotifier.dispose();
    _telemetryTickNotifier.dispose();
    _pronationLeftDraft.dispose();
    _pronationRightDraft.dispose();
    _footstrikeAngleDraft.dispose();
    super.dispose();
  }

  // Calibration zeroing simulator (Feature 419)
  void _startZeroingCalibration() {
    _zeroingProgress = 0.0;
    _zeroingProgressNotifier.value = 0.0;
    setState(() {
      _isZeroing = true;
    });
    _zeroingTimer?.cancel();
    _zeroingTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _zeroingProgress = (_zeroingProgress + 0.05).clamp(0.0, 1.0);
      _zeroingProgressNotifier.value = _zeroingProgress;
      if (_zeroingProgress >= 1.0) {
        timer.cancel();
        setState(() {
          _isZeroing = false;
          _calibrationStep = 3;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionScaffold(
      variant: AppBackgroundVariant.gear,
      hueShift: 0.71,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          'Smart Insole Telemetry'.tr(),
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
                'SMART INSOLE PRESSURE TELEMETRY'.tr(),
                style: const TextStyle(
                  color: _neonCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Analyze footstrike biomechanics, ground contact time (GCT), and pronation in real time from pressure sensors in your shoe insoles.'
                    .tr(),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // FEATURE 419: Smart Insole Calibration Guide
              _buildCalibrationCard(),
              const SizedBox(height: 16),

              if (_calibrationStep == 3)
                ValueListenableBuilder<int>(
                  valueListenable: _telemetryTickNotifier,
                  builder: (context, _, _) {
                    final bool symmetryOptimal =
                        (_leftRightBalance - 50.0).abs() <= 1.5;
                    return _buildCalibratedTelemetry(symmetryOptimal);
                  },
                )
              else ...[
                // Fallback for calibration wizard instructions
                _buildGlassmorphicCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24.0),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: _neonGold,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'TELEMETRY PROFILE LOCKED'.tr(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Please run insole calibration above to initialize biomechanical tracking.'
                                .tr(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCalibratedTelemetry(bool symmetryOptimal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Double Foot pressure Heatmap card (Feature 413 & 411)
        _buildGlassmorphicCard(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FOOTSTRIKE PRESSURE DISTRIBUTION'.tr(),
                        style: const TextStyle(
                          color: _textWhite,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '6-zone live diagnostics'.tr(),
                        style: const TextStyle(color: _textMuted, fontSize: 9),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _neonCyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _neonCyan.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      'LIVE PODOSKOP'.tr(),
                      style: TextStyle(
                        color: _neonCyan,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // The Foot pressure Heatmap Painter (Feature 413)
              SizedBox(
                height: 240,
                width: double.infinity,
                child: RepaintBoundary(
                  child: Semantics(
                    image: true,
                    label:
                        'Insole foot pressure heatmap, strike pattern $_strikePattern',
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _FootPressurePainter(
                          strikePattern: _strikePattern,
                          pulseValue: _pulseWave,
                          colorCyan: _neonCyan,
                          colorPink: _neonPink,
                          colorGold: _neonGold,
                          colorPurple: _neonPurple,
                          pronationLeft: _pronationLeft,
                          pronationRight: _pronationRight,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Selector for Strike Patterns
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStrikeButton(
                    pattern: 'HEEL',
                    label: 'Heel strike'.tr(),
                  ),
                  _buildStrikeButton(pattern: 'MIDFOOT', label: 'Midfoot'.tr()),
                  _buildStrikeButton(
                    pattern: 'FOREFOOT',
                    label: 'Forefoot'.tr(),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // FEATURE 411: Footstrike Angle Analyzer Pitch Angle Display
        _buildFootstrikeAngleCard(),
        const SizedBox(height: 16),

        // FEATURE 412: Pronation/Supination Dynamic Tracker Graph
        _buildPronationTrackerCard(),
        const SizedBox(height: 16),

        // 2. Dynamic biomechanical stats grid (Row 1 with L/R GCT - Feature 414 & 415)
        Row(
          children: [
            Expanded(
              child: _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DOBA KONTAKTU (L/R GCT)'.tr(),
                      style: TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$_groundContactTime ms',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'L: $_gctLeft ms  |  R: $_gctRight ms',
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
            const SizedBox(width: 12),
            Expanded(
              child: _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FLIGHT TIME RATIO (FTR)'.tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '${_flightTimeRatio.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            value: _flightTimeRatio / 100.0,
                            semanticsLabel: 'Progress'.tr(),
                            strokeWidth: 2.5,
                            color: _neonPurple,
                            backgroundColor: Colors.white10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '{ms} ms airborne'.trWith({
                        'ms': _flightTime.toStringAsFixed(0),
                      }),
                      style: const TextStyle(color: _neonPurple, fontSize: 9),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dynamic biomechanical stats grid (Row 2 with G-Force Shock Waves - Feature 416 & 414)
        Row(
          children: [
            Expanded(
              child: _buildGlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IMPACT FORCE (SHOCK WAVE)'.tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'L: ${_shockWaveGLeft.toStringAsFixed(1)}G  |  R: ${_shockWaveGRight.toStringAsFixed(1)}G',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _shockWaveGLeft > 2.2 || _shockWaveGRight > 2.2
                          ? '⚠️ HIGH IMPACT SHOCKS'.tr()
                          : 'LOW SHOCK WAVES'.tr(),
                      style: TextStyle(
                        color: _shockWaveGLeft > 2.2 || _shockWaveGRight > 2.2
                            ? _neonPink
                            : _neonGreen,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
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
                    Text(
                      'L/R FOOTSTRIKE BALANCE'.tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_leftRightBalance.toStringAsFixed(1)}% L / ${(100.0 - _leftRightBalance).toStringAsFixed(1)}% R',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _balanceDriftWarning
                          ? '⚠️ BALANCE DEVIATION'.tr()
                          : 'SYMMETRIC GCT FLOW'.tr(),
                      style: TextStyle(
                        color: _balanceDriftWarning ? _neonPink : _neonCyan,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // FEATURE 417: Foot Arch Collapse Alert
        _buildArchCollapseCard(),
        const SizedBox(height: 16),

        // FEATURE 418: Stride Length Progression
        _buildStrideProgressionCard(),
        const SizedBox(height: 16),

        // FEATURE 420: RPG status "Lehký Krok" Card
        _buildRpgStatusCard(symmetryOptimal),
        const SizedBox(height: 16),

        // 3. Pronation/Supination Slider Cards
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PRONACE A DEVIACE CHODIDEL'.tr(),
                style: TextStyle(
                  color: _textWhite,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              _buildPronationBar(
                label: 'Left foot (Gait Angle)'.tr(),
                draft: _pronationLeftDraft,
                onCommit: (v) => setState(() => _pronationLeft = v),
              ),
              const SizedBox(height: 12),
              _buildPronationBar(
                label: 'Right foot (Gait Angle)'.tr(),
                draft: _pronationRightDraft,
                onCommit: (v) => setState(() => _pronationRight = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. AI Injury Scanner & Biomechanical Recommendations
        _buildGlassmorphicCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.health_and_safety_rounded,
                    color: _neonCyan,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'BIOMECHANICAL AI DIAGNOSTICS'.tr(),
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
              const SizedBox(height: 12),
              Text(
                'Orthopedic assessment and injury risks:'.tr(),
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _strikePattern == 'HEEL'
                    ? 'Warning! Heel strike generates sharp transient braking shocks around {g}G. These vibrations bypass calf damping and travel directly into the knee joint and lower back, increasing runner’s knee and shin splint risk. Shorten your stride slightly, raise cadence, and land under your center of mass.'
                          .trWith({'g': _shockWaveGLeft.toStringAsFixed(1)})
                    : (_strikePattern == 'FOREFOOT'
                          ? 'Forefoot strike is biomechanically fastest, but heavily loads the plantar fascia and Achilles tendon, raising calf strain and plantar fasciitis risk. Make sure you regularly stretch, foam roll your calves, and perform eccentric rehab exercises.'
                                .tr()
                          : 'Great! Midfoot strike is biomechanically the most efficient. Kinetic energy absorbs smoothly in the arch and calf. Ground contact time {gct} ms is in the ideal zone, and low shock {g}G protects your joints and tendons.'
                                .trWith({
                                  'gct': '$_groundContactTime',
                                  'g': _shockWaveGLeft.toStringAsFixed(1),
                                })),
                style: const TextStyle(
                  color: _textMuted,
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  // Feature 419: Calibration wizard UI card
  Widget _buildCalibrationCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.settings_input_component_rounded,
                color: _neonGold,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'INSOLE CALIBRATION GUIDE (419)'.tr(),
                style: const TextStyle(
                  color: _neonGold,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (_calibrationStep == 3)
                const Icon(
                  Icons.check_circle_rounded,
                  color: _neonGreen,
                  size: 18,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_calibrationStep == 0) ...[
            Text(
              'Insole sensors have not been initialized yet. Run a quick static calibration for accurate pressure and balance readings.'
                  .tr(),
              style: const TextStyle(
                color: _textMuted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _neonGold.withValues(alpha: 0.15),
                foregroundColor: _neonGold,
                side: const BorderSide(color: _neonGold, width: 1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                minimumSize: const Size.fromHeight(40),
              ),
              onPressed: () => setState(() => _calibrationStep = 1),
              child: Text(
                'Start sensor pairing'.tr(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ] else if (_calibrationStep == 1) ...[
            Text(
              'Step 1: Fit & Pairing\nPlace the insoles in your shoes, turn on the BLE modules, and stand firmly on both feet.'
                  .tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => setState(() => _calibrationStep = 0),
                    child: Text(
                      'Back'.tr(),
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _neonCyan,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => setState(() => _calibrationStep = 2),
                    child: Text(
                      'Paired'.tr(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (_calibrationStep == 2) ...[
            Text(
              'Step 2: Sensor Zeroing\nStand still without moving. Auto-calibrating baseline load.'
                  .tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            if (_isZeroing) ...[
              ValueListenableBuilder<double>(
                valueListenable: _zeroingProgressNotifier,
                builder: (context, progress, _) => Column(
                  children: [
                    LinearProgressIndicator(
                      value: progress,
                      color: _neonCyan,
                      backgroundColor: Colors.white10,
                      borderRadius: BorderRadius.circular(4),
                      semanticsLabel: 'Insole calibration',
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        'Calibrating... {percent}%'.trWith({
                          'percent': (progress * 100).toStringAsFixed(0),
                        }),
                        style: const TextStyle(
                          color: _neonCyan,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _neonCyan,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  minimumSize: const Size.fromHeight(40),
                ),
                onPressed: _startZeroingCalibration,
                child: Text(
                  'Start sensor zeroing'.tr(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Insoles successfully calibrated. Live monitoring is active.'
                        .tr(),
                    style: const TextStyle(
                      color: _neonGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _calibrationStep = 0),
                  child: Text(
                    'Rekalibrovat'.tr(),
                    style: TextStyle(
                      color: _neonGold,
                      fontSize: 10,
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

  // Feature 411: Footstrike Angle Card
  Widget _buildFootstrikeAngleCard() {
    return _buildGlassmorphicCard(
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
                    'FOOTSTRIKE ANGLE (411)'.tr(),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '3D rotational axis tilt at contact'.tr(),
                    style: const TextStyle(color: _textMuted, fontSize: 9),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _neonCyan.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: ValueListenableBuilder<double>(
                  valueListenable: _footstrikeAngleDraft,
                  builder: (context, angle, _) => Text(
                    '{angle}° pitch'.trWith({
                      'angle': angle.toStringAsFixed(1),
                    }),
                    style: const TextStyle(
                      color: _neonCyan,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Foot pitch visualizer (CustomPainter)
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 100,
                  child: RepaintBoundary(
                    child: Semantics(
                      image: true,
                      label:
                          'Footstrike pitch angle diagram, ${_footstrikeAngle.toStringAsFixed(1)} degrees',
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          painter: _FootstrikeAnglePainter(
                            angleDegrees: _footstrikeAngle,
                            colorCyan: _neonCyan,
                            colorPink: _neonPink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Explanatory notes
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pitch angle detection:'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _footstrikeAngle > 18.0
                          ? 'Pronounced heel strike. Heel lands far ahead of forefoot.'
                                .tr()
                          : _footstrikeAngle < 2.0
                          ? 'Extreme forefoot strike. Risk of toe ligament and arch overload.'
                                .tr()
                          : 'Ideal flat midfoot strike. Kinetic wave disperses evenly.'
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
          const SizedBox(height: 8),
          ValueListenableBuilder<double>(
            valueListenable: _footstrikeAngleDraft,
            builder: (context, angle, _) => Semantics(
              label: 'Insole pronation angle',
              child: AccessibleAdaptiveSlider(
                label: 'Insole pronation angle',
                semanticFormatterCallback: (double v) =>
                    '${v.toStringAsFixed(1)}°',
                activeColor: _neonCyan,
                inactiveColor: Colors.white10,
                min: -10.0,
                max: 35.0,
                divisions: 90,
                value: angle,
                onChanged: (val) {
                  _footstrikeAngleDraft.value = val;
                },
                onChangeEnd: (val) {
                  setState(() {
                    _footstrikeAngle = val;
                    // Automatically adapt pattern trigger for simulation matching
                    if (_footstrikeAngle > 15.0) {
                      _strikePattern = 'HEEL';
                    } else if (_footstrikeAngle < 4.0) {
                      _strikePattern = 'FOREFOOT';
                    } else {
                      _strikePattern = 'MIDFOOT';
                    }
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Feature 412: Pronation dynamic tracker wave card
  Widget _buildPronationTrackerCard() {
    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LIVE DYNAMIC PRONATION TRACKER (412)'.tr(),
            style: const TextStyle(
              color: _textWhite,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Foot roll tilt profile across the full stride cycle.'.tr(),
            style: const TextStyle(color: _textMuted, fontSize: 9),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 80,
            width: double.infinity,
            child: RepaintBoundary(
              child: Semantics(
                image: true,
                label:
                    'Pronation cycle chart, left ${_pronationLeft.toStringAsFixed(1)}, right ${_pronationRight.toStringAsFixed(1)}',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _PronationCyclePainter(
                      pronationLeft: _pronationLeft,
                      pronationRight: _pronationRight,
                      pulseWave: _pulseWave,
                      colorCyan: _neonCyan,
                      colorPurple: _neonPurple,
                      colorGold: _neonGold,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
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
                'Left foot'.tr(),
                style: const TextStyle(color: _textMuted, fontSize: 9),
              ),
              const SizedBox(width: 16),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: _neonPurple,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'Right foot'.tr(),
                style: const TextStyle(color: _textMuted, fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Feature 417: Foot arch collapse alert card
  Widget _buildArchCollapseCard() {
    Color gaugeColor = _neonGreen;
    String statusText = 'Arch ligaments stable'.tr();
    if (_archStability < 75.0) {
      gaugeColor = _neonPink;
      statusText = '🚨 ARCH COLLAPSE! Deep tendon fatigue'.tr();
    } else if (_archStability < 88.0) {
      gaugeColor = _neonGold;
      statusText = '⚠️ Arch dropping due to fatigue'.tr();
    }

    return _buildGlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ARCH & LIGAMENT STABILITY (417)'.tr(),
                style: const TextStyle(
                  color: _textWhite,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                '{percent}% stabilita'.trWith({
                  'percent': _archStability.toStringAsFixed(0),
                }),
                style: TextStyle(
                  color: gaugeColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: _archStability / 100.0,
            color: gaugeColor,
            backgroundColor: Colors.white10,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Arch stability',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: gaugeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                'Distance: {distance}'.trWith({
                  'distance': UnitPreferencesService.instance.formatDistance(
                    _simulatedDistance,
                    decimals: 1,
                  ),
                }),
                style: const TextStyle(color: _textMuted, fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Feature 418: Stride Length Progression Card
  Widget _buildStrideProgressionCard() {
    return _buildGlassmorphicCard(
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
                    'STRIDE LENGTH FATIGUE TREND (418)'.tr(),
                    style: const TextStyle(
                      color: _textWhite,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Stride shortening as an indicator of local fatigue'.tr(),
                    style: const TextStyle(color: _textMuted, fontSize: 9),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _neonPurple.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${_strideLength.toStringAsFixed(2)} m',
                  style: const TextStyle(
                    color: _neonPurple,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Custom graph painting the stride length drop over simulated training steps
          SizedBox(
            height: 90,
            width: double.infinity,
            child: RepaintBoundary(
              child: Semantics(
                image: true,
                label:
                    'Stride length progression chart, ${_strideLength.toStringAsFixed(2)} m',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _StrideLengthProgressPainter(
                      currentStride: _strideLength,
                      distanceCovered: _simulatedDistance,
                      colorPurple: _neonPurple,
                      colorCyan: _neonCyan,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '💡 Tip: When stride length drops by more than 8%, strengthen hamstrings and glutes to restore elastic rebound.'
                .tr(),
            style: const TextStyle(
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

  // Feature 420: RPG status "Light Stride" card
  Widget _buildRpgStatusCard(bool symmetryOptimal) {
    Color statusColor = symmetryOptimal ? _neonGreen : _textMuted;
    String statusTitle = symmetryOptimal
        ? 'ACTIVE: LIGHT STRIDE (+5% speed)'.tr()
        : 'INACTIVE (Unbalanced footstrike)'.tr();

    return CyraCard(
      radius: 24,
      glow: statusColor.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.directions_run_rounded, color: statusColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RPG GUILD STATUS (420)'.tr(),
                      style: const TextStyle(
                        color: _textMuted,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusTitle,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (symmetryOptimal && !_rpgBonusClaimed)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _neonGreen,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    minimumSize: const Size(80, 44),
                  ),
                  onPressed: () {
                    setState(() {
                      _rpgBonusClaimed = true;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '✨ Bonus "Light Stride" activated for your clan! +5% speed on LifeMap.'
                              .tr(),
                        ),
                        backgroundColor: Colors.teal,
                      ),
                    );
                  },
                  child: Text(
                    'AKTIVOVAT'.tr(),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                )
              else if (_rpgBonusClaimed && symmetryOptimal)
                const Icon(
                  Icons.check_box_rounded,
                  color: _neonGreen,
                  size: 20,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            symmetryOptimal
                ? 'Great! Your footstrike is perfectly symmetric (asymmetry under 1.5%). The "Light Stride" RPG buff is ready to share energy with your guild.'
                      .tr()
                : 'To activate the clan speed bonus, stabilize L/R footstrike balance between 48.5% and 51.5%. Currently drifting off center.'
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
      glow: _neonCyan.withValues(alpha: 0.08),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _buildStrikeButton({required String pattern, required String label}) {
    final bool active = _strikePattern == pattern;
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: active
            ? _neonCyan
            : Colors.white.withValues(alpha: 0.03),
        foregroundColor: active ? const Color(0xFF05070B) : _textWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        minimumSize: const Size(0, 44),
      ),
      onPressed: () {
        setState(() {
          _strikePattern = pattern;
          // Synchronize simulated angles
          if (pattern == 'HEEL') {
            _footstrikeAngle = 22.0;
          } else if (pattern == 'FOREFOOT') {
            _footstrikeAngle = 1.0;
          } else {
            _footstrikeAngle = 10.0;
          }
          _footstrikeAngleDraft.value = _footstrikeAngle;
        });
      },
      child: Text(
        label,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildPronationBar({
    required String label,
    required ValueNotifier<double> draft,
    required ValueChanged<double> onCommit,
  }) {
    return ValueListenableBuilder<double>(
      valueListenable: draft,
      builder: (context, val, _) {
        String stateStr = 'Neutral'.tr();
        Color stateColor = _neonCyan;
        if (val < -0.2) {
          stateStr = 'Supination'.tr();
          stateColor = _neonPurple;
        } else if (val > 0.2) {
          stateStr = 'Pronation'.tr();
          stateColor = _neonGold;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _textWhite,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '$stateStr (${val >= 0 ? '+' : ''}${val.toStringAsFixed(2)})',
                  style: TextStyle(
                    color: stateColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Semantics(
              label: 'Insole arch balance',
              child: AccessibleAdaptiveSlider(
                label: 'Insole arch balance',
                semanticFormatterCallback: (double v) => v == v.roundToDouble()
                    ? '${v.round()}'
                    : v.toStringAsFixed(1),
                activeColor: stateColor,
                inactiveColor: Colors.white.withValues(alpha: 0.05),
                min: -1.0,
                max: 1.0,
                divisions: 200,
                value: val,
                onChanged: (next) => draft.value = next,
                onChangeEnd: onCommit,
              ),
            ),
          ],
        );
      },
    );
  }
}

// FEATURE 413: Highly detailed 6-point pressure heatmap painter
class _FootPressurePainter extends CustomPainter {
  final String strikePattern;
  final double pulseValue;
  final Color colorCyan;
  final Color colorPink;
  final Color colorGold;
  final Color colorPurple;
  final double pronationLeft;
  final double pronationRight;

  _FootPressurePainter({
    required this.strikePattern,
    required this.pulseValue,
    required this.colorCyan,
    required this.colorPink,
    required this.colorGold,
    required this.colorPurple,
    required this.pronationLeft,
    required this.pronationRight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw grid behind the feet
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double i = 0.1; i < 1.0; i += 0.1) {
      canvas.drawLine(
        Offset(width * i, 0),
        Offset(width * i, height),
        gridPaint,
      );
      canvas.drawLine(
        Offset(0, height * i),
        Offset(width, height * i),
        gridPaint,
      );
    }

    // Two feet outlines
    _drawFootOutline(
      canvas,
      Offset(width * 0.3, height * 0.5),
      size.height * 0.8,
      isLeft: true,
    );
    _drawFootOutline(
      canvas,
      Offset(width * 0.7, height * 0.5),
      size.height * 0.8,
      isLeft: false,
    );

    // Advanced Plantar Heatmap Spots (6 key zones for each foot)
    _drawPlantarHeatmap(
      canvas,
      Offset(width * 0.3, height * 0.5),
      size.height * 0.8,
      isLeft: true,
    );
    _drawPlantarHeatmap(
      canvas,
      Offset(width * 0.7, height * 0.5),
      size.height * 0.8,
      isLeft: false,
    );
  }

  void _drawFootOutline(
    Canvas canvas,
    Offset center,
    double height, {
    required bool isLeft,
  }) {
    final double w = height * 0.44;
    final double h = height;

    final outlinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final footPath = Path();
    final sign = isLeft ? -1 : 1;

    // Outer edge curve starting from heel
    footPath.moveTo(center.dx + sign * (w * 0.08), center.dy + h * 0.42);

    // Heel curve
    footPath.quadraticBezierTo(
      center.dx - sign * (w * 0.28),
      center.dy + h * 0.38,
      center.dx - sign * (w * 0.12),
      center.dy + h * 0.45,
    );

    // Outer lateral border
    footPath.cubicTo(
      center.dx - sign * (w * 0.25),
      center.dy + h * 0.1,
      center.dx - sign * (w * 0.38),
      center.dy - h * 0.12,
      center.dx - sign * (w * 0.32),
      center.dy - h * 0.28,
    );

    // Ball of the foot (lateral and toes start)
    footPath.quadraticBezierTo(
      center.dx - sign * (w * 0.1),
      center.dy - h * 0.45,
      center.dx + sign * (w * 0.25),
      center.dy - h * 0.42,
    );

    // Arch (inner side - curved inwards)
    footPath.cubicTo(
      center.dx + sign * (w * 0.32),
      center.dy - h * 0.2,
      center.dx + sign * (w * 0.08),
      center.dy + h * 0.05,
      center.dx + sign * (w * 0.15),
      center.dy + h * 0.35,
    );

    footPath.close();
    canvas.drawPath(footPath, outlinePaint);
  }

  void _drawPlantarHeatmap(
    Canvas canvas,
    Offset center,
    double height, {
    required bool isLeft,
  }) {
    final double h = height;
    final double sign = isLeft ? -1.0 : 1.0;
    final double pronation = isLeft ? pronationLeft : pronationRight;

    // High-fidelity pressure spot generator with dynamic pulse wave
    void drawPressureSpot(Offset offset, double maxRadius, double intensity) {
      if (intensity <= 0.0) return;
      final double r = maxRadius * (0.92 + math.sin(pulseValue * 1.8) * 0.08);

      final outerPaint = Paint()
        ..color = colorPink.withValues(alpha: intensity * 0.22)
        ..style = PaintingStyle.fill;

      final midPaint = Paint()
        ..color = colorGold.withValues(alpha: intensity * 0.42)
        ..style = PaintingStyle.fill;

      final corePaint = Paint()
        ..color = colorCyan.withValues(alpha: intensity * 0.92)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(offset, r * 1.15, outerPaint);
      canvas.drawCircle(offset, r * 0.65, midPaint);
      canvas.drawCircle(offset, r * 0.25, corePaint);
    }

    // 6 strategic sensor zones of the smart insole:
    // 1. Heel center (pata)
    // 2. Arch lateral (outer arch)
    // 3. Arch medial (inner arch - collapsed if high pronation)
    // 4. Ball medial (inner ball)
    // 5. Ball lateral (outer ball)
    // 6. Toes (prsty)

    final double heelInt = strikePattern == 'HEEL'
        ? 0.95
        : (strikePattern == 'MIDFOOT' ? 0.45 : 0.15);
    final double midouterInt = strikePattern == 'MIDFOOT'
        ? 0.8
        : (strikePattern == 'HEEL' ? 0.35 : 0.2);
    // Collapses/overloads medial arch if pronation is severe (> 0.2)
    final double innerArchInt = pronation > 0.25 ? 0.75 : 0.15;

    final double ballMedialInt = strikePattern == 'FOREFOOT'
        ? 0.9
        : (strikePattern == 'MIDFOOT' ? 0.6 : 0.25);
    final double ballLateralInt = strikePattern == 'FOREFOOT'
        ? (pronation < -0.2 ? 0.95 : 0.6)
        : 0.4;
    final double toesInt = strikePattern == 'FOREFOOT' ? 0.85 : 0.35;

    // Coordinate mapping
    final heelPos = Offset(
      center.dx - sign * (height * 0.04),
      center.dy + h * 0.32,
    );
    final outerArchPos = Offset(
      center.dx - sign * (height * 0.1),
      center.dy + h * 0.08,
    );
    final innerArchPos = Offset(
      center.dx + sign * (height * 0.05),
      center.dy + h * 0.12,
    );
    final ballMedialPos = Offset(
      center.dx + sign * (height * 0.08),
      center.dy - h * 0.18,
    );
    final ballLateralPos = Offset(
      center.dx - sign * (height * 0.08),
      center.dy - h * 0.16,
    );
    final toesPos = Offset(
      center.dx + sign * (height * 0.02),
      center.dy - h * 0.34,
    );

    drawPressureSpot(heelPos, 26, heelInt);
    drawPressureSpot(outerArchPos, 16, midouterInt);
    drawPressureSpot(innerArchPos, 15, innerArchInt);
    drawPressureSpot(ballMedialPos, 22, ballMedialInt);
    drawPressureSpot(ballLateralPos, 20, ballLateralInt);
    drawPressureSpot(toesPos, 18, toesInt);
  }

  @override
  bool shouldRepaint(covariant _FootPressurePainter oldDelegate) {
    return oldDelegate.strikePattern != strikePattern ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.pronationLeft != pronationLeft ||
        oldDelegate.pronationRight != pronationRight ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink ||
        oldDelegate.colorGold != colorGold ||
        oldDelegate.colorPurple != colorPurple;
  }
}

// FEATURE 411: Custom Painter for Pitch/Footstrike Angle
class _FootstrikeAnglePainter extends CustomPainter {
  final double angleDegrees;
  final Color colorCyan;
  final Color colorPink;

  _FootstrikeAnglePainter({
    required this.angleDegrees,
    required this.colorCyan,
    required this.colorPink,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw baseline
    final basePaint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(10, height - 15),
      Offset(width - 10, height - 15),
      basePaint,
    );

    // Draw a stylized side view of a foot rotating by angleDegrees
    final double rad = -angleDegrees * math.pi / 180.0;

    canvas.save();
    // Rotate relative to heel point (width * 0.3, height - 15)
    final Offset heelPivot = Offset(width * 0.3, height - 20);
    canvas.translate(heelPivot.dx, heelPivot.dy);
    canvas.rotate(rad);

    final footPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    // Simple side shoe profile starting from heel (0,0) to toe (width * 0.45, 0)
    final shoePath = Path();
    shoePath.moveTo(-10, -5);
    shoePath.lineTo(0, 0); // heel bottom
    shoePath.quadraticBezierTo(
      width * 0.2,
      -8,
      width * 0.45,
      -2,
    ); // sole profile
    shoePath.quadraticBezierTo(width * 0.5, -15, width * 0.42, -22); // toe box
    shoePath.cubicTo(
      width * 0.3,
      -25,
      width * 0.22,
      -35,
      width * 0.15,
      -40,
    ); // upper shoe
    shoePath.lineTo(width * 0.05, -25); // collar
    shoePath.quadraticBezierTo(-8, -18, -10, -5);
    shoePath.close();

    // Draw filled inner shadow
    final fillPaint = Paint()
      ..color = colorCyan.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawPath(shoePath, fillPaint);
    canvas.drawPath(shoePath, footPaint);

    // Draw ankle connection
    final anklePaint = Paint()
      ..color = colorPink.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(width * 0.12, -33),
      Offset(width * 0.15, -55),
      anklePaint,
    );

    canvas.restore();

    // Draw angle arc indicator
    final arcPaint = Paint()
      ..color = colorPink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final double arcRadius = 38.0;
    canvas.drawArc(
      Rect.fromCircle(center: heelPivot, radius: arcRadius),
      0,
      rad,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _FootstrikeAnglePainter oldDelegate) {
    return oldDelegate.angleDegrees != angleDegrees ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPink != colorPink;
  }
}

// FEATURE 412: Custom Painter for Pronation/Supination dynamic waveform
class _PronationCyclePainter extends CustomPainter {
  static const TextStyle _axisLabelStyle = TextStyle(
    color: Colors.white24,
    fontSize: 8,
    fontWeight: FontWeight.bold,
  );
  static final TextPainter _pronationLabel = TextPainter(
    text: const TextSpan(text: 'PRONACE', style: _axisLabelStyle),
    textDirection: TextDirection.ltr,
  )..layout();
  static final TextPainter _supinationLabel = TextPainter(
    text: const TextSpan(text: 'SUPINACE', style: _axisLabelStyle),
    textDirection: TextDirection.ltr,
  )..layout();

  final double pronationLeft;
  final double pronationRight;
  final double pulseWave;
  final Color colorCyan;
  final Color colorPurple;
  final Color colorGold;

  _PronationCyclePainter({
    required this.pronationLeft,
    required this.pronationRight,
    required this.pulseWave,
    required this.colorCyan,
    required this.colorPurple,
    required this.colorGold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw central Neutral line
    final linePaint = Paint()
      ..color = Colors.white10
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, height * 0.5),
      Offset(width, height * 0.5),
      linePaint,
    );

    // Labels for Y axis (Pronation/Supination)
    _pronationLabel.paint(canvas, const Offset(5, 2));
    _supinationLabel.paint(canvas, Offset(5, height - 12));

    // Dynamic wave curves matching the contact phase
    final double step = width / 40.0;

    // Draw curves representing the gait stance phase (Left Foot Cyan, Right Foot Purple)
    final leftPath = Path();
    final rightPath = Path();

    double calculateWaveY(int i, double bias) {
      final double progress = i / 40.0;
      // Stance phase curve profile
      final double rawStance =
          math.sin(progress * math.pi) *
          0.8 *
          math.sin((progress * 4.0) + pulseWave);
      final double normalizedVal = 0.5 + (rawStance * 0.4) + (bias * 0.3);
      return height * normalizedVal.clamp(0.05, 0.95);
    }

    leftPath.moveTo(0, calculateWaveY(0, pronationLeft));
    rightPath.moveTo(0, calculateWaveY(0, pronationRight));

    for (int i = 1; i <= 40; i++) {
      final double x = i * step;
      leftPath.lineTo(x, calculateWaveY(i, pronationLeft));
      rightPath.lineTo(x, calculateWaveY(i, pronationRight));
    }

    final wavePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    wavePaint.color = colorCyan;
    canvas.drawPath(leftPath, wavePaint);

    wavePaint.color = colorPurple;
    canvas.drawPath(rightPath, wavePaint);

    // Current phase cursor dot
    final double cursorX = width * 0.5;
    final double curYLeft = calculateWaveY(20, pronationLeft);
    canvas.drawCircle(Offset(cursorX, curYLeft), 4, Paint()..color = colorCyan);
    canvas.drawCircle(
      Offset(cursorX, curYLeft),
      1.5,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _PronationCyclePainter oldDelegate) {
    return oldDelegate.pronationLeft != pronationLeft ||
        oldDelegate.pronationRight != pronationRight ||
        oldDelegate.pulseWave != pulseWave ||
        oldDelegate.colorCyan != colorCyan ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorGold != colorGold;
  }
}

// FEATURE 418: Custom Painter for Stride Length fatigue-decay progression
class _StrideLengthProgressPainter extends CustomPainter {
  final double currentStride;
  final double distanceCovered;
  final Color colorPurple;
  final Color colorCyan;

  _StrideLengthProgressPainter({
    required this.currentStride,
    required this.distanceCovered,
    required this.colorPurple,
    required this.colorCyan,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw baseline grid lines
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawLine(
      Offset(0, height * 0.2),
      Offset(width, height * 0.2),
      linePaint,
    );
    canvas.drawLine(
      Offset(0, height * 0.5),
      Offset(width, height * 0.5),
      linePaint,
    );
    canvas.drawLine(
      Offset(0, height * 0.8),
      Offset(width, height * 0.8),
      linePaint,
    );

    // Plot a simulated progression curve showing length decay from 1.25m down to 1.12m
    final double step = width / 20.0;
    final curvePath = Path();

    // Map stride values: 1.25m -> y: height*0.2, 1.10m -> y: height*0.8
    double mapStrideToY(double val) {
      final double ratio = (val - 1.10) / 0.15;
      return height - (ratio * height * 0.6 + height * 0.2);
    }

    curvePath.moveTo(0, mapStrideToY(1.25));

    for (int i = 1; i <= 20; i++) {
      final double pointDist = (i / 20.0) * math.max(0.1, distanceCovered);
      // Simulated decay with some organic noise
      final double fatFactor = (pointDist / 10.0).clamp(0.0, 0.15);
      final double pointStride =
          1.25 * (1.0 - fatFactor) + math.cos(i * 1.5) * 0.005;
      final double x = i * step;
      curvePath.lineTo(x, mapStrideToY(pointStride));
    }

    // Draw smooth line
    final pathPaint = Paint()
      ..color = colorPurple
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawPath(curvePath, pathPaint);

    // Glow at latest point
    final Offset latestPivot = Offset(width, mapStrideToY(currentStride));
    canvas.drawCircle(
      latestPivot,
      6,
      Paint()..color = colorCyan.withValues(alpha: 0.3),
    );
    canvas.drawCircle(latestPivot, 3.5, Paint()..color = colorCyan);
    canvas.drawCircle(latestPivot, 1.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _StrideLengthProgressPainter oldDelegate) {
    return oldDelegate.currentStride != currentStride ||
        oldDelegate.distanceCovered != distanceCovered ||
        oldDelegate.colorPurple != colorPurple ||
        oldDelegate.colorCyan != colorCyan;
  }
}
