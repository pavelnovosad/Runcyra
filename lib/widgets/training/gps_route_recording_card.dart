import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../utils/formatters.dart';
import '../../theme/app_motion.dart';

/// Interactive GPS Route Recording & Elevation Tracker card widget.
/// Styled following Apple Fitness+ and WHOOP 4.0 telemetry standards:
/// Pure obsidian dark surfaces, hairline borders, tabular figures, and fluid feedback.
class GpsRouteRecordingCard extends StatefulWidget {
  const GpsRouteRecordingCard({super.key, required this.onRouteCompleted});

  final Function(
    double distanceKm,
    int durationSeconds,
    double elevationGainMeters,
  )
  onRouteCompleted;

  @override
  State<GpsRouteRecordingCard> createState() => _GpsRouteRecordingCardState();
}

enum GpsRecordingState { stopped, recording, paused }

class _GpsRouteRecordingCardState extends State<GpsRouteRecordingCard>
    with SingleTickerProviderStateMixin, PausableAnimationMixin {
  GpsRecordingState _recordingState = GpsRecordingState.stopped;
  Timer? _timer;
  int _secondsElapsed = 0;
  double _distanceKm = 0.0;
  double _elevationGainM = 0.0;
  final List<double> _elevationProfile = [];
  final ValueNotifier<int> _telemetryTick = ValueNotifier<int>(0);

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _pulseAnimation = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    registerPausableAnimation(
      _pulseController,
      mode: PausableAnimationMode.repeatReverse,
      shouldRun: () => _recordingState == GpsRecordingState.recording,
    );
  }

  void _startRecording() {
    HapticService.medium();
    setState(() {
      _recordingState = GpsRecordingState.recording;
    });
    syncPausableAnimations();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == false) return;
      _secondsElapsed++;
      // Simulate incremental GPS distance gain (~ 3.2 m/s average speed)
      _distanceKm += 0.0032 + (math.Random().nextDouble() * 0.0008);

      // Dynamic Digital Elevation Model (DEM) gain simulation
      final elevationDelta = math.Random().nextDouble() > 0.6
          ? math.Random().nextDouble() * 0.8
          : 0.0;
      _elevationGainM += elevationDelta;

      if (_elevationProfile.length > 36) {
        _elevationProfile.removeAt(0);
      }
      _elevationProfile.add(
        100.0 + _elevationGainM + (math.sin(_secondsElapsed * 0.1) * 5),
      );
      _telemetryTick.value++;
    });
  }

  void _pauseRecording() {
    HapticService.light();
    _timer?.cancel();
    setState(() {
      _recordingState = GpsRecordingState.paused;
    });
    syncPausableAnimations();
  }

  void _resumeRecording() {
    _startRecording();
  }

  void _stopAndSaveRecording() {
    HapticService.success();
    _timer?.cancel();
    final finalDist = _distanceKm;
    final finalSec = _secondsElapsed;
    final finalElev = _elevationGainM;

    widget.onRouteCompleted(finalDist, finalSec, finalElev);

    setState(() {
      _recordingState = GpsRecordingState.stopped;
      _secondsElapsed = 0;
      _distanceKm = 0.0;
      _elevationGainM = 0.0;
      _elevationProfile.clear();
    });
    syncPausableAnimations();
  }

  String _formatDuration(int totalSeconds) =>
      RunCyraFormatters.formatDuration(Duration(seconds: totalSeconds));

  String _formatPace() {
    if (_distanceKm <= 0.001 || _secondsElapsed == 0) return '--:--';
    final paceSecPerKm = _secondsElapsed / _distanceKm;
    if (paceSecPerKm > 30 * 60) return '--:--';
    return RunCyraFormatters.formatPaceSeconds(paceSecPerKm);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _telemetryTick.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRecording = _recordingState == GpsRecordingState.recording;
    final isPaused = _recordingState == GpsRecordingState.paused;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0D12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRecording
              ? const Color(0xFF30D158).withValues(alpha: 0.35)
              : isPaused
              ? const Color(0xFFFF9F0A).withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          if (isRecording)
            BoxShadow(
              color: const Color(0xFF30D158).withValues(alpha: 0.10),
              blurRadius: 20,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isRecording
                      ? const Color(0xFF30D158).withValues(alpha: 0.15)
                      : isPaused
                      ? const Color(0xFFFF9F0A).withValues(alpha: 0.15)
                      : Colors.white.withValues(alpha: 0.06),
                ),
                child: Icon(
                  Icons.near_me_rounded,
                  color: isRecording
                      ? const Color(0xFF30D158)
                      : isPaused
                      ? const Color(0xFFFF9F0A)
                      : Colors.white.withValues(alpha: 0.80),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GPS Route & Elevation Tracker'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (isRecording)
                          AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) => Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(
                                  0xFF30D158,
                                ).withValues(alpha: _pulseAnimation.value),
                              ),
                            ),
                          )
                        else if (isPaused)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFFF9F0A),
                            ),
                          ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            isRecording
                                ? 'GPS Signal Locked • Telemetry Active'
                                : isPaused
                                ? 'Paused'
                                : 'Ready to Record Route',
                            style: TextStyle(
                              color: isRecording
                                  ? const Color(0xFF30D158)
                                  : isPaused
                                  ? const Color(0xFFFF9F0A)
                                  : Colors.white.withValues(alpha: 0.45),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Metrics 4-Column Strip & Real-time Elevation Profile Graph
          ValueListenableBuilder<bool>(
            valueListenable: UnitPreferencesService.instance.isImperialNotifier,
            builder: (context, _, _) => ValueListenableBuilder<int>(
              valueListenable: _telemetryTick,
              builder: (context, _, _) {
                final units = UnitPreferencesService.instance;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141720),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.05),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildMetricTile(
                              label: 'DISTANCE'.tr(),
                              value: units
                                  .distanceInPreferredUnit(_distanceKm)
                                  .toStringAsFixed(2),
                              unit: units.distanceUnit,
                            ),
                          ),
                          _buildDivider(),
                          Expanded(
                            child: _buildMetricTile(
                              label: 'TIME'.tr(),
                              value: _formatDuration(_secondsElapsed),
                              unit: '',
                            ),
                          ),
                          _buildDivider(),
                          Expanded(
                            child: _buildMetricTile(
                              label: 'PACE'.tr(),
                              value: _formatPace(),
                              unit: units.isImperial ? '/mi' : '/km',
                            ),
                          ),
                          _buildDivider(),
                          Expanded(
                            child: _buildMetricTile(
                              label: 'ELEVATION'.tr(),
                              value:
                                  '+${units.elevationInPreferredUnit(_elevationGainM).toStringAsFixed(0)}',
                              unit: units.elevationUnit,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_elevationProfile.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        height: 52,
                        width: double.infinity,
                        padding: const EdgeInsets.only(top: 6),
                        child: RepaintBoundary(
                          child: Semantics(
                            image: true,
                            label: 'Live GPS elevation profile chart',
                            child: CustomPaint(
                              painter: _ElevationGraphPainter(
                                data: _elevationProfile,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Apple-style Action Controls
          Row(
            children: [
              if (_recordingState == GpsRecordingState.stopped)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _startRecording,
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(
                      'START GPS TRACKING'.tr(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF30D158),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
              if (isRecording) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _pauseRecording,
                    icon: const Icon(Icons.pause_rounded, size: 18),
                    label: Text(
                      'PAUSE'.tr(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(
                        0xFFFF9F0A,
                      ).withValues(alpha: 0.20),
                      foregroundColor: const Color(0xFFFF9F0A),
                      side: BorderSide(
                        color: const Color(0xFFFF9F0A).withValues(alpha: 0.50),
                        width: 0.8,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus().withFocusRingSide(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _stopAndSaveRecording,
                    icon: const Icon(Icons.stop_rounded, size: 18),
                    label: Text(
                      'FINISH & ATTACH'.tr(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF453A),
                      foregroundColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFFF453A),
                      ),
                      iconColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFFFF453A),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
              ],
              if (isPaused) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _resumeRecording,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(
                      'RESUME'.tr(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF30D158),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _stopAndSaveRecording,
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      'SAVE ROUTE'.tr(),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0A84FF),
                      foregroundColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFF0A84FF),
                      ),
                      iconColor: AppTheme.onSurfaceForBackground(
                        const Color(0xFF0A84FF),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ).withDualContrastFocus(),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 0.5,
      height: 28,
      color: Colors.white.withValues(alpha: 0.08),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                    letterSpacing: -0.4,
                  ),
                ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 2),
              Text(
                unit,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            color: AppTheme.textTertiary,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _ElevationGraphPainter extends CustomPainter {
  _ElevationGraphPainter({required this.data});
  final List<double> data;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    final minVal = data.reduce(math.min);
    final maxVal = data.reduce(math.max);
    final range = (maxVal - minVal) == 0 ? 1.0 : (maxVal - minVal);

    final linePath = Path();
    final areaPath = Path();
    final dx = size.width / (data.length - 1);

    for (int i = 0; i < data.length; i++) {
      final x = i * dx;
      final y =
          size.height - 4 - ((data[i] - minVal) / range) * (size.height - 12);
      if (i == 0) {
        linePath.moveTo(x, y);
        areaPath.moveTo(x, size.height);
        areaPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        areaPath.lineTo(x, y);
      }
    }

    areaPath.lineTo(size.width, size.height);
    areaPath.close();

    // Subtle area gradient
    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, size.height), [
        const Color(0xFF30D158).withValues(alpha: 0.22),
        const Color(0xFF30D158).withValues(alpha: 0.0),
      ])
      ..style = PaintingStyle.fill;

    canvas.drawPath(areaPath, fillPaint);

    // Hairline stroke
    final strokePaint = Paint()
      ..color = const Color(0xFF30D158)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(linePath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ElevationGraphPainter oldDelegate) {
    return oldDelegate.data.length != data.length ||
        (data.isNotEmpty && oldDelegate.data.last != data.last);
  }
}
