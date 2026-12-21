import 'package:flutter/material.dart';

import '../../theme/app_elevation.dart';
import '../../theme/app_theme.dart';

/// Friendly, on-brand empty state with a glowing icon halo, message and an
/// optional call to action. Replaces bare `Center(child: Text('No data'.tr()))`.
class CyraEmptyState extends StatelessWidget {
  const CyraEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.accent,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Color? accent;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = this.accent ?? AppElevation.defaultGlow;
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 24 : 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: compact ? 72 : 96,
              height: compact ? 72 : 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    accent.withValues(alpha: 0.22),
                    accent.withValues(alpha: 0.04),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: 0.28)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: accent.withValues(alpha: 0.22),
                    blurRadius: 28,
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Icon(icon, size: compact ? 32 : 44, color: accent),
            ),
            SizedBox(height: compact ? 16 : 22),
            Semantics(
              liveRegion: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (message != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      message!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppTheme.shellMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 22),
              FilledButton.tonalIcon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(actionLabel!),
                style: FilledButton.styleFrom(
                  backgroundColor: accent.withValues(alpha: 0.16),
                  foregroundColor: accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
