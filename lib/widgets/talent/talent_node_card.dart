import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/talent_node.dart';
import '../../localization/czech_plurals.dart';
import 'talent_glyph.dart';
import 'talent_tree_theme.dart';
import '../common/accessible_visual_encoding.dart';
import '../cyra/cyra_status_indicator.dart';
import '../cyra/cyra_focusable_tap.dart';

/// How a node currently reads to the athlete.
///
/// `unlocked` means "owned and maxed"; a talent that still has ranks left to
/// buy reports `upgradable` (or `tooExpensive`) so the canvas keeps inviting
/// the athlete to reinforce it.
enum TalentNodeState { locked, available, tooExpensive, upgradable, unlocked }

/// A single node of the constellation.
///
/// Renders in two levels of detail: a full crystal card when the canvas is
/// zoomed in, and a glyph orb when zoomed out, so an overview of 14 nodes never
/// turns into a wall of unreadable 4px text.
class TalentNodeCard extends StatefulWidget {
  const TalentNodeCard({
    super.key,
    required this.placement,
    required this.palette,
    required this.state,
    required this.ambient,
    required this.entrance,
    required this.compact,
    required this.selected,
    required this.onTap,
    this.justUnlocked = false,
  });

  final TalentNodePlacement placement;
  final TalentPalette palette;
  final TalentNodeState state;

  /// Shared 0..1 ambient loop. Only the painters listen to it, so the text
  /// content of a node is built once instead of 60 times a second.
  final Animation<double> ambient;

  /// 0..1 entrance progress for this node (already staggered by the canvas).
  final double entrance;
  final bool compact;
  final bool selected;
  final bool justUnlocked;
  final VoidCallback onTap;

  @override
  State<TalentNodeCard> createState() => _TalentNodeCardState();
}

class _TalentNodeCardState extends State<TalentNodeCard> {
  bool _pressed = false;

  TalentNode get _node => widget.placement.node;

