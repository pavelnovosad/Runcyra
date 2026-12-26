import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import 'cyra_focus_visibility_scope.dart';
import 'cyra_refresh_scope.dart';

/// An iOS-native Large Title Sliver Navigation Bar adhering to Apple Human
/// Interface Guidelines (HIG).
///
/// Features:
/// - Dynamic collapsing transition from prominent 34pt Large Title to inline 17pt title.
/// - Specular frosted glass material backdrop with subtle bottom rim.
/// - Full safe-area awareness and optical alignment.
/// - Works seamlessly inside [CustomScrollView] with [AppMotion.bouncingScroll].
class CyraSliverNavigationBar extends StatelessWidget {
  const CyraSliverNavigationBar({
    super.key,
    required this.largeTitle,
    this.eyebrow,
    this.title,
    this.leading,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.expandedHeight,
    this.stretch = true,
    this.bottom,
    this.accent,
    this.onRefresh,
  });

  final String largeTitle;
  final String? eyebrow;
  final String? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final double? expandedHeight;
  final bool stretch;
  final PreferredSizeWidget? bottom;
  final Color? accent;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final effectiveTitle = title ?? largeTitle;
    final topPadding = MediaQuery.paddingOf(context).top;
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    final double baseExpandedHeight = eyebrow != null ? 122.0 : 108.0;
    final double effectiveExpandedHeight =
        expandedHeight ??
        (baseExpandedHeight * (1.0 + (textScale - 1.0) * 0.85));
    final double collapsedExtent =
        kToolbarHeight + topPadding + (bottom?.preferredSize.height ?? 0);
    CyraFocusVisibilityScope.reportTopObscuredHeight(context, collapsedExtent);

    return SliverAppBar(
      pinned: true,
      stretch: stretch,
      expandedHeight:
          effectiveExpandedHeight + (bottom?.preferredSize.height ?? 0),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      actions: (actions != null || onRefresh != null)
          ? <Widget>[
              if (onRefresh != null)
                CyraRefreshButton(onRefresh: onRefresh!, visualSize: 34),
              ...?actions,
              const SizedBox(width: 8),
            ]
          : null,
      bottom: bottom,
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final double maxExtent =
              effectiveExpandedHeight +
              topPadding +
              (bottom?.preferredSize.height ?? 0);
          final double minExtent =
              kToolbarHeight + topPadding + (bottom?.preferredSize.height ?? 0);
          CyraFocusVisibilityScope.reportTopObscuredHeight(
            context,
            constraints.maxHeight.clamp(minExtent, maxExtent),
          );
          final double delta = maxExtent - minExtent;
          final double t = delta > 0
              ? ((constraints.maxHeight - minExtent) / delta).clamp(0.0, 1.0)
              : 0.0;

          // As the bar collapses (t -> 0), the inline title fades in and the large title fades out
          final double inlineTitleOpacity = (1.0 - t).clamp(0.0, 1.0);
          final double largeTitleOpacity = t.clamp(0.0, 1.0);

          return ClipRect(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(
                  alpha: (0.92 + (1.0 - t) * 0.06).clamp(0.92, 0.98),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.black.withValues(
                      alpha: ((1.0 - t) * 0.08).clamp(0.0, 0.08),
                    ),
                    width: 0.8,
                  ),
                ),
              ),
              child: FlexibleSpaceBar(
                centerTitle: true,
                titlePadding: EdgeInsets.zero,
                title: ExcludeSemantics(
                  excluding: t >= 0.5,
                  child: Opacity(
                    opacity: inlineTitleOpacity,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                        header: true,
                        headingLevel: 1,
                        child: Text(
                          effectiveTitle,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.shellText,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                background: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 36, 20, 12),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: ExcludeSemantics(
                        excluding: t < 0.5,
                        child: Opacity(
                          opacity: largeTitleOpacity,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: (constraints.maxWidth - 40).clamp(
                                120.0,
                                double.infinity,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (eyebrow != null) ...[
                                  Text(
                                    eyebrow!.toUpperCase(),
                                    maxLines: textScale > 1.35 ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.shellMuted,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                ],
                                Semantics(
                                  header: true,
                                  headingLevel: 1,
                                  child: Text(
                                    largeTitle,
                                    maxLines: textScale > 1.35 ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.shellText,
                                      letterSpacing: -0.8,
                                      height: 1.1,
                                    ),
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
            ),
          );
        },
      ),
    );
  }
}
