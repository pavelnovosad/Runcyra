import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../services/haptic_service.dart';
import '../theme/app_motion.dart';
import 'cyra/iconly_icons.dart';

class AppShellDestination {
  const AppShellDestination({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.accent,
    required this.background,
    this.iconlyGlyph,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Color accent;
  final Color background;
  final IconlyGlyph? iconlyGlyph;
}

/// Floating frosted obsidian dock inspired by Juice Lab's VitalSync & Apple HIG.
///
/// Features a `1px` top-lit specular hairline, neutral accessible label tones,
/// calm active pill fill, and smooth Iconly Pro stateful morphing (`Light` ->
/// `Bulk`) when [AppShellDestination.iconlyGlyph] is provided.
class AppShellNavigationBar extends StatefulWidget {
  const AppShellNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.destinations,
    this.compact = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<AppShellDestination> destinations;
  final bool compact;

  @override
  State<AppShellNavigationBar> createState() => _AppShellNavigationBarState();
}

class _AppShellNavigationBarState extends State<AppShellNavigationBar> {
  int get _safeIndex =>
      widget.currentIndex.clamp(0, widget.destinations.length - 1);

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final destinations = widget.destinations;
    final currentIndex = _safeIndex;

    return Semantics(
      role: SemanticsRole.navigation,
      container: true,
      label: 'Primary navigation',
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          4,
          12,
          bottomInset > 0 ? bottomInset : 10,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.08),
              width: 0.8,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              width: double.infinity,
              color: Colors.white.withValues(alpha: 0.94),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final count = destinations.isEmpty ? 1 : destinations.length;
                  final itemWidth = constraints.maxWidth / count;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: AppMotion.adapt(
                          context,
                          const Duration(milliseconds: 240),
                        ),
                        curve: AppMotion.emphasizedDecelerate,
                        left: currentIndex * itemWidth + 2,
                        top: 0,
                        bottom: 0,
                        width: (itemWidth - 4).clamp(0.0, double.infinity),
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0x10111111),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: List<Widget>.generate(destinations.length, (
                          index,
                        ) {
                          final destination = destinations[index];
                          final active = index == currentIndex;
                          return Expanded(
                            child: _ShellNavItem(
                              destination: destination,
                              active: active,
                              compact: widget.compact,
                              onTap: () => widget.onTap(index),
                            ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellNavItem extends StatefulWidget {
  const _ShellNavItem({
    required this.destination,
    required this.active,
    required this.compact,
    required this.onTap,
  });

  final AppShellDestination destination;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_ShellNavItem> createState() => _ShellNavItemState();
}

class _ShellNavItemState extends State<_ShellNavItem> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final labelStyle =
        (Theme.of(context).textTheme.labelMedium ?? const TextStyle()).copyWith(
          color: widget.active
              ? const Color(0xFF111111)
              : const Color(0xFF48484A),
          fontWeight: widget.active ? FontWeight.w700 : FontWeight.w500,
          fontSize: 10.5,
          letterSpacing: -0.1,
        );

    // The primary navigation was a bare GestureDetector, so a screen reader
    // announced only the bare label — not that it is a tab, not which one is
    // selected, and not how many there are. It is the first control anyone
    // using TalkBack or VoiceOver meets.
    return Semantics(
      container: true,
      button: true,
      selected: widget.active,
      label: widget.destination.label,
      onTap: _activate,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: ExcludeSemantics(child: _buildButton(context, labelStyle)),
      ),
    );
  }

  /// Activation from assistive technology.
  ///
  /// The semantic tap goes straight to this node, bypassing the GestureDetector
  /// below, so the haptic a sighted tap gets has to be fired here too —
  /// otherwise the one user who cannot see the press animation is also the only
  /// one who gets no confirmation that the tab registered.
  void _activate() {
    HapticService.selection();
    widget.onTap();
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  Widget _buildButton(BuildContext context, TextStyle labelStyle) {
    const inactiveTone = Color(0xFF48484A);
    const activeTone = Color(0xFF111111);
    final iconColor = widget.active ? activeTone : inactiveTone;
    final glyph = widget.destination.iconlyGlyph;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: GestureDetector(
        onTapDown: (_) {
          _setPressed(true);
          HapticService.light();
        },
        onTapUp: (_) {
          _setPressed(false);
          _activate();
        },
        onTapCancel: () => _setPressed(false),
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: AnimatedScale(
            scale: _pressed ? 0.94 : 1.0,
            duration: AppMotion.adapt(
              context,
              const Duration(milliseconds: 100),
            ),
            curve: AppMotion.applePress,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.textScalerOf(context).scale(1.0) > 1.25
                    ? 2
                    : 6,
                vertical: 5,
              ),
              decoration: _focused
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFF007AFF),
                        width: 2.0,
                      ),
                    )
                  : null,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (glyph != null)
                    IconlyStatefulIcon(
                      glyph: glyph,
                      active: widget.active,
                      inactiveStyle: IconlyStyle.light,
                      activeStyle: IconlyStyle.bulk,
                      size: 22,
                      color: activeTone,
                      inactiveColor: inactiveTone,
                    )
                  else
                    Icon(
                      widget.active
                          ? widget.destination.activeIcon
                          : widget.destination.icon,
                      color: iconColor,
                      size: 22,
                    ),
                  const SizedBox(height: 3),
                  Text(
                    widget.destination.label,
                    maxLines: 2,
                    softWrap: true,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: labelStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
