import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Describes a single discrete interactive target inside an
/// [AccessibleSpatialPickerScope].
class AccessibleSpatialTarget {
  const AccessibleSpatialTarget({
    required this.id,
    required this.label,
    required this.bounds,
    required this.onSelect,
    this.value,
    this.selected = false,
  });

  /// Stable identifier for focus-node lifecycle tracking.
  final String id;

  /// Accessible button label announced by screen readers.
  final String label;

  /// Optional current value/status text announced alongside [label].
  final String? value;

  /// Whether this discrete target is currently selected.
  final bool selected;

  /// Normalized canvas bounds in `0.0..1.0` coordinates relative to the
  /// picker's rendered size.
  final Rect bounds;

  /// Invoked on screen-reader tap or keyboard Enter/Space activation.
  final VoidCallback onSelect;
}

/// Reusable keyboard & screen-reader wrapper for discrete 2D spatial pickers
/// rendered with `CustomPaint` (tactile maps, grids, sector dials, quadrants).
///
/// Keeps pointer hit-testing on the underlying [child] (`GestureDetector` +
/// `CustomPaint`) completely untouched via [IgnorePointer], while exposing
/// individually focusable `Semantics(button: true, selected: ..., onTap: ...)`
/// nodes aligned to each target's normalized canvas coordinates.
class AccessibleSpatialPickerScope extends StatefulWidget {
  const AccessibleSpatialPickerScope({
    super.key,
    required this.label,
    required this.targets,
    required this.child,
    this.borderRadius = 14,
  });

  final String label;
  final List<AccessibleSpatialTarget> targets;
  final double borderRadius;
  final Widget child;

  @override
  State<AccessibleSpatialPickerScope> createState() =>
      _AccessibleSpatialPickerScopeState();
}

class _AccessibleSpatialPickerScopeState
    extends State<AccessibleSpatialPickerScope> {
  final Map<String, FocusNode> _focusNodes = <String, FocusNode>{};
  String? _focusedId;

  @override
  void initState() {
    super.initState();
    _syncFocusNodes();
  }

  @override
  void didUpdateWidget(covariant AccessibleSpatialPickerScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncFocusNodes();
  }

  void _syncFocusNodes() {
    final activeIds = widget.targets.map((t) => t.id).toSet();
    final staleIds = _focusNodes.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _focusNodes.remove(id)?.dispose();
      if (_focusedId == id) {
        _focusedId = null;
      }
    }
    for (final target in widget.targets) {
      _focusNodes.putIfAbsent(
        target.id,
        () => FocusNode(debugLabel: 'spatial-target-${target.id}'),
      );
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _focusNodes.clear();
    super.dispose();
  }

  void _moveFocus(int currentIndex, int delta) {
    if (widget.targets.isEmpty) return;
    final nextIndex =
        (currentIndex + delta + widget.targets.length) % widget.targets.length;
    final nextId = widget.targets[nextIndex].id;
    _focusNodes[nextId]?.requestFocus();
  }

  Rect _normalizedRect(Rect raw) {
    final left = raw.left.clamp(0.0, 0.99);
    final top = raw.top.clamp(0.0, 0.99);
    final right = raw.right.clamp(left + 0.01, 1.0);
    final bottom = raw.bottom.clamp(top + 0.01, 1.0);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.label,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            ExcludeSemantics(child: widget.child),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final height = constraints.maxHeight;
                  if (!width.isFinite ||
                      !height.isFinite ||
                      width <= 0 ||
                      height <= 0) {
                    return const SizedBox.shrink();
                  }
                  return Stack(
                    children: [
                      for (int i = 0; i < widget.targets.length; i++)
                        _buildTargetNode(
                          index: i,
                          target: widget.targets[i],
                          canvasWidth: width,
                          canvasHeight: height,
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTargetNode({
    required int index,
    required AccessibleSpatialTarget target,
    required double canvasWidth,
    required double canvasHeight,
  }) {
    final rect = _normalizedRect(target.bounds);
    final left = rect.left * canvasWidth;
    final top = rect.top * canvasHeight;
    final width = (rect.width * canvasWidth).clamp(1.0, canvasWidth);
    final height = (rect.height * canvasHeight).clamp(1.0, canvasHeight);
    final node = _focusNodes[target.id]!;
    final isFocused = _focusedId == target.id;

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.arrowLeft):
              _SpatialMoveIntent.prev(),
          SingleActivator(LogicalKeyboardKey.arrowUp):
              _SpatialMoveIntent.prev(),
          SingleActivator(LogicalKeyboardKey.arrowRight):
              _SpatialMoveIntent.next(),
          SingleActivator(LogicalKeyboardKey.arrowDown):
              _SpatialMoveIntent.next(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                target.onSelect();
                return null;
              },
            ),
            _SpatialMoveIntent: CallbackAction<_SpatialMoveIntent>(
              onInvoke: (intent) {
                _moveFocus(index, intent.delta);
                return null;
              },
            ),
          },
          child: Focus(
            focusNode: node,
            onFocusChange: (focused) {
              if (!mounted) return;
              if (focused && _focusedId != target.id) {
                setState(() => _focusedId = target.id);
              } else if (!focused && _focusedId == target.id) {
                setState(() => _focusedId = null);
              }
            },
            child: Semantics(
              button: true,
              selected: target.selected,
              label: target.label,
              value: target.value,
              onTap: target.onSelect,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: isFocused
                        ? Border.all(color: AppTheme.focusRingColor, width: 2.5)
                        : null,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpatialMoveIntent extends Intent {
  const _SpatialMoveIntent._(this.delta);
  const _SpatialMoveIntent.prev() : this._(-1);
  const _SpatialMoveIntent.next() : this._(1);

  final int delta;
}
