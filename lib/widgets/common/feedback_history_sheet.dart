import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/accessibility_announcer.dart';
import '../../services/feedback/feedback_history_service.dart';
import '../../theme/app_theme.dart';
import '../cyra/modal_semantics_scope.dart';

/// Compact icon button with an unread count badge that opens
/// [FeedbackHistorySheet]. Guaranteed >= 48x48 dp tap target.
class FeedbackHistoryButton extends StatelessWidget {
  const FeedbackHistoryButton({
    super.key,
    this.iconColor,
    this.backgroundColor,
    this.tooltip,
    this.compact = false,
  });

  final Color? iconColor;
  final Color? backgroundColor;
  final String? tooltip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final resolvedIconColor = iconColor ?? cs.onSurface;
    return ListenableBuilder(
      listenable: FeedbackHistoryService.instance,
      builder: (context, _) {
        final unread = FeedbackHistoryService.instance.unreadCount;
        final label = tooltip ?? 'Recent messages'.tr(context);
        final semanticLabel = unread > 0 ? '$label ($unread)' : label;
        final button = IconButton(
          tooltip: semanticLabel,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: () => FeedbackHistorySheet.show(context),
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                color: resolvedIconColor,
                size: compact ? 20 : 22,
              ),
              if (unread > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accessibleBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        if (backgroundColor == null) return button;
        return Material(
          color: backgroundColor,
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.18),
          shape: const CircleBorder(
            side: BorderSide(color: Color(0xFF767676), width: 1.0),
          ),
          child: button,
        );
      },
    );
  }
}

/// Non-timed modal bottom sheet displaying the session's recent transient
/// messages, coach cues, splits, shop reveals, and talent unlocks.
class FeedbackHistorySheet extends StatelessWidget {
  const FeedbackHistorySheet({super.key, this.filterSources});

  final Set<FeedbackSource>? filterSources;

  static Future<void> show(
    BuildContext context, {
    Set<FeedbackSource>? filterSources,
  }) {
    FeedbackHistoryService.instance.markAllRead();
    final label =
        filterSources != null && filterSources.contains(FeedbackSource.coachCue)
        ? 'Cues & Splits'.tr(context)
        : 'Recent messages'.tr(context);
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: label,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FeedbackHistorySheet(filterSources: filterSources),
    );
  }

  String _sourceLabel(BuildContext context, FeedbackSource source) {
    return switch (source) {
      FeedbackSource.coachCue => 'Coach cue'.tr(context),
      FeedbackSource.split => 'Split'.tr(context),
      FeedbackSource.shop => 'Shop'.tr(context),
      FeedbackSource.talent => 'Talent'.tr(context),
      FeedbackSource.training => 'Training'.tr(context),
      FeedbackSource.error => 'Alert'.tr(context),
      FeedbackSource.system => 'System'.tr(context),
    };
  }

  String _formatTime(DateTime ts) {
    final hh = ts.hour.toString().padLeft(2, '0');
    final mm = ts.minute.toString().padLeft(2, '0');
    final ss = ts.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  Color _sourceColor(ColorScheme cs, FeedbackSource source) {
    return switch (source) {
      FeedbackSource.error => cs.error,
      FeedbackSource.coachCue => AppTheme.accessibleBlue,
      FeedbackSource.split => AppTheme.accessibleGreen,
      FeedbackSource.shop => AppTheme.accessibleAmber,
      FeedbackSource.talent => AppTheme.accessibleBlue,
      FeedbackSource.training => AppTheme.accessibleBlue,
      FeedbackSource.system => cs.onSurfaceVariant,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final title =
        filterSources != null &&
            filterSources!.contains(FeedbackSource.coachCue)
        ? 'Cues & Splits'.tr(context)
        : 'Recent messages'.tr(context);

    return FractionallySizedBox(
      heightFactor: 0.72,
      child: Material(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      headingLevel: 2,
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () {
                      final hadEntries =
                          FeedbackHistoryService.instance.entries.isNotEmpty;
                      FeedbackHistoryService.instance.clear();
                      if (hadEntries) {
                        AccessibilityAnnouncer.announce(
                          context,
                          'Feedback history cleared'.tr(context),
                        );
                      }
                    },
                    child: Text('Clear history'.tr(context)),
                  ),
                  IconButton(
                    tooltip: 'Close'.tr(context),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: Icon(Icons.close_rounded, color: cs.onSurface),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListenableBuilder(
                listenable: FeedbackHistoryService.instance,
                builder: (context, _) {
                  final all = FeedbackHistoryService.instance.entries;
                  final items = filterSources == null
                      ? all
                      : all
                            .where((e) => filterSources!.contains(e.source))
                            .toList(growable: false);

                  if (items.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Semantics(
                          liveRegion: true,
                          container: true,
                          child: Text(
                            'No recent messages yet.'.tr(context),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final entry = items[index];
                      final accent = AppTheme.ensureContrast(
                        _sourceColor(cs, entry.source),
                        cs.surfaceContainerHighest,
                        minRatio: 4.5,
                      );
                      return Semantics(
                        container: true,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppTheme.ensureContrast(
                                entry.isError ? cs.error : cs.outlineVariant,
                                cs.surfaceContainerLowest,
                                minRatio: 3.0,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _sourceLabel(context, entry.source),
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    _formatTime(entry.timestamp),
                                    style: TextStyle(
                                      color: cs.onSurfaceVariant,
                                      fontSize: 11.5,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                entry.message,
                                style: TextStyle(
                                  color: cs.onSurface,
                                  fontSize: 14,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
