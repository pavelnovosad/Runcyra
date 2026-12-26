import 'package:flutter/material.dart';

/// Ensures keyboard-focused descendants inside a [Scrollable] scroll clear of
/// floating top or bottom chrome (such as translucent app bars, floating nav
/// docks, or extended FABs) to satisfy WCAG 2.2 SC 2.4.11 Focus Not Obscured.
class CyraFocusVisibilityScope extends StatefulWidget {
  const CyraFocusVisibilityScope({
    super.key,
    required this.child,
    this.topObscuredHeight = 0,
    this.bottomObscuredHeight = 0,
  });

  final Widget child;

  /// Height of floating chrome overlapping the top edge of [child].
  final double topObscuredHeight;

  /// Height of floating chrome overlapping the bottom edge of [child].
  final double bottomObscuredHeight;

  /// Reports dynamic pinned top-chrome height (e.g. from a pinned
  /// `CyraSliverNavigationBar`) to the nearest enclosing scope without
  /// triggering rebuilds.
  static void reportTopObscuredHeight(BuildContext context, double height) {
    final host = context
        .getInheritedWidgetOfExactType<_CyraFocusVisibilityHost>();
    host?.state._dynamicTopObscured = height < 0 ? 0 : height;
  }

  @override
  State<CyraFocusVisibilityScope> createState() =>
      _CyraFocusVisibilityScopeState();
}

class _CyraFocusVisibilityHost extends InheritedWidget {
  const _CyraFocusVisibilityHost({required this.state, required super.child});

  final _CyraFocusVisibilityScopeState state;

  @override
  bool updateShouldNotify(covariant _CyraFocusVisibilityHost oldWidget) =>
      false;
}

class _CyraFocusVisibilityScopeState extends State<CyraFocusVisibilityScope> {
  static const double _extraClearance = 8.0;
  double _dynamicTopObscured = 0.0;
  FocusNode? _lastScheduledNode;
  bool _adjustmentScheduled = false;

  double get _effectiveTopObscured =>
      widget.topObscuredHeight > _dynamicTopObscured
      ? widget.topObscuredHeight
      : _dynamicTopObscured;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() {
    if (_effectiveTopObscured <= 0 && widget.bottomObscuredHeight <= 0) {
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || identical(primary, _lastScheduledNode)) return;
    final focusContext = primary.context;
    if (focusContext == null) return;

    // Only react to focus nodes inside this scope's subtree.
    final scopeBox = context.findRenderObject();
    if (scopeBox is! RenderBox || !scopeBox.attached) return;
    bool isDescendant = false;
    focusContext.visitAncestorElements((element) {
      if (identical(element, context)) {
        isDescendant = true;
        return false;
      }
      return true;
    });
    if (!isDescendant) return;

    _lastScheduledNode = primary;
    if (_adjustmentScheduled) return;
    _adjustmentScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _adjustmentScheduled = false;
      if (!mounted) return;
      _ensureClearOfChrome(primary);
    });
  }

  void _ensureClearOfChrome(FocusNode node) {
    final focusContext = node.context;
    if (focusContext == null || !focusContext.mounted) return;
    final focusObject = focusContext.findRenderObject();
    final scopeObject = context.findRenderObject();
    if (focusObject is! RenderBox ||
        !focusObject.attached ||
        scopeObject is! RenderBox ||
        !scopeObject.attached) {
      return;
    }

    final scrollable = Scrollable.maybeOf(focusContext, axis: Axis.vertical);
    if (scrollable == null) return;
    final position = scrollable.position;
    if (!position.hasPixels || !position.hasContentDimensions) return;

    final focusTop = scopeObject
        .globalToLocal(focusObject.localToGlobal(Offset.zero))
        .dy;
    final focusBottom = focusTop + focusObject.size.height;
    final effectiveTop = _effectiveTopObscured;
    final safeTop = effectiveTop > 0 ? effectiveTop + _extraClearance : 0.0;
    final safeBottom =
        scopeObject.size.height -
        (widget.bottomObscuredHeight > 0
            ? widget.bottomObscuredHeight + _extraClearance
            : 0.0);

    double delta = 0.0;
    if (focusTop < safeTop) {
      delta = focusTop - safeTop;
    } else if (focusBottom > safeBottom) {
      delta = focusBottom - safeBottom;
    }
    if (delta.abs() < 1.0) return;

    final targetOffset = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((targetOffset - position.pixels).abs() >= 1.0) {
      position.jumpTo(targetOffset);
    }
  }

  @override
  Widget build(BuildContext context) =>
      _CyraFocusVisibilityHost(state: this, child: widget.child);
}
