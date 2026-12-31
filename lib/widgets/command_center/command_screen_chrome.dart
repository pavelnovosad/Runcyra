import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../common/apple_metric_score_card.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/cyra_refresh_scope.dart';
import '../cyra/cyra_responsive_action_row.dart';

/// Visual preset for [CommandScoreAccent] so intentional domain threshold and
/// color differences remain explicit rather than drifting across copies.
enum CommandScorePreset {
  /// Default command-center scale: >=80 green, >=60 sky blue, else amber.
  standard,

  /// Warm-orange scale: >=80 green, >=62 sky blue, else orange.
  warmOrange,

  /// Glucose stability scale: >=80 teal, >=62 sky blue, else amber.
  glucose,

  /// Nutrition readiness scale: >=80 green, >=60 amber, else coral red.
  nutrition,

  /// Cycle phase scale: >=80 pink, >=60 purple, else sky blue.
  cycle,

  /// High-bar readiness scale: >=84 green, >=66 sky blue, else amber.
  strict84,

  /// Signal quality scale: >=82 green, >=64 sky blue, else amber.
  signal82,
}

/// Centralized score-to-color resolver for command-center screens.
abstract final class CommandScoreAccent {
  static Color resolve(
    int score, {
    CommandScorePreset preset = CommandScorePreset.standard,
  }) {
    return switch (preset) {
      CommandScorePreset.standard =>
        score >= 80
            ? const Color(0xFF22C55E)
            : (score >= 60 ? const Color(0xFF38BDF8) : const Color(0xFFF59E0B)),
      CommandScorePreset.warmOrange =>
        score >= 80
            ? const Color(0xFF22C55E)
            : (score >= 62 ? const Color(0xFF38BDF8) : const Color(0xFFF97316)),
      CommandScorePreset.glucose =>
        score >= 80
            ? const Color(0xFF22C55E)
            : (score >= 62 ? const Color(0xFF14B8A6) : const Color(0xFFF97316)),
      CommandScorePreset.nutrition =>
        score >= 80
            ? const Color(0xFF22C55E)
            : (score >= 65 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444)),
      CommandScorePreset.cycle =>
        score >= 80
            ? const Color(0xFF22C55E)
            : (score >= 62 ? const Color(0xFFEC4899) : const Color(0xFFF97316)),
      CommandScorePreset.strict84 =>
        score >= 84
            ? const Color(0xFF22C55E)
            : (score >= 68 ? const Color(0xFF06B6D4) : const Color(0xFFF97316)),
      CommandScorePreset.signal82 =>
        score >= 82
            ? const Color(0xFF22C55E)
            : (score >= 64 ? const Color(0xFF38BDF8) : const Color(0xFFF97316)),
    };
  }
}

/// Surface style variant for [CommandGhostButton].
enum CommandGhostButtonStyle {
  /// Dark elevated command surface (`#1C1C1E` with `#8E8E93` border).
  darkCard,

  /// Light Apple grouped surface (`AppTheme.shellSurface`).
  shellSurface,
}

/// Shared rounded command button supporting optional haptics and icon-only use.
class CommandGhostButton extends StatelessWidget {
  const CommandGhostButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.enableHaptics = false,
    this.style = CommandGhostButtonStyle.darkCard,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool enableHaptics;
  final CommandGhostButtonStyle style;

