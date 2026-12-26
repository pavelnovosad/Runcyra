import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/talent_node.dart';
import '../../theme/app_motion.dart';
import 'talent_backdrop.dart';
import 'talent_link_painter.dart';
import 'talent_node_card.dart';
import 'talent_tree_layout.dart';
import 'talent_tree_theme.dart';

/// The pannable / zoomable constellation: backdrop, energy rails and nodes.
///
/// The tree is authored in a fixed virtual canvas and mapped into the viewport
/// by an [InteractiveViewer], which keeps the layout identical on a phone and
/// on a tablet — only the amount you see at once changes.
class TalentConstellationView extends StatefulWidget {
  const TalentConstellationView({
    super.key,
    required this.constellation,
    required this.ambient,
    required this.controller,
    required this.availablePoints,
    required this.selectedId,
    required this.onSelect,
    required this.isUnlocked,
    this.resonance = 0,
    this.surgeChildId,
    this.surgeProgress = 0,
  });

  final TalentConstellation constellation;
  final Animation<double> ambient;
  final TransformationController controller;
  final int availablePoints;
  final String? selectedId;
  final ValueChanged<TalentNodePlacement> onSelect;

  /// Resolves the unlocked flag through the screen so state stays in one place.
  final bool Function(String id) isUnlocked;

  /// 0..1 share of the branch's resonance ladder that is active.
  final double resonance;

  final String? surgeChildId;
  final double surgeProgress;

  @override
  State<TalentConstellationView> createState() =>
      TalentConstellationViewState();
}

