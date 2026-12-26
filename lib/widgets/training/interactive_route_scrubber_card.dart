import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' as ll;
import '../../models/training_session.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/activity_recording_service.dart';

/// Interactive Elevation & Telemetry Scrubber Card for workout analysis.
/// Allows athletes to drag horizontally across the elevation profile to inspect
/// instantaneous pace, GAP, grade, heart rate, and GPS route location (Strava Summit style).
class InteractiveRouteScrubberCard extends StatefulWidget {
  final TrainingSession session;
  final ValueChanged<ll.LatLng?>? onScrubPositionChanged;
  final double? syncedScrubProgress;
  final ValueChanged<double?>? onScrubProgressChanged;

  const InteractiveRouteScrubberCard({
    super.key,
    required this.session,
    this.onScrubPositionChanged,
    this.syncedScrubProgress,
    this.onScrubProgressChanged,
  });

  @override
  State<InteractiveRouteScrubberCard> createState() =>
      _InteractiveRouteScrubberCardState();
}

class _InteractiveRouteScrubberCardState
    extends State<InteractiveRouteScrubberCard> {
  static const int _maxPainterElevationPoints = 180;

  double _scrubProgress = 0.5; // 0.0 to 1.0
  bool _isScrubbing = false;
  bool _scrubberFocused = false;
  int _lastHapticSecond = -1;
  late List<double> _downsampledElevations;

  @override
  void initState() {
    super.initState();
    _downsampledElevations = _downsampleElevations(
      widget.session.elevationBySecond ?? const [],
    );
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    super.dispose();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant InteractiveRouteScrubberCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.elevationBySecond !=
        widget.session.elevationBySecond) {
      _downsampledElevations = _downsampleElevations(
        widget.session.elevationBySecond ?? const [],
      );
    }
  }

  List<double> _downsampleElevations(List<double> source) {
    if (source.length <= _maxPainterElevationPoints) {
      return source;
    }
    final result = List<double>.filled(
      _maxPainterElevationPoints,
      0.0,
      growable: false,
    );
    final step = (source.length - 1) / (_maxPainterElevationPoints - 1);
    for (int i = 0; i < _maxPainterElevationPoints; i++) {
      result[i] = source[(i * step).round()];
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final elevations = session.elevationBySecond ?? const [];
    final paces = session.paceBySecond ?? const [];
    final heartRates = session.heartRateBySecond ?? const [];
    final route = session.route ?? const [];

    final effectiveProgress = _isScrubbing
        ? _scrubProgress
        : (widget.syncedScrubProgress?.clamp(0.0, 1.0) ?? _scrubProgress);
    final hasExternalScrub =
        !_isScrubbing && widget.syncedScrubProgress != null;

    // Derive current telemetry values based on effectiveProgress
    final telemetry = _deriveTelemetry(
      session: session,
      elevations: elevations,
      paces: paces,
      heartRates: heartRates,
      route: route,
      progress: effectiveProgress,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF141416),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.insights_rounded,
                        color: Color(0xFF38BDF8),
                        size: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'PROFIL TRASY & OKAMŽITÁ TELEMETRIE',
                    style: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _isScrubbing ? 'AKTIVNÍ INSPEKCE' : 'POSUVNÍK AKTIVNÍ',
                  style: TextStyle(
                    color: _isScrubbing
                        ? const Color(0xFF5AC8FA)
                        : const Color(0xFF8E8E93),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Real-time Scrubbing Telemetry HUD
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E22),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isScrubbing
                    ? const Color(0xFF5AC8FA).withValues(alpha: 0.3)
                    : Colors.white.withValues(alpha: 0.06),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildMetricCol(
                  label: 'VZDL.',
                  value: UnitPreferencesService.instance.formatDistance(
                    telemetry.distanceKm,
                    decimals: 2,
                  ),
                ),
                _buildDivider(),
                _buildMetricCol(
                  label: 'VÝŠKA',
                  value: '${telemetry.elevationM.toStringAsFixed(0)} m',
                  badge:
                      '${telemetry.gradePercent >= 0 ? '+' : ''}${telemetry.gradePercent.toStringAsFixed(1)}%',
                  badgeColor: telemetry.gradePercent > 1.0
                      ? const Color(0xFFFF9F0A)
                      : (telemetry.gradePercent < -1.0
                            ? const Color(0xFF30D158)
                            : const Color(0xFF8E8E93)),
                ),
                _buildDivider(),
                _buildMetricCol(label: 'TEMPO', value: telemetry.formattedPace),
                _buildDivider(),
                _buildMetricCol(
                  label: 'GAP',
                  value: telemetry.formattedGap,
                  valueColor: const Color(0xFF38BDF8),
                ),
                if (telemetry.heartRateBpm != null) ...[
                  _buildDivider(),
                  _buildMetricCol(
                    label: 'TEP',
                    value: '${telemetry.heartRateBpm} bpm',
                    valueColor: const Color(0xFFFF375F),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Interactive Canvas Scrubber
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              const height = 90.0;

              return FocusableActionDetector(
                onShowFocusHighlight: (focused) {
                  if (_scrubberFocused != focused && mounted) {
                    setState(() => _scrubberFocused = focused);
                  }
                },
                shortcuts: const <ShortcutActivator, Intent>{
                  SingleActivator(LogicalKeyboardKey.arrowLeft):
                      DirectionalFocusIntent(TraversalDirection.left),
                  SingleActivator(LogicalKeyboardKey.arrowRight):
                      DirectionalFocusIntent(TraversalDirection.right),
                },
                actions: <Type, Action<Intent>>{
                  DirectionalFocusIntent:
                      CallbackAction<DirectionalFocusIntent>(
                        onInvoke: (intent) {
                          final step =
                              intent.direction == TraversalDirection.right
                              ? 0.05
                              : -0.05;
                          final next = (_scrubProgress + step).clamp(0.0, 1.0);
                          _updateScrub(next * width, width, route);
                          return null;
                        },
                      ),
                },
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: _scrubberFocused
                        ? Border.all(color: const Color(0xFF4DA3FF), width: 2.5)
                        : null,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: (details) =>
                        _updateScrub(details.localPosition.dx, width, route),
                    onHorizontalDragUpdate: (details) =>
                        _updateScrub(details.localPosition.dx, width, route),
                    onHorizontalDragEnd: (_) {
                      setState(() => _isScrubbing = false);
                      widget.onScrubProgressChanged?.call(null);
                    },
                    onTapUp: (details) =>
                        _updateScrub(details.localPosition.dx, width, route),
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: RepaintBoundary(
                        child: Semantics(
                          image: true,
                          label:
                              'Interactive route elevation profile, range ${(session.minElevation ?? 180.0).round()} to ${(session.maxElevation ?? 320.0).round()} meters',
                          child: CustomPaint(
                            size: Size(width, height),
                            painter: _ElevationScrubberPainter(
                              elevations: _downsampledElevations,
                              minElevation: session.minElevation ?? 180.0,
                              maxElevation: session.maxElevation ?? 320.0,
                              progress: effectiveProgress,
                              isScrubbing: _isScrubbing || hasExternalScrub,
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
          const SizedBox(height: 8),

          // Bottom axis labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0.0 ${UnitPreferencesService.instance.distanceUnit} (Start)',
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Posunem prstu procházej trasu',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '${UnitPreferencesService.instance.formatDistance(session.distance, decimals: 1)} (Cíl)',
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _updateScrub(double touchX, double width, List<dynamic> route) {
    if (width <= 0) return;
    final progress = (touchX / width).clamp(0.0, 1.0);

    final totalSeconds = widget.session.duration.inSeconds;

    // Haptic tick on whole kilometers
    if (totalSeconds > 0) {
      final km = (progress * widget.session.distance).floor();
      if (km != _lastHapticSecond) {
        _lastHapticSecond = km;
        HapticService.light();
      }
    }

    setState(() {
      _scrubProgress = progress;
      _isScrubbing = true;
    });
    widget.onScrubProgressChanged?.call(progress);

    if (route.isNotEmpty && widget.onScrubPositionChanged != null) {
      final idx = ((route.length - 1) * progress).round().clamp(
        0,
        route.length - 1,
      );
      final pt = route[idx];
      final latLng = ll.LatLng(
        (pt.latitude as num).toDouble(),
        (pt.longitude as num).toDouble(),
      );
      widget.onScrubPositionChanged!(latLng);
    }
  }

  Widget _buildMetricCol({
    required String label,
    required String value,
    Color? valueColor,
    String? badge,
    Color? badgeColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                decoration: BoxDecoration(
                  color: (badgeColor ?? Colors.white70).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: badgeColor ?? Colors.white70,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? Colors.white,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 0.8,
      height: 24,
      color: Colors.white.withValues(alpha: 0.08),
    );
  }

  _ScrubTelemetry _deriveTelemetry({
    required TrainingSession session,
    required List<double> elevations,
    required List<double> paces,
    required List<double> heartRates,
    required List<dynamic> route,
    required double progress,
  }) {
    final distanceKm = session.distance * progress;

    double elevationM = session.minElevation ?? 200.0;
    double gradePercent = 0.0;
    if (elevations.isNotEmpty) {
      final idx = ((elevations.length - 1) * progress).round().clamp(
        0,
        elevations.length - 1,
      );
      elevationM = elevations[idx];

      if (idx > 0 && idx < elevations.length - 1) {
        final dElev = elevations[idx] - elevations[idx - 1];
        // Approximate distance per step
        final dDistMeters = (session.distance * 1000.0) / elevations.length;
        gradePercent = dDistMeters > 0 ? (dElev / dDistMeters) * 100.0 : 0.0;
      }
    }

    final avgPaceMin = session.averagePaceMinutesPerKm;
    double paceSeconds = avgPaceMin != null ? avgPaceMin * 60.0 : 270.0;
    if (paces.isNotEmpty) {
      final idx = ((paces.length - 1) * progress).round().clamp(
        0,
        paces.length - 1,
      );
      final rawPace = paces[idx];
      if (rawPace > 60.0 && rawPace < 900.0) {
        paceSeconds = rawPace;
      }
    }

    // Minetti GAP cost factor
    final costFactor = ActivityRecordingService.calculateGradeCostFactor(
      gradePercent / 100.0,
    );
    final gapSeconds = paceSeconds / costFactor;

    int? hr;
    if (heartRates.isNotEmpty) {
      final idx = ((heartRates.length - 1) * progress).round().clamp(
        0,
        heartRates.length - 1,
      );
      final rawHr = heartRates[idx];
      if (rawHr > 40 && rawHr < 220) {
        hr = rawHr.round();
      }
    }

    return _ScrubTelemetry(
      distanceKm: distanceKm,
      elevationM: elevationM,
      gradePercent: gradePercent.clamp(-25.0, 25.0),
      paceSecondsPerKm: paceSeconds,
      gapSecondsPerKm: gapSeconds,
      heartRateBpm: hr ?? session.averageHeartRate?.round(),
    );
  }
}

class _ScrubTelemetry {
  final double distanceKm;
  final double elevationM;
  final double gradePercent;
  final double paceSecondsPerKm;
  final double gapSecondsPerKm;
  final int? heartRateBpm;

  const _ScrubTelemetry({
    required this.distanceKm,
    required this.elevationM,
    required this.gradePercent,
    required this.paceSecondsPerKm,
    required this.gapSecondsPerKm,
    this.heartRateBpm,
  });

  String get formattedPace {
    return UnitPreferencesService.instance
        .formatPaceSecondsPerKm(paceSecondsPerKm)
        .split(' ')
        .first;
  }

  String get formattedGap {
    return UnitPreferencesService.instance
        .formatPaceSecondsPerKm(gapSecondsPerKm)
        .split(' ')
        .first;
  }
}

/// Custom painter that draws the elevation terrain polygon and the interactive
/// vertical scrubber needle with glowing neon pointer.
class _ElevationScrubberPainter extends CustomPainter {
  final List<double> elevations;
  final double minElevation;
  final double maxElevation;
  final double progress;
  final bool isScrubbing;

  _ElevationScrubberPainter({
    required this.elevations,
    required this.minElevation,
    required this.maxElevation,
    required this.progress,
    required this.isScrubbing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final range = (maxElevation - minElevation).abs();
    final safeRange = range > 1.0 ? range : 10.0;

    // 1. Draw Baseline Axis
    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, h), Offset(w, h), axisPaint);

    // 2. Generate elevation path
    final path = Path();
    final fillPath = Path();

    if (elevations.isNotEmpty) {
      final stepX = w / (elevations.length - 1);
      fillPath.moveTo(0, h);

      for (int i = 0; i < elevations.length; i++) {
        final x = i * stepX;
        final norm = ((elevations[i] - minElevation) / safeRange).clamp(
          0.0,
          1.0,
        );
        // Leave top 10px and bottom 6px padding
        final y = h - 6 - (norm * (h - 16));

        if (i == 0) {
          path.moveTo(x, y);
          fillPath.lineTo(x, y);
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
      }
      fillPath.lineTo(w, h);
      fillPath.close();

      // Draw elevation gradient fill
      final fillGradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.28),
          const Color(0xFF38BDF8).withValues(alpha: 0.02),
        ],
      );
      final fillPaint = Paint()
        ..shader = fillGradient.createShader(Rect.fromLTWH(0, 0, w, h))
        ..style = PaintingStyle.fill;
      canvas.drawPath(fillPath, fillPaint);

      // Draw elevation top stroke
      final strokePaint = Paint()
        ..color = const Color(0xFF38BDF8)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, strokePaint);
    } else {
      // Fallback gentle wave
      final strokePaint = Paint()
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.5)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(0, h * 0.6), Offset(w, h * 0.4), strokePaint);
    }

    // 3. Draw Vertical Scrubber Needle
    final scrubX = (w * progress).clamp(0.0, w);

    // Needle Line
    final needlePaint = Paint()
      ..color = isScrubbing
          ? const Color(0xFF5AC8FA)
          : Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = isScrubbing ? 2.0 : 1.2;
    canvas.drawLine(Offset(scrubX, 0), Offset(scrubX, h), needlePaint);

    // Scrubber Knob Handle
    final knobY = elevations.isNotEmpty
        ? _getElevationYAtProgress(
            elevations,
            minElevation,
            safeRange,
            h,
            progress,
          )
        : h * 0.5;

    // Soft Halo (avoid MaskFilter.blur shader allocation on every drag frame)
    final haloPaint = Paint()
      ..color =
          (isScrubbing ? const Color(0xFF5AC8FA) : const Color(0xFF38BDF8))
              .withValues(alpha: isScrubbing ? 0.28 : 0.14);
    canvas.drawCircle(Offset(scrubX, knobY), 9.5, haloPaint);

    // Solid Knob
    final knobPaint = Paint()
      ..color = isScrubbing ? const Color(0xFF5AC8FA) : Colors.white;
    canvas.drawCircle(Offset(scrubX, knobY), 4.5, knobPaint);

    final knobInner = Paint()..color = const Color(0xFF141416);
    canvas.drawCircle(Offset(scrubX, knobY), 2.0, knobInner);
  }

  double _getElevationYAtProgress(
    List<double> elevs,
    double minE,
    double range,
    double h,
    double prog,
  ) {
    final idx = ((elevs.length - 1) * prog).round().clamp(0, elevs.length - 1);
    final norm = ((elevs[idx] - minE) / range).clamp(0.0, 1.0);
    return h - 6 - (norm * (h - 16));
  }

  @override
  bool shouldRepaint(covariant _ElevationScrubberPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isScrubbing != isScrubbing ||
        oldDelegate.elevations != elevations;
  }
}
