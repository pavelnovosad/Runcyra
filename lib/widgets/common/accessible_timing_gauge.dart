import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../cyra/cyra_selector_group.dart';
import 'accessible_adaptive_slider.dart';
import 'minigame_timing_controller.dart';

/// Visual styling tokens for [AccessibleTimingGauge] and
/// [AccessibleTimingModeSelector] so light and dark minigames keep their
/// distinct aesthetics while sharing identical accessibility mechanics.
class AccessibleTimingGaugeStyle {
  final Color activeColor;
  final Color activeForegroundColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color textColor;
  final Color mutedTextColor;
  final Color disabledColor;
  final Color sliderInactiveColor;
  final bool feedbackShadow;

  const AccessibleTimingGaugeStyle({
    required this.activeColor,
    required this.activeForegroundColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.textColor,
    required this.mutedTextColor,
    required this.disabledColor,
    required this.sliderInactiveColor,
    this.feedbackShadow = false,
  });

  static AccessibleTimingGaugeStyle fallbackFromTheme(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AccessibleTimingGaugeStyle(
      activeColor: scheme.primary,
      activeForegroundColor: scheme.onPrimary,
      surfaceColor: scheme.surfaceContainerHighest,
      borderColor: scheme.outlineVariant,
      textColor: scheme.onSurface,
      mutedTextColor: scheme.onSurfaceVariant,
      disabledColor: scheme.onSurface.withValues(alpha: 0.38),
      sliderInactiveColor: scheme.outlineVariant,
    );
  }
}

/// Standalone SC 2.2.1 timing-mode selector (`Standard` / `Slow` / `No Timer`)
/// suitable for both lobby pre-configuration and active minigame play.
class AccessibleTimingModeSelector extends StatelessWidget {
  final MinigameTimingController controller;
  final bool shouldAnimate;
  final AccessibleTimingGaugeStyle? style;

  const AccessibleTimingModeSelector({
    super.key,
    required this.controller,
    this.shouldAnimate = true,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final resolved =
        style ?? AccessibleTimingGaugeStyle.fallbackFromTheme(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Timing Mode'.tr(context).toUpperCase(),
              style: TextStyle(
                color: resolved.mutedTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            CyraSelectorGroup.radio(
              semanticLabel: 'Timing Mode'.tr(context),
              child: Row(
                children: [
                  _buildOption(
                    context,
                    mode: MinigameTimingMode.standard,
                    label: 'Standard'.tr(context),
                    style: resolved,
                  ),
                  const SizedBox(width: 8),
                  _buildOption(
                    context,
                    mode: MinigameTimingMode.slow,
                    label: 'Slow'.tr(context),
                    style: resolved,
                  ),
                  const SizedBox(width: 8),
                  _buildOption(
                    context,
                    mode: MinigameTimingMode.noTimer,
                    label: 'No Timer'.tr(context),
                    style: resolved,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildOption(
    BuildContext context, {
    required MinigameTimingMode mode,
    required String label,
    required AccessibleTimingGaugeStyle style,
  }) {
    final selected = controller.mode == mode;
    final enabled = controller.canSelectMode(mode);

    return Expanded(
      child: CyraFocusableTap(
        semanticLabel: label,
        selected: selected,
        excludeSemantics: true,
        exposeDisabledSemantics: true,
        useMaterialInk: true,
        expand: true,
        borderRadius: BorderRadius.circular(12),
        onTap: enabled
            ? () {
                HapticService.selection();
                controller.setMode(
                  mode,
                  shouldAnimate: shouldAnimate,
                  context: context,
                );
              }
            : null,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? style.activeColor : style.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? style.activeColor : style.borderColor,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: !enabled
                  ? style.disabledColor
                  : selected
                  ? style.activeForegroundColor
                  : style.textColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable timing gauge composing:
/// - optional [AccessibleTimingModeSelector] (SC 2.2.1),
/// - custom painter slot rendered via [painterBuilder],
/// - [AccessibleAdaptiveSlider] for manual positioning in `noTimer` mode
///   (Reduce Motion & SC 2.5.1/2.5.7 compliant), and
/// - `Semantics(liveRegion: true)` feedback banner slot (SC 4.1.3).
class AccessibleTimingGauge extends StatelessWidget {
  final MinigameTimingController controller;
  final CustomPainter Function(double pointerValue) painterBuilder;
  final String semanticLabel;
  final String feedbackText;
  final Color? feedbackColor;
  final double gaugeHeight;
  final bool showModeSelector;
  final bool isInteractive;
  final AccessibleTimingGaugeStyle? style;

  const AccessibleTimingGauge({
    super.key,
    required this.controller,
    required this.painterBuilder,
    required this.semanticLabel,
    required this.feedbackText,
    this.feedbackColor,
    this.gaugeHeight = 140,
    this.showModeSelector = true,
    this.isInteractive = true,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    final resolved =
        style ?? AccessibleTimingGaugeStyle.fallbackFromTheme(context);
    final effectiveFeedbackColor = feedbackColor ?? resolved.textColor;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final fullLabel = feedbackText.isNotEmpty
            ? '$semanticLabel: $feedbackText'
            : semanticLabel;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showModeSelector) ...[
              AccessibleTimingModeSelector(
                controller: controller,
                shouldAnimate: isInteractive,
                style: resolved,
              ),
              const SizedBox(height: 14),
            ],
            SizedBox(
              height: gaugeHeight,
              child: Semantics(
                image: true,
                label: fullLabel,
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: controller.animation,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: painterBuilder(controller.animation.value),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (controller.isManualMode) ...[
              const SizedBox(height: 8),
              AccessibleAdaptiveSlider(
                value: controller.value,
                min: 0.0,
                max: 1.0,
                divisions: 20,
                label: 'Pointer Position'.tr(context),
                activeColor: resolved.activeColor,
                inactiveColor: resolved.sliderInactiveColor,
                semanticFormatterCallback: (double v) =>
                    '${(v * 100).round()}%',
                onChanged: isInteractive ? controller.setManualValue : null,
              ),
            ],
            const SizedBox(height: 14),
            Center(
              child: Semantics(
                liveRegion: true,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Text(
                    feedbackText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: effectiveFeedbackColor,
                      fontSize: 18,
                      fontWeight: resolved.feedbackShadow
                          ? FontWeight.w900
                          : FontWeight.w800,
                      shadows:
                          resolved.feedbackShadow && feedbackText.isNotEmpty
                          ? [
                              Shadow(
                                color: effectiveFeedbackColor.withValues(
                                  alpha: 0.4,
                                ),
                                blurRadius: 8,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
