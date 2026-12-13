import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../models/talent_ascension.dart';
import '../../models/talent_node.dart';
import '../../models/talent_resonance.dart';
import '../../services/haptic_service.dart';
import '../../widgets/talent/talent_ascension_strip.dart';
import '../../widgets/talent/talent_loadout_bar.dart';
import '../../widgets/talent/talent_side_console.dart';
import '../../widgets/talent/talent_tree_theme.dart';
import 'talent_tree_state.dart';

/// The biometrics console: radar, resonance, convergence, race slots and the
/// projection, assembled from the live [TalentTreeState].
///
/// It is one panel shown in two places — a permanent rail on wide layouts and a
/// bottom sheet on phones — so it lives outside the screen and takes its state
/// explicitly rather than being duplicated.
class TalentBiometricsPanel extends StatefulWidget {
  const TalentBiometricsPanel({
    super.key,
    required this.state,
    required this.palette,
    required this.branch,
    required this.ambient,
    required this.selected,
    required this.padded,
    required this.onAllocate,
    required this.onSelectNode,
    required this.onEmptySlotTap,
    required this.onTapResonance,
    required this.onTapAscension,
  });

  final TalentTreeState state;
  final TalentPalette palette;
  final TalentBranch branch;
  final Animation<double> ambient;
  final TalentNode? selected;
  final bool padded;

  /// Spends one point on a raw attribute. Returns after the state changed.
  final ValueChanged<String> onAllocate;
  final ValueChanged<TalentNode> onSelectNode;
  final VoidCallback onEmptySlotTap;
  final ValueChanged<TalentResonance> onTapResonance;
  final ValueChanged<TalentAscension> onTapAscension;

  @override
  State<TalentBiometricsPanel> createState() => _TalentBiometricsPanelState();
}

class _TalentBiometricsPanelState extends State<TalentBiometricsPanel> {
  @override
  Widget build(BuildContext context) {
    final TalentTreeState state = widget.state;

    return TalentSideConsole(
      stats: state.stats,
      preview: state.previewStatsFor(widget.selected),
      palette: widget.palette,
      ambient: widget.ambient,
      overall: state.overall,
      availablePoints: state.points,
      highlightKey: widget.selected?.statKey,
      projection: state.projection,
      projectionPreview: state.previewProjectionFor(widget.selected),
      resonanceLadder: TalentResonanceData.forBranch(widget.branch),
      branchCompletion: state.constellations
          .firstWhere((dynamic c) => c.branch == widget.branch)
          .completion,
      onTapResonance: widget.onTapResonance,
      loadoutBar: TalentLoadoutBar(
        loadout: state.loadout,
        skillNodes: state.ultimateNodes,
        skillIdByNodeId: state.skillIdByNodeId,
        ambient: widget.ambient,
        onTapSlot: widget.onSelectNode,
        onTapEmpty: widget.onEmptySlotTap,
      ),
      ascensionStrip: TalentAscensionStrip(
        weakestCompletion: state.weakestBranchCompletion,
        activeIds: state.activeAscensions,
        onTapTier: widget.onTapAscension,
      ),
      padding: EdgeInsets.all(widget.padded ? 16 : 0),
      onAllocate: (String key) {
        widget.onAllocate(key);
        // The sheet keeps its own element tree, so it has to rebuild itself
        // after the screen mutates the shared state.
        setState(() {});
      },
    );
  }
}

/// Opens the panel as a draggable sheet — the phone layout's entry point.
Future<void> showTalentBiometricsSheet(
  BuildContext context, {
  required Widget panel,
  required TalentPalette palette,
}) {
  HapticService.selection();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (BuildContext context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (BuildContext context, ScrollController scrollController) =>
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFA091426), Color(0xF0040711)],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: palette.core.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Column(
                  children: <Widget>[
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.core.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        child: panel,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    ),
  );
}
