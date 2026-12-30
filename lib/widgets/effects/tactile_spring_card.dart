import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../cyra/cyra_focusable_tap.dart';

class TactileSpringCard extends StatefulWidget {
  const TactileSpringCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = 24.0,
    this.glowColor = const Color(0xFF00D1FA),
    this.enableHaptics = true,
    this.pressedScale = 0.965,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final Color glowColor;
  final bool enableHaptics;
  final double pressedScale;

  @override
  State<TactileSpringCard> createState() => _TactileSpringCardState();
}

class _TactileSpringCardState extends State<TactileSpringCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _glowAnimation;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 160),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: widget.pressedScale)
        .animate(
          CurvedAnimation(
            parent: _pressController,
            curve: Curves.easeInOutQuad,
            reverseCurve: Curves.easeOutBack,
          ),
        );

    _glowAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _pressController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (widget.enableHaptics) {
      HapticService.light();
    }
    if (AppMotion.reduced(context)) return;
    _pressController.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (AppMotion.reduced(context)) {
      _pressController.value = 0.0;
    } else {
      _pressController.reverse();
    }
    widget.onTap?.call();
  }

  void _handleTapCancel() {
    if (AppMotion.reduced(context)) {
      _pressController.value = 0.0;
    } else {
      _pressController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isInteractive =
        widget.onTap != null || widget.onLongPress != null;

    final animatedBody = AnimatedBuilder(
      animation: _pressController,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: _focused && isInteractive
                  ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
                  : null,
              boxShadow: _glowAnimation.value > 0.01
                  ? [
                      BoxShadow(
                        color: widget.glowColor.withValues(
                          alpha: 0.28 * _glowAnimation.value,
                        ),
                        blurRadius: 18 * _glowAnimation.value,
                        spreadRadius: 1 * _glowAnimation.value,
                      ),
                    ]
                  : const [],
            ),
            child: child,
          ),
        );
      },
      child: RepaintBoundary(child: widget.child),
    );

    if (!isInteractive) {
      return animatedBody;
    }

    return Semantics(
      button: isInteractive,
      container: true,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.contextMenu):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.f10, shift: true):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.enter, alt: true):
              SecondaryActionIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              if (widget.onTap != null) {
                if (widget.enableHaptics) {
                  HapticService.light();
                }
                widget.onTap!();
              } else if (widget.onLongPress != null) {
                if (widget.enableHaptics) {
                  HapticService.medium();
                }
                widget.onLongPress!();
              }
              return null;
            },
          ),
          SecondaryActionIntent: CallbackAction<SecondaryActionIntent>(
            onInvoke: (_) {
              if (widget.onLongPress != null) {
                if (widget.enableHaptics) {
                  HapticService.medium();
                }
                widget.onLongPress!();
              }
              return null;
            },
          ),
        },
        child: GestureDetector(
          excludeFromSemantics: true,
          onTapDown: _handleTapDown,
          onTapUp: _handleTapUp,
          onTapCancel: _handleTapCancel,
          onLongPress: widget.onLongPress != null
              ? () {
                  if (widget.enableHaptics) {
                    HapticService.medium();
                  }
                  widget.onLongPress?.call();
                }
              : null,
          behavior: HitTestBehavior.opaque,
          child: animatedBody,
        ),
      ),
    );
  }
}
