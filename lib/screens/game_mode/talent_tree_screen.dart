import 'dart:async';
import 'package:flutter/material.dart';

import 'dart:ui' as ui;
import '../../data/talent_tree_data.dart';
import '../../localization/app_strings.dart';
import '../../models/game_mode_athlete.dart';
import '../../models/talent_ascension.dart';
import '../../models/talent_build.dart';
import '../../models/talent_node.dart';
import '../../models/talent_resonance.dart';
import '../../services/feedback/feedback_history_service.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../widgets/common/feedback_history_sheet.dart';
import '../../widgets/effects/ambient_loops.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/talent/talent_constellation_view.dart';
import '../../widgets/talent/talent_detail_panel.dart';
import '../../widgets/talent/talent_hud.dart';
import '../../widgets/talent/talent_list_view.dart';
import '../../widgets/talent/talent_resonance_bar.dart';
import '../../widgets/talent/talent_side_console.dart';
import '../../widgets/talent/talent_tree_layout.dart';
import '../../widgets/talent/talent_tree_theme.dart';
import '../../widgets/talent/talent_unlock_burst.dart';
import 'talent_biometrics_panel.dart';
import 'talent_camera_rig.dart';
import 'talent_tree_chrome.dart';
import 'talent_tree_repository.dart';
import 'talent_tree_state.dart';

export '../../models/talent_node.dart' show TalentNode;

/// The academy talent nexus: three explorable constellations of talents, a live
/// biometric radar and the point economy that connects them.
class TalentTreeScreen extends StatefulWidget {
  const TalentTreeScreen({
    super.key,
    required this.athlete,
    this.onAthleteSaved,
  });

  final GameModeAthlete athlete;
  final ValueChanged<GameModeAthlete>? onAthleteSaved;

  @override
  State<TalentTreeScreen> createState() => _TalentTreeScreenState();
}

