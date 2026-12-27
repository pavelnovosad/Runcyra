import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../services/sensors/ble_heart_rate_service.dart';
import '../../services/training/coach_action_service.dart';
import '../../services/wellness/hrv_readiness_diagnostic_service.dart';
import '../../theme/app_motion.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

class HrvReadinessDiagnosticScreen extends StatefulWidget {
  const HrvReadinessDiagnosticScreen({super.key});

  @override
  State<HrvReadinessDiagnosticScreen> createState() =>
      _HrvReadinessDiagnosticScreenState();
}

class _HrvReadinessDiagnosticScreenState
    extends State<HrvReadinessDiagnosticScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bgDark = Colors.black;
  static const Color _cardBg = Color(0xFF0F1118);
  static const Color _cardBgSubtle = Color(0xFF141722);
  static const Color _accentGreen = Color(0xFF30D158);
  static const Color _accentAmber = Color(0xFFFF9F0A);
  static const Color _accentRed = Color(0xFFFF453A);

  HrvDiagnosticSample? _currentSample;
  bool _isMeasuring = false;
  int _countdownSeconds = 60;
  final ValueNotifier<int> _measurementTick = ValueNotifier<int>(0);
  Timer? _measurementTimer;
  late final AnimationController _pulseAnimationController;
  final List<double> _liveRrIntervals = [];

  @override
  void initState() {
    super.initState();
    _pulseAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _loadInitialOrHistory();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _pulseAnimationController.stop();
      _pulseAnimationController.value = 0.0;
    } else if (!_pulseAnimationController.isAnimating) {
      _pulseAnimationController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _measurementTimer?.cancel();
    _measurementTick.dispose();
    _pulseAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialOrHistory() async {
    final history = await HrvReadinessDiagnosticService.instance
        .getDiagnosticHistory();
    if (!mounted) return;
    if (history.isNotEmpty) {
      setState(() => _currentSample = history.first);
    }
  }

  void _start60sDiagnostic() {
    final bleState = BleHeartRateService.instance.state.value;
    if (!bleState.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Connect a BLE heart rate strap or sync Apple Health for real HRV measurement.'
                .tr(context),
          ),
        ),
      );
      return;
    }

    HapticService.heavy();
    setState(() {
      _isMeasuring = true;
      _countdownSeconds = 60;
      _liveRrIntervals.clear();
    });

    _measurementTimer?.cancel();
    _measurementTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false) return;
      if (AppMotion.pauseLiveUpdates.value) return;

      final currentBle = BleHeartRateService.instance.state.value;
      final rrMs =
          currentBle.rrIntervalMs?.toDouble() ??
          ((currentBle.heartRateBpm != null && currentBle.heartRateBpm! > 0)
              ? 60000.0 / currentBle.heartRateBpm!
              : null);

      _countdownSeconds--;
      if (rrMs != null && rrMs >= 300.0 && rrMs <= 2000.0) {
        _liveRrIntervals.add(rrMs);
      }
      _measurementTick.value++;

      if (_countdownSeconds <= 0) {
        timer.cancel();
        _finishDiagnostic();
      }
    });
  }

  void _finishDiagnostic() {
    HapticService.heavy();
    if (_liveRrIntervals.length < 10) {
      setState(() => _isMeasuring = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Not enough real R-R intervals from the sensor. Check your HR strap and try again.'
                .tr(context),
          ),
        ),
      );
      return;
    }

    final sample = HrvReadinessDiagnosticService.instance.evaluateRrIntervals(
      rrIntervalsMs: List<double>.from(_liveRrIntervals),
    );

    setState(() {
      _isMeasuring = false;
      _currentSample = sample;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primaryLightGray,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
        content: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: sample.tier.color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Morning HRV diagnostic complete! Readiness: {score}% ({tier})'
                    .trWith({
                      'score': sample.readinessScore,
                      'tier': sample.tier.labelCzech,
                    }, context),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _applySmartRestPlan() async {
    HapticService.heavy();
    final result = await CoachActionService().reduceIntensity();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.primaryLightGray,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
        content: Row(
          children: [
            Icon(
              result != null
                  ? Icons.check_circle_rounded
                  : Icons.info_outline_rounded,
              color: result != null ? _accentGreen : const Color(0xFF8E8E93),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                result != null
                    ? 'Workout "{title}" was adjusted to lower intensity based on your recovery.'
                          .trWith({'title': result.workoutTitle}, context)
                    : 'There is no upcoming workout in the plan to adjust.'.tr(
                        context,
                      ),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sample = _currentSample;

    return Scaffold(
      backgroundColor: _bgDark,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Center(
          child: Semantics(
            button: true,
            label: 'Back'.tr(context),
            child: InkWell(
              onTap: () {
                HapticService.selection();
                Navigator.of(context).pop();
              },
              borderRadius: BorderRadius.circular(19),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _cardBgSubtle,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Morning HRV Diagnostic'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            Text(
              'Autonomic nervous system & recovery'.tr(context),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 11,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isMeasuring)
                _buildLiveMeasurementCard()
              else if (sample != null)
                _buildReadinessGaugeCard(sample)
              else
                _buildEmptyStateCard(),

              const SizedBox(height: 14),

              if (!_isMeasuring) _buildDiagnosticControls(),

              const SizedBox(height: 14),

              if (sample != null) ...[
                _buildSmartRestPrescriptionCard(sample),

                const SizedBox(height: 14),

                _buildPoincarePlotCard(sample),

                const SizedBox(height: 14),

                _buildBiomarkerGrid(sample),

                const SizedBox(height: 14),

                _buildRecoveryProtocolCard(sample),

                const SizedBox(height: 32),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _accentGreen.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.monitor_heart_outlined,
              color: _accentGreen,
              size: 32,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No morning HRV reading'.tr(context),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Measure your morning heart rate variability for accurate autonomic nervous system analysis and training guidance.'
                .tr(context),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveMeasurementCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: _accentGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'MORNING VARIABILITY MEASUREMENT'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _cardBgSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: _measurementTick,
                  builder: (context, _, _) => Text(
                    '${_countdownSeconds}s',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Breathing pacing visual
          AnimatedBuilder(
            animation: _pulseAnimationController,
            builder: (context, child) {
              final scale = 0.9 + (_pulseAnimationController.value * 0.22);
              return SizedBox(
                height: 120,
                child: Center(
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _accentGreen.withValues(alpha: 0.12),
                        border: Border.all(
                          color: _accentGreen.withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.favorite_rounded,
                          color: _accentGreen,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),

          Text(
            (_pulseAnimationController.value > 0.5
                    ? 'INHALE (4 seconds)...'
                    : 'EXHALE (6 seconds)...')
                .tr(context),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Breathe smoothly with the ring rhythm to activate the vagus nerve.'
                .tr(context),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),

          // Clean linear progress bar
          ValueListenableBuilder<int>(
            valueListenable: _measurementTick,
            builder: (context, _, _) {
              final progress = (60 - _countdownSeconds) / 60.0;
              return ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: const AlwaysStoppedAnimation<Color>(_accentGreen),
                  semanticsLabel: 'HRV measurement progress',
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildReadinessGaugeCard(HrvDiagnosticSample sample) {
    final tierColor = sample.tier.color;
    final score = sample.readinessScore;

    String motivation;
    String statusBadge;
    if (score >= 80) {
      motivation =
          'Your body is in full supercompensation. Your autonomic nervous system is rested and ready for peak training load.'
              .tr(context);
      statusBadge = 'OPTIMAL READINESS'.tr(context);
    } else if (score >= 60) {
      motivation =
          'Stable autonomic balance. You can safely complete your planned volume and intervals.'
              .tr(context);
      statusBadge = 'GOOD ADAPTATION'.tr(context);
    } else if (score >= 40) {
      motivation =
          'Elevated cumulative fatigue. We recommend lowering intensity and focusing on sleep, mobility, and nutrition.'
              .tr(context);
      statusBadge = 'ELEVATED FATIGUE'.tr(context);
    } else {
      motivation =
          'Acute exhaustion. Choose active recovery today, replenish electrolytes, and prioritize deep rest.'
              .tr(context);
      statusBadge = 'RECOVERY NEEDED'.tr(context);
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DAILY READINESS INDEX'.tr(context),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: tierColor.withValues(alpha: 0.25),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  statusBadge,
                  style: TextStyle(
                    color: tierColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Custom Circular Gauge
          SizedBox(
            width: 176,
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: Semantics(
                    image: true,
                    label: 'Readiness gauge: $score out of 100',
                    child: CustomPaint(
                      size: const Size(176, 176),
                      painter: _ReadinessDialPainter(
                        score: score.toDouble(),
                        tierColor: tierColor,
                      ),
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$score',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 50,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10, left: 2),
                          child: Text(
                            '%',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'READINESS'.tr(context),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tierColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: tierColor.withValues(alpha: 0.25),
                width: 0.5,
              ),
            ),
            child: Text(
              sample.tier.labelCzech,
              style: TextStyle(
                color: tierColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Motivation & Clinical explanation
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _cardBgSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.05),
                width: 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.auto_awesome_rounded, color: tierColor, size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    motivation,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3-metric quick health summary
          Row(
            children: [
              _buildMiniMetric(
                label: 'rMSSD',
                value: '${sample.rmssdMs.round()} ms',
                color: _accentGreen,
              ),
              const SizedBox(width: 8),
              _buildMiniMetric(
                label: 'Resting HR'.tr(context),
                value: '${sample.restingHeartRateBpm.round()} bpm',
                color: const Color(0xFFFF2D55),
              ),
              const SizedBox(width: 8),
              _buildMiniMetric(
                label: 'LF / HF',
                value: sample.lfHfRatio.toStringAsFixed(2),
                color: _accentAmber,
              ),
            ],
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
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        decoration: BoxDecoration(
          color: _cardBgSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.05),
            width: 0.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiagnosticControls() {
    return Row(
      children: [
        Expanded(
          child: CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            onTap: _start60sDiagnostic,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: _cardBgSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                  width: 0.5,
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_arrow_rounded, color: _accentGreen, size: 18),
                  SizedBox(width: 8),
                  Text(
                    '60s Test variability',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            onTap: () async {
              HapticService.selection();
              final messenger = ScaffoldMessenger.of(context);
              await _loadInitialOrHistory();
              if (!mounted) return;
              if (_currentSample == null) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'No real HRV data is saved yet. Connect an HR strap or Apple Health.'
                          .tr(context),
                    ),
                  ),
                );
              }
            },
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: _cardBgSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                  width: 0.5,
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sync_rounded, color: _accentAmber, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Synchronizovat',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSmartRestPrescriptionCard(HrvDiagnosticSample sample) {
    final isRest =
        sample.tier == ReadinessTier.deepStrainSmartRest ||
        sample.tier == ReadinessTier.elevatedFatigue;
    final accent = isRest ? _accentRed : _accentGreen;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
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
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isRest ? Icons.nightlife_rounded : Icons.bolt_rounded,
                      color: accent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Coaching recommendation'.tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  (isRest ? 'REST' : 'CLEARED FOR PERFORMANCE').tr(context),
                  style: TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            sample.smartRestPrescription,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            sample.permittedIntensity.labelCzech,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 14),
          CyraFocusableTap(
            useMaterialInk: true,
            expand: true,
            onTap: _applySmartRestPlan,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  "Adapt today's training plan".tr(context),
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoincarePlotCard(HrvDiagnosticSample sample) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.grain_rounded, color: Colors.white70, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Poincaré Plot (RRₙ vs RRₙ₊₁)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
              Text(
                'SD1: ${(sample.rmssdMs * 0.707).round()} ms • SD2: ${(sample.sdnnMs * 1.414).round()} ms',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Custom Scatter Canvas
          SizedBox(
            height: 170,
            width: double.infinity,
            child: RepaintBoundary(
              child: Semantics(
                image: true,
                label:
                    'Poincare HRV scatter plot, ${sample.rrIntervalsMs.length} RR intervals',
                child: CustomPaint(
                  painter: _PoincarePlotPainter(
                    rrIntervals: sample.rrIntervalsMs,
                    accentColor: sample.tier.color,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'A wide scatter of points indicates strong parasympathetic heart rate regulation (healthy adaptation).'
                .tr(context),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBiomarkerGrid(HrvDiagnosticSample sample) {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.55,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildMetricTile(
          label: 'rMSSD (Parasympatikus)',
          value: '${sample.rmssdMs.toStringAsFixed(1)} ms',
          subtext: 'Range: 45 - 90 ms'.tr(context),
          color: _accentGreen,
        ),
        _buildMetricTile(
          label: 'SDNN (Total variability)'.tr(context),
          value: '${sample.sdnnMs.toStringAsFixed(1)} ms',
          subtext: 'Range: > 100 ms'.tr(context),
          color: const Color(0xFF0A84FF),
        ),
        _buildMetricTile(
          label: 'LF / HF Balance'.tr(context),
          value: sample.lfHfRatio.toStringAsFixed(2),
          subtext:
              (sample.lfHfRatio > 2.0 ? 'Sympathetic dominance' : 'Balanced')
                  .tr(context),
          color: _accentAmber,
        ),
        _buildMetricTile(
          label: 'Resting HR (RHR)'.tr(context),
          value: '${sample.restingHeartRateBpm.round()} bpm',
          subtext: 'Morning basal HR'.tr(context),
          color: const Color(0xFFFF2D55),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String subtext,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label.tr(),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            subtext,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecoveryProtocolCard(HrvDiagnosticSample sample) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.health_and_safety_rounded,
                color: Colors.white70,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Recommended bio-recovery protocol'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildProtocolItem(
            icon: Icons.bedtime_rounded,
            title: 'Sleep goal: 8h 30m'.tr(context),
            description:
                'Minimize blue light 90 min before bed to support deep NREM sleep.'
                    .tr(context),
          ),
          const SizedBox(height: 12),
          _buildProtocolItem(
            icon: Icons.water_drop_rounded,
            title: 'Electrolytes & Magnesium bisglycinate'.tr(context),
            description:
                '400 mg elemental magnesium in the evening to calm the CNS and support parasympathetic recovery.'
                    .tr(context),
          ),
          const SizedBox(height: 12),
          _buildProtocolItem(
            icon: Icons.ac_unit_rounded,
            title: 'Cold therapy / Contrast shower'.tr(context),
            description:
                '2-3 minutes of cold water activates vagal tone and reduces systemic inflammation.'
                    .tr(context),
          ),
        ],
      ),
    );
  }

  Widget _buildProtocolItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _cardBgSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
              width: 0.5,
            ),
          ),
          child: Icon(icon, color: Colors.white70, size: 15),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description.tr(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadinessDialPainter extends CustomPainter {
  final double score;
  final Color tierColor;

  _ReadinessDialPainter({required this.score, required this.tierColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 10;

    const startAngle = 135 * (math.pi / 180);
    const sweepTotalAngle = 270 * (math.pi / 180);

    // Track
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepTotalAngle,
      false,
      trackPaint,
    );

    // Progress Arc
    final progressFraction = (score / 100.0).clamp(0.0, 1.0);
    final progressSweep = sweepTotalAngle * progressFraction;

    if (progressFraction > 0.01) {
      final progressPaint = Paint()
        ..color = tierColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        progressSweep,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ReadinessDialPainter oldDelegate) {
    return oldDelegate.score != score || oldDelegate.tierColor != tierColor;
  }
}

class _PoincarePlotPainter extends CustomPainter {
  final List<double> rrIntervals;
  final Color accentColor;

  _PoincarePlotPainter({required this.rrIntervals, required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (rrIntervals.length < 2) return;

    final bgPaint = Paint()..color = const Color(0xFF101012);
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      bgPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      borderPaint,
    );

    // Diagonal Line of Identity (x = y)
    final diagonalPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(10, size.height - 10),
      Offset(size.width - 10, 10),
      diagonalPaint,
    );

    // Normalize coordinates to [600..1400] ms range
    const minMs = 600.0;
    const maxMs = 1400.0;

    final dotPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < rrIntervals.length - 1; i++) {
      final xVal = rrIntervals[i];
      final yVal = rrIntervals[i + 1];

      final xNorm = ((xVal - minMs) / (maxMs - minMs)).clamp(0.0, 1.0);
      final yNorm = ((yVal - minMs) / (maxMs - minMs)).clamp(0.0, 1.0);

      final px = 10 + xNorm * (size.width - 20);
      final py = size.height - 10 - yNorm * (size.height - 20);

      canvas.drawCircle(Offset(px, py), 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PoincarePlotPainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.rrIntervals.length != rrIntervals.length ||
        (rrIntervals.isNotEmpty &&
            oldDelegate.rrIntervals.last != rrIntervals.last);
  }
}
