import 'dart:ui';

import 'package:flutter/material.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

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
        (baseExpandedHeight * (1.0 + (textScale - 1.0) * 0.45));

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
      actions: actions != null
          ? <Widget>[...actions!, const SizedBox(width: 8)]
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
          final double delta = maxExtent - minExtent;
          final double t = delta > 0
              ? ((constraints.maxHeight - minExtent) / delta).clamp(0.0, 1.0)
              : 0.0;

          // As the bar collapses (t -> 0), the inline title fades in and the large title fades out
          final double inlineTitleOpacity = (1.0 - t).clamp(0.0, 1.0);
          final double largeTitleOpacity = t.clamp(0.0, 1.0);

          return ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: 18.0 * (1.0 - t * 0.5),
                sigmaY: 18.0 * (1.0 - t * 0.5),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: (0.82 + (1.0 - t) * 0.14).clamp(0.0, 0.96),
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
                  title: Opacity(
                    opacity: inlineTitleOpacity,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                        header: true,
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
                  background: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 36, 20, 12),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Opacity(
                          opacity: largeTitleOpacity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.bottomLeft,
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
                                      maxLines: 1,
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
                                    child: Text(
                                      largeTitle,
                                      maxLines: 1,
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
            ),
          );
        },
      ),
    );
  }
}
