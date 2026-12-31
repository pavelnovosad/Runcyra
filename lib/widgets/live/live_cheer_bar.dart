import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../models/live/live_runner_state.dart';
import '../../services/haptic_service.dart';
import '../../services/live/live_spectator_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../cyra/cyra_focusable_tap.dart';

/// Minimalist Apple-inspired live cheer reaction bar for spectators.
///
/// Features three tactile quick-reaction buttons:
/// - 👏 Tlesknout
/// - 🔥 Plyn!
/// - ⚡ Finišuj!
///
/// Triggers immediate haptic feedback and sends a real-time message to the runner's
/// device to buzz their phone/watch.
class LiveCheerBar extends StatefulWidget {
  final String runnerId;
  final String runnerName;
  final String senderId;
  final String senderName;
  final ValueChanged<LiveCheerType>? onCheerSent;

  const LiveCheerBar({
    super.key,
    required this.runnerId,
    required this.runnerName,
    this.senderId = 'current_user',
    this.senderName = 'Ty',
    this.onCheerSent,
  });

  @override
  State<LiveCheerBar> createState() => _LiveCheerBarState();
}

class _LiveCheerBarState extends State<LiveCheerBar>
    with TickerProviderStateMixin {
  final List<_FloatingParticle> _particles = [];
  final math.Random _random = math.Random();

  Future<void> _triggerCheer(LiveCheerType cheerType) async {
    // Dispatch real-time cheer via Spectator service before confirming
    final sent = await LiveSpectatorService.instance.sendCheer(
      runnerId: widget.runnerId,
      type: cheerType,
      senderId: widget.senderId,
      senderName: widget.senderName,
    );
    if (!mounted || !sent) return;

    HapticService.medium();

    // Spawn floating emoji particles
    for (int i = 0; i < 4; i++) {
      _spawnParticle(cheerType.emoji);
    }

    widget.onCheerSent?.call(cheerType);
  }

  void _spawnParticle(String emoji) {
    if (AppMotion.reduced(context)) return;
    final controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 900 + _random.nextInt(400)),
    );

    final startX = 60.0 + _random.nextDouble() * 200.0;
    final curveX = (_random.nextDouble() - 0.5) * 60.0;
    final opacityAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(controller);
    final particle = _FloatingParticle(
      emoji: emoji,
      startX: startX,
      curveX: curveX,
      scale: 0.8 + _random.nextDouble() * 0.5,
      controller: controller,
      opacityAnimation: opacityAnimation,
    );

    setState(() {
      _particles.add(particle);
    });

    controller.forward().then((_) {
      if (mounted) {
        setState(() {
          _particles.remove(particle);
        });
      }
      controller.dispose();
    });
  }

  @override
  void dispose() {
    for (final p in _particles) {
      p.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Floating emoji reaction bursts
        ..._particles.map((p) => _buildParticleWidget(p)),

        // Minimalist cheer bar
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5E5EA), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            children: [
              Expanded(
                child: _CheerButton(
                  emoji: '👏',
                  label: 'Tlesknout',
                  onTap: () => _triggerCheer(LiveCheerType.clap),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _CheerButton(
                  emoji: '🔥',
                  label: 'Plyn!',
                  accentColor: const Color(0xFFD9381E),
                  onTap: () => _triggerCheer(LiveCheerType.fire),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _CheerButton(
                  emoji: '⚡',
                  label: 'Sprint!'.tr(context),
                  accentColor: const Color(0xFFB45309),
                  onTap: () => _triggerCheer(LiveCheerType.lightning),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParticleWidget(_FloatingParticle p) {
    return Positioned(
      left: p.startX,
      bottom: 40,
      child: FadeTransition(
        opacity: p.opacityAnimation,
        child: AnimatedBuilder(
          animation: p.controller,
          child: RepaintBoundary(
            child: ExcludeSemantics(
              child: Text(p.emoji, style: const TextStyle(fontSize: 26)),
            ),
          ),
          builder: (context, child) {
            final progress = p.controller.value;
            final dx = math.sin(progress * math.pi) * p.curveX;
            final dy = -progress * 130.0;
            final scale = p.scale * (0.8 + (progress * 0.4));
            return Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.scale(scale: scale, child: child),
            );
          },
        ),
      ),
    );
  }
}

class _FloatingParticle {
  final String emoji;
  final double startX;
  final double curveX;
  final double scale;
  final AnimationController controller;
  final Animation<double> opacityAnimation;

  _FloatingParticle({
    required this.emoji,
    required this.startX,
    required this.curveX,
    required this.scale,
    required this.controller,
    required this.opacityAnimation,
  });
}

class _CheerButton extends StatefulWidget {
  final String emoji;
  final String label;
  final Color? accentColor;
  final VoidCallback onTap;

  const _CheerButton({
    required this.emoji,
    required this.label,
    this.accentColor,
    required this.onTap,
  });

  @override
  State<_CheerButton> createState() => _CheerButtonState();
}

class _CheerButtonState extends State<_CheerButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor;
    const containerBg = Color(0xFFF2F2F7);
    final fgColor = accent != null
        ? AppTheme.ensureContrastOnTint(
            accent,
            accent,
            containerBg,
            alpha: 0.12,
            minRatio: 4.5,
          )
        : const Color(0xFF1C1C1E);
    final borderColor = accent != null
        ? AppTheme.ensureContrast(accent, containerBg, minRatio: 3.0)
        : const Color(0xFF76767A);
    return CyraFocusableTap(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: AppMotion.applePress,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: accent != null
                ? accent.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 0.8),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Text(widget.emoji, style: const TextStyle(fontSize: 16)),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