  @override
  Widget build(BuildContext context) {
    final isLight = style == CommandGhostButtonStyle.shellSurface;
    final foreground = isLight ? AppTheme.shellText : Colors.white;
    final background = isLight
        ? AppTheme.shellSurface
        : const Color(0xFF1C1C1E);
    final borderColor = isLight
        ? AppTheme.inputBorderColor
        : const Color(0xFF8E8E93);
    final borderRadius = isLight ? 12.0 : 14.0;
    final hasLabel = label.isNotEmpty;

    return CyraFocusableTap(
      useMaterialInk: true,
      semanticLabel: semanticLabel,
      excludeSemantics: semanticLabel != null,
      onTap: () {
        if (enableHaptics) HapticService.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(isLight ? 12 : 16),
      child: Ink(
        padding: EdgeInsets.symmetric(
          horizontal: hasLabel ? 12 : 10,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(color: borderColor, width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: foreground, size: 18),
            if (hasLabel) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shared dark command-center section header with `headingLevel` semantics.
///
/// Distinct from `CyraSectionHeader` (which uses an uppercase eyebrow and left
/// gradient bar for light Apple grouped lists).
class CommandSectionHeader extends StatelessWidget {
  const CommandSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.headingLevel = 2,
  });

  final String title;
  final String? subtitle;
  final int headingLevel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: headingLevel,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}

/// Shared top bar for dark command-center screens.
class CommandTopBar extends StatelessWidget {
  const CommandTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.onRefresh,
    this.refreshLabel = 'Refresh',
    this.useCyraRefreshButton = false,
    this.darkTranslucentRefresh = false,
    this.narrowStacked = false,
    this.headingLevel = 1,
    this.trailing,
    this.trailingActions,
    this.buttonStyle = CommandGhostButtonStyle.darkCard,
  });

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onRefresh;
  final String refreshLabel;
  final bool useCyraRefreshButton;
  final bool darkTranslucentRefresh;
  final bool narrowStacked;
  final int headingLevel;
  final Widget? trailing;
  final List<Widget>? trailingActions;
  final CommandGhostButtonStyle buttonStyle;

  Widget _buildRefreshControl() {
    if (darkTranslucentRefresh) {
      return CyraRefreshButton(
        onRefresh: () async => onRefresh!(),
        compact: false,
        iconColor: Colors.white,
        backgroundColor: Colors.white.withValues(alpha: 0.12),
        visualSize: 36,
      );
    }
    if (useCyraRefreshButton) {
      return CyraRefreshButton(
        onRefresh: () async => onRefresh!(),
        compact: true,
      );
    }
    return CommandGhostButton(
      icon: Icons.refresh_rounded,
      label: refreshLabel,
      onTap: onRefresh!,
      style: buttonStyle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLight = buttonStyle == CommandGhostButtonStyle.shellSurface;
    final titleColor = isLight ? AppTheme.shellText : Colors.white;

    final backButton = CommandGhostButton(
      icon: Icons.arrow_back_ios_new_rounded,
      label: '',
      semanticLabel: 'Back',
      style: buttonStyle,
      onTap: onBack ?? () => Navigator.of(context).pop(),
    );

    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final actions = trailingActions;
    Widget? rightAction;
    if (actions != null && actions.isNotEmpty) {
      rightAction = CyraResponsiveActionRow(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.end,
        children: actions,
      );
    } else if (trailing != null) {
      rightAction = trailing;
    } else if (onRefresh != null) {
      rightAction = _buildRefreshControl();
    }

    Widget buildTitle({required bool allowWrap}) => Semantics(
      header: true,
      headingLevel: headingLevel,
      child: Text(
        title,
        maxLines: allowWrap ? null : 1,
        overflow: allowWrap ? null : TextOverflow.ellipsis,
        softWrap: allowWrap,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: titleColor,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            (narrowStacked && constraints.maxWidth < 420) ||
            constraints.maxWidth < 360 ||
            textScale >= 1.35;
        final allowWrap = stack || textScale > 1.3;
        final titleWidget = buildTitle(allowWrap: allowWrap);

        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CyraResponsiveActionRow(
                spaceBetween: true,
                spacing: 8,
                runSpacing: 8,
                children: [backButton, ?rightAction],
              ),
              const SizedBox(height: 10),
              titleWidget,
            ],
          );
        }

        return Row(
          children: [
            backButton,
            const SizedBox(width: 8),
            Expanded(child: Center(child: titleWidget)),
            const SizedBox(width: 8),
            ?rightAction,
          ],
        );
      },
    );
  }
}

/// Immutable view-model decoupling [CommandMetricCard] from domain snapshots.
class CommandMetricItem {
  const CommandMetricItem({
    required this.label,
    required this.status,
    required this.formattedValue,
    required this.progress,
    required this.accent,
    required this.summary,
  });

  final String label;
  final String status;
  final String formattedValue;
  final double progress;
  final Color accent;
  final String summary;
}

/// Shared dark metric progress card for command-center screens.
class CommandMetricCard extends StatelessWidget {
  const CommandMetricCard({
    super.key,
    required this.item,
    this.darkTranslucent = false,
  });

