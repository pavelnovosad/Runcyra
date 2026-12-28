import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'cyra_focusable_tap.dart';
import 'cyra_route_title.dart';
import 'modal_semantics_scope.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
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

  /// Opens the context menu overlay anchored to [targetKey] without wrapping
  /// an already-interactive control in a second `button` role or Tab stop.
  static void show(
    BuildContext context, {
    required GlobalKey targetKey,
    required List<CyraContextMenuAction> actions,
    required Widget preview,
  }) {
    if (actions.isEmpty) return;
    HapticService.medium();
    final renderBox =
        targetKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final targetOffset = renderBox.localToGlobal(Offset.zero);
    final targetSize = renderBox.size;

    Navigator.of(context).push(
      cyraTransitionPageRoute<void>(
        routeName: '/context_menu',
        title: 'Actions',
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
            actions: actions,
            preview: preview,
            animation: animation,
          );
        },
      ),
    );
  }

  @override
  State<CyraContextMenu> createState() => _CyraContextMenuState();
}

class _CyraContextMenuState extends State<CyraContextMenu> {
  final GlobalKey _childKey = GlobalKey();
  bool _isFocused = false;

  void _showContextMenu() {
    CyraContextMenu.show(
      context,
      targetKey: _childKey,
      actions: widget.actions,
      preview: widget.preview ?? widget.child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasActions = widget.actions.isNotEmpty;
    assert(() {
      if (hasActions && CyraInteractiveAncestorScope.hasAncestor(context)) {
        throw FlutterError(
          'Nested CyraContextMenu detected inside an ancestor '
          'CyraFocusableTap, interactive CyraCard, or TopLitSurface(onTap:). '
          'Attach CyraContextMenu.show(...) to onLongPress instead.',
        );
      }
      return true;
    }());
    return Semantics(
      onLongPress: hasActions ? _showContextMenu : null,
      customSemanticsActions: hasActions
          ? <CustomSemanticsAction, VoidCallback>{
              CustomSemanticsAction(label: 'Show actions'.tr()):
                  _showContextMenu,
            }
          : null,
      child: FocusableActionDetector(
        enabled: hasActions,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.contextMenu):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.f10, shift: true):
              SecondaryActionIntent(),
          SingleActivator(LogicalKeyboardKey.enter, alt: true):
              SecondaryActionIntent(),
        },
        actions: hasActions
            ? <Type, Action<Intent>>{
                SecondaryActionIntent: CallbackAction<SecondaryActionIntent>(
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
                      // Target Preview (gently scaled up, isolated from pointer, focus & semantics)
                      Positioned(
                        left: targetOffset.dx,
                        top: targetOffset.dy.clamp(
                          safeTop + 8.0,
                          screenSize.height - targetSize.height - safeBottom,
                        ),
                        width: targetSize.width,
                        height: targetSize.height,
                        child: IgnorePointer(
                          child: ExcludeFocus(
                            child: ExcludeSemantics(
                              child: Transform.scale(
                                scale: 1.0 + (0.03 * curved.value),
                                alignment: Alignment.center,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: preview,
                                ),
                              ),
                            ),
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
                                            _CyraContextMenuActionRow(
                                              action: action,
                                              itemColor: itemColor,
                                              autofocus: index == 0,
                                              onActivate: () {
                                                HapticService.selection();
                                                Navigator.of(context).pop();
                                                action.onTap();
                                              },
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

class _CyraContextMenuActionRow extends StatefulWidget {
  const _CyraContextMenuActionRow({
    required this.action,
    required this.itemColor,
    required this.onActivate,
    this.autofocus = false,
  });

  final CyraContextMenuAction action;
  final Color itemColor;
  final VoidCallback onActivate;
  final bool autofocus;

  @override
  State<_CyraContextMenuActionRow> createState() =>
      _CyraContextMenuActionRowState();
}

class _CyraContextMenuActionRowState extends State<_CyraContextMenuActionRow> {
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'CyraContextMenuActionRow',
  );
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = _focused ? Colors.white : widget.itemColor;
    final bg = _focused ? const Color(0xFF0055CC) : Colors.transparent;

    return Semantics(
      button: true,
      container: true,
      label: widget.action.label,
      child: Material(
        color: bg,
        child: InkWell(
          focusNode: _focusNode,
          autofocus: widget.autofocus,
          onFocusChange: (focused) {
            if (_focused != focused) setState(() => _focused = focused);
          },
          focusColor: const Color(0xFF0055CC),
          onTap: widget.onActivate,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 48.0),
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 10.0,
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.action.label,
                      maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.3
                          ? 2
                          : 1,
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w400,
                        color: fg,
                        letterSpacing: -0.2,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.action.trailing != null)
                    widget.action.trailing!
                  else if (widget.action.icon != null)
                    Icon(widget.action.icon, size: 20.0, color: fg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
