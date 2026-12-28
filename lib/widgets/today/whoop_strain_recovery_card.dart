import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/wellness/whoop_biometrics_engine_service.dart';
import '../../services/haptic_service.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';
import '../cyra/iconly_icons.dart';
import '../cyra/juice_metrics.dart';

/// A flagship Whoop-style Strain vs. Recovery Bento Card designed
/// according to Apple HIG and Figma UI3 dark glass specifications.
class WhoopStrainRecoveryCard extends StatelessWidget {
  final WhoopBiometricsSnapshot? biometrics;
  final VoidCallback? onTap;

  const WhoopStrainRecoveryCard({
    super.key,
    required this.biometrics,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bio = biometrics;
    final hasData = bio != null && bio.hasSufficientData;

    if (!hasData) {
      return _FocusableCardDetector(
        label: 'DAILY STRAIN & RECOVERY'.tr(context),
        onTap: onTap,
        child: TopLitSurface(
          borderRadius: 22,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconlySquircleBadge(
                    glyph: IconlyGlyph.bolt,
                    style: IconlyStyle.bulk,
                    color: Color(0xFF0056CC),
                    size: 32,
                    iconSize: 16,
                    radius: 10,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DAILY STRAIN & RECOVERY'.tr(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF52525B),
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'WAITING FOR SENSOR DATA'.tr(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF3A3A3C),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Connect Apple Health or a smartwatch for real recovery and strain scores.'
                    .tr(context),
                style: const TextStyle(
                  color: Color(0xFF52525B),
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final strain = bio.dayStrain;
    final targetMin = bio.strainTargetMin;
    final targetMax = bio.strainTargetMax;
    final recovery = bio.recoveryScore;
    final zone = bio.recoveryZone;

    Color zoneColor;
    Color zoneTextColor;
    String zoneLabel;
    switch (zone) {
      case WhoopRecoveryZone.green:
        zoneColor = const Color(0xFF15803D);
        zoneTextColor = const Color(0xFF15803D);
        zoneLabel = 'READY TO PERFORM'.tr(context);
        break;
      case WhoopRecoveryZone.yellow:
        zoneColor = const Color(0xFFB45309);
        zoneTextColor = const Color(0xFFA16207);
        zoneLabel = 'MAINTENANCE MODE'.tr(context);
        break;
      case WhoopRecoveryZone.red:
        zoneColor = const Color(0xFFB91C1C);
        zoneTextColor = const Color(0xFFB91C1C);
        zoneLabel = 'RECOVERY NEEDED'.tr(context);
        break;
    }

    final pillBackground = Color.alphaBlend(
      zoneColor.withValues(alpha: 0.12),
      Colors.white,
    );
    final pillTextColor = AppTheme.ensureContrast(
      zoneTextColor,
      pillBackground,
      minRatio: 4.5,
    );
    final subtitleTextColor = AppTheme.ensureContrast(
      zoneTextColor,
      Colors.white,
      minRatio: 4.5,
    );

    return _FocusableCardDetector(
      label: 'DAILY STRAIN & RECOVERY'.tr(context),
      onTap: onTap,
      child: TopLitSurface(
        borderRadius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const IconlySquircleBadge(
                        glyph: IconlyGlyph.bolt,
                        style: IconlyStyle.bulk,
                        color: Color(0xFF0056CC),
                        size: 32,
                        iconSize: 16,
                        radius: 10,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'DAILY STRAIN & RECOVERY'.tr(context),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF52525B),
                                fontSize: 10.0,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                            Text(
                              zoneLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: subtitleTextColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Recovery % Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: zoneColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: zoneColor.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconlyIcon(
                        glyph: IconlyGlyph.heart,
                        style: IconlyStyle.bold,
                        color: pillTextColor,
                        size: 11,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$recovery% REC',
                        style: TextStyle(
                          color: pillTextColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Sickness warning banner if detected
            if (bio.isSicknessWarning &&
                bio.sicknessWarningMessage != null) ...[
              Semantics(
                liveRegion: true,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF453A).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFFF453A).withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFB91C1C),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          bio.sicknessWarningMessage!,
                          style: const TextStyle(
                            color: Color(0xFFB91C1C),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Main Bento Row: Strain Gauge on Left, Biometrics Breakdown on Right
            Builder(
              builder: (context) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final dialSize = 108.0 * textScale.clamp(1.0, 1.45);
                final dial = SizedBox(
                  width: dialSize,
                  height: dialSize,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Semantics(
                        image: true,
                        label:
                            'Strain dial: ${strain.toStringAsFixed(1)} of 21, target ${targetMin.toStringAsFixed(1)} to ${targetMax.toStringAsFixed(1)}',
                        child: CustomPaint(
                          size: Size(dialSize, dialSize),
                          painter: _WhoopStrainDialPainter(
                            strain: strain,
                            targetMin: targetMin,
                            targetMax: targetMax,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DimmedFractionMetric.fromNumber(
                              strain,
                              fractionDigits: 1,
                              fontSize: 26,
                              dimmedScale: 0.72,
                            ),
                            const Text(
                              'STRAIN',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF52525B),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
                final telemetry = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Target strain range pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const IconlyIcon(
                            glyph: IconlyGlyph.compass,
                            style: IconlyStyle.light,
                            size: 13,
                            color: Color(0xFF0284C7),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Target strain: {min} - {max}'.trWith({
                                'min': targetMin.toStringAsFixed(1),
                                'max': targetMax.toStringAsFixed(1),
                              }, context),
                              maxLines: textScale > 1.3 ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF1C1C1E),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Biometric Telemetry Grid
                    _buildBiometricRow(
                      label: 'HRV (rMSSD)',
                      value: '${bio.todayHrv.toStringAsFixed(0)} ms',
                      subtext: 'baseline {value}'.trWith({
                        'value': bio.baselineHrvMean.toStringAsFixed(0),
                      }, context),
                      isPositive: bio.todayHrv >= bio.baselineHrvMean,
                    ),
                    const SizedBox(height: 6),
                    _buildBiometricRow(
                      label: 'Resting HR'.tr(context),
                      value: '${bio.todayRhr.toStringAsFixed(0)} bpm',
                      subtext: 'baseline {value}'.trWith({
                        'value': bio.baselineRhrMean.toStringAsFixed(0),
                      }, context),
                      isPositive: bio.todayRhr <= bio.baselineRhrMean,
                    ),
                    const SizedBox(height: 6),
                    _buildBiometricRow(
                      label: 'Sleep'.tr(context),
                      value:
                          '${(bio.sleepNeedMinutes / 60).toStringAsFixed(1)} h',
                      subtext: bio.sleepDebtMinutes > 0
                          ? 'debt +{min}m'.trWith({
                              'min': '${bio.sleepDebtMinutes}',
                            }, context)
                          : 'recovered'.tr(context),
                      isPositive: bio.sleepDebtMinutes <= 15,
                    ),
                  ],
                );
                if (textScale > 1.3) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(child: dial),
                      const SizedBox(height: 14),
                      telemetry,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    dial,
                    const SizedBox(width: 18),
                    Expanded(child: telemetry),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBiometricRow({
    required String label,
    required String value,
    required String subtext,
    required bool isPositive,
  }) {
    final valueGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: isPositive
                  ? const Color(0xFF30D158).withValues(alpha: 0.14)
                  : const Color(0xFFFF9F0A).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              subtext,
              style: TextStyle(
                color: isPositive
                    ? const Color(0xFF15803D)
                    : const Color(0xFFB45309),
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF52525B),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          valueGroup,
        ],
      ),
    );
  }
}

/// Custom painter rendering the 270-degree WHOOP 4.0 Strain Arc
/// with target bracket illumination and gradient filling.
class _WhoopStrainDialPainter extends CustomPainter {
  final double strain;
  final double targetMin;
  final double targetMax;

  _WhoopStrainDialPainter({
    required this.strain,
    required this.targetMin,
    required this.targetMax,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8.0;

    // Dial sweeps 270 degrees (from 135 deg to 405 deg)
    const startAngle = 135.0 * math.pi / 180.0;
    const sweepAngle = 270.0 * math.pi / 180.0;
    const maxStrain = 21.0;

    // 1. Background Track
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      bgPaint,
    );

    // 2. Target Strain Bracket Band
    final targetStartRatio = (targetMin / maxStrain).clamp(0.0, 1.0);
    final targetEndRatio = (targetMax / maxStrain).clamp(0.0, 1.0);
    final targetStartAngle = startAngle + (targetStartRatio * sweepAngle);
    final targetSweepAngle = ((targetEndRatio - targetStartRatio) * sweepAngle)
        .clamp(0.0, sweepAngle);

    final targetPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      targetStartAngle,
      targetSweepAngle,
      false,
      targetPaint,
    );

    // 3. Active Strain Progress Arc
    final strainRatio = (strain / maxStrain).clamp(0.0, 1.0);
    if (strainRatio > 0.01) {
      final activeSweep = strainRatio * sweepAngle;

      final gradient = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepAngle,
        colors: const [
          Color(0xFF38BDF8), // Azure
          Color(0xFF5AC8FA), // Neon Cyan
          Color(0xFFFF9F0A), // High strain orange
          Color(0xFFFF375F), // Extreme strain red
        ],
        stops: const [0.0, 0.45, 0.75, 1.0],
        transform: GradientRotation(startAngle),
      );

      final activePaint = Paint()
        ..shader = gradient.createShader(
          Rect.fromCircle(center: center, radius: radius),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        activeSweep,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WhoopStrainDialPainter oldDelegate) {
    return oldDelegate.strain != strain ||
        oldDelegate.targetMin != targetMin ||
        oldDelegate.targetMax != targetMax;
  }
}

class _FocusableCardDetector extends StatefulWidget {
  const _FocusableCardDetector({
    required this.label,
    required this.child,
    this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_FocusableCardDetector> createState() => _FocusableCardDetectorState();
}

class _FocusableCardDetectorState extends State<_FocusableCardDetector> {
  bool _isFocused = false;

  void _activate() {
    HapticService.selection();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: enabled,
      label: widget.label,
      onTap: enabled ? _activate : null,
      child: FocusableActionDetector(
        enabled: enabled,
        actions: enabled
            ? <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    _activate();
                    return null;
                  },
                ),
              }
            : const <Type, Action<Intent>>{},
        onShowFocusHighlight: (focused) {
          if (_isFocused != focused && mounted) {
            setState(() => _isFocused = focused);
          }
        },
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? _activate : null,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: _isFocused
                    ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
