import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import '../../models/gene_locus.dart';
import '../../localization/app_strings.dart';

/// Live read-out of what the current genome does to the race simulation.
///
/// Replaces the old five-row text dump: each line is a rail so the shape of the
/// genome — sprinter, diesel, or balanced — is readable without doing maths.
class SpliceConsole extends StatelessWidget {
  const SpliceConsole({
    super.key,
    required this.loci,
    required this.levels,
    required this.ambient,
    this.highlightId,
  });

  final List<GeneLocus> loci;
  final Map<String, int> levels;
  final Animation<double> ambient;
  final String? highlightId;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.terminal_rounded,
                color: GeneLocusData.cyan,
                size: 13,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'KALIBRACE SIMULACE'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _LiveDot(ambient: ambient),
            ],
          ),
          const SizedBox(height: 12),
          for (final GeneLocus locus in loci)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _CalibrationRail(
                locus: locus,
                level: levels[locus.id] ?? 1,
                highlighted: highlightId == locus.id,
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.ambient});

  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ambient,
      builder: (BuildContext context, Widget? child) {
        final double pulse = 0.5 + 0.5 * math.sin(ambient.value * 4 * math.pi);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: GeneLocusData.cyan.withValues(alpha: 0.4 + 0.6 * pulse),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: GeneLocusData.cyan.withValues(alpha: 0.5 * pulse),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'LIVE'.tr(),
              style: TextStyle(
                color: GeneLocusData.cyan.withValues(alpha: 0.75),
                fontSize: 8,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CalibrationRail extends StatelessWidget {
  const _CalibrationRail({
    required this.locus,
    required this.level,
    required this.highlighted,
  });

  final GeneLocus locus;
  final int level;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final int effect = locus.effectAt(level);
    final int maxEffect = locus.effectAt(locus.maxLevel);

    return Row(
      children: <Widget>[
        SizedBox(
          width: 62,
          child: Text(
            locus.symbol,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlighted
                  ? locus.color
                  : Colors.white.withValues(alpha: 0.55),
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                end: maxEffect == 0 ? 0 : effect / maxEffect,
              ),
              duration: const Duration(milliseconds: 560),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? _) =>
                  LinearProgressIndicator(
                    value: v.clamp(0.0, 1.0),
                    minHeight: 5,
                    backgroundColor: Colors.white.withValues(alpha: 0.05),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      highlighted
                          ? locus.color
                          : locus.color.withValues(alpha: 0.72),
                    ),
                    semanticsLabel: locus.symbol,
                    semanticsValue: '+$effect${locus.effectUnit}',
                  ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        SizedBox(
          width: 40,
          child: Text(
            '+$effect${locus.effectUnit}',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: locus.color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }
}

/// Progress readout shown while a splice is running.
class SpliceProgressPanel extends StatelessWidget {
  const SpliceProgressPanel({
    super.key,
    required this.progress,
    required this.status,
    required this.accent,
  });

  final ValueListenable<double> progress;
  final ValueListenable<String> status;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.biotech_rounded, color: accent, size: 14),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'SEKVENÁTOR AKTIVNÍ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accent,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (BuildContext context, double v, Widget? _) => Text(
                  '${(v * 100).round()} %',
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (BuildContext context, double v, Widget? _) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
                semanticsLabel: 'Sequencer progress',
                semanticsValue: '${(v * 100).round()}%',
              ),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<String>(
            valueListenable: status,
            builder: (BuildContext context, String s, Widget? _) => Text(
              s,
              maxLines: 2,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 9,
                height: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
