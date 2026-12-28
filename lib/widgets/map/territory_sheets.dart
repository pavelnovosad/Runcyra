import 'dart:math' as math;
import '../cyra/modal_semantics_scope.dart';

import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_selector_group.dart';
import 'package:flutter/semantics.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../models/map/territory_models.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import 'territory_share_card_modal.dart';
import '../cyra/cyra_focusable_tap.dart';
import '../../localization/app_strings.dart';

class TerritoryCommandSheet extends StatefulWidget {
  final TerritorySnapshot snapshot;
  final ValueChanged<TerritoryColorPreset> onSelectColor;
  final Future<TerritorySnapshot> Function(TerritoryLeague)? onSelectLeague;
  final ValueChanged<CapturedTerritory> onFocusTerritory;
  final VoidCallback onStartRun;

  const TerritoryCommandSheet({
    super.key,
    required this.snapshot,
    required this.onSelectColor,
    this.onSelectLeague,
    required this.onFocusTerritory,
    required this.onStartRun,
  });

  static Future<void> show({
    required BuildContext context,
    required TerritorySnapshot snapshot,
    required ValueChanged<TerritoryColorPreset> onSelectColor,
    Future<TerritorySnapshot> Function(TerritoryLeague)? onSelectLeague,
    required ValueChanged<CapturedTerritory> onFocusTerritory,
    required VoidCallback onStartRun,
  }) {
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Territory command'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.shellSurface,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TerritoryCommandSheet(
        snapshot: snapshot,
        onSelectColor: onSelectColor,
        onSelectLeague: onSelectLeague,
        onFocusTerritory: onFocusTerritory,
        onStartRun: onStartRun,
      ),
    );
  }

  @override
  State<TerritoryCommandSheet> createState() => _TerritoryCommandSheetState();
}

class _TerritoryCommandSheetState extends State<TerritoryCommandSheet> {
  int _selectedTab = 0; // 0: Přehled, 1: Moje území, 2: Boje
  late TerritoryColorPreset _activeColor;
  late TerritorySnapshot _currentSnapshot;

  @override
  void initState() {
    super.initState();
    _currentSnapshot = widget.snapshot;
    _activeColor = widget.snapshot.playerColorPreset;
  }

