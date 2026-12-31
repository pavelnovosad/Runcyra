import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../localization/czech_plurals.dart';
import '../../models/talent_build.dart';
import '../../models/talent_node.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_focusable_tap.dart';
import 'talent_glyph.dart';
import 'talent_loadout_bar.dart';
import 'talent_tree_theme.dart';
import '../../theme/app_theme.dart';

/// Diagnostic read-out for the selected talent.
///
/// Committing a point is a *hold* gesture rather than a tap: it makes the
/// moment feel deliberate, gives room for the charge animation, and removes
/// accidental spends on a densely packed canvas.
class TalentDetailPanel extends StatefulWidget {
  const TalentDetailPanel({
    super.key,
    required this.node,
    required this.palette,
    required this.ambient,
    required this.currentValue,
    required this.availablePoints,
    required this.prerequisite,
    required this.onUnlock,
    required this.onClose,
    required this.onFocus,
    required this.pathCost,
    required this.pathLength,
    required this.onUnlockPath,
    required this.refund,
    required this.onRefund,
    required this.isUltimate,
    required this.isEquipped,
    required this.canEquip,
    required this.onToggleEquipped,
  });

  final TalentNode node;
  final TalentPalette palette;
  final Animation<double> ambient;
  final int currentValue;
  final int availablePoints;
  final TalentNode? prerequisite;
  final VoidCallback onUnlock;
  final VoidCallback onClose;

  /// Centres the camera on this node.
  final VoidCallback onFocus;

  /// Points needed to open every locked node between the root and this one.
  final int pathCost;

  /// How many nodes that path covers, including this one.
  final int pathLength;

  /// Buys the whole path in one gesture.
  final VoidCallback onUnlockPath;

  /// Whether one rank can be handed back right now, and at what price.
  final RefundVerdict refund;
  final VoidCallback onRefund;

  /// Ultimates occupy race slots; passives never do.
  final bool isUltimate;
  final bool isEquipped;
  final bool canEquip;
  final VoidCallback onToggleEquipped;

  @override
  State<TalentDetailPanel> createState() => _TalentDetailPanelState();
}

