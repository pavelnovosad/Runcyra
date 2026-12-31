import 'package:flutter/material.dart';

/// Stateless reflow-safe action/header row (WCAG 2.2 SC 1.4.4, SC 1.4.10).
///
/// Renders children on a single horizontal line when space allows and wraps
/// cleanly onto multiple lines at large text scales or narrow viewports.
class CyraResponsiveActionRow extends StatelessWidget {
  const CyraResponsiveActionRow({
    super.key,
    required this.children,
    this.spacing = 8,
    this.runSpacing = 8,
    this.alignment = WrapAlignment.start,
    this.runAlignment = WrapAlignment.start,
    this.crossAxisAlignment = WrapCrossAlignment.center,
    this.spaceBetween = false,
  });

  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final WrapAlignment alignment;
  final WrapAlignment runAlignment;
  final WrapCrossAlignment crossAxisAlignment;
  final bool spaceBetween;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveAlignment = spaceBetween
            ? WrapAlignment.spaceBetween
            : alignment;
        final wrap = Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          alignment: effectiveAlignment,
          runAlignment: runAlignment,
          crossAxisAlignment: crossAxisAlignment,
          children: children,
        );
        if (constraints.hasBoundedWidth && spaceBetween) {
          return SizedBox(width: constraints.maxWidth, child: wrap);
        }
        return wrap;
      },
    );
  }
}
