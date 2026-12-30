import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../localization/app_strings.dart';
import '../../../models/equipment_catalog.dart';
import '../../../services/feedback/feedback_history_service.dart';
import '../../../theme/app_motion.dart';
import '../../cyra/accessible_in_tree_overlay_scope.dart';
import 'athlete_mannequin.dart';
import 'equipment_item_art.dart';
import 'shop_cards.dart';

// ── Odhalení po nákupu ───────────────────────────────────────────────────────
/// Krátká oslava po nákupu — kus vyjede z výbuchu jisker v barvě vzácnosti.
///
/// Při zapnutém omezení pohybu zůstává karta staticky viditelná na plné
/// průhlednosti s tlačítkem pro ruční zavření (WCAG 2.2 SC 2.2.1).
class PurchaseRevealOverlay extends StatefulWidget {
  const PurchaseRevealOverlay({
    super.key,
    required this.item,
    required this.onFinished,
    this.title,
    this.mannequinIds,
  });

  final EquipItem item;
  final VoidCallback onFinished;

  /// Vlastní nadpis místo názvu kusu — používá se u kompletů.
  final String? title;

  /// Když je vyplněné, místo jednoho kusu se ukáže oblečená figurína.
  final Set<String>? mannequinIds;

  @override
  State<PurchaseRevealOverlay> createState() => _PurchaseRevealOverlayState();
}

class _PurchaseRevealOverlayState extends State<PurchaseRevealOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  bool _didStartReveal = false;
  bool _isReducedMotion = false;
  bool _didFinish = false;

  void _finish() {
    if (_didFinish) return;
    _didFinish = true;
    widget.onFinished();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didStartReveal) return;
    _didStartReveal = true;

    final label = widget.title ?? widget.item.name;
    FeedbackHistoryService.instance.record(
      '$label — ${'Added to gear'.tr(context)}',
      source: FeedbackSource.shop,
    );

    _isReducedMotion = AppMotion.reduced(context);
    if (_isReducedMotion) {
      // Keep the reveal visible at full opacity with an explicit dismiss button.
      _ctrl.value = 0.5;
    } else {
      _ctrl.forward().whenComplete(() {
        if (mounted) _finish();
      });
    }
  }

  late final Animation<double> _fadeAnimation = _ctrl.drive(
    TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(tween: ConstantTween<double>(1.0), weight: 75),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 0.0),
        weight: 25,
      ),
    ]),
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rarity = kRarityColour[widget.item.rarity] ?? ShopTokens.cyan;
    final staticLabelFooter = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        RarityBadge(rarity: widget.item.rarity),
        const SizedBox(height: 10),
        Text(
          widget.title ?? widget.item.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: ShopTokens.text,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Added to gear'.tr(context).toUpperCase(),
          style: const TextStyle(
            color: ShopTokens.sub,
            fontSize: 11,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
    final staticMannequin = widget.mannequinIds == null
        ? null
        : AthleteMannequin(equippedIds: widget.mannequinIds!);

    final revealLabel = widget.title ?? widget.item.name;
    if (_isReducedMotion) {
      return AccessibleInTreeOverlayScope(
        semanticLabel: revealLabel,
        onDismiss: _finish,
        child: Material(
          color: Colors.black.withValues(alpha: 0.72),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 190,
                    height: 190,
                    child:
                        staticMannequin ??
                        EquipmentItemArt(item: widget.item, sheen: 0.5),
                  ),
                  staticLabelFooter,
                  const SizedBox(height: 20),
                  FilledButton(
                    autofocus: true,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(160, 48),
                    ),
                    onPressed: _finish,
                    child: Text('Continue'.tr(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AccessibleInTreeOverlayScope(
      semanticLabel: revealLabel,
      onDismiss: _finish,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Material(
          color: Colors.black.withValues(alpha: 0.55),
          child: AnimatedBuilder(
            animation: _ctrl,
            child: staticLabelFooter,
            builder: (context, footer) {
              final t = _ctrl.value;
              final pop = Curves.easeOutBack.transform(
                (t / 0.45).clamp(0.0, 1.0),
              );
              return Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _SparkPainter(progress: t, colour: rarity),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.6 + pop * 0.4,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 190,
                              height: 190,
                              child:
                                  staticMannequin ??
                                  EquipmentItemArt(item: widget.item, sheen: t),
                            ),
                            footer!,
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextButton(
                        autofocus: true,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(120, 48),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _finish,
                        child: Text('Continue'.tr(context)),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({required this.progress, required this.colour});

  final double progress;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final fade = (1 - progress).clamp(0.0, 1.0);
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..strokeCap = StrokeCap.round;

    const count = 26;
    for (var i = 0; i < count; i++) {
      final angle = i * math.pi * 2 / count + i * 0.13;
      final reach = (140 + (i % 5) * 34) * eased;
      final start =
          centre + Offset(math.cos(angle), math.sin(angle)) * (reach * 0.82);
      final end = centre + Offset(math.cos(angle), math.sin(angle)) * reach;
      paint
        ..color = colour.withValues(alpha: 0.5 * fade)
        ..strokeWidth = 2.5 * fade + 0.5;
      canvas.drawLine(start, end, paint);
    }

    canvas.drawCircle(
      centre,
      190 * eased,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = colour.withValues(alpha: 0.35 * fade),
    );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.progress != progress || old.colour != colour;
}