class TalentConstellationViewState extends State<TalentConstellationView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  final ValueNotifier<Offset> _parallaxNotifier = ValueNotifier<Offset>(
    Offset.zero,
  );
  final ValueNotifier<bool> _compactNotifier = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: TalentTreeMetrics.entrance,
    );
    widget.controller.addListener(_onTransform);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (AppMotion.reduced(context)) {
        _entrance.value = 1;
      } else {
        _entrance.forward();
      }
      _onTransform();
    });
  }

  @override
  void didUpdateWidget(covariant TalentConstellationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTransform);
      widget.controller.addListener(_onTransform);
    }
    if (oldWidget.constellation.branch != widget.constellation.branch) {
      _entrance
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTransform);
    _parallaxNotifier.dispose();
    _compactNotifier.dispose();
    _entrance.dispose();
    super.dispose();
  }

  void _onTransform() {
    final Matrix4 m = widget.controller.value;
    final double scale = m.getMaxScaleOnAxis();
    final Offset translation = Offset(
      m.getTranslation().x,
      m.getTranslation().y,
    );
    if ((translation - _parallaxNotifier.value).distance > 0.5) {
      _parallaxNotifier.value = translation;
    }
    final bool compact = scale < TalentTreeMetrics.orbThreshold;
    if (compact != _compactNotifier.value) {
      _compactNotifier.value = compact;
    }
  }

  TalentNodeState _stateOf(TalentNode node) {
    if (node.isMaxed) return TalentNodeState.unlocked;
    final String? prereq = node.prerequisiteId;
    if (prereq != null && !widget.isUnlocked(prereq)) {
      return TalentNodeState.locked;
    }
    if (node.nextRankCost > widget.availablePoints) {
      return TalentNodeState.tooExpensive;
    }
    return node.isUnlocked
        ? TalentNodeState.upgradable
        : TalentNodeState.available;
  }

  /// Ids from the root down to [id] — used to light the path to the selection.
  Set<String> _pathTo(String? id) {
    if (id == null) return const <String>{};
    final Set<String> chain = <String>{};
    String? cursor = id;
    while (cursor != null && chain.add(cursor)) {
      cursor = widget.constellation.placementOf(cursor)?.node.prerequisiteId;
    }
    return chain;
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = AppMotion.reduced(context);
    final TalentPalette palette = widget.constellation.palette;
    final Size canvas = TalentTreeMetrics.canvas;
    final Set<String> highlighted = _pathTo(widget.selectedId);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TalentBackdrop(
          palette: palette,
          animation: widget.ambient,
          parallaxListenable: _parallaxNotifier,
          resonance: widget.resonance,
          reducedMotion: reduced,
        ),
        InteractiveViewer(
          transformationController: widget.controller,
          minScale: TalentTreeMetrics.minScale,
          maxScale: TalentTreeMetrics.maxScale,
          // The canvas is deliberately larger than the viewport; without this
          // the child would be squeezed to viewport size and every node outside
          // it would stop hit-testing even though it still paints.
          constrained: false,
          boundaryMargin: const EdgeInsets.symmetric(
            horizontal: 160,
            vertical: 220,
          ),
          child: SizedBox(
            width: canvas.width,
            height: canvas.height,
            child: AnimatedBuilder(
              animation: _entrance,
              builder: (BuildContext context, Widget? child) {
                final double e = reduced
                    ? 1.0
                    : Curves.easeOutCubic.transform(_entrance.value);
                return Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: widget.ambient,
                            builder: (BuildContext context, Widget? _) {
                              return CustomPaint(
                                painter: TalentLinkPainter(
                                  links: widget.constellation.links,
                                  palette: palette,
                                  flow: reduced ? 0.25 : widget.ambient.value,
                                  reveal: e,
                                  highlightedIds: highlighted,
                                  surgeChildId: widget.surgeChildId,
                                  surge: widget.surgeProgress,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    ...widget.constellation.placements.map((
                      TalentNodePlacement p,
                    ) {
                      return _positioned(p, reduced, e);
                    }),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _positioned(
    TalentNodePlacement p,
    bool reduced,
    double entranceValue,
  ) {
    final Size card = TalentTreeMetrics.nodeCard;
    // Depth-staggered entrance so the tree grows outwards from the root.
    final double start = math.min(0.55, p.depth * 0.10);
    final double local = reduced
        ? 1.0
        : ((entranceValue - start) / (1 - start)).clamp(0.0, 1.0);

    return Positioned(
      left: p.center.dx - card.width / 2,
      top: p.center.dy - card.height / 2,
      width: card.width,
      height: card.height,
      child: RepaintBoundary(
        child: ValueListenableBuilder<bool>(
          valueListenable: _compactNotifier,
          builder: (BuildContext context, bool compact, Widget? _) {
            return TalentNodeCard(
              placement: p,
              palette: widget.constellation.palette,
              state: _stateOf(p.node),
              ambient: reduced ? kAlwaysDismissedAnimation : widget.ambient,
              entrance: local,
              compact: compact,
              selected: widget.selectedId == p.node.id,
              onTap: () => widget.onSelect(p),
            );
          },
        ),
      ),
    );
  }
}

/// Camera helpers for the constellation viewport.
class TalentCamera {
  TalentCamera._();

  /// Matrix that parks [canvasPoint] in a [viewport] at the given [scale].
  ///
  /// [verticalAnchor] chooses where the point lands vertically: 0.5 centres it,
  /// while the default 0.30 keeps the focused node in the upper third so the
  /// branches growing below it stay on screen.
  static Matrix4 focus(
    Offset canvasPoint,
    Size viewport,
    double scale, {
    double verticalAnchor = 0.30,
  }) {
    return Matrix4.identity()
      ..translateByDouble(
        viewport.width / 2 - canvasPoint.dx * scale,
        viewport.height * verticalAnchor - canvasPoint.dy * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// Matrix that fits the whole [bounds] into [viewport].
  static Matrix4 fit(Rect bounds, Size viewport) {
    if (viewport.isEmpty || bounds.isEmpty) return Matrix4.identity();
    final double scale = math
        .min(viewport.width / bounds.width, viewport.height / bounds.height)
        .clamp(TalentTreeMetrics.minScale, TalentTreeMetrics.maxScale);
    return focus(bounds.center, viewport, scale, verticalAnchor: 0.5);
  }
}
