import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../common/accessible_visual_encoding.dart';

/// Shared non-color status indicator enforcing WCAG 2.2 SC 1.4.1 (Use of Color)
/// and SC 4.1.2 (Name, Role, Value).
///
/// Every instance must provide a geometric [shape] ([VisualGlyphShape]) or
/// [icon] ([IconData]) alongside [color], and must either provide a spoken
/// [semanticLabel]/[label] or opt out with [excludeSemantics]: `true` when an
/// ancestor [Semantics] node owns the announcement.
class CyraStatusIndicator extends StatefulWidget {
  const CyraStatusIndicator({
    super.key,
    this.shape,
    this.icon,
    required this.color,
    this.label,
    this.semanticLabel,
    this.excludeSemantics = false,
    this.liveRegion = false,
    this.pulse = false,
    this.pill = false,
    this.size = 10.0,
    this.strokeWidth = 1.4,
    this.spacing = 5.0,
    this.fontSize = 10.0,
    this.letterSpacing = 0.5,
    this.foregroundColor,
    this.surfaceColor,
    this.textStyle,
  }) : assert(
         shape != null || icon != null,
         'CyraStatusIndicator requires a non-color VisualGlyphShape or IconData.',
       ),
       assert(
         excludeSemantics ||
             (semanticLabel != null && semanticLabel != '') ||
             (label != null && label != ''),
         'CyraStatusIndicator requires semanticLabel, label, or excludeSemantics: true.',
       );

  final VisualGlyphShape? shape;
  final IconData? icon;
  final Color color;
  final String? label;
  final String? semanticLabel;
  final bool excludeSemantics;
  final bool liveRegion;
  final bool pulse;
  final bool pill;
  final double size;
  final double strokeWidth;
  final double spacing;
  final double fontSize;
  final double letterSpacing;
  final Color? foregroundColor;
  final Color? surfaceColor;
  final TextStyle? textStyle;

  @override
  State<CyraStatusIndicator> createState() => _CyraStatusIndicatorState();
}

class _CyraStatusIndicatorState extends State<CyraStatusIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseAnimation = Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    AppMotion.pauseLiveUpdates.addListener(_syncPulseMotion);
  }

  void _syncPulseMotion() {
    if (!mounted) return;
    if (!widget.pulse || AppMotion.shouldPauseContinuous(context)) {
      _pulseController.stop(canceled: false);
      _pulseController.value = 1.0;
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulseMotion();
  }

  @override
  void didUpdateWidget(covariant CyraStatusIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse != oldWidget.pulse) {
      _syncPulseMotion();
    }
  }

  @override
  void dispose() {
    AppMotion.pauseLiveUpdates.removeListener(_syncPulseMotion);
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = AppMotion.reduced(context);
    final bool shouldAnimate =
        widget.pulse && !reduced && !AppMotion.shouldPauseContinuous(context);
    final Color baseSurface =
        widget.surfaceColor ??
        (Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF1C1C1E)
            : AppTheme.shellBackground);
    final Color pillBg = widget.pill
        ? widget.color.withValues(alpha: 0.14)
        : Colors.transparent;
    final Color effectiveSurface = widget.pill
        ? Color.alphaBlend(pillBg, baseSurface)
        : baseSurface;
    final Color glyphColor = AppTheme.ensureContrast(
      widget.color,
      effectiveSurface,
      minRatio: 3.0,
    );
    final Color textColor = AppTheme.ensureContrast(
      widget.color,
      effectiveSurface,
      minRatio: 4.5,
    );
    final Color innerFg =
        widget.foregroundColor ??
        (AppTheme.contrastRatio(Colors.white, glyphColor) >=
                AppTheme.contrastRatio(const Color(0xFF1C1C1E), glyphColor)
            ? Colors.white
            : const Color(0xFF1C1C1E));

    Widget buildGlyph(double opacity) {
      final Color activeColor = glyphColor.withValues(
        alpha: (glyphColor.a * opacity).clamp(0.0, 1.0),
      );
      if (widget.shape != null) {
        return VisualGlyphBadge(
          shape: widget.shape!,
          color: activeColor,
          size: widget.size,
          foregroundColor: innerFg,
          strokeWidth: widget.strokeWidth,
        );
      }
      return Icon(widget.icon, size: widget.size, color: activeColor);
    }

    final Widget glyphWidget = shouldAnimate
        ? AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, _) => buildGlyph(_pulseAnimation.value),
          )
        : buildGlyph(1.0);

    final bool hasLabel = widget.label != null && widget.label!.isNotEmpty;
    Widget content = hasLabel
        ? Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              glyphWidget,
              SizedBox(width: widget.spacing),
              Text(
                widget.label!,
                maxLines: 1,
                softWrap: false,
                style:
                    widget.textStyle ??
                    TextStyle(
                      color: textColor,
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: widget.letterSpacing,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
              ),
            ],
          )
        : glyphWidget;

    if (widget.pill) {
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppTheme.ensureContrast(
              widget.color,
              baseSurface,
              minRatio: 3.0,
            ).withValues(alpha: 0.72),
            width: 0.8,
          ),
        ),
        child: content,
      );
    }

    if (widget.excludeSemantics) {
      return ExcludeSemantics(child: content);
    }

    final String spoken = (widget.semanticLabel?.trim().isNotEmpty ?? false)
        ? widget.semanticLabel!.trim()
        : (widget.label?.trim() ?? '');
    assert(
      spoken.isNotEmpty,
      'CyraStatusIndicator requires a non-empty semanticLabel or label.',
    );

    return Semantics(
      container: true,
      liveRegion: widget.liveRegion,
      label: spoken,
      child: ExcludeSemantics(child: content),
    );
  }
}