  final CommandMetricItem item;
  final bool darkTranslucent;

  @override
  Widget build(BuildContext context) {
    final clamped = item.progress.clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: darkTranslucent
            ? Colors.white.withValues(alpha: 0.06)
            : const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(darkTranslucent ? 24 : 16),
        border: Border.all(
          color: darkTranslucent
              ? item.accent.withValues(alpha: 0.18)
              : AppTheme.hairlineBorder,
          width: darkTranslucent ? 1.0 : 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final labelStyle = Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800);
              final statusStyle = TextStyle(
                color: item.accent,
                fontWeight: FontWeight.w800,
              );
              if (textScale >= 1.35 || constraints.maxWidth < 260) {
                final maxW = constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : double.infinity;
                return CyraResponsiveActionRow(
                  spaceBetween: true,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxW),
                      child: Text(item.label, style: labelStyle),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxW),
                      child: Text(item.status, style: statusStyle),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: Text(item.label, style: labelStyle)),
                  const SizedBox(width: 8),
                  Text(item.status, style: statusStyle),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            item.formattedValue,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 28,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped,
              minHeight: 8,
              color: item.accent,
              backgroundColor: AppTheme.progressTrack,
              semanticsLabel: item.label,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.summary,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared metrics section header plus list of [CommandMetricCard] entries.
class CommandMetricsSection extends StatelessWidget {
  const CommandMetricsSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.items,
    this.darkTranslucent = false,
  });

  final String title;
  final String? subtitle;
  final List<CommandMetricItem> items;
  final bool darkTranslucent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommandSectionHeader(title: title, subtitle: subtitle),
        const SizedBox(height: 12),
        for (final item in items)
          CommandMetricCard(item: item, darkTranslucent: darkTranslucent),
      ],
    );
  }
}

/// Shared compact metadata chip used in dark command-center hero cards.
class CommandInfoChip extends StatelessWidget {
  const CommandInfoChip({
    super.key,
    required this.icon,
    required this.label,
    this.pill = false,
    this.tabularFigures = false,
  });

  final IconData icon;
  final String label;
  final bool pill;
  final bool tabularFigures;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: pill ? 12 : 10,
        vertical: pill ? 9 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: pill ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(pill ? 999 : 8),
        border: pill
            ? null
            : Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 0.5,
              ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: Colors.white.withValues(alpha: pill ? 0.88 : 0.75),
            size: pill ? 16 : 13,
          ),
          SizedBox(width: pill ? 8 : 6),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                color: Colors.white.withValues(alpha: pill ? 0.88 : 0.85),
                fontWeight: pill ? FontWeight.w700 : FontWeight.w600,
                fontSize: pill ? 12 : 11.5,
                fontFeatures: tabularFigures
                    ? const <ui.FontFeature>[ui.FontFeature.tabularFigures()]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared dark hero summary card with score orb used across command screens.
class CommandHeroCard extends StatelessWidget {
  const CommandHeroCard({
    super.key,
    required this.title,
    required this.summary,
    required this.score,
    required this.label,
    required this.accent,
    this.summaryLineHeight = 1.46,
    this.trailingFooter,
  });

  final String title;
  final String summary;
  final int score;
  final String label;
  final Color accent;
  final double summaryLineHeight;
  final Widget? trailingFooter;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final rawScale = MediaQuery.textScalerOf(context).scale(1);
              final orbWidth = 78 * rawScale.clamp(1.0, 1.8);
              final stackVertically =
                  (constraints.maxWidth - orbWidth - 16) < 160 ||
                  rawScale >= 1.35;
              final copy = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    summary,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.76),
                      height: summaryLineHeight,
                    ),
                  ),
                ],
              );
              final orb = AppleScoreOrb(
                score: score,
                label: label,
                accent: accent,
                size: 78,
                strokeWidth: 5.5,
              );
              if (stackVertically) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    copy,
                    const SizedBox(height: 16),
                    Center(child: orb),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: copy),
                  const SizedBox(width: 16),
                  orb,
                ],
              );
            },
          ),
          if (trailingFooter != null) ...[
            const SizedBox(height: 14),
            trailingFooter!,
          ],
        ],
      ),
    );
  }
}
