import 'dart:ui';
import 'package:flutter/material.dart';

import 'modal_semantics_scope.dart';
import 'package:flutter/services.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

/// An action item within a [CyraContextMenu].
class CyraContextMenuAction {
  const CyraContextMenuAction({
    required this.label,
    this.icon,
    required this.onTap,
    this.isDestructive = false,
    this.trailing,
  });

  /// Action title text.
  final String label;

  /// Optional trailing or leading icon.
  final IconData? icon;

  /// Callback when pressed.
  final VoidCallback onTap;

  /// Whether this action represents a destructive operation (rendered in system red).
  final bool isDestructive;

  /// Optional trailing accessory.
  final Widget? trailing;
}

/// An Apple iOS-style Haptic Context Menu that reveals a preview and glass action menu
/// on long press.
class CyraContextMenu extends StatefulWidget {
  const CyraContextMenu({
    super.key,
    required this.child,
    required this.actions,
    this.preview,
  });

  /// The widget that triggers the context menu on long press.
  final Widget child;

  /// List of quick actions revealed in the menu.
  final List<CyraContextMenuAction> actions;

  /// Optional custom preview widget shown in the highlighted state.
  final Widget? preview;

  @override
  State<CyraContextMenu> createState() => _CyraContextMenuState();
}

class _CyraContextMenuState extends State<CyraContextMenu> {
  final GlobalKey _childKey = GlobalKey();
  bool _isFocused = false;

  void _showContextMenu() {
    HapticService.medium();
    final renderBox =
        _childKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final targetOffset = renderBox.localToGlobal(Offset.zero);
    final targetSize = renderBox.size;

    Navigator.of(context).push(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/context_menu'),
        opaque: false,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(
          context,
        ).modalBarrierDismissLabel,
        barrierColor: Colors.black.withValues(alpha: 0.30),
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (context, animation, secondaryAnimation) {
          return _CyraContextMenuOverlay(
            targetOffset: targetOffset,
            targetSize: targetSize,
            actions: widget.actions,
            preview: widget.preview ?? widget.child,
            animation: animation,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasActions = widget.actions.isNotEmpty;
    return Semantics(
      button: hasActions,
      child: FocusableActionDetector(
        enabled: hasActions,
        actions: hasActions
            ? <Type, Action<Intent>>{
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) {
                    _showContextMenu();
                    return null;
                  },
                ),
              }
            : const <Type, Action<Intent>>{},
        onShowFocusHighlight: (focused) {
          if (_isFocused != focused && mounted) {
            setState(() => _isFocused = focused);
          }
        },
        child: GestureDetector(
          key: _childKey,
          onLongPress: hasActions ? _showContextMenu : null,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.0),
              border: _isFocused
                  ? Border.all(color: AppTheme.accessibleBlue, width: 2.0)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _CyraContextMenuOverlay extends StatelessWidget {
  const _CyraContextMenuOverlay({
    required this.targetOffset,
    required this.targetSize,
    required this.actions,
    required this.preview,
    required this.animation,
  });

  final Offset targetOffset;
  final Size targetSize;
  final List<CyraContextMenuAction> actions;
  final Widget preview;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.appleSheet,
      reverseCurve: Curves.easeOut,
    );

    // Determine whether to place menu below or above preview
    final spaceBelow =
        screenSize.height - (targetOffset.dy + targetSize.height) - safeBottom;
    final menuHeight = actions.length * 48.0;
    final placeBelow =
        spaceBelow >= menuHeight + 16.0 || targetOffset.dy < 200.0;

    return ModalSemanticsScope(
      label: 'Context menu',
      child: FocusScope(
        autofocus: true,
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: AnimatedBuilder(
              animation: curved,
              builder: (context, _) {
                return BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 16.0 * curved.value,
                    sigmaY: 16.0 * curved.value,
                  ),
                  child: Stack(
                    children: <Widget>[
                      // Target Preview (gently scaled up)
                      Positioned(
                        left: targetOffset.dx,
                        top: targetOffset.dy.clamp(
                          safeTop + 8.0,
                          screenSize.height - targetSize.height - safeBottom,
                        ),
                        width: targetSize.width,
                        height: targetSize.height,
                        child: Transform.scale(
                          scale: 1.0 + (0.03 * curved.value),
                          alignment: Alignment.center,
                          child: Material(
                            type: MaterialType.transparency,
                            child: preview,
                          ),
                        ),
                      ),

                      // Glass Context Menu Container
                      Positioned(
                        left: (targetOffset.dx + targetSize.width / 2 - 125.0)
                            .clamp(16.0, screenSize.width - 266.0),
                        top: placeBelow
                            ? (targetOffset.dy + targetSize.height + 12.0)
                            : (targetOffset.dy - menuHeight - 12.0),
                        width: 250.0,
                        child: Opacity(
                          opacity: curved.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: 0.88 + (0.12 * curved.value),
                            alignment: placeBelow
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14.0),
                              child: Material(
                                color: Colors.transparent,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.96),
                                    borderRadius: BorderRadius.circular(14.0),
                                    border: Border.all(
                                      color: Colors.black.withValues(
                                        alpha: 0.08,
                                      ),
                                      width: 0.6,
                                    ),
                                    boxShadow: const <BoxShadow>[
                                      BoxShadow(
                                        color: Color(0x1F000000),
                                        blurRadius: 24,
                                        offset: Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: List<Widget>.generate(
                                      actions.length,
                                      (index) {
                                        final action = actions[index];
                                        final isDestructive =
                                            action.isDestructive;
                                        final itemColor = isDestructive
                                            ? const Color(0xFFB91C1C)
                                            : const Color(0xFF1C1C1E);

                                        return Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Semantics(
                                              button: true,
                                              label: action.label,
                                              child: InkWell(
                                                focusColor: const Color(
                                                  0xFF0055CC,
                                                ).withValues(alpha: 0.80),
                                                onTap: () {
                                                  HapticService.selection();
                                                  Navigator.of(context).pop();
                                                  action.onTap();
                                                },
                                                child: Container(
                                                  constraints:
                                                      const BoxConstraints(
                                                        minHeight: 48.0,
                                                      ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16.0,
                                                        vertical: 10.0,
                                                      ),
                                                  alignment: Alignment.center,
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: <Widget>[
                                                      Expanded(
                                                        child: Text(
                                                          action.label,
                                                          maxLines:
                                                              MediaQuery.textScalerOf(
                                                                    context,
                                                                  ).scale(1) >
                                                                  1.3
                                                              ? 2
                                                              : 1,
                                                          style: TextStyle(
                                                            fontSize: 16.0,
                                                            fontWeight:
                                                                FontWeight.w400,
                                                            color: itemColor,
                                                            letterSpacing: -0.2,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      if (action.trailing !=
                                                          null)
                                                        action.trailing!
                                                      else if (action.icon !=
                                                          null)
                                                        Icon(
                                                          action.icon,
                                                          size: 20.0,
                                                          color: itemColor,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            if (index < actions.length - 1)
                                              Container(
                                                height: 0.5,
                                                color: Colors.black.withValues(
                                                  alpha: 0.08,
                                                ),
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
