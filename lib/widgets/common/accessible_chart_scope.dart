import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Reusable keyboard & screen-reader wrapper for interactive charts.
///
/// Provides:
/// - [FocusableActionDetector] with `ArrowLeft`/`ArrowRight`/`Home`/`End`/
///   `Enter`/`Space`/`Escape` navigation across [itemCount] data points.
/// - Visible WCAG 2.2 focus ring using [AppTheme.focusRingColor].
/// - Slider semantics with synchronized `value`, `increasedValue`, and
///   `decreasedValue` annotations whenever `onIncrease`/`onDecrease` are set.
/// - Optional compact readout badge shown while a point is actively selected.
class AccessibleChartScope extends StatefulWidget {
  const AccessibleChartScope({
    super.key,
    required this.label,
    required this.itemCount,
    required this.valueBuilder,
    required this.child,
    this.activeIndex,
    this.onIndexChanged,
    this.onClear,
    this.stepSize,
    this.borderRadius = 12,
    this.showActiveReadout = false,
  });

  final String label;
  final int itemCount;
  final String Function(int index) valueBuilder;
  final int? activeIndex;
  final ValueChanged<int>? onIndexChanged;
  final VoidCallback? onClear;
  final int? stepSize;
  final double borderRadius;
  final bool showActiveReadout;
  final Widget child;

  @override
  State<AccessibleChartScope> createState() => _AccessibleChartScopeState();
}

class _AccessibleChartScopeState extends State<AccessibleChartScope> {
  bool _focused = false;
  int? _internalIndex;

  int? get _effectiveIndex => widget.activeIndex ?? _internalIndex;

  int get _step {
    if (widget.stepSize != null && widget.stepSize! > 0) {
      return widget.stepSize!;
    }
    if (widget.itemCount <= 12) return 1;
    return math.max(1, (widget.itemCount / 20).round());
  }

  void _select(int rawIndex) {
    if (widget.itemCount <= 0) return;
    final clamped = rawIndex.clamp(0, widget.itemCount - 1);
    setState(() => _internalIndex = clamped);
    widget.onIndexChanged?.call(clamped);
  }

  void _clear() {
    if (_internalIndex != null || widget.activeIndex != null) {
      setState(() => _internalIndex = null);
      widget.onClear?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasData = widget.itemCount > 0;
    final currentIdx = hasData
        ? (_effectiveIndex ?? widget.itemCount - 1).clamp(
            0,
            widget.itemCount - 1,
          )
        : 0;
    final activeIdx = hasData ? _effectiveIndex : null;
    final semanticValue = hasData ? widget.valueBuilder(currentIdx) : 'No data';
    final increasedIdx = hasData
        ? ((activeIdx ?? -_step) + _step).clamp(0, widget.itemCount - 1)
        : 0;
    final decreasedIdx = hasData
        ? ((activeIdx ?? widget.itemCount - 1) - _step).clamp(
            0,
            widget.itemCount - 1,
          )
        : 0;

    return FocusableActionDetector(
      onShowFocusHighlight: (focused) {
        if (_focused != focused && mounted) {
          setState(() => _focused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): _ChartScrubIntent.prev(),
        SingleActivator(LogicalKeyboardKey.arrowRight):
            _ChartScrubIntent.next(),
        SingleActivator(LogicalKeyboardKey.home): _ChartScrubIntent.start(),
        SingleActivator(LogicalKeyboardKey.end): _ChartScrubIntent.end(),
        SingleActivator(LogicalKeyboardKey.enter): _ChartScrubIntent.next(),
        SingleActivator(LogicalKeyboardKey.space): _ChartScrubIntent.next(),
        SingleActivator(LogicalKeyboardKey.escape): _ChartScrubIntent.clear(),
      },
      actions: <Type, Action<Intent>>{
        _ChartScrubIntent: CallbackAction<_ChartScrubIntent>(
          onInvoke: (intent) {
            if (!hasData) return null;
            switch (intent.kind) {
              case _ChartScrubKind.prev:
                _select((activeIdx ?? widget.itemCount - 1) - _step);
              case _ChartScrubKind.next:
                _select((activeIdx ?? -_step) + _step);
              case _ChartScrubKind.start:
                _select(0);
              case _ChartScrubKind.end:
                _select(widget.itemCount - 1);
              case _ChartScrubKind.clear:
                _clear();
            }
            return null;
          },
        ),
      },
      child: Semantics(
        slider: hasData,
        label: widget.label,
        value: semanticValue,
        increasedValue: hasData ? widget.valueBuilder(increasedIdx) : null,
        decreasedValue: hasData ? widget.valueBuilder(decreasedIdx) : null,
        onIncrease: hasData
            ? () => _select((activeIdx ?? -_step) + _step)
            : null,
        onDecrease: hasData
            ? () => _select((activeIdx ?? widget.itemCount - 1) - _step)
            : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: _focused
                ? Border.all(color: AppTheme.focusRingColor, width: 2.5)
                : null,
          ),
          child: widget.showActiveReadout && hasData && activeIdx != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppTheme.focusRingColor.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                          child: Text(
                            widget.valueBuilder(activeIdx),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: widget.child),
                  ],
                )
              : widget.child,
        ),
      ),
    );
  }
}

enum _ChartScrubKind { prev, next, start, end, clear }

class _ChartScrubIntent extends Intent {
  const _ChartScrubIntent._(this.kind);
  const _ChartScrubIntent.prev() : this._(_ChartScrubKind.prev);
  const _ChartScrubIntent.next() : this._(_ChartScrubKind.next);
  const _ChartScrubIntent.start() : this._(_ChartScrubKind.start);
  const _ChartScrubIntent.end() : this._(_ChartScrubKind.end);
  const _ChartScrubIntent.clear() : this._(_ChartScrubKind.clear);

  final _ChartScrubKind kind;
}