  @override
  Widget build(BuildContext context) {
    final double e = widget.entrance.clamp(0.0, 1.0);
    if (e <= 0.001) return const SizedBox.shrink();

    final double scale =
        (0.82 + 0.18 * Curves.easeOutBack.transform(e)) *
        (_pressed ? 0.94 : 1.0);

    return Opacity(
      opacity: Curves.easeOut.transform(e),
      child: Transform.scale(
        scale: scale,
        child: CyraFocusableTap(
          semanticLabel: _semanticLabel(),
          selected: widget.selected,
          exposeDisabledSemantics: true,
          excludeSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            child: widget.compact ? _buildOrb() : _buildCard(),
          ),
        ),
      ),
    );
  }

  /// One spoken sentence per node — the constellation is unreadable to a
  /// screen reader without it, since everything else here is painted.
  String _semanticLabel() {
    final TalentNode node = _node;
    final String stat = TalentStatPalette.label(node.statKey);
    final StringBuffer buffer = StringBuffer(node.title)
      ..write('. ')
      ..write(
        (node.isActiveSkill ? 'Ultimate skill. ' : 'Passive module. ').tr(
          context,
        ),
      );

    if (node.isUnlocked) {
      buffer.write(
        'Rank {rank} of {max}. '
            .tr(context)
            .replaceAll('{rank}', '${node.rank}')
            .replaceAll('{max}', '${node.maxRank}'),
      );
      buffer.write(
        'Currently adds {bonus} to {stat}. '
            .tr(context)
            .replaceAll('{bonus}', '${node.investedBonus}')
            .replaceAll('{stat}', stat),
      );
    } else {
      buffer.write(
        'Locked. Grants {bonus} to {stat}. '
            .tr(context)
            .replaceAll('{bonus}', '${node.statBonus}')
            .replaceAll('{stat}', stat),
      );
    }

    final String price = pointsWord(node.nextRankCost);
    switch (widget.state) {
      case TalentNodeState.unlocked:
        buffer.write('Fully upgraded.'.tr(context));
        break;
      case TalentNodeState.available:
        buffer.write(
          'Unlock for {price}.'.tr(context).replaceAll('{price}', price),
        );
        break;
      case TalentNodeState.upgradable:
        buffer.write(
          'Upgrade for {price}.'.tr(context).replaceAll('{price}', price),
        );
        break;
      case TalentNodeState.tooExpensive:
        buffer.write(
          'Not enough points, needs {price}.'
              .tr(context)
              .replaceAll('{price}', price),
        );
        break;
      case TalentNodeState.locked:
        buffer.write('Requires previous talent.'.tr(context));
        break;
    }
    return buffer.toString();
  }

  double _pulse(double ambient) =>
      0.5 +
      0.5 * math.sin(ambient * 2 * math.pi + widget.placement.depth * 0.9);

  // ── Zoomed-out level of detail ───────────────────────────────────────────
  Widget _buildOrb() {
    final TalentPalette p = widget.palette;
    final bool lit = _node.isUnlocked;
    final bool ready =
        widget.state == TalentNodeState.available ||
        widget.state == TalentNodeState.upgradable;
    final double size = widget.placement.tier == TalentTier.capstone
        ? 74
        : widget.placement.tier == TalentTier.root
        ? 70
        : 58;

    return Center(
      child: SizedBox(
        width: size + 26,
        height: size + 26,
        child: AnimatedBuilder(
          animation: widget.ambient,
          builder: (BuildContext context, Widget? child) => CustomPaint(
            painter: _OrbPainter(
              palette: p,
              lit: lit,
              ready: ready,
              selected: widget.selected,
              pulse: _pulse(widget.ambient.value),
              ambient: widget.ambient.value,
              capstone: widget.placement.tier == TalentTier.capstone,
            ),
            child: child,
          ),
          child: Center(
            child: TalentGlyph(
              node: _node,
              palette: p,
              ambient: widget.ambient,
              size: size * 0.72,
              showRankRing: false,
            ),
          ),
        ),
      ),
    );
  }

  // ── Zoomed-in level of detail ────────────────────────────────────────────
  Widget _buildCard() {
    final TalentPalette p = widget.palette;
    final bool lit = _node.isUnlocked;
    final bool ready =
        widget.state == TalentNodeState.available ||
        widget.state == TalentNodeState.upgradable;

    return AnimatedBuilder(
      animation: widget.ambient,
      builder: (BuildContext context, Widget? child) => CustomPaint(
        painter: _NodeFramePainter(
          palette: p,
          state: widget.state,
          selected: widget.selected,
          pulse: _pulse(widget.ambient.value),
          ambient: widget.ambient.value,
          tier: widget.placement.tier,
        ),
        child: child,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TalentGlyph(
                  node: _node,
                  palette: p,
                  ambient: widget.ambient,
                  size: 34,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _node.title.toUpperCase(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: lit
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.82),
                          fontSize: 10.5,
                          height: 1.12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _node.isUnlocked
                            ? '+${_node.investedBonus} ${TalentStatPalette.label(_node.statKey)}'
                            : '+${_node.statBonus} ${TalentStatPalette.label(_node.statKey)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: TalentStatPalette.color(
                            _node.statKey,
                          ).withValues(alpha: lit ? 1 : 0.75),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: _node.isMaxed
                          ? _Chip(
                              label: _node.maxRank > 1
                                  ? 'MAX ${_node.rank}/${_node.maxRank}'
                                  : 'ACTIVE'.tr(context),
                              color: p.core,
                              icon: Icons.verified_rounded,
                              filled: true,
                            )
                          : _CostPips(
                              cost: _node.nextRankCost,
                              palette: p,
                              affordable: ready,
                              ambient: widget.ambient,
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                if (_node.maxRank > 1 && !_node.isMaxed)
                  _RankPips(
                    rank: _node.rank,
                    maxRank: _node.maxRank,
                    palette: p,
                  )
                else if (_node.isActiveSkill && !lit)
                  _Chip(
                    label: 'ULTIMATE'.tr(context),
                    color: const Color(0xFFFF6B6B),
                    icon: Icons.bolt_rounded,
                    filled: false,
                  )
                else if (widget.state == TalentNodeState.locked)
                  Icon(
                    Icons.lock_rounded,
                    size: 12,
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Cost shown as spendable pips instead of a number — reads faster.
class _CostPips extends StatelessWidget {
  const _CostPips({
    required this.cost,
    required this.palette,
    required this.affordable,
    required this.ambient,
  });

  final int cost;
  final TalentPalette palette;
  final bool affordable;
  final Animation<double> ambient;

  @override
  Widget build(BuildContext context) {
    if (!affordable) return _pips(0);
    return AnimatedBuilder(
      animation: ambient,
      builder: (BuildContext context, Widget? child) =>
          _pips(0.5 + 0.5 * math.sin(ambient.value * 2 * math.pi)),
    );
  }

  Widget _pips(double pulse) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < cost; i++)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: CyraStatusIndicator(
              shape: affordable
                  ? VisualGlyphShape.diamond
                  : VisualGlyphShape.dashedRing,
              color: affordable
                  ? palette.spark
                  : Colors.white.withValues(alpha: 0.72),
              surfaceColor: const Color(0xFF0A101B),
              size: 7,
              strokeWidth: 1.2,
              pulse: affordable,
              excludeSemantics: true,
            ),
          ),
        if (!affordable) ...<Widget>[
          Icon(
            Icons.remove_circle_outline_rounded,
            size: 10,
            color: Colors.white.withValues(alpha: 0.72),
          ),
          const SizedBox(width: 2),
        ] else
          const SizedBox(width: 2),
        Text(
          'Pt',
          style: TextStyle(
            color: Colors.white.withValues(alpha: affordable ? 0.75 : 0.62),
            fontSize: 8,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

/// Rank readout on a node card: filled diamonds for owned ranks.
class _RankPips extends StatelessWidget {
  const _RankPips({
    required this.rank,
    required this.maxRank,
    required this.palette,
  });

  final int rank;
  final int maxRank;
  final TalentPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < maxRank; i++)
          Padding(
            padding: const EdgeInsets.only(left: 3),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i < rank ? palette.spark : Colors.transparent,
                  border: Border.all(
                    color: i < rank
                        ? palette.spark
                        : Colors.white.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.color,
    required this.icon,
    required this.filled,
  });

  final String label;
  final Color color;
  final IconData icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: filled ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 9, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 7.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bevelled sci-fi frame behind a node card.
class _NodeFramePainter extends CustomPainter {
  _NodeFramePainter({
    required this.palette,
    required this.state,
    required this.selected,
    required this.pulse,
    required this.ambient,
    required this.tier,
  });

  final TalentPalette palette;
  final TalentNodeState state;
  final bool selected;
  final double pulse;
  final double ambient;
  final TalentTier tier;

  @override
  void paint(Canvas canvas, Size size) {
    final double cut = tier == TalentTier.capstone ? 20 : 13;
    final Path frame = Path()
      ..moveTo(cut, 0)
      ..lineTo(size.width - 6, 0)
      ..lineTo(size.width, 6)
      ..lineTo(size.width, size.height - cut)
      ..lineTo(size.width - cut, size.height)
      ..lineTo(6, size.height)
      ..lineTo(0, size.height - 6)
      ..lineTo(0, cut)
      ..close();

    final bool lit =
        state == TalentNodeState.unlocked ||
        state == TalentNodeState.upgradable;
    final bool ready =
        state == TalentNodeState.available ||
        state == TalentNodeState.upgradable;

    // Outer bloom (layered soft strokes — avoids per-frame MaskFilter.blur).
    if (lit || ready || selected) {
      final Color bloom = selected ? Colors.white : palette.glow;
      final double baseAlpha = selected
          ? 0.28
          : lit
          ? 0.20
          : 0.10 + 0.12 * pulse;
      canvas.drawPath(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lit ? 14 : 10 + 4 * pulse
          ..color = bloom.withValues(alpha: baseAlpha * 0.38),
      );
      canvas.drawPath(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lit ? 6 : 4.5 + 2 * pulse
          ..color = bloom.withValues(alpha: baseAlpha * 0.72),
      );
    }

    // Surface.
    canvas.drawPath(
      frame,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: lit
              ? <Color>[
                  Color.lerp(
                    palette.deep,
                    palette.core,
                    0.30,
                  )!.withValues(alpha: 0.95),
                  palette.deep.withValues(alpha: 0.88),
                ]
              : <Color>[
                  const Color(0xFF0B1220).withValues(alpha: 0.90),
                  const Color(0xFF060A14).withValues(alpha: 0.86),
                ],
        ).createShader(Offset.zero & size),
    );

    // Scanline texture on energised cards.
    if (lit) {
      final Paint scan = Paint()..color = palette.core.withValues(alpha: 0.06);
      canvas.save();
      canvas.clipPath(frame);
      for (double y = (ambient * 6) % 6; y < size.height; y += 6) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), scan);
      }
      canvas.restore();
    }

    // Border.
    final Color border = selected
        ? Colors.white
        : lit
        ? palette.core
        : ready
        ? palette.core.withValues(alpha: 0.35 + 0.5 * pulse)
        : Colors.white.withValues(alpha: 0.10);
    canvas.drawPath(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected
            ? 2.2
            : (lit
                  ? 1.6
                  : ready
                  ? 1.2 + 0.6 * pulse
                  : 1.0)
        ..color = border,
    );

    // Corner ticks — cheap way to make a rectangle feel engineered.
    final Paint tick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = (lit || selected ? palette.spark : Colors.white).withValues(
        alpha: lit || selected ? 0.9 : 0.16,
      );
    const double t = 9;
    canvas.drawLine(Offset(cut, 0), Offset(cut + t, 0), tick);
    canvas.drawLine(Offset(0, cut), Offset(0, cut + t), tick);
    canvas.drawLine(
      Offset(size.width - cut, size.height),
      Offset(size.width - cut - t, size.height),
      tick,
    );
    canvas.drawLine(
      Offset(size.width, size.height - cut),
      Offset(size.width, size.height - cut - t),
      tick,
    );

    // A slow shimmer sweeps across nodes the athlete can afford right now.
    if (ready) {
      final double sweep = ((ambient * 1.4) % 1.0) * (size.width + 120) - 60;
      canvas.save();
      canvas.clipPath(frame);
      canvas.drawRect(
        Rect.fromLTWH(sweep, 0, 46, size.height),
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              Colors.transparent,
              palette.spark.withValues(alpha: 0.16),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(sweep, 0, 46, size.height)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _NodeFramePainter old) =>
      old.state != state ||
      old.selected != selected ||
      old.pulse != pulse ||
      old.ambient != ambient ||
      old.palette.core != palette.core;
}

/// Compact representation used when the canvas is zoomed out.
class _OrbPainter extends CustomPainter {
  _OrbPainter({
    required this.palette,
    required this.lit,
    required this.ready,
    required this.selected,
    required this.pulse,
    required this.ambient,
    required this.capstone,
  });

  final TalentPalette palette;
  final bool lit;
  final bool ready;
  final bool selected;
  final double pulse;
  final double ambient;
  final bool capstone;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = size.center(Offset.zero);
    final double r = size.shortestSide / 2 - 13;

    if (lit || ready || selected) {
      final double haloR = r + 14 + 6 * pulse;
      final Color bloom = selected ? Colors.white : palette.glow;
      final double baseAlpha = lit ? 0.30 : 0.12 + 0.16 * pulse;
      canvas.drawCircle(
        c,
        haloR,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              bloom.withValues(alpha: baseAlpha),
              bloom.withValues(alpha: baseAlpha * 0.32),
              Colors.transparent,
            ],
            stops: const <double>[0.45, 0.76, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: haloR)),
      );
    }

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: lit
              ? <Color>[
                  Color.lerp(palette.core, Colors.white, 0.25)!,
                  palette.deep,
                ]
              : <Color>[const Color(0xFF101827), const Color(0xFF05080F)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.4 : 1.4
        ..color = selected
            ? Colors.white
            : lit
            ? palette.core
            : ready
            ? palette.core.withValues(alpha: 0.3 + 0.5 * pulse)
            : Colors.white.withValues(alpha: 0.12),
    );

    if (capstone) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-ambient * 2 * math.pi);
      final Paint ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = (lit ? palette.spark : Colors.white).withValues(
          alpha: lit ? 0.85 : 0.22,
        );
      for (int i = 0; i < 6; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r + 7),
          i * math.pi / 3,
          0.42,
          false,
          ring,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter old) =>
      old.lit != lit ||
      old.ready != ready ||
      old.selected != selected ||
      old.pulse != pulse ||
      old.ambient != ambient;
}
