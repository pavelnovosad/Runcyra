import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';

/// Motivational stage metadata for 0-100 scores
class ScoreMotivationTier {
  final String stageBadge;
  final String motivationalCopy;
  final Color stageColor;

  const ScoreMotivationTier({
    required this.stageBadge,
    required this.motivationalCopy,
    required this.stageColor,
  });

  factory ScoreMotivationTier.fromScore(int score, Color fallbackAccent) {
    if (score <= 25) {
      return ScoreMotivationTier(
        stageBadge: 'BASE'.tr(),
        motivationalCopy: 'Building the base. Every step counts.'.tr(),
        stageColor: const Color(0xFF60A5FA), // Apple soft blue
      );
    } else if (score <= 50) {
      return ScoreMotivationTier(
        stageBadge: 'RAMP'.tr(),
        motivationalCopy: 'Steady rhythm. Adaptation is progressing well.'.tr(),
        stageColor: const Color(0xFF38BDF8), // Cyan blue
      );
    } else if (score <= 75) {
      return ScoreMotivationTier(
        stageBadge: 'PROGRESS'.tr(),
        motivationalCopy: 'High efficiency. Great training window.'.tr(),
        stageColor: const Color(0xFFA78BFA), // Violet
      );
    } else {
      return ScoreMotivationTier(
        stageBadge: 'OPTIMAL'.tr(),
        motivationalCopy: 'Peak readiness for maximum performance.'.tr(),
        stageColor: const Color(0xFF34D399), // Emerald
      );
    }
  }
}

/// Apple Minimalist Score Orb / Ring
///
/// Replaces raw `CircularProgressIndicator(value: score / 100)` and crude
/// unfinished circles with an authentic Apple Health / Fitness style metric ring
/// featuring smooth rounded caps, subtle tinted tracks, tip glow, and tabular figures.
class AppleScoreOrb extends StatelessWidget {
  final int score;
  final String label;
  final Color accent;
  final double size;
  final double strokeWidth;
  final bool showMotivationBadge;

  const AppleScoreOrb({
    super.key,
    required this.score,
    required this.label,
    required this.accent,
    this.size = 110,
    this.strokeWidth = 7.5,
    this.showMotivationBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final clampedScore = score.clamp(0, 100);
    final progress = clampedScore / 100.0;
    final tier = ScoreMotivationTier.fromScore(clampedScore, accent);
    final trimmedLabel = label.trim();
    final semanticLabel = trimmedLabel.isEmpty
        ? '$clampedScore / 100 (${tier.stageBadge})'
        : '$trimmedLabel: $clampedScore / 100 (${tier.stageBadge})';
    final rawScale = MediaQuery.textScalerOf(context).scale(1);
    final scale = rawScale.clamp(1.0, 2.0);
    final effectiveSize = size * scale;

    return Semantics(
      image: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: effectiveSize,
          minHeight: effectiveSize,
        ),
        child: SizedBox(
          width: effectiveSize,
          height: effectiveSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Background soft atmospheric glow
              Container(
                width: effectiveSize * 0.90,
                height: effectiveSize * 0.90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF141416),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.12),
                      blurRadius: 16,
                      spreadRadius: -2,
                    ),
                  ],
                ),
              ),

              // Custom Apple Progress Ring Painter
              CustomPaint(
                size: Size(effectiveSize, effectiveSize),
                painter: _AppleRingPainter(
                  progress: progress,
                  accent: accent,
                  strokeWidth: strokeWidth,
                ),
              ),

              // Center Metric & Label
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (rawScale >= 1.5 && size < 105)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$clampedScore',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              height: 1.0,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            '/100',
                            style: const TextStyle(
                              color: AppTheme.textTertiary,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              height: 1.05,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$clampedScore',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: size > 100 ? 24 : 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            '/100',
                            style: TextStyle(
                              color: AppTheme.textTertiary,
                              fontSize: size > 100 ? 10.5 : 9,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 1),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.70),
                        fontSize: size > 100 ? 9.5 : 8.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        height: 1.1,
                      ),
                    ),
                    if (showMotivationBadge && size >= 105) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: tier.stageColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: tier.stageColor.withValues(alpha: 0.35),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          tier.stageBadge,
                          style: TextStyle(
                            color: tier.stageColor,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Apple Minimalist Full-Width Score Hero Card
///
/// Combines the sleek Apple metric ring with motivating narrative copy and
/// single-touch action cue in a premium `#141416` glass surface.
class AppleScoreHeroCard extends StatelessWidget {
  final int score;
  final String title;
  final String? subtitle;
  final String? actionPrompt;
  final Color accent;
  final VoidCallback? onTap;

  const AppleScoreHeroCard({
    super.key,
    required this.score,
    required this.title,
    this.subtitle,
    this.actionPrompt,
    this.accent = const Color(0xFF38BDF8),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final clampedScore = score.clamp(0, 100);
    final tier = ScoreMotivationTier.fromScore(clampedScore, accent);

    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      onTap: onTap != null
          ? () {
              HapticService.selection();
              onTap!();
            }
          : null,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF141416),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final rawScale = MediaQuery.textScalerOf(context).scale(1);
            final orbWidth = 96 * rawScale.clamp(1.0, 1.8);
            final stackVertically =
                (constraints.maxWidth - orbWidth - 16) < 160 ||
                rawScale >= 1.35;
            final orb = AppleScoreOrb(
              score: clampedScore,
              label: '',
              accent: accent,
              size: 96,
              strokeWidth: 6.5,
              showMotivationBadge: false,
            );
            final content = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: tier.stageColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: tier.stageColor.withValues(alpha: 0.35),
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        tier.stageBadge,
                        style: TextStyle(
                          color: tier.stageColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Text(
                      title,
                      softWrap: true,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle ?? tier.motivationalCopy,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                if (actionPrompt != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          actionPrompt!,
                          softWrap: true,
                          style: TextStyle(
                            color: accent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 10,
                        color: accent,
                      ),
                    ],
                  ),
                ],
              ],
            );
            if (stackVertically) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: orb),
                  const SizedBox(height: 16),
                  content,
                ],
              );
            }
            return Row(
              children: [
                // Left: Apple Metric Ring
                orb,
                const SizedBox(width: 16),

                // Right: Content & Motivation
                Expanded(child: content),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Custom painter for Apple Watch / Health style continuous progress ring
class _AppleRingPainter extends CustomPainter {
  final double progress;
  final Color accent;
  final double strokeWidth;

  _AppleRingPainter({
    required this.progress,
    required this.accent,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // 1. Background Track (WCAG 2.2 SC 1.4.11 >= 3.0:1 against #141416)
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(center, radius, trackPaint);

    // 2. Active Progress Arc
    if (progress > 0) {
      final sweepAngle = 2 * math.pi * progress;
      const startAngle = -math.pi / 2;

      final arcPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        arcPaint,
      );

      // 3. Tip Glow Bead (Apple tactile finish)
      final tipAngle = startAngle + sweepAngle;
      final tipCenter = Offset(
        center.dx + radius * math.cos(tipAngle),
        center.dy + radius * math.sin(tipAngle),
      );

      final beadGlowPaint = Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawCircle(tipCenter, strokeWidth / 2, beadGlowPaint);

      final beadCorePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(tipCenter, strokeWidth * 0.28, beadCorePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AppleRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accent != accent ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
