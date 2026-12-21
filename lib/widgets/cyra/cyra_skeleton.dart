import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../localization/app_strings.dart';
import '../../theme/app_motion.dart';

/// Shimmer skeleton primitives. Use these instead of a bare
/// `CircularProgressIndicator` so content has a shape while it loads (no layout
/// jump when real data arrives).
class CyraSkeleton extends StatelessWidget {
  const CyraSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.radius = 8,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE5E5EA),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    if (AppMotion.reduced(context)) return box;
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE5E5EA),
      highlightColor: const Color(0xFFF2F2F7),
      period: const Duration(milliseconds: 1400),
      child: box,
    );
  }
}

/// A placeholder card matching the shape of [CyraCard]/[CyraListTile] content.
class CyraSkeletonCard extends StatelessWidget {
  const CyraSkeletonCard({super.key, this.lines = 2, this.hasLeading = true});

  final int lines;
  final bool hasLeading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (hasLeading) ...<Widget>[
            const CyraSkeleton(width: 44, height: 44, radius: 13),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int i = 0; i < lines; i++) ...<Widget>[
                  CyraSkeleton(
                    width: i == 0 ? 160 : double.infinity,
                    height: 12,
                  ),
                  if (i < lines - 1) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A column of [CyraSkeletonCard]s for list loading states.
class CyraSkeletonList extends StatelessWidget {
  const CyraSkeletonList({super.key, this.count = 5, this.padding});

  final int count;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Loading...'.tr(context),
      excludeSemantics: true,
      child: ListView(
        padding: padding ?? const EdgeInsets.all(16),
        children: <Widget>[
          for (int i = 0; i < count; i++) const CyraSkeletonCard(),
        ],
      ),
    );
  }
}
