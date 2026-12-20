import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_elevation.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_typography.dart';

enum CyraBadgeVariant { glow, outline, subtle, solid }

/// A cybernetic status badge / pill used for live indicators, personal bests,
/// competition tiers, and category tags.
///
/// Features:
/// - Optional pulsing live dot
/// - Specular rim border
/// - Tap feedback with haptics
class CyraBadge extends StatefulWidget {
  const CyraBadge({
    super.key,
    required this.label,
    this.icon,
    this.accent,
    this.variant = CyraBadgeVariant.subtle,
    this.isLive = false,
    this.onTap,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final Color? accent;
  final CyraBadgeVariant variant;
  final bool isLive;
  final VoidCallback? onTap;
  final bool compact;

  @override
  State<CyraBadge> createState() => _CyraBadgeState();
}

class _CyraBadgeState extends State<CyraBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _pressed = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnimation = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !widget.isLive) {
      _pulseController.stop();
      _pulseController.value = 1.0;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant CyraBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLive != oldWidget.isLive) {
      if (widget.isLive && !MediaQuery.disableAnimationsOf(context)) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
        _pulseController.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent ?? AppElevation.defaultGlow;
    final bool reduced = AppMotion.reduced(context);

    Color bg;
    Border? border;
    List<BoxShadow>? shadows;
    Color fg;

    switch (widget.variant) {
      case CyraBadgeVariant.glow:
        bg = accent.withValues(alpha: 0.16);
        border = Border.all(color: accent.withValues(alpha: 0.6), width: 1);
        shadows = [
          BoxShadow(
            color: accent.withValues(alpha: 0.35),
            blurRadius: 10,
            spreadRadius: -2,
          ),
        ];
        fg = accent;
        break;
      case CyraBadgeVariant.outline:
        bg = Colors.transparent;
        border = Border.all(color: accent.withValues(alpha: 0.45), width: 1);
        shadows = null;
        fg = accent;
        break;
      case CyraBadgeVariant.solid:
        bg = accent;
        border = null;
        shadows = [
          BoxShadow(
            color: accent.withValues(alpha: 0.4),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ];
        final isLightAccent =
            ThemeData.estimateBrightnessForColor(accent) == Brightness.light;
        fg = isLightAccent ? const Color(0xFF1C1C1E) : Colors.white;
        break;
      case CyraBadgeVariant.subtle:
        bg = accent.withValues(alpha: 0.10);
        border = Border.all(color: accent.withValues(alpha: 0.22), width: 1);
        shadows = null;
        fg = accent;
        break;
    }

    final verticalPad = widget.compact ? 3.0 : 5.0;
    final horizontalPad = widget.compact ? 8.0 : 12.0;

    Widget badgeContent = Container(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPad,
        vertical: verticalPad,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
        border: _focused && widget.onTap != null
            ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
            : border,
        boxShadow: shadows,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (widget.isLive) ...<Widget>[
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                final double opacity = reduced ? 1.0 : _pulseAnimation.value;
                return Container(
                  width: widget.compact ? 6 : 7,
                  height: widget.compact ? 6 : 7,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: opacity),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: opacity * 0.7),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                );
              },
            ),
          ] else if (widget.icon != null) ...<Widget>[
            Icon(widget.icon, size: widget.compact ? 12 : 14, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            widget.label.toUpperCase(),
            style: AppType.eyebrow(color: fg).copyWith(
              fontSize: widget.compact ? 10 : 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) {
      return Semantics(
        container: true,
        label: widget.label,
        liveRegion: widget.isLive,
        child: badgeContent,
      );
    }

    return Semantics(
      container: true,
      button: true,
      enabled: true,
      label: widget.label,
      liveRegion: widget.isLive,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              HapticService.selection();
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
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            HapticService.selection();
            widget.onTap!();
          },
          child: AnimatedScale(
            scale: _pressed ? 0.94 : 1.0,
            duration: AppMotion.adapt(context, AppMotion.micro),
            curve: AppMotion.standard,
            child: badgeContent,
          ),
        ),
      ),
    );
  }
}
