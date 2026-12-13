import 'package:flutter/material.dart';

import '../services/haptic_service.dart';
import '../theme/app_motion.dart';
import 'cyra/cyra_focusable_tap.dart';

class AppModeIcon extends StatelessWidget {
  const AppModeIcon({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.active,
    required this.accent,
    required this.background,
    this.size = 26,
  });

  final IconData icon;
  final IconData activeIcon;
  final bool active;
  final Color accent;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 28,
      child: Center(
        child: Icon(
          active ? activeIcon : icon,
          color: active ? accent : const Color(0xFF8E8E93),
          size: size,
        ),
      ),
    );
  }
}

class PremiumIconBadge extends StatelessWidget {
  const PremiumIconBadge({
    super.key,
    required this.icon,
    required this.accent,
    this.background,
    this.size = 42,
    this.iconSize = 20,
    this.active = true,
  });

  final IconData icon;
  final Color accent;
  final Color? background;
  final double size;
  final double iconSize;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final Color base = background ?? Colors.white;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            active
                ? Color.lerp(accent, Colors.white, 0.22) ?? accent
                : base.withValues(alpha: 0.98),
            active ? accent : Color.lerp(base, accent, 0.12) ?? base,
          ],
        ),
        border: Border.all(
          color: active
              ? Colors.white.withValues(alpha: 0.24)
              : accent.withValues(alpha: 0.16),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accent.withValues(alpha: active ? 0.2 : 0.08),
            blurRadius: active ? 18 : 10,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: 6,
            left: 8,
            right: 8,
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: active ? 0.36 : 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Center(
            child: Icon(
              icon,
              size: iconSize,
              color: active ? Colors.white : accent,
            ),
          ),
        ],
      ),
    );
  }
}

class PremiumIconButton extends StatefulWidget {
  const PremiumIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.accent,
    this.tooltip,
    this.background,
    this.active = true,
    this.size = 44,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final Color accent;
  final String? tooltip;
  final Color? background;
  final bool active;
  final double size;
  final double iconSize;

  @override
  State<PremiumIconButton> createState() => _PremiumIconButtonState();
}

class _PremiumIconButtonState extends State<PremiumIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveSize = widget.size < 44 ? 44.0 : widget.size;
    final button = CyraFocusableTap(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticService.light();
        setState(() => _pressed = true);
      },
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: AppMotion.adapt(context, AppMotion.micro),
        curve: AppMotion.applePress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: effectiveSize,
            minHeight: effectiveSize,
          ),
          child: PremiumIconBadge(
            icon: widget.icon,
            accent: widget.accent,
            background: widget.background,
            active: widget.active,
            size: effectiveSize,
            iconSize: widget.iconSize,
          ),
        ),
      ),
    );

    if (widget.tooltip == null || widget.tooltip!.isEmpty) {
      return button;
    }

    return Tooltip(message: widget.tooltip!, child: button);
  }
}
