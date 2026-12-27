import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

class CyraSegmentItem<T> {
  const CyraSegmentItem({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// A glass sliding segmented control / tab bar with spring physics,
/// ambient indicator glow, and haptic feedback.
class CyraSegmentedControl<T> extends StatelessWidget {
  const CyraSegmentedControl({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.accent,
    this.height = 44.0,
    this.margin,
    this.compact = false,
  });

  final List<CyraSegmentItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final Color? accent;
  final double height;
  final EdgeInsetsGeometry? margin;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final int selectedIndex = items.indexWhere(
      (item) => item.value == selectedValue,
    );
    final safeIndex = selectedIndex >= 0 ? selectedIndex : 0;

    return Container(
      margin: margin,
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E5EA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.04),
          width: 0.6,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double segmentWidth = constraints.maxWidth / items.length;

          return Stack(
            children: <Widget>[
              // Animated sliding indicator pill
              AnimatedPositioned(
                left: safeIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                duration: AppMotion.adapt(context, AppMotion.fast),
                curve: AppMotion.appleSheet,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: Colors.white,
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.04),
                      width: 0.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              // Segment options
              Semantics(
                role: items.isNotEmpty
                    ? SemanticsRole.tabBar
                    : SemanticsRole.none,
                container: true,
                explicitChildNodes: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (int i = 0; i < items.length; i++)
                      Expanded(
                        child: _CyraSegmentOption<T>(
                          item: items[i],
                          isSelected: i == safeIndex,
                          compact: compact,
                          minOptionHeight: (height - 6).clamp(32.0, 200.0),
                          accent: accent,
                          onSelect: () {
                            if (items[i].value != selectedValue) {
                              HapticService.selection();
                              onChanged(items[i].value);
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CyraSegmentOption<T> extends StatefulWidget {
  const _CyraSegmentOption({
    required this.item,
    required this.isSelected,
    required this.compact,
    required this.minOptionHeight,
    required this.accent,
    required this.onSelect,
  });

  final CyraSegmentItem<T> item;
  final bool isSelected;
  final bool compact;
  final double minOptionHeight;
  final Color? accent;
  final VoidCallback onSelect;

  @override
  State<_CyraSegmentOption<T>> createState() => _CyraSegmentOptionState<T>();
}

class _CyraSegmentOptionState<T> extends State<_CyraSegmentOption<T>> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final activeColor = widget.accent ?? AppTheme.shellText;

    return Semantics(
      role: SemanticsRole.tab,
      container: true,
      button: false,
      selected: widget.isSelected,
      inMutuallyExclusiveGroup: true,
      label: widget.item.label,
      onTap: widget.onSelect,
      child: FocusableActionDetector(
        onShowFocusHighlight: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onSelect();
              return null;
            },
          ),
        },
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onSelect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                border: _focused
                    ? Border.all(color: const Color(0xFF007AFF), width: 2.0)
                    : null,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minOptionHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (widget.item.icon != null) ...<Widget>[
                          Icon(
                            widget.item.icon,
                            size: widget.compact ? 13 : 15,
                            color: widget.isSelected
                                ? activeColor
                                : AppTheme.shellMuted,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            widget.item.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: widget.compact ? 12 : 13,
                              fontWeight: widget.isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: widget.isSelected
                                  ? activeColor
                                  : AppTheme.shellMuted,
                              letterSpacing: 0.1,
                            ),
                            maxLines:
                                MediaQuery.textScalerOf(context).scale(1) > 1.3
                                ? 2
                                : 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