class _TalentDetailPanelState extends State<TalentDetailPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold;
  bool _unlockFocused = false;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(
      vsync: this,
      duration: TalentTreeMetrics.holdToUnlock,
    )..addStatusListener(_onHoldStatus);
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _onHoldStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _hold.value = 0;
    HapticService.heavy();
    widget.onUnlock();
  }

  bool get _prereqMet =>
      widget.prerequisite == null || widget.prerequisite!.isUnlocked;

  bool get _canUnlock =>
      !widget.node.isMaxed &&
      _prereqMet &&
      widget.availablePoints >= widget.node.nextRankCost;

  @override
  Widget build(BuildContext context) {
    final TalentPalette p = widget.palette;
    final TalentNode node = widget.node;

    // Opaque so pointers stop here: the panel floats over the constellation and
    // a press must never fall through to the node card underneath it.
    return Listener(
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color.lerp(
                  const Color(0xFF060B16),
                  p.deep,
                  0.55,
                )!.withValues(alpha: 0.90),
                const Color(0xFF04070E).withValues(alpha: 0.88),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.core.withValues(alpha: 0.28)),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: p.glow.withValues(alpha: 0.10),
                blurRadius: 26,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: widget.ambient,
                        builder: (BuildContext context, Widget? _) =>
                            CustomPaint(
                              painter: _PanelChromePainter(
                                palette: p,
                                t: widget.ambient.value,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _header(p, node),
                    const SizedBox(height: 12),
                    // Header and action stay pinned; only the read-out scrolls,
                    // so the commit button can never be pushed off a short
                    // phone screen by a long description or a rank ladder.
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              node.description,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.72),
                                fontSize: 11.5,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (node.maxRank > 1) ...<Widget>[
                              _rankLadder(p, node),
                              const SizedBox(height: 14),
                            ],
                            _statDelta(p, node),
                            if (!_prereqMet) ...<Widget>[
                              const SizedBox(height: 12),
                              _prereqNotice(),
                              const SizedBox(height: 10),
                              _pathOffer(p),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _action(p, node),
                    if (widget.isUltimate && node.isUnlocked) ...<Widget>[
                      const SizedBox(height: 10),
                      _slotToggle(p),
                    ],
                    if (node.isUnlocked) ...<Widget>[
                      const SizedBox(height: 8),
                      _refundRow(),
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

  Widget _header(TalentPalette p, TalentNode node) {
    final String tier = node.isActiveSkill
        ? 'ULTIMATE SKILL'.tr(context)
        : 'PASSIVE MODULE · RANK {rank}/{max}'
              .tr(context)
              .replaceAll('{rank}', '${node.rank}')
              .replaceAll('{max}', '${node.maxRank}');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TalentGlyph(node: node, palette: p, ambient: widget.ambient, size: 54),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                tier,
                style: TextStyle(
                  color: node.isActiveSkill ? const Color(0xFFFF6B6B) : p.spark,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                node.title.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.center_focus_strong_rounded,
            color: Colors.white.withValues(alpha: 0.45),
            size: 18,
          ),
          tooltip: 'Focus on node'.tr(context),
          onPressed: widget.onFocus,
        ),
        IconButton(
          tooltip: 'Close'.tr(),
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.close_rounded,
            color: Colors.white.withValues(alpha: 0.45),
            size: 20,
          ),
          onPressed: widget.onClose,
        ),
      ],
    );
  }

  /// The full progression of a passive talent laid out as steps, so the cost
  /// and payout of every rank is visible before committing to the first one.
  Widget _rankLadder(TalentPalette p, TalentNode node) {
    return Row(
      children: <Widget>[
        for (int r = 1; r <= node.maxRank; r++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: r == node.maxRank ? 0 : 6),
              child: _RankStep(
                rank: r,
                owned: node.rank >= r,
                next: node.rank + 1 == r,
                cost: node.costForRank(r),
                bonus: node.bonusForRank(r),
                palette: p,
                statColor: TalentStatPalette.color(node.statKey),
              ),
            ),
          ),
      ],
    );
  }

  Widget _statDelta(TalentPalette p, TalentNode node) {
    final Color statColor = TalentStatPalette.color(node.statKey);
    final int step = node.nextRankBonus;
    final int preview = math.min(99, widget.currentValue + step);
    final bool applied = node.isMaxed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              TalentStatPalette.label(node.statKey).toUpperCase(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
            const Spacer(),
            Text(
              applied ? '${widget.currentValue}' : '${widget.currentValue}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (!applied) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Icon(
                  Icons.arrow_right_alt_rounded,
                  size: 14,
                  color: p.spark,
                ),
              ),
              Text(
                '$preview',
                style: TextStyle(
                  color: p.spark,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
            Text(
              ' / 99',
              style: TextStyle(
                color: AppTheme.textTertiary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Semantics(
          label: TalentStatPalette.label(node.statKey),
          value:
              '${widget.currentValue} / 99${!applied && step > 0 ? ', +$step' : ''}',
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double total = constraints.maxWidth;
              final double base =
                  (widget.currentValue / 99).clamp(0.0, 1.0) * total;
              final double bonus = applied
                  ? 0
                  : math.min(total - base, step / 99 * total);
              return SizedBox(
                height: 8,
                child: AnimatedBuilder(
                  animation: widget.ambient,
                  builder: (BuildContext context, Widget? _) {
                    final double pulse =
                        0.5 +
                        0.5 * math.sin(widget.ambient.value * 2 * math.pi);
                    return Stack(
                      children: <Widget>[
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 520),
                          curve: Curves.easeOutCubic,
                          width: base,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[
                                statColor.withValues(alpha: 0.65),
                                statColor,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        if (bonus > 0)
                          Positioned(
                            left: base,
                            child: Container(
                              width: bonus,
                              height: 8,
                              decoration: BoxDecoration(
                                color: p.spark.withValues(
                                  alpha: 0.35 + 0.45 * pulse,
                                ),
                                borderRadius: BorderRadius.horizontal(
                                  right: const Radius.circular(4),
                                  left: Radius.circular(base < 1 ? 4 : 0),
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: p.glow.withValues(
                                      alpha: 0.4 * pulse,
                                    ),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _prereqNotice() {
    final TalentNode prereq = widget.prerequisite!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF87171).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFFF87171).withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.lock_rounded, size: 13, color: Color(0xFFF87171)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Unlock first: {title}'
                  .tr(context)
                  .replaceAll('{title}', prereq.title),
              style: const TextStyle(
                color: Color(0xFFFCA5A5),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Equip / unequip an owned ultimate.
  Widget _slotToggle(TalentPalette p) {
    final bool blocked = !widget.isEquipped && !widget.canEquip;
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      exposeDisabledSemantics: true,
      toggled: widget.isEquipped,
      borderRadius: BorderRadius.circular(12),
      onTap: blocked ? null : widget.onToggleEquipped,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: widget.isEquipped
              ? const Color(0xFFFF6B6B).withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: widget.isEquipped
                ? const Color(0xFFFF6B6B).withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.09),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              widget.isEquipped
                  ? Icons.bolt_rounded
                  : Icons.add_circle_outline_rounded,
              size: 15,
              color: widget.isEquipped
                  ? const Color(0xFFFF6B6B)
                  : (blocked ? Colors.white24 : Colors.white70),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.isEquipped
                    ? 'EQUIPPED · TAP TO UNEQUIP'.tr(context)
                    : blocked
                    ? 'SLOTS FULL ({n}/{n})'
                          .tr(context)
                          .replaceAll('{n}', '$kMaxEquippedSkills')
                    : 'EQUIP TO RACE SLOT'.tr(context),
                style: TextStyle(
                  color: widget.isEquipped
                      ? const Color(0xFFFF6B6B)
                      : (blocked
                            ? Colors.white24
                            : Colors.white), // wcag-inactive: disabled control
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            if (widget.isEquipped) EquippedBadge(ambient: widget.ambient),
          ],
        ),
      ),
    );
  }

  /// Hand one rank back for coins.
  Widget _refundRow() {
    final bool allowed = widget.refund.allowed;
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      exposeDisabledSemantics: true,
      borderRadius: BorderRadius.circular(10),
      onTap: allowed ? widget.onRefund : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: allowed
                ? Colors.white.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.05),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.undo_rounded,
              size: 13,
              color: allowed ? Colors.white54 : Colors.white24,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                allowed
                    ? '${'Refund rank'.tr(context)} · ${coinsWord(widget.refund.coinCost)}, '
                          '+${pointsWord(widget.refund.refundedPoints)}'
                    : widget.refund.blockedBy ??
                          'Refund unavailable'.tr(context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: allowed
                      ? Colors.white.withValues(alpha: 0.65)
                      : Colors.white.withValues(
                          alpha: 0.3,
                        ), // wcag-inactive: disabled control
                  fontSize: 9.5,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One-tap shortcut that opens the whole locked chain leading here.
  Widget _pathOffer(TalentPalette p) {
    final bool affordable = widget.pathCost <= widget.availablePoints;
    final int missing = widget.pathCost - widget.availablePoints;

    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      exposeDisabledSemantics: true,
      borderRadius: BorderRadius.circular(12),
      onTap: affordable ? widget.onUnlockPath : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: affordable
              ? p.core.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: affordable
                ? p.core.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.07),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              affordable ? Icons.route_rounded : Icons.timeline_rounded,
              size: 15,
              color: affordable ? p.spark : Colors.white24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    affordable
                        ? 'UNLOCK FULL PATH'.tr(context)
                        : 'FULL PATH · NEED {missing}'
                              .tr(context)
                              .replaceAll('{missing}', '$missing'),
                    style: TextStyle(
                      color: affordable
                          ? Colors.white
                          : Colors.white30, // wcag-inactive: disabled control
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${nodesWord(widget.pathLength)} · ${pointsWord(widget.pathCost)}',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (affordable)
              Icon(Icons.arrow_forward_ios_rounded, size: 12, color: p.spark),
          ],
        ),
      ),
    );
  }

  Widget _action(TalentPalette p, TalentNode node) {
    if (node.isMaxed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: p.core.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.core.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.verified_rounded, size: 15, color: p.core),
            const SizedBox(width: 8),
            Text(
              node.maxRank > 1
                  ? 'MAX RANK {rank}/{max}'
                        .tr(context)
                        .replaceAll('{rank}', '${node.rank}')
                        .replaceAll('{max}', '${node.maxRank}')
                  : 'MODULE ACTIVATED'.tr(context),
              style: TextStyle(
                color: p.core,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      );
    }

    final int nextCost = node.nextRankCost;
    final int missing = nextCost - widget.availablePoints;
    final String verb =
        (node.isUnlocked ? 'HOLD TO UPGRADE' : 'HOLD TO ACTIVATE').tr(context);
    final String label = !_prereqMet
        ? 'LOCKED BY PREVIOUS NODE'.tr(context)
        : missing > 0
        ? 'NEED {pts}'
              .tr(context)
              .replaceAll('{pts}', pointsWord(missing).toUpperCase())
        : '$verb · $nextCost Pt';

    // A raw [Listener] rather than a GestureDetector: the charge has to start
    // on the very first pointer event, not after the tap-arena deadline.
    return FocusableActionDetector(
      enabled: _canUnlock,
      onShowFocusHighlight: (focused) {
        if (_unlockFocused != focused && mounted) {
          setState(() => _unlockFocused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            if (_canUnlock) {
              HapticService.heavy();
              widget.onUnlock();
            }
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        enabled: _canUnlock,
        onTap: _canUnlock ? widget.onUnlock : null,
        child: Listener(
          onPointerDown: _canUnlock
              ? (_) {
                  HapticService.selection();
                  _hold.forward();
                }
              : null,
          onPointerUp: _canUnlock ? (_) => _hold.reverse() : null,
          onPointerCancel: _canUnlock ? (_) => _hold.reverse() : null,
          child: AnimatedBuilder(
            animation: _hold,
            builder: (BuildContext context, Widget? child) {
              final double v = AppMotion.reduced(context)
                  ? (_hold.value > 0 ? 1.0 : 0.0)
                  : _hold.value;
              return Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 46),
                decoration: BoxDecoration(
                  color: _canUnlock
                      ? p.core.withValues(alpha: 0.10)
                      : Colors.white.withValues(alpha: 0.035),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _unlockFocused && _canUnlock
                        ? const Color(0xFF4DA3FF)
                        : (_canUnlock
                              ? p.core.withValues(alpha: 0.5 + 0.5 * v)
                              : Colors.white.withValues(alpha: 0.07)),
                    width: _unlockFocused && _canUnlock ? 2.5 : 1 + v,
                  ),
                  boxShadow: v > 0
                      ? <BoxShadow>[
                          BoxShadow(
                            color: p.glow.withValues(alpha: 0.35 * v),
                            blurRadius: 20 * v,
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (_canUnlock)
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: v,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[p.core, p.spark],
                              ),
                            ),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            _canUnlock
                                ? Icons.bolt_rounded
                                : Icons.lock_rounded,
                            size: 15,
                            color: _canUnlock ? Colors.white : Colors.white24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            label,
                            style: TextStyle(
                              color: _canUnlock
                                  ? Colors.white
                                  : Colors
                                        .white24, // wcag-inactive: disabled control
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One step of the rank ladder.
class _RankStep extends StatelessWidget {
  const _RankStep({
    required this.rank,
    required this.owned,
    required this.next,
    required this.cost,
    required this.bonus,
    required this.palette,
    required this.statColor,
  });

  final int rank;
  final bool owned;
  final bool next;
  final int cost;
  final int bonus;
  final TalentPalette palette;
  final Color statColor;

  @override
  Widget build(BuildContext context) {
    final Color accent = owned
        ? palette.spark
        : (next ? palette.core : Colors.white24);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: owned
            ? palette.core.withValues(alpha: 0.14)
            : next
            ? palette.core.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.025),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: owned
              ? palette.core.withValues(alpha: 0.5)
              : next
              ? palette.core.withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                owned ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 10,
                color: accent,
              ),
              const SizedBox(width: 4),
              Text(
                'R$rank',
                style: TextStyle(
                  color: accent,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '+$bonus',
            style: TextStyle(
              color: owned
                  ? statColor
                  : Colors.white.withValues(alpha: next ? 0.75 : 0.3),
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            '$cost Pt',
            style: TextStyle(
              color: Colors.white.withValues(alpha: owned ? 0.45 : 0.3),
              fontSize: 8,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Corner ticks and a slow scanline, drawn behind the panel content.
class _PanelChromePainter extends CustomPainter {
  _PanelChromePainter({required this.palette, required this.t});

  final TalentPalette palette;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint tick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = palette.core.withValues(alpha: 0.55);
    const double m = 12;
    const double l = 14;
    canvas.drawLine(const Offset(m, m + l), const Offset(m, m), tick);
    canvas.drawLine(const Offset(m, m), const Offset(m + l, m), tick);
    canvas.drawLine(
      Offset(size.width - m - l, size.height - m),
      Offset(size.width - m, size.height - m),
      tick,
    );
    canvas.drawLine(
      Offset(size.width - m, size.height - m - l),
      Offset(size.width - m, size.height - m),
      tick,
    );

    final double y = (t % 1.0) * size.height;
    canvas.drawRect(
      Rect.fromLTWH(0, y, size.width, 1.4),
      Paint()..color = palette.spark.withValues(alpha: 0.07),
    );
  }

  @override
  bool shouldRepaint(covariant _PanelChromePainter old) => old.t != t;
}
