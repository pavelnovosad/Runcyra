import 'package:flutter/material.dart';

/// Reflow-safe, screen-reader-accessible labeled slider row (WCAG 2.2 SC 1.3.1,
/// SC 1.4.4, SC 1.4.10, SC 4.1.2).
class CyraAccessibleSliderRow extends StatelessWidget {
  const CyraAccessibleSliderRow({
    super.key,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.semanticFormatterCallback,
    this.divisions,
    this.sliderLabel,
    this.labelStyle = const TextStyle(
      color: Color(0xFF1C1C1E),
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    this.valueStyle = const TextStyle(
      color: Color(0xFF6C6C70),
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? sliderLabel;
  final ValueChanged<double>? onChanged;
  final SemanticFormatterCallback semanticFormatterCallback;
  final TextStyle labelStyle;
  final TextStyle valueStyle;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final header = textScale >= 1.5
        ? Wrap(
            spacing: 8,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label, style: labelStyle),
              Text(valueText, style: valueStyle),
            ],
          )
        : Row(
            children: [
              Expanded(child: Text(label, style: labelStyle)),
              const SizedBox(width: 8),
              Text(valueText, style: valueStyle),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Semantics(
          label: label,
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: sliderLabel ?? valueText,
            semanticFormatterCallback: semanticFormatterCallback,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
