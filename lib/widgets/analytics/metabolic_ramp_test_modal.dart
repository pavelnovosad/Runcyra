import 'dart:async';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/modal_semantics_scope.dart';
import 'package:flutter/material.dart';
import '../../services/analytics/metabolic_ramp_test_service.dart';
import '../../services/analytics/ventilatory_threshold_engine_service.dart';
import '../../services/audio/ai_pace_audio_coach_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import 'live_fueling_widget.dart';
import 'metabolic_threshold_card.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

/// Modal dialog running the guided 15-minute metabolic ramp test.
class MetabolicRampTestModal extends StatefulWidget {
  final VoidCallback? onCompleted;

  const MetabolicRampTestModal({super.key, this.onCompleted});

  static Future<VentilatoryThresholdProfile?> show(BuildContext context) {
    return showCyraModalBottomSheet<VentilatoryThresholdProfile>(
      context: context,
      semanticLabel: 'Metabolic ramp test'.tr(context),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const MetabolicRampTestModal(),
    );
  }

  @override
  State<MetabolicRampTestModal> createState() => _MetabolicRampTestModalState();
}

class _MetabolicRampTestModalState extends State<MetabolicRampTestModal> {
  final MetabolicRampTestService _service = MetabolicRampTestService.instance;
  StreamSubscription<RampTestTickState>? _tickSub;

  RampTestTickState? _lastTick;
  double _simulatedHr = 115.0;
  bool _audioMuted = !AiPaceAudioCoachService.instance.isEnabled;

  static const Color _bgDeep = Color(0xFF0A0B0E);
  static const Color _vt1Cyan = Color(0xFF00D2FF);
  static const Color _vt2Coral = Color(0xFFFF3B30);
  static const Color _fatGold = Color(0xFFFFB800);

  @override
  void initState() {
    super.initState();
    _tickSub = _service.tickStream.listen((tick) {
      if (mounted) {
        setState(() {
          _lastTick = tick;
        });
      }
    });

    if (!_service.isRunning) {
      _service.configure(
        heightCm: 180,
        ageYears: 28,
        weightKg: 72,
        gender: 'MALE',
        restingHr: 45,
        maxHr: 192,
        warmupSpeedKmh: 7.5,
        initialRampSpeedKmh: 8.5,
        speedStepKmh: 0.5,
        stageDurationSeconds: 90,
      );
      _service.startTest();
      // Record initial telemetry
      _service.recordTelemetry(heartRateBpm: _simulatedHr);
    }
  }

  @override
  void dispose() {
    _tickSub?.cancel();
    super.dispose();
  }

  void _simulateHrStep(double delta) {
    setState(() {
      _simulatedHr = (_simulatedHr + delta).clamp(90.0, 195.0);
    });
    // Generate synthetic RR intervals corresponding to this HR with RSA modulation
    final baseRr = 60000.0 / _simulatedHr;
    final rrs = [
      baseRr - 35,
      baseRr - 18,
      baseRr + 15,
      baseRr + 38,
      baseRr + 10,
      baseRr - 25,
    ];
    _service.recordTelemetry(heartRateBpm: _simulatedHr, rrIntervalsMs: rrs);
  }

