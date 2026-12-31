import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';

import '../../localization/app_strings.dart';
import '../../models/talent_resonance.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// The resonance ladder of one branch, shown as a segmented track.
///
/// It answers one question at a glance: how far is this branch from its next
/// synergy, and what does that synergy pay.
class TalentResonanceBar extends StatelessWidget {
  const TalentResonanceBar({
    super.key,
    required this.palette,
    required this.ladder,
    required this.completion,
    required this.ambient,
    required this.onTapTier,
  });

  final TalentPalette palette;
  final List<TalentResonance> ladder;

  /// Branch completion, 0..1.
  final double completion;
  final Animation<double> ambient;
  final ValueChanged<TalentResonance> onTapTier;

  TalentResonance? get _next {
    for (final TalentResonance r in ladder) {
      if (completion + 1e-9 < r.threshold) return r;
    }
    return null;
  }

  int get _achievedCount => ladder
      .where((TalentResonance r) => completion + 1e-9 >= r.threshold)
      .length;

  @override
  Widget build(BuildContext context) {
    final TalentResonance? next = _next;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _achievedCount > 0
              ? palette.core.withValues(alpha: 0.32)
              : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.hub_rounded, size: 13, color: palette.spark),
              const SizedBox(width: 7),
              Text(
                'BRANCH RESONANCE'.tr(context),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              const Spacer(),
              Text(
                '$_achievedCount/${ladder.length}',
                style: TextStyle(
                  color: palette.spark,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              for (int i = 0; i < ladder.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == ladder.length - 1 ? 0 : 5,
                    ),
                    child: _ResonanceSegment(
                      resonance: ladder[i],
                      previousThreshold: i == 0 ? 0 : ladder[i - 1].threshold,
                      completion: completion,
                      palette: palette,
                      ambient: ambient,
                      onTap: () => onTapTier(ladder[i]),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            next == null
                ? 'Branch fully resonates — all synergies are active.'.tr(
                    context,
                  )
                : '{title} · {pct}% of branch to unlock'
                      .tr(context)
                      .replaceAll('{title}', next.title)
                      .replaceAll(
                        '{pct}',
                        '${((next.threshold - completion) * 100).ceil()}',
                      ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 9.5,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResonanceSegment extends StatelessWidget {
  const _ResonanceSegment({
    required this.resonance,
    required this.previousThreshold,
    required this.completion,
    required this.palette,
    required this.ambient,
    required this.onTap,
  });

  final TalentResonance resonance;
  final double previousThreshold;
  final double completion;
  final TalentPalette palette;
  final Animation<double> ambient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool achieved = completion + 1e-9 >= resonance.threshold;
    final double span = resonance.threshold - previousThreshold;
    final double fill = span <= 0
        ? 1
        : ((completion - previousThreshold) / span).clamp(0.0, 1.0);
    final bool active = !achieved && fill > 0;

    return Tooltip(
      message: '${resonance.title}\n${resonance.description}',
      excludeFromSemantics: true,
      child: CyraFocusableTap(
        useMaterialInk: true,
        expand: true,
        semanticLabel: cyraJoinSemanticParts([
          resonance.title,
          resonance.description,
          '${(fill.clamp(0.0, 1.0) * 100).round()}%',
          if (achieved) 'achieved',
        ]),
        excludeSemantics: true,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedBuilder(
              animation: ambient,
              builder: (BuildContext context, Widget? child) {
                final double pulse =
                    0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi);
                return Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: achieved
                        ? <BoxShadow>[
                            BoxShadow(
                              color: palette.glow.withValues(
                                alpha: 0.18 + 0.16 * pulse,
                              ),
                              blurRadius: 9,
                            ),
                          ]
                        : null,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: fill,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: achieved
                                ? <Color>[palette.core, palette.spark]
                                : <Color>[
                                    palette.core.withValues(alpha: 0.55),
                                    palette.core.withValues(alpha: 0.8),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 5),
            Text(
              'T${resonance.tier}',
              style: TextStyle(
                color: achieved
                    ? palette.spark
                    : Colors.white.withValues(alpha: active ? 0.55 : 0.28),
                fontSize: 8,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width banner announcing a freshly unlocked resonance.
class TalentResonanceBanner extends StatelessWidget {
  const TalentResonanceBanner({
    super.key,
    required this.resonance,
    required this.palette,
    required this.progress,
  });

  final TalentResonance resonance;
  final TalentPalette palette;

  /// 0..1 lifetime of the banner.
  final double progress;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return const SizedBox.shrink();

    final double appear = Curves.easeOutBack.transform(
      (progress / 0.25).clamp(0.0, 1.0),
    );
    final double fade = progress > 0.78
        ? (1 - (progress - 0.78) / 0.22).clamp(0.0, 1.0)
        : 1.0;

    return IgnorePointer(
      child: Opacity(
        opacity: fade,
        child: Transform.translate(
          offset: Offset(0, (1 - appear) * -28),
          child: Transform.scale(
            scale: 0.92 + 0.08 * appear,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    palette.nebulaB.withValues(alpha: 0.92),
                    palette.deep.withValues(alpha: 0.94),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: palette.spark.withValues(alpha: 0.7),
                  width: 1.4,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: palette.glow.withValues(alpha: 0.42),
                    blurRadius: 26,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.hub_rounded, color: palette.spark, size: 20),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'RESONANCE T{tier} ACTIVATED'
                              .tr(context)
                              .replaceAll('{tier}', '${resonance.tier}'),
                          style: TextStyle(
                            color: palette.spark,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          resonance.title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          resonance.bonuses.entries
                              .map(
                                (MapEntry<String, int> e) =>
                                    '+${e.value} ${TalentStatPalette.label(e.key)}',
                              )
                              .join('  ·  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
