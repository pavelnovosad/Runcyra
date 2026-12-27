import 'package:flutter/material.dart';
import 'cyra_disclosure_toggle.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';

class _ExpandSheetIntent extends Intent {
  const _ExpandSheetIntent();
}

class _CollapseSheetIntent extends Intent {
  const _CollapseSheetIntent();
}

class _CloseSheetIntent extends Intent {
  const _CloseSheetIntent();
}

/// Accessible drop-in replacement for [DraggableScrollableSheet] that provides
/// single-pointer tap controls (expand/collapse + optional close) and keyboard
/// shortcuts (`PageUp` expand, `PageDown` collapse, `Escape` close) to satisfy
/// WCAG 2.2 SC 2.5.7 (Dragging Movements) and SC 2.1.1 (Keyboard).
class AccessibleDraggableSheet extends StatefulWidget {
  const AccessibleDraggableSheet({
    super.key,
    this.initialChildSize = 0.5,
    this.minChildSize = 0.25,
    this.maxChildSize = 1.0,
    this.expand = true,
    this.snap = false,
    this.snapSizes,
    this.snapAnimationDuration,
    this.controller,
    this.shouldCloseOnMinExtent = true,
    this.showControls = true,
    this.showCloseButton = true,
    required this.builder,
  });

  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;
  final bool expand;
  final bool snap;
  final List<double>? snapSizes;
  final Duration? snapAnimationDuration;
  final DraggableScrollableController? controller;
  final bool shouldCloseOnMinExtent;
  final bool showControls;
  final bool showCloseButton;
  final ScrollableWidgetBuilder builder;

  @override
  State<AccessibleDraggableSheet> createState() =>
      _AccessibleDraggableSheetState();
}

class _AccessibleDraggableSheetState extends State<AccessibleDraggableSheet> {
  DraggableScrollableController? _ownedController;
  bool _isExpanded = false;

  DraggableScrollableController get _effectiveController =>
      widget.controller ?? _ownedController!;

  double get _expandThreshold =>
      (widget.initialChildSize + widget.maxChildSize) / 2;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = DraggableScrollableController();
    }
    _effectiveController.addListener(_syncExpandedState);
  }

  @override
  void didUpdateWidget(covariant AccessibleDraggableSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final oldController = oldWidget.controller ?? _ownedController;
      oldController?.removeListener(_syncExpandedState);
      if (widget.controller == null) {
        _ownedController ??= DraggableScrollableController();
      } else {
        _ownedController?.dispose();
        _ownedController = null;
      }
      _effectiveController.addListener(_syncExpandedState);
      _syncExpandedState();
    }
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_syncExpandedState);
    _ownedController?.dispose();
    super.dispose();
  }

  void _syncExpandedState() {
    if (!mounted || !_effectiveController.isAttached) return;
    final expanded = _effectiveController.size >= _expandThreshold;
    if (expanded != _isExpanded) {
      setState(() => _isExpanded = expanded);
    }
  }

  void _animateToSize(double target) {
    if (!_effectiveController.isAttached) return;
    final clamped = target.clamp(widget.minChildSize, widget.maxChildSize);
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) {
      _effectiveController.jumpTo(clamped);
    } else {
      _effectiveController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
    final expanded = clamped >= _expandThreshold;
    if (mounted && expanded != _isExpanded) {
      setState(() => _isExpanded = expanded);
    }
  }

  void _toggleExpand() {
    final target = _isExpanded ? widget.initialChildSize : widget.maxChildSize;
    _animateToSize(target);
  }

  void _collapse() {
    final target = _isExpanded || widget.shouldCloseOnMinExtent
        ? widget.initialChildSize
        : widget.minChildSize;
    _animateToSize(target);
  }

  void _expand() {
    _animateToSize(widget.maxChildSize);
  }

  void _close() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final canResize = widget.maxChildSize > widget.minChildSize;
    final showPill =
        widget.showControls && (canResize || widget.showCloseButton);

    return Focus(
      debugLabel: 'AccessibleDraggableSheet',
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.pageUp): _ExpandSheetIntent(),
          SingleActivator(LogicalKeyboardKey.pageDown): _CollapseSheetIntent(),
          SingleActivator(LogicalKeyboardKey.escape): _CloseSheetIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _ExpandSheetIntent: CallbackAction<_ExpandSheetIntent>(
              onInvoke: (_) {
                _expand();
                return null;
              },
            ),
            _CollapseSheetIntent: CallbackAction<_CollapseSheetIntent>(
              onInvoke: (_) {
                _collapse();
                return null;
              },
            ),
            _CloseSheetIntent: CallbackAction<_CloseSheetIntent>(
              onInvoke: (_) {
                _close();
                return null;
              },
            ),
          },
          child: DraggableScrollableSheet(
            initialChildSize: widget.initialChildSize,
            minChildSize: widget.minChildSize,
            maxChildSize: widget.maxChildSize,
            expand: widget.expand,
            snap: widget.snap,
            snapSizes: widget.snapSizes,
            snapAnimationDuration: widget.snapAnimationDuration,
            controller: _effectiveController,
            shouldCloseOnMinExtent: widget.shouldCloseOnMinExtent,
            builder: (context, scrollController) {
              if (!showPill) {
                return widget.builder(context, scrollController);
              }
              return Column(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                      child: Material(
                        color: const Color(0xE61C1C1E),
                        elevation: 2,
                        borderRadius: BorderRadius.circular(999),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canResize)
                              CyraDisclosureToggle(
                                isExpanded: _isExpanded,
                                child: IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: 44,
                                    minHeight: 44,
                                  ),
                                  iconSize: 20,
                                  color: Colors.white,
                                  tooltip: _isExpanded
                                      ? 'Collapse sheet'.tr(context)
                                      : 'Expand sheet'.tr(context),
                                  icon: Icon(
                                    _isExpanded
                                        ? Icons.unfold_less_rounded
                                        : Icons.unfold_more_rounded,
                                  ),
                                  onPressed: _toggleExpand,
                                ),
                              ),
                            if (widget.showCloseButton)
                              IconButton(
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                iconSize: 20,
                                color: Colors.white,
                                tooltip: 'Close sheet'.tr(context),
                                icon: const Icon(Icons.close_rounded),
                                onPressed: _close,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: widget.builder(context, scrollController)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