  Future<void> _switchLeague(TerritoryLeague league) async {
    if (league == _currentSnapshot.activeLeague ||
        widget.onSelectLeague == null) {
      return;
    }
    HapticService.selection();
    final updated = await widget.onSelectLeague!(league);
    if (!mounted) return;
    setState(() {
      _currentSnapshot = updated;
      _activeColor = updated.playerColorPreset;
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TERITORIÁLNÍ MAPA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _activeColor.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Semantics(
                          header: true,
                          headingLevel: 2,
                          child: const Text(
                            'Obsazování území',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _activeColor.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          size: 14,
                          color: _activeColor.color,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '#${_currentSnapshot.playerRank}',
                          style: TextStyle(
                            color: _activeColor.color,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final league in TerritoryLeague.values) ...[
                    if (league != TerritoryLeague.values.first)
                      const SizedBox(width: 8),
                    CyraFocusableTap(
                      onTap: () => _switchLeague(league),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _currentSnapshot.activeLeague == league
                              ? _activeColor.color
                              : AppTheme.shellBackground,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _currentSnapshot.activeLeague == league
                                ? _activeColor.color
                                : AppTheme.shellBorder,
                          ),
                        ),
                        child: Text(
                          'Liga: ${league.label}',
                          style: TextStyle(
                            color: _currentSnapshot.activeLeague == league
                                ? Colors.white
                                : AppTheme.shellMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (_currentSnapshot.empireBonusPercent > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Impérium +${_currentSnapshot.empireBonusPercent} %',
                        style: const TextStyle(
                          color: Color(0xFFB45309),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSegmentedControl(),
              const SizedBox(height: 16),
              Flexible(
                child: SingleChildScrollView(
                  child: _selectedTab == 0
                      ? _buildOverviewTab()
                      : (_selectedTab == 1
                            ? _buildTerritoriesTab()
                            : _buildEventsTab()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedControl() {
    const labels = ['Přehled', 'Moje území', 'Boje'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Semantics(
        role: SemanticsRole.tabBar,
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: List.generate(labels.length, (i) {
            final selected = _selectedTab == i;
            return Expanded(
              child: CyraFocusableTap(
                selected: selected,
                inMutuallyExclusiveGroup: true,
                semanticRole: SemanticsRole.tab,
                onTap: () {
                  HapticService.selection();
                  setState(() => _selectedTab = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.shellSurface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        color: selected
                            ? AppTheme.shellText
                            : AppTheme.shellMuted,
                        fontSize: 12.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final snap = _currentSnapshot;
    final topArea = snap.leaderboard.isEmpty
        ? 1.0
        : math.max(1.0, snap.leaderboard.first.totalAreaM2);
    final leader = snap.leaderboard.isNotEmpty ? snap.leaderboard.first : null;
    final gapToLeaderM2 = leader != null && !leader.isPlayer
        ? math.max(0.0, leader.totalAreaM2 - snap.totalPlayerAreaM2)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _activeColor.color.withValues(alpha: 0.14),
                AppTheme.shellBackground,
              ],
            ),
            border: Border.all(
              color: _activeColor.color.withValues(alpha: 0.30),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MOJE CELKOVÁ PLOCHA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Text(
                            formatTerritoryArea(snap.totalPlayerAreaM2),
                            style: TextStyle(
                              color: _activeColor.color,
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _activeColor.color,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Pořadí #${snap.playerRank}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Ukradeno +${formatTerritoryArea(snap.totalStolenAreaM2)}',
                        style: const TextStyle(
                          color: Color(0xFF059669),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    snap.playerRank == 1
                        ? Icons.workspace_premium_rounded
                        : Icons.trending_up_rounded,
                    size: 15,
                    color: snap.playerRank == 1
                        ? const Color(0xFFF59E0B)
                        : AppTheme.shellMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      snap.playerRank == 1
                          ? 'Jsi Král čtvrti! Udržuj své sektory opevněné.'
                          : (leader != null
                                ? 'Chybí ti ${formatTerritoryArea(gapToLeaderM2)} na 1. místo (${leader.ownerName})'
                                : 'Uběhni okruh a zaber první zónu'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'BARVA TVÉHO ÚZEMÍ',
          style: TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        CyraSelectorGroup.radio(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: TerritoryColorPreset.values
                .map((preset) {
                  final isSelected = preset == _activeColor;
                  return CyraFocusableTap(
                    selected: isSelected,
                    semanticLabel: preset.label,
                    onTap: () {
                      HapticService.selection();
                      setState(() => _activeColor = preset);
                      widget.onSelectColor(preset);
                    },
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: preset.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? AppTheme.shellText
                                  : Colors.white,
                              width: isSelected ? 3 : 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: preset.color.withValues(alpha: 0.28),
                                blurRadius: isSelected ? 10 : 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 20,
                                )
                              : null,
                        ),
                      ],
                    ),
                  );
                })
                .toList(growable: false),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'ŽEBŘÍČEK OKOLÍ (KRÁL ČTVRTI)',
          style: TextStyle(
            color: AppTheme.shellMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.shellBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.shellBorder),
          ),
          child: Column(
            children: List.generate(snap.leaderboard.length, (idx) {
              final entry = snap.leaderboard[idx];
              final ratio = (entry.totalAreaM2 / topArea).clamp(0.0, 1.0);
              final rowColor = entry.isPlayer
                  ? _activeColor.color
                  : entry.color;

              return Column(
                children: [
                  if (idx > 0)
                    const Divider(color: AppTheme.hairline, height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SizedBox(
                              width: 26,
                              child: entry.rank <= 3
                                  ? Icon(
                                      entry.rank == 1
                                          ? Icons.workspace_premium_rounded
                                          : Icons.military_tech_rounded,
                                      color: entry.rank == 1
                                          ? const Color(0xFFF59E0B)
                                          : (entry.rank == 2
                                                ? const Color(0xFF94A3B8)
                                                : const Color(0xFFD97706)),
                                      size: 18,
                                    )
                                  : Text(
                                      '#${entry.rank}',
                                      style: const TextStyle(
                                        color: AppTheme.shellMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                            ),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: rowColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                entry.isPlayer
                                    ? 'Ty (${entry.territoryCount} zón)'
                                    : '${entry.ownerName} (${entry.territoryCount} zón)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.shellText,
                                  fontSize: 13.5,
                                  fontWeight: entry.isPlayer
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              entry.formattedArea,
                              style: TextStyle(
                                color: entry.isPlayer
                                    ? _activeColor.color
                                    : AppTheme.shellText,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 4,
                            backgroundColor: AppTheme.progressTrackColor,
                            valueColor: AlwaysStoppedAnimation<Color>(rowColor),
                            semanticsLabel:
                                'Territory area share: ${entry.formattedArea}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildTerritoriesTab() {
    final territories = _currentSnapshot.playerTerritories;
    if (territories.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Column(
          children: [
            Icon(Icons.shield_outlined, size: 38, color: _activeColor.color),
            const SizedBox(height: 10),
            const Text(
              'Zatím nemáš žádné území',
              style: TextStyle(
                color: AppTheme.shellText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Uběhni uzavřený okruh a zaber své první území. Překryj území soupeřů na mapě a ukradni jim ho.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onStartRun();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: _activeColor.color,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: const Text(
                  'Vyrazit zabrat území',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: territories
          .map((t) {
            final freshnessPct = (t.freshness * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CyraFocusableTap(
                onTap: () {
                  HapticService.selection();
                  Navigator.of(context).pop();
                  widget.onFocusTerritory(t);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.shellBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.shellBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: _activeColor.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.shield_rounded,
                              color: _activeColor.color,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.name,
                                  style: const TextStyle(
                                    color: AppTheme.shellText,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Úroveň ${t.defenseLevel} • ${t.tierLabel}',
                                  style: const TextStyle(
                                    color: AppTheme.shellMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                t.formattedArea,
                                style: TextStyle(
                                  color: _activeColor.color,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                'Čerstvost $freshnessPct %',
                                style: const TextStyle(
                                  color: AppTheme.shellMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: t.freshness,
                          minHeight: 4,
                          backgroundColor: AppTheme.progressTrackColor,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _activeColor.color,
                          ),
                          semanticsLabel: 'Territory freshness',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }

  Widget _buildEventsTab() {
    final events = _currentSnapshot.events;
    if (events.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.shellBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: const Column(
          children: [
            Icon(Icons.history_rounded, size: 34, color: AppTheme.shellMuted),
            SizedBox(height: 8),
            Text(
              'Zatím žádné bitvy o území',
              style: TextStyle(
                color: AppTheme.shellText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Každý zabraný, opevněný nebo ukradený sektor se zde automaticky zapíše.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.shellMuted, fontSize: 12.5),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        children: List.generate(events.length, (i) {
          final e = events[i];
          final (icon, color) = _styleForEvent(e.type);
          return Column(
            children: [
              if (i > 0) const Divider(color: AppTheme.hairline, height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: color, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.message,
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatRelativeDate(e.timestamp),
                            style: const TextStyle(
                              color: AppTheme.shellMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  (IconData, Color) _styleForEvent(TerritoryEventType type) {
    switch (type) {
      case TerritoryEventType.captured:
        return (Icons.flag_rounded, _activeColor.color);
      case TerritoryEventType.fortified:
        return (Icons.shield_rounded, const Color(0xFF10B981));
      case TerritoryEventType.expanded:
        return (Icons.open_in_full_rounded, const Color(0xFF0EA5E9));
      case TerritoryEventType.stolen:
        return (Icons.bolt_rounded, const Color(0xFFEF4444));
    }
  }

  String _formatRelativeDate(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Právě teď';
    if (diff.inHours < 1) return 'Před ${diff.inMinutes} min';
    if (diff.inDays < 1) return 'Před ${diff.inHours} h';
    return 'Před ${diff.inDays} d';
  }
}

class TerritoryDetailSheet extends StatelessWidget {
  final CapturedTerritory territory;
  final VoidCallback onPrimaryAction;
  final ValueChanged<ll.LatLng>? onPlanRoute;
  final VoidCallback? onShare;

  const TerritoryDetailSheet({
    super.key,
    required this.territory,
    required this.onPrimaryAction,
    this.onPlanRoute,
    this.onShare,
  });

  static Future<void> show({
    required BuildContext context,
    required CapturedTerritory territory,
    required VoidCallback onPrimaryAction,
    ValueChanged<ll.LatLng>? onPlanRoute,
    VoidCallback? onShare,
  }) {
    return showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Territory details'.tr(context),
      backgroundColor: AppTheme.shellSurface,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TerritoryDetailSheet(
        territory: territory,
        onPrimaryAction: onPrimaryAction,
        onPlanRoute: onPlanRoute,
        onShare: onShare,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPlayer = territory.ownerType == TerritoryOwnerType.player;
    final color = territory.color;
    final freshnessPct = (territory.freshness * 100).round();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPlayer
                              ? Icons.shield_rounded
                              : Icons.person_rounded,
                          size: 13,
                          color: color,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isPlayer
                                ? 'TVOJE ÚZEMÍ'
                                : 'SOUPEŘ • ${territory.ownerName.toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: color,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  territory.mergedZoneCount > 1
                      ? '${territory.league.label} • Impérium ${territory.mergedZoneCount}×'
                      : '${territory.league.label} • ${territory.tierLabel}',
                  style: const TextStyle(
                    color: AppTheme.shellMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      territory.name,
                      style: const TextStyle(
                        color: AppTheme.shellText,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ),
                Text(
                  territory.formattedArea,
                  style: TextStyle(
                    color: color,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 104,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF10131A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Semantics(
                image: true,
                label:
                    'Territory silhouette for ${territory.name}, defense level ${territory.defenseLevel}',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: TerritorySilhouettePainter(
                      polygon: territory.polygon,
                      accent: color,
                      defenseLevel: territory.defenseLevel,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.shellBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.shellBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Obrana Lv. ${territory.defenseLevel}/5',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.shellMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: List.generate(5, (i) {
                            final active = i < territory.defenseLevel;
                            return Expanded(
                              child: Container(
                                height: 6,
                                margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                                decoration: BoxDecoration(
                                  color: active
                                      ? color
                                      : Colors.black.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statChip(
                    'Čerstvost • ${territory.freshness >= 0.60 ? 'Silná' : (territory.freshness >= 0.30 ? 'Slábne' : 'Ohroženo')}',
                    '$freshnessPct %',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statChip('Síla', '${territory.dominancePower}'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: territory.freshness,
                minHeight: 5,
                backgroundColor: AppTheme.progressTrackColor,
                valueColor: AlwaysStoppedAnimation<Color>(
                  territory.freshness >= 0.60
                      ? const Color(0xFF10B981)
                      : (territory.freshness >= 0.30
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFEF4444)),
                ),
                semanticsLabel: 'Territory freshness',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (isPlayer && onShare != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                        onShare!();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.shellText,
                        side: const BorderSide(
                          color: AppTheme.outlinedButtonBorderColor,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      icon: const Icon(Icons.ios_share_rounded, size: 17),
                      label: const Text(
                        'Sdílet',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (!isPlayer && onPlanRoute != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(context).pop();
                        onPlanRoute!(territory.centroid);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.shellText,
                        side: const BorderSide(
                          color: AppTheme.outlinedButtonBorderColor,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      icon: const Icon(Icons.route_outlined, size: 17),
                      label: const Text(
                        'Naplánovat',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () {
                      HapticService.selection();
                      Navigator.of(context).pop();
                      onPrimaryAction();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: color,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: Icon(
                      isPlayer ? Icons.shield_rounded : Icons.bolt_rounded,
                      size: 18,
                    ),
                    label: Text(
                      isPlayer ? 'Opevnit hlídkou' : 'Dobýt území',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.shellBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.shellBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
