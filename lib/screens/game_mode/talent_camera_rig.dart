import 'package:flutter/material.dart';

import '../../models/talent_node.dart';
import '../../widgets/talent/talent_constellation_view.dart';
import '../../widgets/talent/talent_tree_layout.dart';
import '../../widgets/talent/talent_tree_theme.dart';

/// Owns one pan/zoom camera per branch and every move it can make.
///
/// The screen used to interleave camera maths with the point economy and the
/// layout; keeping the viewport, the controllers and the framing rules together
/// means a camera change is one file, and disposing them can't be forgotten.
class TalentCameraRig {
  TalentCameraRig(int branchCount)
    : _controllers = List<TransformationController>.generate(
        branchCount,
        (_) => TransformationController(),
      );

  final List<TransformationController> _controllers;

  Size viewport = Size.zero;

  /// True while the whole branch is framed and nodes render as orbs.
  bool overview = false;

  TransformationController controllerFor(int branchIndex) =>
      _controllers[branchIndex];

  bool get hasViewport => !viewport.isEmpty;

  /// True before the camera has ever been positioned for this branch.
  bool isUnpositioned(int branchIndex) =>
      _controllers[branchIndex].value == Matrix4.identity();

  /// Screen position of a node, for anchoring effects over the canvas.
  Offset screenPositionOf(
    int branchIndex,
    TalentConstellation constellation,
    String nodeId,
  ) {
    final TalentNodePlacement? placement = constellation.placementOf(nodeId);
    if (placement == null) return viewport.center(Offset.zero);
    return MatrixUtils.transformPoint(
      _controllers[branchIndex].value,
      placement.center,
    );
  }

  void focusOn(int branchIndex, Offset canvasPoint, {double? scale}) {
    if (!hasViewport) return;
    _controllers[branchIndex].value = TalentCamera.focus(
      canvasPoint,
      viewport,
      scale ?? TalentTreeMetrics.readableScale(viewport),
    );
  }

  void focusNode(
    int branchIndex,
    TalentConstellation constellation,
    String nodeId, {
    double? scale,
  }) {
    final TalentNodePlacement? placement = constellation.placementOf(nodeId);
    if (placement == null) return;
    focusOn(branchIndex, placement.center, scale: scale);
    overview = false;
  }

  void fit(int branchIndex, TalentConstellation constellation) {
    if (!hasViewport) return;
    _controllers[branchIndex].value = TalentCamera.fit(
      constellation.bounds,
      viewport,
    );
    overview = true;
  }

  /// Frames whichever node the athlete should look at next.
  void frameSuggestion(
    int branchIndex,
    TalentConstellation constellation,
    int availablePoints,
  ) {
    if (!hasViewport) return;
    final TalentNodePlacement focus =
        constellation.nextSuggestion(availablePoints) ??
        constellation.placements.first;
    focusOn(branchIndex, focus.center);
    overview = false;
  }

  void zoomBy(int branchIndex, double factor) {
    if (!hasViewport) return;
    final Matrix4 matrix = _controllers[branchIndex].value;
    final double scale = (matrix.getMaxScaleOnAxis() * factor).clamp(
      TalentTreeMetrics.minScale,
      TalentTreeMetrics.maxScale,
    );
    final Offset centre = MatrixUtils.transformPoint(
      Matrix4.inverted(matrix),
      viewport.center(Offset.zero),
    );
    focusOn(branchIndex, centre, scale: scale);
    overview = false;
  }

  void dispose() {
    for (final TransformationController controller in _controllers) {
      controller.dispose();
    }
  }
}
