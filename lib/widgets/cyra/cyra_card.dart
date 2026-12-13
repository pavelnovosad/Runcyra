import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_typography.dart';
import 'juice_metrics.dart';
import 'cyra_focusable_tap.dart';

/// Premium glass card — the default container for grouped content.
///
/// Replaces hand-rolled `Container(decoration: BoxDecoration(...))` and raw
/// `Card` usages. Adds an overhead-lit `1px` specular hairline, elevation
/// shadows, optional accent glow and tap-scale press feedback when [onTap]
/// is provided.
class CyraCard extends StatefulWidget {
  const CyraCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.elevation = CyraElevation.e1,
    this.glow,
    this.glowStrength = 1,
    this.radius = 24,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final CyraElevation elevation;
  final Color? glow;
  final double glowStrength;
  final double radius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<CyraCard> createState() => _CyraCardState();
}

class _CyraCardState extends State<CyraCard> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final outerRadius = BorderRadius.circular(widget.radius);
    final bool isInteractive =
        widget.onTap != null || widget.onLongPress != null;

    Widget surface = Container(
      padding: widget.padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: outerRadius,
        border: Border.all(
          color: _focused && isInteractive
              ? const Color(0xFF007AFF)
              : Colors.black.withValues(alpha: 0.06),
          width: _focused && isInteractive ? 2.0 : 0.8,
        ),
        boxShadow: widget.elevation == CyraElevation.e0
            ? const <BoxShadow>[]
            : <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: widget.child,
    );

    if (widget.margin != null) {
      surface = Padding(padding: widget.margin!, child: surface);
    }

    final card = AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: AppMotion.adapt(context, AppMotion.micro),
      curve: AppMotion.applePress,
      child: surface,
    );

    if (!isInteractive) return card;

    return Semantics(
      button: true,
      enabled: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        child: CyraFocusableTap(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            HapticService.light();
            setState(() => _pressed = true);
          },
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress != null
              ? () {
                  HapticService.heavy();
                  widget.onLongPress!();
                }
              : null,
          child: card,
        ),
      ),
    );
  }
}

/// A stat card with an eyebrow label, an animated count-up metric with dimmed
/// decimals/unit, and an optional trailing icon badge.
class CyraStatCard extends StatelessWidget {
  const CyraStatCard({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.icon,
    this.accent,
    this.animate = true,
    this.fractionDigits = 0,
    this.onTap,
    this.elevation = CyraElevation.e1,
  });

  /// Eyebrow label above the number.
  final String label;

  /// The numeric value to display (counts up from 0 when [animate]).
  final double value;
  final String? unit;
  final IconData? icon;
  final Color? accent;
  final bool animate;
  final int fractionDigits;
  final VoidCallback? onTap;
  final CyraElevation elevation;

  @override
  Widget build(BuildContext context) {
    final accentColor = accent ?? AppElevation.defaultGlow;
    final reduced = AppMotion.reduced(context);

    final Widget number = TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduced || !animate ? value : 0, end: value),
      duration: reduced || !animate ? Duration.zero : AppMotion.count,
      curve: AppMotion.emphasized,
      builder: (context, v, _) => DimmedFractionMetric.fromNumber(
        v,
        fractionDigits: fractionDigits,
        unit: unit != null ? ' $unit' : '',
        fontSize: 34,
        primaryWeight: FontWeight.w700,
        dimmedScale: 0.54,
      ),
    );

    return CyraCard(
      onTap: onTap,
      glow: accentColor,
      glowStrength: 0.65,
      elevation: elevation,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(label.toUpperCase(), style: AppType.eyebrow()),
              ),
              if (icon != null)
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.18),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(icon, size: 15, color: accentColor),
                ),
            ],
          ),
          const SizedBox(height: 10),
          number,
        ],
      ),
    );
  }
}
