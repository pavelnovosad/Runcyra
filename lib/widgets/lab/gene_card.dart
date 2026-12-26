import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/gene_locus.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import 'gene_glyph.dart';
import '../cyra/cyra_focusable_tap.dart';

/// One splice-able locus.
///
/// Committing a mutation is a hold, not a tap — it matches the talent nexus,
/// gives the charge animation somewhere to live, and stops a mis-tap from
/// spending scarce RNA.
class GeneCard extends StatefulWidget {
  const GeneCard({
    super.key,
    required this.locus,
    required this.level,
    required this.rnaShards,
    required this.glycogenCores,
    required this.ambient,
    required this.busy,
    required this.selected,
    required this.onSplice,
    required this.onSelect,
  });

  final GeneLocus locus;
  final int level;
  final int rnaShards;
  final int glycogenCores;
  final Animation<double> ambient;

  /// True while another splice is running — the whole lab is locked out.
  final bool busy;
  final bool selected;
  final VoidCallback onSplice;
  final VoidCallback onSelect;

  static const Duration holdDuration = Duration(milliseconds: 620);

  @override
  State<GeneCard> createState() => _GeneCardState();
}

class _GeneCardState extends State<GeneCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold;
  bool _spliceFocused = false;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: GeneCard.holdDuration)
      ..addStatusListener(_onHoldStatus);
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
    widget.onSplice();
  }

  bool get _maxed => widget.locus.isMaxed(widget.level);

  bool get _affordable =>
      widget.rnaShards >= widget.locus.rnaCost &&
      widget.glycogenCores >= widget.locus.glycogenCost;

  bool get _canSplice => !_maxed && _affordable && !widget.busy;

  @override
  Widget build(BuildContext context) {
    final GeneLocus locus = widget.locus;

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: _semanticLabel(),
      excludeSemantics: true,
      onTap: widget.onSelect,
      child: CyraFocusableTap(
        onTap: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                Color.lerp(
                  const Color(0xFF0A1020),
                  locus.color,
                  widget.selected ? 0.14 : 0.06,
                )!.withValues(alpha: 0.92),
                const Color(0xFF05080F).withValues(alpha: 0.88),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.selected
                  ? locus.color.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.07),
              width: widget.selected ? 1.4 : 1,
            ),
            boxShadow: widget.selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: locus.color.withValues(alpha: 0.14),
                      blurRadius: 22,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _header(locus),
              const SizedBox(height: 12),
              Text(
                locus.description,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.62),
                  fontSize: 11,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              _expressionTrack(locus),
              const SizedBox(height: 12),
              _effectRow(locus),
              const SizedBox(height: 12),
              _action(locus),
            ],
          ),
        ),
      ),
    );
  }

  /// One spoken sentence per locus — everything on this card is painted, so a
  /// screen reader would otherwise find nothing but the button.
  String _semanticLabel() {
    final GeneLocus locus = widget.locus;
    final StringBuffer buffer =
        StringBuffer('${locus.symbol}, ${locus.title}. ')
          ..write('Úroveň ${widget.level} z ${locus.maxLevel}. ')
          ..write(
            'Aktivní efekt plus ${locus.effectAt(widget.level)} procent '
            '${locus.effectLabel}. ',
          );

    if (_maxed) {
      buffer.write('Maximální exprese genu.');
    } else if (widget.busy) {
      buffer.write('Sekvenátor právě pracuje.');
    } else if (_affordable) {
      buffer.write(
        'Mutace stojí ${locus.rnaCost} RNA a '
        '${locus.glycogenCost} glykogenu. Podrž pro mutaci.',
      );
    } else {
      buffer.write(
        'Nedostatek zdrojů: potřebuje ${locus.rnaCost} RNA a '
        '${locus.glycogenCost} glykogenu.',
      );
    }
    return buffer.toString();
  }

  Widget _header(GeneLocus locus) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GeneGlyph(
          locus: locus,
          level: widget.level,
          ambient: widget.ambient,
          size: 46,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                locus.symbol,
                style: TextStyle(
                  color: locus.color,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Text(
                locus.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: locus.color.withValues(alpha: _maxed ? 0.20 : 0.10),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: locus.color.withValues(alpha: _maxed ? 0.6 : 0.28),
            ),
          ),
          child: Text(
            _maxed ? 'MAX' : 'LVL ${widget.level}/${locus.maxLevel}',
            style: TextStyle(
              color: locus.color,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ],
    );
  }

  /// Level track drawn as base pairs rather than a plain bar.
  Widget _expressionTrack(GeneLocus locus) {
    return AnimatedBuilder(
      animation: widget.ambient,
      builder: (BuildContext context, Widget? child) {
        final double pulse =
            0.5 + 0.5 * math.sin(widget.ambient.value * 2 * math.pi);
        return Row(
          children: <Widget>[
            for (int i = 0; i < locus.maxLevel; i++)
              Expanded(
                child: Container(
                  height: 7,
                  margin: EdgeInsets.only(
                    right: i == locus.maxLevel - 1 ? 0 : 5,
                  ),
                  decoration: BoxDecoration(
                    color: i < widget.level
                        ? locus.color
                        : Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(3.5),
                    boxShadow: i == widget.level - 1
                        ? <BoxShadow>[
                            BoxShadow(
                              color: locus.color.withValues(
                                alpha: 0.30 + 0.35 * pulse,
                              ),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _effectRow(GeneLocus locus) {
    final int current = locus.effectAt(widget.level);
    final int next = locus.effectAt(math.min(locus.maxLevel, widget.level + 1));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'AKTIVNÍ EFEKT',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    '+$current${locus.effectUnit}',
                    style: TextStyle(
                      color: locus.color,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (!_maxed) ...<Widget>[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_right_alt_rounded,
                      size: 14,
                      color: locus.color.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '+$next${locus.effectUnit}',
                      style: TextStyle(
                        color: locus.color.withValues(alpha: 0.65),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                locus.effectLabel,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        if (!_maxed)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              _CostChip(
                icon: Icons.token_outlined,
                value: locus.rnaCost,
                label: 'RNA',
                enough: widget.rnaShards >= locus.rnaCost,
                color: GeneLocusData.cyan,
              ),
              const SizedBox(height: 4),
              _CostChip(
                icon: Icons.flash_on_rounded,
                value: locus.glycogenCost,
                label: 'GLY',
                enough: widget.glycogenCores >= locus.glycogenCost,
                color: GeneLocusData.pink,
              ),
            ],
          ),
      ],
    );
  }

  Widget _action(GeneLocus locus) {
    if (_maxed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: locus.color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: locus.color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.verified_rounded, size: 14, color: locus.color),
            const SizedBox(width: 8),
            Text(
              'MAXIMÁLNÍ EXPRESE GENU',
              style: TextStyle(
                color: locus.color,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      );
    }

    final String label = widget.busy
        ? 'SEKVENÁTOR PRACUJE…'
        : _affordable
        ? 'PODRŽ PRO MUTACI'
        : 'NEDOSTATEK ZDROJŮ';

    return FocusableActionDetector(
      enabled: _canSplice,
      onShowFocusHighlight: (focused) {
        if (_spliceFocused != focused && mounted) {
          setState(() => _spliceFocused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            if (_canSplice) {
              HapticService.heavy();
              widget.onSplice();
            }
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        enabled: _canSplice,
        label: label,
        onTap: _canSplice ? widget.onSplice : null,
        child: Listener(
          onPointerDown: _canSplice
              ? (_) {
                  HapticService.selection();
                  _hold.forward();
                }
              : null,
          onPointerUp: _canSplice ? (_) => _hold.reverse() : null,
          onPointerCancel: _canSplice ? (_) => _hold.reverse() : null,
          child: AnimatedBuilder(
            animation: _hold,
            builder: (BuildContext context, Widget? child) {
              final double v = AppMotion.reduced(context)
                  ? (_hold.value > 0 ? 1.0 : 0.0)
                  : _hold.value;
              return Container(
                width: double.infinity,
                height: 44,
                decoration: BoxDecoration(
                  color: _canSplice
                      ? locus.color.withValues(alpha: 0.10)
                      : Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: _spliceFocused && _canSplice
                        ? const Color(0xFF4DA3FF)
                        : (_canSplice
                              ? locus.color.withValues(alpha: 0.45 + 0.55 * v)
                              : Colors.white.withValues(alpha: 0.07)),
                    width: _spliceFocused && _canSplice ? 2.5 : 1 + v,
                  ),
                  boxShadow: v > 0
                      ? <BoxShadow>[
                          BoxShadow(
                            color: locus.color.withValues(alpha: 0.35 * v),
                            blurRadius: 20 * v,
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (_canSplice)
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: v,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[
                                  locus.color.withValues(alpha: 0.85),
                                  locus.color,
                                ],
                              ),
                            ),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            widget.busy
                                ? Icons.hourglass_top_rounded
                                : _affordable
                                ? Icons.biotech_rounded
                                : Icons.lock_rounded,
                            size: 15,
                            color: _canSplice ? Colors.white : Colors.white24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            label,
                            style: TextStyle(
                              color: _canSplice ? Colors.white : Colors.white30,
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

class _CostChip extends StatelessWidget {
  const _CostChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.enough,
    required this.color,
  });

  final IconData icon;
  final int value;
  final String label;
  final bool enough;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final Color tint = enough ? color : const Color(0xFFF87171);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: tint.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 11, color: tint),
          const SizedBox(width: 5),
          Text(
            '$value $label',
            style: TextStyle(
              color: tint,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
