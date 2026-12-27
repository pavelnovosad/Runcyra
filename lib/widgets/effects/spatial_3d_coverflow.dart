import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../localization/app_strings.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';

/// An interactive 3D cylindrical coverflow carousel that projects items along a curved
/// 3D cylindrical arc with perspective depth, scale tapering, dynamic floor reflection,
/// and smooth magnetic snapping.
class Spatial3DCoverflow extends StatefulWidget {
  const Spatial3DCoverflow({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.itemWidth = 260.0,
    this.itemHeight = 360.0,
    this.viewportFraction = 0.65,
    this.initialIndex = 0,
    this.perspective = 0.0018,
    this.maxRotationY = 0.65, // ~37 degrees max rotation
    this.depthTranslation = 140.0, // Push backward on Z axis
    this.enableReflection = true,
    this.enableHaptics = true,
    this.showNavigationControls = true,
    this.semanticLabel,
    this.onIndexChanged,
  });

  final int itemCount;
  final Widget Function(BuildContext context, int index, bool isCurrent)
  itemBuilder;
  final double itemWidth;
  final double itemHeight;
  final double viewportFraction;
  final int initialIndex;
  final double perspective;
  final double maxRotationY;
  final double depthTranslation;
  final bool enableReflection;
  final bool enableHaptics;
  final bool showNavigationControls;
  final String? semanticLabel;
  final ValueChanged<int>? onIndexChanged;

  @override
  State<Spatial3DCoverflow> createState() => _Spatial3DCoverflowState();
}

class _Spatial3DCoverflowState extends State<Spatial3DCoverflow> {
  late final PageController _pageController;
  double _currentPage = 0.0;
  int _lastSnappedIndex = 0;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _lastSnappedIndex = widget.initialIndex;
    _currentPage = widget.initialIndex.toDouble();
    _pageController = PageController(
      initialPage: widget.initialIndex,
      viewportFraction: widget.viewportFraction,
    )..addListener(_onScroll);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final double? page = _pageController.page;
    if (page != null) {
      _currentPage = page;

      final int snapped = page.round();
      if (snapped != _lastSnappedIndex &&
          snapped >= 0 &&
          snapped < widget.itemCount) {
        _lastSnappedIndex = snapped;
        if (widget.enableHaptics) {
          HapticService.selection();
        }
        widget.onIndexChanged?.call(snapped);
      }
    }
  }

  void _goToPage(int index) {
    if (widget.itemCount <= 0) return;
    final clamped = index.clamp(0, widget.itemCount - 1);
    if (clamped == _lastSnappedIndex &&
        (_pageController.hasClients
            ? (_pageController.page?.round() == clamped)
            : true)) {
      return;
    }
    _lastSnappedIndex = clamped;
    _currentPage = clamped.toDouble();
    if (widget.enableHaptics) {
      HapticService.selection();
    }
    widget.onIndexChanged?.call(clamped);
    if (!_pageController.hasClients) {
      setState(() {});
      return;
    }
    if (AppMotion.reduced(context)) {
      _pageController.jumpToPage(clamped);
      setState(() {});
    } else {
      _pageController.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canGoPrev = _lastSnappedIndex > 0;
    final bool canGoNext = _lastSnappedIndex < widget.itemCount - 1;

    final Widget pager = SizedBox(
      height: widget.itemHeight * (widget.enableReflection ? 1.38 : 1.0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _pageController,
            builder: (context, _) {
              final double currentPage =
                  _pageController.hasClients && _pageController.page != null
                  ? _pageController.page!
                  : _currentPage;

              return PageView.builder(
                controller: _pageController,
                itemCount: widget.itemCount,
                physics: const BouncingScrollPhysics(),
                clipBehavior: Clip.none,
                onPageChanged: (index) {
                  if (index != _lastSnappedIndex) {
                    setState(() => _lastSnappedIndex = index);
                  } else {
                    setState(() {});
                  }
                },
                itemBuilder: (context, index) {
                  final double distance = currentPage - index;
                  final double clampedDist = distance.clamp(-2.0, 2.0);

                  // 3D perspective rotation around Y
                  final double rotationY = -clampedDist * widget.maxRotationY;

                  // Scale tapers smoothly as distance increases
                  final double scale = (1.0 - clampedDist.abs() * 0.18).clamp(
                    0.65,
                    1.0,
                  );

                  // Translate along Z (push backward)
                  final double zTranslate =
                      -clampedDist.abs() * widget.depthTranslation;

                  // Opacity diminishes for distant cards
                  final double opacity = (1.0 - clampedDist.abs() * 0.35).clamp(
                    0.3,
                    1.0,
                  );

                  final bool isCurrent = distance.abs() < 0.5;
                  final bool reduced = AppMotion.reduced(context);

                  final Matrix4 transform = reduced
                      ? Matrix4.identity()
                      : (Matrix4.identity()
                          ..setEntry(3, 2, widget.perspective)
                          ..setTranslationRaw(0.0, 0.0, zTranslate)
                          ..rotateY(rotationY));

                  final Widget card = SizedBox(
                    width: widget.itemWidth,
                    height: widget.itemHeight,
                    child: widget.itemBuilder(context, index, isCurrent),
                  );

                  return Center(
                    child: RepaintBoundary(
                      child: Transform.scale(
                        scale: reduced ? 1.0 : scale,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: transform,
                          child: Opacity(
                            opacity: opacity,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Main 3D Card
                                card,

                                // 3D Floor Reflection (purely decorative)
                                if (widget.enableReflection) ...[
                                  const SizedBox(height: 8.0),
                                  ExcludeSemantics(
                                    child: ClipRect(
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        heightFactor: 0.30,
                                        child: Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.rotationX(math.pi),
                                          child: ShaderMask(
                                            shaderCallback: (Rect bounds) {
                                              return LinearGradient(
                                                begin: Alignment.bottomCenter,
                                                end: Alignment.topCenter,
                                                colors: [
                                                  Colors.black.withValues(
                                                    alpha: 0.35,
                                                  ),
                                                  Colors.transparent,
                                                ],
                                                stops: const [0.0, 0.85],
                                              ).createShader(bounds);
                                            },
                                            blendMode: BlendMode.dstIn,
                                            child: card,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          if (widget.showNavigationControls && widget.itemCount > 1) ...[
            Positioned(
              left: 4,
              child: IconButton.filledTonal(
                tooltip: 'Previous'.tr(context),
                onPressed: canGoPrev
                    ? () => _goToPage(_lastSnappedIndex - 1)
                    : null,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ),
            Positioned(
              right: 4,
              child: IconButton.filledTonal(
                tooltip: 'Next'.tr(context),
                onPressed: canGoNext
                    ? () => _goToPage(_lastSnappedIndex + 1)
                    : null,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      label: widget.semanticLabel,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _goToPage(_lastSnappedIndex - 1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _goToPage(_lastSnappedIndex + 1),
          const SingleActivator(LogicalKeyboardKey.home): () => _goToPage(0),
          const SingleActivator(LogicalKeyboardKey.end): () =>
              _goToPage(widget.itemCount - 1),
        },
        child: Focus(
          onFocusChange: (focused) {
            if (_focused != focused) {
              setState(() => _focused = focused);
            }
          },
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: _focused
                  ? Border.all(color: AppTheme.focusRingColor, width: 2.5)
                  : null,
            ),
            child: pager,
          ),
        ),
      ),
    );
  }
}
