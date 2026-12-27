import 'package:flutter/material.dart';

import '../../theme/app_elevation.dart';
import '../../theme/app_typography.dart';

/// Consistent section header: an accent rule, a condensed eyebrow title and an
/// optional trailing action. Use above grouped content instead of ad-hoc
/// `Text('Section'.tr(), style: ...)`.
class CyraSectionHeader extends StatelessWidget {
  const CyraSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.accent,
    this.trailing,
    this.headingLevel = 2,
    this.padding = const EdgeInsets.fromLTRB(2, 4, 2, 12),
  }) : assert(
         headingLevel >= 1 && headingLevel <= 6,
         'headingLevel must be between 1 and 6',
       );

  final String title;
  final String? subtitle;
  final Color? accent;
  final Widget? trailing;
  final int headingLevel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final accent = this.accent ?? AppElevation.defaultGlow;
    final theme = Theme.of(context);

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 4,
            height: 22,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[accent, accent.withValues(alpha: 0.2)],
              ),
              borderRadius: BorderRadius.circular(3),
              boxShadow: <BoxShadow>[
                BoxShadow(color: accent.withValues(alpha: 0.5), blurRadius: 8),
              ],
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              headingLevel: headingLevel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title.toUpperCase(),
                    style: AppType.eyebrow(color: theme.colorScheme.onSurface),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
