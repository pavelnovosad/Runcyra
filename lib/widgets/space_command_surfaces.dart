import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'cyra/cyra_focusable_tap.dart';
import '../theme/sovereign_design_system.dart';

export 'whoop/whoop_colors.dart';
export 'whoop/whoop_radial_ring.dart';
export 'whoop/today_whoop_dashboard_card.dart';
export 'whoop/shoe_cushioning_whoop_ring.dart';
export 'whoop/weekly_mileage_whoop_ring.dart';
export 'whoop/habit_impact_journal_sheet.dart';
export 'whoop/habit_impact_analytics_sheet.dart';

const _spaceVoid = Color(0xFF000000);
const _spacePanel = Color(0xFF1C1C1E);

class SpaceCommandScaffold extends StatelessWidget {
  const SpaceCommandScaffold({
    super.key,
    required this.accent,
    required this.child,
  });

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: _spaceVoid),
      child: child,
    );
  }
}

/// Minimalist, Apple Health-style clean score ring
class SpaceHeroOrb extends StatelessWidget {
  const SpaceHeroOrb({
    super.key,
    required this.score,
    required this.label,
    required this.accent,
    this.size = 110,
  });

  final int score;
  final String label;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final clampedScore = score.clamp(0, 100);
    final progress = clampedScore / 100.0;

    return Semantics(
      label: label.isNotEmpty ? label : 'Score',
      value: '${clampedScore.round()} out of 100',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Clean background disc
                Container(
                  width: size * 0.92,
                  height: size * 0.92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF1C1C1E),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.06),
                      width: 0.5,
                    ),
                  ),
                ),

                // Circular progress ring
                ExcludeSemantics(
                  child: CustomPaint(
                    size: Size(size, size),
                    painter: _CleanRingPainter(
                      progress: value,
                      accent: accent,
                      strokeWidth: size > 100 ? 7.0 : 5.5,
                    ),
                  ),
                ),

                // Center content: clean score and label
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${(value * 100).round()}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: size > 100 ? 26 : 21,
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
                              color: SovereignColors.textTertiary,
                              fontSize: size > 100 ? 11 : 9.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (label.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: size * 0.72),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: size > 100 ? 10 : 8.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SpaceGlyph extends StatelessWidget {
  const SpaceGlyph({super.key, required this.accent, this.size = 64});

  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.08),
        border: Border.all(color: accent.withValues(alpha: 0.20), width: 1),
      ),
      child: Icon(Icons.insights_rounded, color: accent, size: size * 0.45),
    );
  }
}

class SpaceGhostButton extends StatelessWidget {
  const SpaceGhostButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                fontSize: 12.5,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpaceInfoChip extends StatelessWidget {
  const SpaceInfoChip({
    super.key,
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: spaceGlassChipDecoration(accent),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.75), size: 14),
          const SizedBox(width: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimalist, modern card decoration (replaces neon sci-fi panels)
BoxDecoration spacePanelDecoration(
  Color accent, {
  double radius = 18,
  double glowAlpha = 0.0,
}) {
  return BoxDecoration(
    color: _spacePanel,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Colors.white.withValues(alpha: 0.06), width: 0.5),
  );
}

/// Minimalist pill decoration
BoxDecoration spaceGlassChipDecoration(Color accent, {double radius = 999}) {
  return BoxDecoration(
    color: Colors.white.withValues(alpha: 0.05),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 0.5),
  );
}

/// Minimalist ring painter
class _CleanRingPainter extends CustomPainter {
  const _CleanRingPainter({
    required this.progress,
    required this.accent,
    required this.strokeWidth,
  });

  final double progress;
  final Color accent;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Track
    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    // Active arc
    if (progress > 0) {
      final arcPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CleanRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accent != accent ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
