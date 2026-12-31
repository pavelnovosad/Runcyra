import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'package:flutter/semantics.dart';

import 'talent_tree_layout.dart';
import 'talent_tree_theme.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

/// Frosted top bar of the talent nexus: identity, spendable points, currency
/// and the two destructive/committing actions.
class TalentHud extends StatelessWidget {
  const TalentHud({
    super.key,
    required this.palette,
    required this.ambient,
    required this.archetype,
    required this.subtitle,
    required this.overall,
    required this.points,
    required this.coins,
    required this.onBack,
    required this.onReset,
    required this.onSave,
    required this.onOpenPresets,
    this.onOpenHistory,
    required this.dirty,
  });

  final TalentPalette palette;
  final Animation<double> ambient;
  final String archetype;
  final String subtitle;
  final int overall;
  final int points;
  final int coins;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onSave;

  /// Opens the saved-build sheet.
  final VoidCallback onOpenPresets;

  /// Opens the non-timed feedback history drawer.
  final VoidCallback? onOpenHistory;

  /// True once something has changed and the save button should demand action.
  final bool dirty;

  @override
  Widget build(BuildContext context) {
    final bool tight = MediaQuery.sizeOf(context).width < 620;

    return ClipRect(
      child: Container(
        padding: EdgeInsets.fromLTRB(
          12,
          MediaQuery.paddingOf(context).top + 8,
          12,
          12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Colors.black.withValues(alpha: 0.55),
              Colors.black.withValues(alpha: 0.12),
            ],
          ),
          border: Border(
            bottom: BorderSide(color: palette.core.withValues(alpha: 0.16)),
          ),
        ),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                _GlassIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  label: 'Back'.tr(),
                  onTap: onBack,
                  palette: palette,
                ),
                const SizedBox(width: 10),
                _RatingRing(
                  overall: overall,
                  palette: palette,
                  ambient: ambient,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'TALENT NEXUS'.tr(context),
                        style: TextStyle(
                          color: palette.spark,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.2,
                        ),
                      ),
                      Semantics(
                        header: true,
                        headingLevel: 1,
                        child: Text(
                          archetype,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!tight) ...<Widget>[
                  _PointsCapsule(
                    points: points,
                    palette: palette,
                    ambient: ambient,
                  ),
                  const SizedBox(width: 8),
                  _CoinCapsule(coins: coins),
                  const SizedBox(width: 8),
                ],
                if (onOpenHistory != null) ...<Widget>[
                  _GlassIconButton(
                    icon: Icons.notifications_none_rounded,
                    label: 'Recent messages'.tr(),
                    onTap: onOpenHistory!,
                    palette: palette,
                  ),
                  const SizedBox(width: 8),
                ],
                _GlassIconButton(
                  icon: Icons.bookmarks_rounded,
                  label: 'Presets'.tr(),
                  onTap: onOpenPresets,
                  palette: palette,
                ),
                const SizedBox(width: 8),
                _GlassIconButton(
                  icon: Icons.restart_alt_rounded,
                  label: 'Reset'.tr(),
                  onTap: onReset,
                  palette: palette,
                  tint: const Color(0xFFF87171),
                ),
                const SizedBox(width: 8),
                _SaveButton(
                  onTap: onSave,
                  dirty: dirty,
                  ambient: ambient,
                  palette: palette,
                ),
              ],
            ),
            if (tight) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _PointsCapsule(
                      points: points,
                      palette: palette,
                      ambient: ambient,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CoinCapsule(coins: coins),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RatingRing extends StatelessWidget {
  const _RatingRing({
    required this.overall,
    required this.palette,
    required this.ambient,
  });

  final int overall;
  final TalentPalette palette;
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: ambient,
          builder: (BuildContext context, Widget? child) {
            return Semantics(
              image: true,
              label: 'Overall rating $overall out of 99',
              child: CustomPaint(
                painter: _RatingRingPainter(
                  value: overall / 99,
                  palette: palette,
                  sweep: ambient.value,
                ),
                child: ExcludeSemantics(child: child),
              ),
            );
          },
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: overall.toDouble()),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double v, Widget? _) => Text(
                v.round().toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RatingRingPainter extends CustomPainter {
  _RatingRingPainter({
    required this.value,
    required this.palette,
    required this.sweep,
  });

  final double value;
  final TalentPalette palette;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2 - 3;
    canvas.drawCircle(
      c,
      r,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: <Color>[palette.core, palette.spark, palette.core],
          transform: GradientRotation(sweep * 2 * math.pi),
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  bool shouldRepaint(covariant _RatingRingPainter old) =>
      old.value != value || old.sweep != sweep;
}

class _PointsCapsule extends StatelessWidget {
  const _PointsCapsule({
    required this.points,
    required this.palette,
    required this.ambient,
  });

  final int points;
  final TalentPalette palette;
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    final bool hasPoints = points > 0;
    return AnimatedBuilder(
      animation: ambient,
      builder: (BuildContext context, Widget? child) {
        final double pulse = 0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: hasPoints
                ? palette.core.withValues(alpha: 0.12 + 0.06 * pulse)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: hasPoints
                  ? palette.core.withValues(alpha: 0.35 + 0.35 * pulse)
                  : Colors.white.withValues(alpha: 0.08),
            ),
            boxShadow: hasPoints
                ? <BoxShadow>[
                    BoxShadow(
                      color: palette.glow.withValues(alpha: 0.18 * pulse),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.auto_awesome_rounded,
            size: 14,
            color: hasPoints ? palette.spark : Colors.white38,
          ),
          const SizedBox(width: 7),
          _RollingNumber(value: points, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            'PTS'.tr(context),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

/// Digit roll used for point and coin counters.
class _RollingNumber extends StatelessWidget {
  const _RollingNumber({required this.value, required this.color});

  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (Widget child, Animation<double> anim) {
        return ClipRect(
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.7),
              end: Offset.zero,
            ).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
        );
      },
      child: Text(
        '$value',
        key: ValueKey<int>(value),
        style: TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _CoinCapsule extends StatelessWidget {
  const _CoinCapsule({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD700).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: const Color(0xFFFFD700).withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.monetization_on_rounded,
            size: 14,
            color: Color(0xFFFFD700),
          ),
          const SizedBox(width: 7),
          _RollingNumber(value: coins, color: Colors.white),
        ],
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.palette,
    this.tint,
  });

  final IconData icon;

  // Caller-supplied: the same button renders back, presets and reset.
  final String label;
  final VoidCallback onTap;
  final TalentPalette palette;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final Color color = tint ?? Colors.white;
    return Material(
      color: Colors.transparent,
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.16)),
            ),
            child: Icon(icon, size: 17, color: color.withValues(alpha: 0.9)),
          ),
        ),
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.onTap,
    required this.dirty,
    required this.ambient,
    required this.palette,
  });

  final VoidCallback onTap;
  final bool dirty;
  final Animation<double> ambient;
  final TalentPalette palette;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ambient,
      builder: (BuildContext context, Widget? child) {
        final double pulse = 0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi);
        return CyraFocusableTap(
          useMaterialInk: true,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dirty
                    ? const <Color>[Color(0xFF34D399), Color(0xFF059669)]
                    : <Color>[
                        Colors.white.withValues(alpha: 0.07),
                        Colors.white.withValues(alpha: 0.04),
                      ],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: dirty
                    ? Colors.transparent
                    : Colors.white.withValues(alpha: 0.12),
              ),
              boxShadow: dirty
                  ? <BoxShadow>[
                      BoxShadow(
                        color: const Color(
                          0xFF10B981,
                        ).withValues(alpha: 0.22 + 0.18 * pulse),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  dirty ? Icons.save_rounded : Icons.check_rounded,
                  size: 16,
                  color: dirty ? Colors.white : Colors.white38,
                ),
                const SizedBox(width: 7),
                Text(
                  dirty ? 'SAVE'.tr(context) : 'SAVED'.tr(context),
                  style: TextStyle(
                    color: dirty
                        ? Colors.white
                        : Colors.white38, // wcag-inactive: disabled control
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Segmented switcher between the three branches, each with its own completion
/// ring so progress is visible without opening the tree.
class TalentBranchSwitcher extends StatelessWidget {
  const TalentBranchSwitcher({
    super.key,
    required this.constellations,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<TalentConstellation> constellations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double segment = constraints.maxWidth / constellations.length;
        final TalentPalette active = constellations[selectedIndex].palette;
        return Listener(
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            height: 56,
            child: Stack(
              children: <Widget>[
                Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.07),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutQuint,
                  left: segment * selectedIndex + 4,
                  top: 4,
                  width: segment - 8,
                  height: 48,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 380),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          active.core.withValues(alpha: 0.26),
                          active.nebulaB.withValues(alpha: 0.16),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active.core.withValues(alpha: 0.45),
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: active.glow.withValues(alpha: 0.18),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                  ),
                ),
                Semantics(
                  role: SemanticsRole.tabBar,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: <Widget>[
                      for (int i = 0; i < constellations.length; i++)
                        Expanded(
                          child: _BranchTab(
                            constellation: constellations[i],
                            selected: i == selectedIndex,
                            onTap: () => onSelect(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BranchTab extends StatelessWidget {
  const _BranchTab({
    required this.constellation,
    required this.selected,
    required this.onTap,
  });

  final TalentConstellation constellation;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TalentPalette p = constellation.palette;
    return Semantics(
      role: SemanticsRole.tab,
      container: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: 30,
              height: 30,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  RepaintBoundary(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: constellation.completion),
                      duration: const Duration(milliseconds: 620),
                      curve: Curves.easeOutCubic,
                      builder: (BuildContext context, double v, Widget? _) =>
                          Semantics(
                            image: true,
                            label:
                                '${(constellation.completion * 100).round()}% complete',
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                size: const Size(30, 30),
                                painter: _CompletionRingPainter(
                                  value: v,
                                  color: p.core,
                                  dim: !selected,
                                ),
                              ),
                            ),
                          ),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Text(p.sigil, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    p.shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.55),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                  Text(
                    '${constellation.unlockedCount}/${constellation.total}',
                    style: TextStyle(
                      color: selected ? p.spark : AppTheme.textTertiary,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompletionRingPainter extends CustomPainter {
  _CompletionRingPainter({
    required this.value,
    required this.color,
    required this.dim,
  });

  final double value;
  final Color color;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2 - 1.5;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.10),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: dim ? 0.45 : 1),
    );
  }

  @override
  bool shouldRepaint(covariant _CompletionRingPainter old) =>
      old.value != value || old.dim != dim || old.color != color;
}