class _TalentTreeScreenState extends State<TalentTreeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const TalentTreeRepository _repository = TalentTreeRepository();
  static const int _resetCost = 100;
  static const double _wideBreakpoint = 900;

  // ── Domain state ──────────────────────────────────────────────────────────
  /// Every rule of the point economy lives here; the widget only renders it.
  late final TalentTreeState _state;

  // ── View state ────────────────────────────────────────────────────────────
  late final TalentCameraRig _rig;
  int _branchIndex = 0;
  TalentNode? _selected;

  /// Linear fallback for the pan/zoom canvas. Turned on automatically when the
  /// platform reports a screen reader, and toggleable by anyone who prefers it.
  bool _listMode = false;
  bool _listModeForcedByA11y = false;

  // ── Motion ────────────────────────────────────────────────────────────────
  final AmbientLoops _loops = AmbientLoops();
  late final AnimationController _ambient;
  late final AnimationController _surge;
  late final AnimationController _burst;
  late final AnimationController _resonanceBanner;
  TalentResonance? _announcedResonance;

  String? _surgeChildId;
  Offset _burstOrigin = Offset.zero;
  String _burstLabel = '';

  StreamSubscription<Map<String, dynamic>>? _unitySub;

  TalentConstellation get _constellation => _state.constellations[_branchIndex];

  TalentPalette get _palette => _constellation.palette;

  TransformationController get _camera => _rig.controllerFor(_branchIndex);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _state = TalentTreeState(
      athlete: widget.athlete,
      branches: <List<TalentNode>>[
        TalentTreeData.speedTree(),
        TalentTreeData.enduranceTree(),
        TalentTreeData.mentalTree(),
      ],
      skillIdByNodeId: _activeSkillIds,
    );
    _rig = TalentCameraRig(_state.constellations.length);

    _ambient = _loops.add(
      AnimationController(vsync: this, duration: TalentTreeMetrics.ambientLoop),
    );
    _surge = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _burst = AnimationController(
      vsync: this,
      duration: TalentTreeMetrics.unlockBurst,
    );
    _resonanceBanner = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );

    _loadUnlockedTalents();

    _unitySub = UnityBridge.instance.stream.listen((
      Map<String, dynamic> payload,
    ) {
      if (!mounted) return;
      if ((payload['type'] as String? ?? '') != 'state_update') return;
      final Object? coins = payload['coins'];
      if (coins is num) setState(() => _state.coins = coins.toInt());
    });
    UnityBridge.instance.send('request_state', <String, dynamic>{});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loops.applyReducedMotion(AppMotion.reduced(context));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _loops.handleLifecycle(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _loops.dispose();
    _ambient.dispose();
    _surge.dispose();
    _burst.dispose();
    _resonanceBanner.dispose();
    _rig.dispose();
    _unitySub?.cancel();
    super.dispose();
  }

  // ── Persistence ───────────────────────────────────────────────────────────
  /// Entries are `id:rank`. Legacy saves stored a bare `id`, which meant the
  /// full bonus had already been applied to the athlete — so those load at max
  /// rank and the stats stay consistent.
  Future<void> _loadUnlockedTalents() async {
    final StoredBuild stored = await _repository.load();
    if (!mounted) return;
    setState(() {
      stored.ranksByNodeId.forEach((String id, int rank) {
        final TalentNode? node = _state.nodesById[id];
        if (node == null) return;
        // -1 marks a legacy entry that always meant "fully unlocked".
        node.rank = (rank == -1 ? node.maxRank : rank).clamp(1, node.maxRank);
      });

      // Saved stats already include every bonus the loaded build earned, so
      // record them as the baseline instead of applying them a second time.
      _state.adoptEarnedBonusesAsBaseline();

      final TalentLoadout loaded = TalentLoadout(
        stored.equippedSkills.take(kMaxEquippedSkills).toList(),
      );
      _state.loadout =
          (stored.hadStoredSlots
                  ? loaded
                  : loaded.autoFilledFrom(_state.ownedSkillIds))
              .prunedTo(_state.ownedSkillIds.toSet());

      _state.presets = stored.presets;
    });
  }

  Future<void> _saveTalents() async {
    HapticService.medium();
    await _repository.saveBuild(
      athlete: _state.updatedAthlete,
      nodes: _state.nodesById.values,
      ownedSkillIds: _state.ownedSkillIds,
      equippedSkillIds: _state.loadout.equipped,
    );

    if (!mounted) return;
    setState(() => _state.dirty = false);
    showTalentToast(
      context,
      'Talent tree saved · rating {rating}%'.trWith({
        'rating': '${_state.overall}',
      }),
      icon: Icons.cloud_done_rounded,
      color: const Color(0xFF10B981),
    );
    widget.onAthleteSaved?.call(_state.updatedAthlete);
    Navigator.of(context).pop();
  }

  /// Talent node id -> the skill id the Unity runtime expects.
  static const Map<String, String> _activeSkillIds = <String, String>{
    'sp_active_adrenaline': 'adrenaline_overdrive',
    'sp_active_kinetic': 'kinetic_surge',
    'sp_active_hyperdrive': 'hyperdrive',
    'end_active_matrix': 'aerobic_lung_matrix',
    'end_active_wind': 'wind_rider',
    'end_active_oxygenation': 'oxygenation_surge',
    'men_active_zone': 'zone_focus',
    'men_active_will': 'iron_will',
    'men_active_transcendence': 'zen_transcendence',
  };

  // ── Point economy ─────────────────────────────────────────────────────────
  void _describeAscension(TalentAscension ascension) => showAscensionToast(
    context,
    ascension: ascension,
    achieved: _state.activeAscensions.contains(ascension.id),
    palette: _palette,
  );

  void _describeResonance(TalentResonance resonance) => showResonanceToast(
    context,
    resonance: resonance,
    achieved: _state.activeResonances.contains(resonance.id),
    palette: _palette,
  );

  void _allocateStat(String key) {
    if (!_state.allocateStat(key)) return;
    setState(() {});
    HapticService.light();
  }

  /// Buys the next rank of [node] and plays whatever the spend unlocked.
  void _investInTalent(TalentNode node) {
    final Offset origin = _screenPositionOf(node.id);
    final InvestOutcome outcome = _state.invest(node);

    final String? blocked = outcome.blockedBy;
    if (blocked != null) {
      showTalentToast(
        context,
        'Unlock first: {blocked}'.trWith({'blocked': blocked}),
        icon: Icons.lock_rounded,
        color: const Color(0xFFF87171),
      );
      return;
    }
    if (!outcome.applied) return;

    setState(() {
      _selected = node;
      _burstLabel = outcome.firstRank
          ? '+${outcome.gain} ${TalentStatPalette.label(node.statKey)}'
          : 'RANK {rank} · +{gain} {stat}'.trWith({
              'rank': '${outcome.newRank}',
              'gain': '${outcome.gain}',
              'stat': TalentStatPalette.label(node.statKey),
            });
      _burstOrigin = origin;
      _surgeChildId = node.id;
    });

    HapticService.heavy();
    if (!AppMotion.reduced(context)) {
      _surge.forward(from: 0);
      _burst.forward(from: 0);
    }

    final TalentResonance? resonance = outcome.unlockedResonance;
    if (resonance != null) {
      _announcedResonance = resonance;
      FeedbackHistoryService.instance.record(
        'T${resonance.tier} ${resonance.title}: ${resonance.description}',
        source: FeedbackSource.talent,
      );
      _resonanceBanner.forward(from: 0);
    }
    final TalentAscension? ascension = outcome.unlockedAscension;
    if (ascension != null) {
      showTalentToast(
        context,
        'Convergence C{tier}: {title}'.trWith({
          'tier': '${ascension.tier}',
          'title': ascension.title,
        }),
        icon: Icons.workspaces_rounded,
        color: Colors.white,
      );
    }
  }

  /// Buys the first rank of every locked node on the way to [target], in order.
  void _unlockPath(TalentNode target) {
    final List<TalentNode> path = _constellation.lockedPathTo(target.id);
    if (path.isEmpty) return;

    final int cost = _constellation.lockedPathCost(target.id);
    if (cost > _state.points) {
      showTalentToast(
        context,
        'Need {points} more for the full path.'.trWith({
          'points': '{n} point|{n} points|{n} points'.trPlural(
            cost - _state.points,
          ),
        }),
        icon: Icons.route_rounded,
        color: const Color(0xFFF87171),
      );
      return;
    }

    for (final TalentNode node in path) {
      _investInTalent(node);
    }
    showTalentToast(
      context,
      'Unlocked {nodes} for {points}.'.trWith({
        'nodes': '{n} node|{n} nodes|{n} nodes'.trPlural(path.length),
        'points': '{n} point|{n} points|{n} points'.trPlural(cost),
      }),
      icon: Icons.route_rounded,
      color: _palette.spark,
    );
  }

  Offset _screenPositionOf(String nodeId) =>
      _rig.screenPositionOf(_branchIndex, _constellation, nodeId);

  // ── Loadout ───────────────────────────────────────────────────────────────
  void _toggleEquipped(TalentNode node) {
    if (!_state.toggleEquipped(node)) {
      showTalentToast(
        context,
        'Slots are full — remove something first.'.tr(),
        icon: Icons.bolt_rounded,
        color: const Color(0xFFFF6B6B),
      );
      return;
    }
    HapticService.selection();
    setState(() {});
  }

  // ── Respec ────────────────────────────────────────────────────────────────
  Future<void> _refundRank(TalentNode node) async {
    final RefundVerdict preview = TalentRespec.verdict(
      node: node,
      allNodes: _state.nodesById.values,
      coins: _state.coins,
    );
    if (!preview.allowed) {
      showTalentToast(
        context,
        preview.blockedBy ?? 'This rank cannot be refunded now.'.tr(),
        icon: Icons.undo_rounded,
        color: const Color(0xFFF87171),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Refund talent rank?'.tr(dialogContext)),
        content: Text(
          'Refund {points} from "{name}" for {coins}?'.trWith({
            'points': '{n} point|{n} points|{n} points'.trPlural(
              preview.refundedPoints,
              dialogContext,
            ),
            'name': node.title,
            'coins': '{n} coin|{n} coins|{n} coins'.trPlural(
              preview.coinCost,
              dialogContext,
            ),
          }, dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
            ),
            child: Text('Refund'.tr(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final RefundVerdict verdict = _state.refundRank(node);
    if (!verdict.allowed) return;

    setState(() {});
    HapticService.medium();
    _repository.spendCoins(amount: verdict.coinCost, reason: 'talent_refund');
    showTalentToast(
      context,
      'Refunded {points} for {coins}.'.trWith({
        'points': '{n} point|{n} points|{n} points'.trPlural(
          verdict.refundedPoints,
        ),
        'coins': '{n} coin|{n} coins|{n} coins'.trPlural(verdict.coinCost),
      }),
      icon: Icons.undo_rounded,
      color: _palette.spark,
    );
  }

  // ── Presets ───────────────────────────────────────────────────────────────
  Future<void> _savePresets() => _repository.savePresets(_state.presets);

  Future<void> _openPresets() {
    HapticService.selection();
    return showTalentPresetsSheet(
      context,
      palette: _palette,
      presets: () => _state.presets,
      currentRankTotal: () => _state.totalRanks,
      planFor: _state.planFor,
      onSaveCurrent: (String name) async {
        setState(() {
          _state.upsertPreset(
            TalentBuildPreset(
              name: name,
              ranks: _state.currentRanks,
              equipped: _state.loadout.equipped,
              savedAt: DateTime.now(),
            ),
          );
        });
        await _savePresets();
      },
      onDelete: (TalentBuildPreset preset) async {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            scrollable: true,
            title: Text('Delete preset?'.tr(dialogContext)),
            content: Text(preset.name),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text('Cancel'.tr(dialogContext)),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB91C1C),
                ),
                child: Text('Delete'.tr(dialogContext)),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
        setState(() => _state.removePreset(preset.name));
        await _savePresets();
      },
      onApply: _applyPreset,
      suggestedName: () => 'Build ${_state.presets.length + 1}',
    );
  }

  Future<void> _applyPreset(TalentBuildPreset preset) async {
    final BuildSwitchPlan plan = _state.planFor(preset);
    if (plan.coinCost > 0 || _state.totalRanks > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: Text('Load talent preset?'.tr(dialogContext)),
          content: Text(
            plan.coinCost > 0
                ? 'Load "{name}" for {cost} coins? Current build ranks will be replaced.'
                      .trWith({
                        'name': preset.name,
                        'cost': plan.coinCost,
                      }, dialogContext)
                : 'Load "{name}" and replace your current build ranks?'.trWith({
                    'name': preset.name,
                  }, dialogContext),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('Cancel'.tr(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Load'.tr(dialogContext)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    if (!_state.applyPreset(preset)) return;

    setState(() => _selected = null);
    HapticService.heavy();
    if (plan.coinCost > 0) {
      _repository.spendCoins(amount: plan.coinCost, reason: 'talent_preset');
    }
    showTalentToast(
      context,
      'Build "{name}" loaded.'.trWith({'name': preset.name}),
      icon: Icons.bookmarks_rounded,
      color: _palette.spark,
    );
  }

  // ── Camera ────────────────────────────────────────────────────────────────
  void _focusNode(String nodeId, {double? scale}) {
    setState(
      () => _rig.focusNode(_branchIndex, _constellation, nodeId, scale: scale),
    );
  }

  /// Toggles between the bird's-eye overview and a readable close-up centred on
  /// the current selection.
  void _toggleOverview() {
    if (!_rig.hasViewport) return;
    HapticService.selection();
    setState(() {
      if (!_rig.overview) {
        _rig.fit(_branchIndex, _constellation);
        return;
      }
      final TalentNode? selected = _selected;
      if (selected != null) {
        _rig.focusNode(_branchIndex, _constellation, selected.id);
      } else {
        _rig.frameSuggestion(_branchIndex, _constellation, _state.points);
      }
    });
  }

  void _jumpToSuggestion() {
    final TalentNodePlacement? next = _constellation.nextSuggestion(
      _state.points,
    );
    if (next == null) {
      showTalentToast(
        context,
        _state.points == 0
            ? 'No free points — win a race and come back.'.tr()
            : 'Nothing left to unlock in this branch.'.tr(),
        icon: Icons.explore_off_rounded,
        color: _palette.core,
      );
      return;
    }
    HapticService.selection();
    setState(() {
      _selected = next.node;
      _rig.focusNode(_branchIndex, _constellation, next.node.id);
    });
  }

  void _zoomBy(double factor) {
    setState(() => _rig.zoomBy(_branchIndex, factor));
  }

  void _selectBranch(int index) {
    if (index == _branchIndex) return;
    HapticService.selection();
    setState(() {
      _branchIndex = index;
      _selected = null;
      _surgeChildId = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(
        () => _rig.frameSuggestion(
          index,
          _state.constellations[index],
          _state.points,
        ),
      );
    });
  }

  // ── Reset ─────────────────────────────────────────────────────────────────
  Future<void> _resetTalentsPrompt() async {
    if (_state.coins < _resetCost) {
      await showTalentDialog(
        context,
        palette: _palette,
        title: 'Not enough coins'.tr(),
        body: 'Resetting talents costs {cost}. You only have {coins}.'.trWith({
          'cost': '{n} coin|{n} coins|{n} coins'.trPlural(_resetCost),
          'coins': '${_state.coins}',
        }),
        confirmLabel: null,
      );
      return;
    }
    final bool confirmed =
        await showTalentDialog(
          context,
          palette: _palette,
          title: 'Reset talents?'.tr(),
          body:
              'Refunds all invested points and restores attributes to base level. Costs {cost}.'
                  .trWith({
                    'cost': '{n} coin|{n} coins|{n} coins'.trPlural(_resetCost),
                  }),
          confirmLabel: 'CONFIRM'.tr(),
        ) ??
        false;
    if (confirmed) await _performReset();
  }

  Future<void> _performReset() async {
    HapticService.heavy();
    late final int refunded;
    setState(() {
      refunded = _state.resetAll();
      _selected = null;
      _surgeChildId = null;
    });

    await _repository.clearBuild(_state.updatedAthlete);

    if (!mounted) return;
    showTalentToast(
      context,
      'Talents reset · refunded {points}'.trWith({
        'points': '{n} point|{n} points|{n} points'.trPlural(refunded),
      }),
      icon: Icons.restart_alt_rounded,
      color: const Color(0xFFF59E0B),
    );
  }

  Future<void> _confirmExit() async {
    if (await confirmDiscardChanges(
          context,
          dirty: _state.dirty,
          palette: _palette,
        ) &&
        mounted) {
      Navigator.of(context).pop();
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final bool wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    _loops.applyReducedMotion(AppMotion.reduced(context));

    // A screen reader cannot drive a pan/zoom canvas, so switch to the list the
    // first time we see one enabled.
    if (!_listModeForcedByA11y &&
        MediaQuery.maybeOf(context)?.accessibleNavigation == true) {
      _listModeForcedByA11y = true;
      _listMode = true;
    }

    return PopScope(
      canPop: !_state.dirty,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF02040A),
        body: CyraFocusVisibilityScope(
          bottomObscuredHeight: wide ? 0 : 88,
          child: Column(
            children: <Widget>[
              TalentHud(
                palette: _palette,
                ambient: _ambient,
                archetype: widget.athlete.archetype.tr(),
                subtitle: 'Academy Lvl {level} • {tier}'.trWith({
                  'level': '${widget.athlete.academyLevel}',
                  'tier': widget.athlete.academyTier,
                }),
                overall: _state.overall,
                points: _state.points,
                coins: _state.coins,
                dirty: _state.dirty,
                onBack: _confirmExit,
                onReset: _resetTalentsPrompt,
                onOpenPresets: _openPresets,
                onOpenHistory: () => FeedbackHistorySheet.show(context),
                onSave: _saveTalents,
              ),
              Expanded(
                child: Row(
                  children: <Widget>[
                    if (wide)
                      SizedBox(
                        width: 336,
                        // The console grew past a laptop screen once resonance and
                        // the projection joined it, so the rail scrolls.
                        child: SingleChildScrollView(
                          child: _buildConsole(padded: true),
                        ),
                      ),
                    Expanded(child: _buildStage(wide)),
                  ],
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: wide ? null : _buildStatsFab(),
      ),
    );
  }

  Widget _buildStage(bool wide) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (viewport != _rig.viewport) {
          _rig.viewport = viewport;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _ensureInitialCamera(),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (_listMode)
              TalentListView(
                constellation: _constellation,
                ambient: _ambient,
                availablePoints: _state.points,
                selectedId: _selected?.id,
                isUnlocked: (String id) =>
                    _state.nodesById[id]?.isUnlocked ?? false,
                onSelect: (TalentNodePlacement p) {
                  HapticService.selection();
                  setState(() => _selected = p.node);
                },
              )
            else
              AnimatedBuilder(
                animation: _surge,
                builder: (BuildContext context, Widget? child) {
                  return TalentConstellationView(
                    key: ValueKey<int>(_branchIndex),
                    constellation: _constellation,
                    ambient: _ambient,
                    controller: _camera,
                    availablePoints: _state.points,
                    selectedId: _selected?.id,
                    isUnlocked: (String id) =>
                        _state.nodesById[id]?.isUnlocked ?? false,
                    resonance: _state.resonanceShareOf(_constellation.branch),
                    onSelect: (TalentNodePlacement p) {
                      HapticService.selection();
                      setState(() => _selected = p.node);
                    },
                    surgeChildId: _surgeChildId,
                    surgeProgress: _surge.value,
                  );
                },
              ),
            Positioned(
              left: 12,
              right: 12,
              top: 10,
              child: TalentBranchSwitcher(
                constellations: _state.constellations,
                selectedIndex: _branchIndex,
                onSelect: _selectBranch,
              ),
            ),
            Positioned(right: 12, top: 82, child: _buildCameraControls()),
            Positioned(
              left: 12,
              right: 12,
              bottom: wide ? 12 : 88,
              child: _buildDetailSlot(),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 78,
              child: AnimatedBuilder(
                animation: _resonanceBanner,
                builder: (BuildContext context, Widget? child) {
                  final TalentResonance? r = _announcedResonance;
                  if (r == null) return const SizedBox.shrink();
                  return Center(
                    child: TalentResonanceBanner(
                      resonance: r,
                      palette: TalentPalette.of(r.branch),
                      progress: _resonanceBanner.value,
                    ),
                  );
                },
              ),
            ),
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _burst,
                builder: (BuildContext context, Widget? child) =>
                    TalentUnlockBurst(
                      origin: _burstOrigin,
                      palette: _palette,
                      progress: _burst.value,
                      label: _burstLabel,
                    ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _ensureInitialCamera() {
    if (!mounted || !_rig.isUnpositioned(_branchIndex)) return;
    _rig.frameSuggestion(_branchIndex, _constellation, _state.points);
  }

  Widget _buildDetailSlot() {
    return AnimatedSwitcher(
      duration: AppMotion.adapt(context, const Duration(milliseconds: 320)),
      switchInCurve: Curves.easeOutQuint,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (Widget child, Animation<double> anim) =>
          FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.16),
                end: Offset.zero,
              ).animate(anim),
              child: child,
            ),
          ),
      child: _detailPanel(),
    );
  }

  Widget _detailPanel() {
    final TalentNode? node = _selected;
    final TalentResonance? resonance = _announcedResonance;
    final Widget? resonanceSummaryCard = resonance == null
        ? null
        : Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 520),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1224).withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: TalentPalette.of(
                  resonance.branch,
                ).core.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'T${resonance.tier} · ${resonance.title}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        resonance.description,
                        style: const TextStyle(
                          color: Color(0xFFD1D5DB),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close'.tr(context),
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _announcedResonance = null),
                ),
              ],
            ),
          );
    if (node == null) {
      if (resonanceSummaryCard != null) {
        return KeyedSubtree(
          key: const ValueKey<String>('resonance-summary-only'),
          child: resonanceSummaryCard,
        );
      }
      return const SizedBox.shrink(key: ValueKey<String>('no-selection'));
    }
    // The node is captured here rather than read from `_selected` inside the
    // callbacks, so a selection change can never redirect a spend mid-gesture.
    return Column(
      key: ValueKey<String>(node.id),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?resonanceSummaryCard,
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            // Never let the panel eat the whole stage — it has to stay a HUD over
            // the constellation, not a full-screen sheet.
            maxHeight: _rig.viewport.isEmpty
                ? 420
                : _rig.viewport.height * 0.62,
          ),
          child: TalentDetailPanel(
            node: node,
            palette: _palette,
            ambient: _ambient,
            currentValue: _state.statOf(node.statKey),
            availablePoints: _state.points,
            prerequisite: node.prerequisiteId == null
                ? null
                : _state.nodesById[node.prerequisiteId!],
            pathCost: _constellation.lockedPathCost(node.id),
            pathLength: _constellation.lockedPathTo(node.id).length,
            refund: TalentRespec.verdict(
              node: node,
              allNodes: _state.nodesById.values,
              coins: _state.coins,
            ),
            onRefund: () => _refundRank(node),
            isUltimate: _activeSkillIds.containsKey(node.id),
            isEquipped: _state.loadout.contains(_activeSkillIds[node.id] ?? ''),
            canEquip: !_state.loadout.isFull,
            onToggleEquipped: () => _toggleEquipped(node),
            onUnlock: () => _investInTalent(node),
            onUnlockPath: () => _unlockPath(node),
            onClose: () => setState(() => _selected = null),
            onFocus: () => _focusNode(node.id),
          ),
        ),
      ],
    );
  }

  Widget _buildCameraControls() {
    if (_listMode) {
      return TalentCameraButton(
        icon: Icons.hub_rounded,
        tooltip: 'Back to constellation'.tr(),
        palette: _palette,
        onTap: _toggleListMode,
      );
    }
    return TalentCameraControls(
      palette: _palette,
      overview: _rig.overview,
      hasSuggestion: _constellation.nextSuggestion(_state.points) != null,
      onJumpToSuggestion: _jumpToSuggestion,
      onToggleOverview: _toggleOverview,
      onZoomIn: () => _zoomBy(1.25),
      onZoomOut: () => _zoomBy(0.8),
      onToggleListMode: _toggleListMode,
    );
  }

  void _toggleListMode() {
    HapticService.selection();
    setState(() => _listMode = !_listMode);
  }

  Widget _buildStatsFab() {
    return FloatingActionButton.extended(
      backgroundColor: _palette.core.withValues(alpha: 0.18),
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _palette.core.withValues(alpha: 0.45)),
      ),
      onPressed: () => showTalentBiometricsSheet(
        context,
        palette: _palette,
        panel: _buildConsole(padded: true),
      ),
      icon: const Icon(Icons.radar_rounded, size: 18),
      label: Text(
        'BIOMETRICS · {overall}'.trWith({'overall': '${_state.overall}'}),
        style: const TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 12,
          letterSpacing: 0.6,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  /// Radar + attribute rails. Shared by the wide side rail and the phone sheet.
  Widget _buildConsole({required bool padded}) {
    return TalentBiometricsPanel(
      state: _state,
      palette: _palette,
      branch: _constellation.branch,
      ambient: _ambient,
      selected: _selected,
      padded: padded,
      onAllocate: _allocateStat,
      onSelectNode: (TalentNode node) => setState(() => _selected = node),
      onEmptySlotTap: () => showTalentToast(
        context,
        'Select an ultimate talent in the tree and insert it into a slot.'.tr(),
        icon: Icons.bolt_rounded,
        color: const Color(0xFFFF6B6B),
      ),
      onTapResonance: _describeResonance,
      onTapAscension: _describeAscension,
    );
  }
}
