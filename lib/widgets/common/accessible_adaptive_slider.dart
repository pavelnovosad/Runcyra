import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';

/// Wraps [Slider.adaptive] with single-pointer `-` / `+` stepper buttons
/// (`>= 44x44` hit targets) so Apple `CupertinoSlider` controls meet WCAG 2.2
/// SC 2.5.1 (Pointer Gestures, Level A) and SC 2.5.7 (Dragging Movements, AA).
class AccessibleAdaptiveSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final Color? activeColor;
  final Color? inactiveColor;
  final Color? thumbColor;
  final String Function(double)? semanticFormatterCallback;

  const AccessibleAdaptiveSlider({
    super.key,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.label,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.activeColor,
    this.inactiveColor,
    this.thumbColor,
    this.semanticFormatterCallback,
  });

  double get _step {
    final span = max - min;
    if (span <= 0) return 0;
    final count = (divisions != null && divisions! > 0) ? divisions! : 20;
    return span / count;
  }

  void _stepBy(double delta) {
    final cb = onChanged;
    if (cb == null || _step <= 0) return;
    final next = (value + delta).clamp(min, max);
    if ((next - value).abs() < 1e-9) return;
    HapticService.selection();
    cb(next);
  }

  @override
  Widget build(BuildContext context) {
    final name = label ?? 'Value'.tr(context);
    final iconColor = activeColor ?? Theme.of(context).colorScheme.primary;
    final canDecrease = onChanged != null && value > min + 1e-9;
    final canIncrease = onChanged != null && value < max - 1e-9;

    final clamped = value.clamp(min, max);
    final formattedValue =
        semanticFormatterCallback?.call(clamped) ?? clamped.toStringAsFixed(1);

    return Row(
      children: [
        IconButton(
          tooltip: 'Decrease {label}'.trWith({'label': name}, context),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: EdgeInsets.zero,
          icon: Icon(
            Icons.remove_circle_outline_rounded,
            size: 20,
            color: canDecrease ? iconColor : iconColor.withValues(alpha: 0.3),
          ),
          onPressed: canDecrease ? () => _stepBy(-_step) : null,
        ),
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              label: name,
              value: formattedValue,
              increasedValue: canIncrease
                  ? (semanticFormatterCallback?.call(
                          (clamped + _step).clamp(min, max),
                        ) ??
                        (clamped + _step).clamp(min, max).toStringAsFixed(1))
                  : null,
              decreasedValue: canDecrease
                  ? (semanticFormatterCallback?.call(
                          (clamped - _step).clamp(min, max),
                        ) ??
                        (clamped - _step).clamp(min, max).toStringAsFixed(1))
                  : null,
              onIncrease: canIncrease ? () => _stepBy(_step) : null,
              onDecrease: canDecrease ? () => _stepBy(-_step) : null,
              child: Slider.adaptive(
                value: clamped,
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged,
                onChangeStart: onChangeStart,
                onChangeEnd: onChangeEnd,
                activeColor: activeColor,
                inactiveColor: inactiveColor,
                thumbColor: thumbColor,
                semanticFormatterCallback: semanticFormatterCallback,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Increase {label}'.trWith({'label': name}, context),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: EdgeInsets.zero,
          icon: Icon(
            Icons.add_circle_outline_rounded,
            size: 20,
            color: canIncrease ? iconColor : iconColor.withValues(alpha: 0.3),
          ),
          onPressed: canIncrease ? () => _stepBy(_step) : null,
        ),
      ],
    );
  }
}