  @override
  Widget build(BuildContext context) {
    final tick = _lastTick;
    final isDone = _service.status == RampTestStatus.completed;
    final certificate = _service.certificate;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: _bgDeep,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(top: BorderSide(color: Color(0x1AFFFFFF), width: 1)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: Column(
          children: [
            _buildTopHandle(),
            _buildHeader(isDone),
            Expanded(
              child: isDone && certificate != null
                  ? _buildCompletedCertificateView(certificate)
                  : _buildLiveTestRunnerView(tick),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHandle() {
    return Center(
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 8),
        width: 44,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDone) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: isDone ? _vt1Cyan : _vt2Coral,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: isDone ? _vt1Cyan : _vt2Coral,
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                header: true,
                headingLevel: 3,
                child: Text(
                  (isDone
                          ? 'TEST COMPLETE • CERTIFICATE'
                          : 'GUIDED 15-MIN RAMP TEST')
                      .tr(context),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Semantics(
                toggled: _audioMuted,
                child: IconButton(
                  tooltip: _audioMuted
                      ? 'Enable audio coach'
                      : 'Mute audio coach',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    _audioMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: _audioMuted ? _vt2Coral : Colors.white70,
                    size: 22,
                  ),
                  onPressed: () {
                    final nextMuted = !_audioMuted;
                    setState(() => _audioMuted = nextMuted);
                    unawaited(
                      AiPaceAudioCoachService.instance.setEnabled(!nextMuted),
                    );
                  },
                ),
              ),
              IconButton(
                tooltip: 'Close',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white70,
                  size: 22,
                ),
                onPressed: () {
                  if (_service.isRunning) {
                    _service.cancelTest();
                  } else {
                    unawaited(AiPaceAudioCoachService.instance.stopSpeaking());
                  }
                  Navigator.of(context).pop(_service.certificate);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveTestRunnerView(RampTestTickState? tick) {
    final stageName = tick?.stageName ?? 'Warmup (Jog)'.tr(context);
    final remaining = tick?.stageRemainingSeconds ?? 180;
    final totalElapsed = tick?.totalElapsedSeconds ?? 0;
    final speed = tick?.currentTargetSpeedKmh ?? 7.5;
    final units = UnitPreferencesService.instance;
    final displaySpeed = units.speedInPreferredUnit(speed).toStringAsFixed(1);
    final pace = RunCyraFormatters.formatPaceSeconds(
      speed > 0 ? 3600.0 / speed : null,
      fallback: '8:00',
      includeUnit: true,
    );
    final hr = tick?.instantaneousHrBpm ?? _simulatedHr;
    final ve = tick?.instantaneousVentilationLmin ?? 24.0;
    final br = tick?.instantaneousBreathingRateBpm ?? 18.0;
    final vt = tick?.instantaneousTidalVolumeL ?? 1.33;
    final fatPct = tick?.instantaneousFatPercent ?? 65.0;
    final choPct = tick?.instantaneousChoPercent ?? 35.0;
    final cue =
        tick?.latestCoachCue ??
        'Keep a relaxed rhythm and breathe deeply.'.tr(context);

    final min = remaining ~/ 60;
    final sec = remaining % 60;
    final countdownStr = '$min:${sec.toString().padLeft(2, '0')}';

    final totalMin = totalElapsed ~/ 60;
    final totalSec = totalElapsed % 60;
    final totalTimeStr =
        '${totalMin.toString().padLeft(2, '0')}:${totalSec.toString().padLeft(2, '0')}';

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        children: [
          // Voice coach cue balloon
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _vt1Cyan.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _vt1Cyan.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.record_voice_over_rounded,
                  size: 18,
                  color: _vt1Cyan,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    cue,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Stage Title & Total Time
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                stageName.toUpperCase(),
                style: const TextStyle(
                  color: _vt1Cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                'Test time: {time} / 15:00'
                    .tr(context)
                    .replaceAll('{time}', totalTimeStr),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Central Countdown & Target Speed Ring
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF141722),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'REMAINING IN STAGE'.tr(context),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  countdownStr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.0,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _vt1Cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _vt1Cyan.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$displaySpeed ${units.speedUnit}',
                        style: const TextStyle(
                          color: _vt1Cyan,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '•  $pace',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Biometric Telemetry Grid (EDR + HR)
          Row(
            children: [
              Expanded(
                child: _buildMetricMiniCard(
                  title: 'HEART RATE'.tr(context),
                  value: '${hr.round()} bpm',
                  icon: Icons.favorite_rounded,
                  accentColor: _vt2Coral,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricMiniCard(
                  title: 'VENTILATION (EDR)'.tr(context),
                  value: '${ve.toStringAsFixed(1)} L/m',
                  icon: Icons.air_rounded,
                  accentColor: _vt1Cyan,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricMiniCard(
                  title: 'BREATH (Vt / BR)'.tr(context),
                  value: '${vt.toStringAsFixed(1)}L • ${br.round()}/m',
                  icon: Icons.waves_rounded,
                  accentColor: _fatGold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Live Substrate Bar
          LiveFuelingWidget(
            fatPercent: fatPct,
            choPercent: choPct,
            isAboveVt1: speed >= 9.5,
            isAboveVt2: speed >= 12.0,
          ),
          const SizedBox(height: 20),

          // Interactive Testing Controls (HR simulator for testing without strap)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'HR SIMULATION:'.tr(context),
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    _buildPillButton('-5 bpm', () => _simulateHrStep(-5)),
                    const SizedBox(width: 6),
                    _buildPillButton('+5 bpm', () => _simulateHrStep(5)),
                    const SizedBox(width: 6),
                    _buildPillButton('+15 bpm', () => _simulateHrStep(15)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Main Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    _service.cancelTest();
                    Navigator.of(context).pop();
                  },
                  style:
                      OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ).copyWith(
                        side: AppTheme.focusableBorderSide(
                          AppTheme.controlBorder,
                        ),
                      ),
                  child: Text(
                    'Cancel'.tr(context),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    _service.finishTest();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _vt2Coral,
                    foregroundColor: AppTheme.onSurfaceForBackground(_vt2Coral),
                    iconColor: AppTheme.onSurfaceForBackground(_vt2Coral),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 12,
                    shadowColor: _vt2Coral.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ).withDualContrastFocus(),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.flag_rounded, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'Finish / Max'.tr(context),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildCompletedCertificateView(VentilatoryThresholdProfile cert) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _vt1Cyan.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_rounded,
              size: 36,
              color: _vt1Cyan,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'TEST COMPLETED SUCCESSFULLY'.tr(context),
            style: const TextStyle(
              color: _vt1Cyan,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'We generated your laboratory ventilatory threshold certificate.'
                .tr(context),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 20),
          MetabolicThresholdCard(profile: cert),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(cert);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _vt1Cyan,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                elevation: 12,
                shadowColor: _vt1Cyan.withValues(alpha: 0.4),
              ).withDualContrastFocus(),
              child: Text(
                'Save & apply thresholds to training'.tr(context),
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildMetricMiniCard({
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF141722),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: accentColor),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillButton(String text, VoidCallback onTap) {
    return CyraFocusableTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
