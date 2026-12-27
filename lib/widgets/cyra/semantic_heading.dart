import 'package:flutter/material.dart';

/// Reusable semantic heading wrapper enforcing WCAG 2.2 heading levels (1..6).
class SemanticHeading extends StatelessWidget {
  const SemanticHeading({super.key, required this.level, required this.child})
    : assert(level >= 1 && level <= 6, 'headingLevel must be between 1 and 6');

  final int level;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(header: true, headingLevel: level, child: child);
  }
}
