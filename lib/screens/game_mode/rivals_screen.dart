import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';

/// Rivals & Rankings screen.
///
/// Shows:
///   - Player profile row at top with national/world rank
///   - List of 5 tier rivals with their PB, rank, wins
///   - "Head to Head" comparison bar for PB vs nearest rival
///   - Season standings summary
///
/// On init, sends `request_rivals` to Unity and refreshes when
/// `rivals_data` arrives.
class RivalsScreen extends StatefulWidget {
  const RivalsScreen({super.key, required this.player, required this.rivals});
  final PlayerRankData player;
  final List<RivalRowData> rivals;

  @override
  State<RivalsScreen> createState() => _RivalsScreenState();
}

class _RivalsScreenState extends State<RivalsScreen> {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _red = Color(0xFFFF4C4C);
  static const _purple = Color(0xFFBB6EFF);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  late PlayerRankData _player;
  late List<RivalRowData> _rivals;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _player = widget.player;
    _rivals = widget.rivals;
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    unawaited(UnityBridge.instance.send('request_rivals', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if (type != 'rivals_data' || !mounted) return;
    final playerRaw = msg['player'] as Map<String, dynamic>? ?? {};
    final rivalsRaw = msg['rivals'] as List<dynamic>? ?? [];
    setState(() {
      _player = PlayerRankData(
        name: playerRaw['athleteName'] as String? ?? _player.name,
        tier: playerRaw['currentTier'] as String? ?? _player.tier,
        focusEvent: playerRaw['focusEvent'] as String? ?? _player.focusEvent,
        nationalRank:
            (playerRaw['nationalRank'] as num?)?.toInt() ??
            _player.nationalRank,
        worldRank:
            (playerRaw['worldRank'] as num?)?.toInt() ?? _player.worldRank,
        personalBest:
            (playerRaw['personalBest'] as num?)?.toDouble() ??
            _player.personalBest,
        wins: (playerRaw['seasonWins'] as num?)?.toInt() ?? _player.wins,
      );
      _rivals = rivalsRaw.map((e) {
        final m = e as Map<String, dynamic>;
        return RivalRowData(
          id: m['id'] as String? ?? '',
          name: m['name'] as String? ?? 'Rival',
          nationalRank: (m['nationalRank'] as num?)?.toInt() ?? 999,
          personalBest: (m['pbSeconds'] as num?)?.toDouble() ?? 0.0,
          wins: (m['wins'] as num?)?.toInt() ?? 0,
          pbGap: (m['pbGap'] as num?)?.toDouble() ?? 0.0,
          rivalryHeat: (m['rivalryHeat'] as num?)?.toDouble() ?? 0.0,
          comebackMomentum: (m['comebackMomentum'] as num?)?.toDouble() ?? 0.0,
          personality: m['personality'] as String? ?? '',
        );
      }).toList();
    });
  }

  PlayerRankData get player => _player;
  List<RivalRowData> get rivals => _rivals;

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      variant: AppBackgroundVariant.race,
      hueShift: 0.38,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'RIVALS & RANKINGS'.tr(),
            eyebrow: player.focusEvent.toUpperCase(),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroCard(),
                  const SizedBox(height: 14),
                  _buildPlayerCard(),
                  const SizedBox(height: 14),
                  _buildHead2Head(),
                  const SizedBox(height: 18),
                  CyraSectionHeader(
                    title: 'DIVISION RIVALS'.tr(),
                    accent: _purple,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (rivals.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: CyraEmptyState(
                  title: 'No rivals yet'.tr(),
                  message: 'Complete your first meet to unlock division rivals.'
                      .tr(),
                  icon: Icons.sports_handball_rounded,
                  accent: _purple,
                  compact: true,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: rivals.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RivalCard(
                    rival: rivals[i],
                    position: i + 1,
                    player: player,
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              child: _buildRankingNote(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard() {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: _cyan,
      radius: 28,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _cyan.withValues(alpha: 0.28)),
                ),
                child: const Icon(
                  Icons.flash_on_rounded,
                  color: _cyan,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Rival Pressure'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            rivals.isEmpty
                ? 'No division rivals yet. Complete a meet to spark personal rivalries.'
                      .tr()
                : '{name} is your closest rival in {event}. Track your head-to-head times and point gap.'
                      .trWith({
                        'name': rivals.first.name,
                        'event': player.focusEvent.toUpperCase(),
                      }),
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              height: 1.42,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CyraBadge(
                label: player.focusEvent.toUpperCase(),
                accent: _cyan,
                variant: CyraBadgeVariant.glow,
              ),
              CyraBadge(
                label: '{n} rival|{n} rivals'.trPlural(rivals.length),
                accent: _gold,
                variant: CyraBadgeVariant.solid,
              ),
              CyraBadge(
                label: '{n} win|{n} wins'.trPlural(player.wins),
                accent: _green,
                variant: CyraBadgeVariant.glow,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Player card ───────────────────────────────────────────────────────────────
  Widget _buildPlayerCard() {
    return CyraCard(
      elevation: CyraElevation.e1,
      glow: _cyan,
      radius: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _cyan.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _cyan.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: const Icon(Icons.person, color: _cyan, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        color: _text,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_tierName(player.tier)} · ${player.focusEvent.toUpperCase()}',
                      style: const TextStyle(color: _sub, fontSize: 12),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: 'YOU'.tr(),
                accent: _cyan,
                variant: CyraBadgeVariant.glow,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatChip(
                label: 'NATIONAL'.tr(),
                value: '#${player.nationalRank}',
                colour: _gold,
              ),
              _StatChip(
                label: 'WORLD'.tr(),
                value: '#${player.worldRank}',
                colour: _purple,
              ),
              _StatChip(
                label: 'PB'.tr(),
                value: _fmtTime(player.personalBest, player.focusEvent),
                colour: _cyan,
              ),
              _StatChip(
                label: 'WINS'.tr(),
                value: '${player.wins}',
                colour: _green,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Head-to-head vs nearest rival ────────────────────────────────────────────
  Widget _buildHead2Head() {
    if (rivals.isEmpty) return const SizedBox.shrink();

    final nearest = rivals.reduce(
      (a, b) =>
          (a.personalBest - player.personalBest).abs() <
              (b.personalBest - player.personalBest).abs()
          ? a
          : b,
    );

    final bool playerFaster = player.personalBest < nearest.personalBest;
    final double diff = (nearest.personalBest - player.personalBest).abs();
    final bool isField = player.focusEvent == 'lj';

    final Color playerColour = playerFaster ? _green : _red;
    final Color rivalColour = !playerFaster ? _green : _red;

    double playerBar = 0.5, rivalBar = 0.5;
    if (diff > 0 && (player.personalBest + nearest.personalBest) > 0) {
      playerBar = isField
          ? player.personalBest / (player.personalBest + nearest.personalBest)
          : nearest.personalBest / (player.personalBest + nearest.personalBest);
      rivalBar = 1 - playerBar;
    }

    return CyraCard(
      elevation: CyraElevation.e1,
      glow: playerFaster ? _green : _red,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CyraSectionHeader(
            title: 'HEAD TO HEAD · PB COMPARISON'.tr(),
            accent: playerFaster ? _green : _red,
            padding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: TextStyle(
                        color: playerColour,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _fmtTime(player.personalBest, player.focusEvent),
                      style: TextStyle(
                        color: playerColour,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: CyraBadge(
                  label: 'VS',
                  accent: _sub,
                  variant: CyraBadgeVariant.subtle,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      nearest.name,
                      style: TextStyle(
                        color: rivalColour,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _fmtTime(nearest.personalBest, player.focusEvent),
                      style: TextStyle(
                        color: rivalColour,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Row(
              children: [
                Expanded(
                  flex: (playerBar * 100).toInt(),
                  child: Container(height: 8, color: playerColour),
                ),
                Expanded(
                  flex: (rivalBar * 100).toInt(),
                  child: Container(height: 8, color: rivalColour),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              playerFaster
                  ? 'Leading by {gap}'.trWith({
                      'gap': isField
                          ? '${diff.toStringAsFixed(2)}m'
                          : '${diff.toStringAsFixed(3)}s',
                    })
                  : 'Trailing by {gap}'.trWith({
                      'gap': isField
                          ? '${diff.toStringAsFixed(2)}m'
                          : '${diff.toStringAsFixed(3)}s',
                    }),
              style: TextStyle(
                color: playerFaster ? _green : _red,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingNote() {
    return CyraCard(
      elevation: CyraElevation.e0,
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: _sub, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Rankings are calculated from personal bests against World Athletics standards. Wind-assisted marks are excluded.'
                  .tr(),
              style: const TextStyle(color: _sub, fontSize: 11, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────
  static String _tierName(String t) => switch (t.toLowerCase()) {
    'local' => 'LOCAL'.tr(),
    'regional' => 'REGIONAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'continental' => 'CONTINENTAL'.tr(),
    'world' => 'WORLD'.tr(),
    'diamond' => 'DIAMOND'.tr(),
    _ => t.toUpperCase(),
  };

  static String _fmtTime(double t, String event) {
    if (event == 'lj') return '${t.toStringAsFixed(2)}m';
    if (t <= 0) return '—';
    if (t >= 60) {
      final m = t ~/ 60;
      final s = t % 60;
      return '$m:${s.toStringAsFixed(2).padLeft(5, '0')}';
    }
    return '${t.toStringAsFixed(2)}s';
  }
}

// ── Rival card ─────────────────────────────────────────────────────────────────
class _RivalCard extends StatelessWidget {
  const _RivalCard({
    required this.rival,
    required this.position,
    required this.player,
  });
  final RivalRowData rival;
  final int position;
  final PlayerRankData player;

  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);
  static const _green = Color(0xFF44CC88);
  static const _red = Color(0xFFFF4C4C);

  @override
  Widget build(BuildContext context) {
    final bool playerFaster = player.personalBest < rival.personalBest;
    final Color pbColour = playerFaster ? _green : _red;

    return CyraCard(
      elevation: CyraElevation.e1,
      glow: rival.rivalryHeat > 0.6 ? const Color(0xFFFF6B35) : null,
      radius: 20,
      padding: const EdgeInsets.all(14),
      onTap: () {
        HapticService.selection();
        _showRivalDetails(context);
      },
      child: Row(
        children: [
          // Position
          SizedBox(
            width: 28,
            child: Text(
              '$position',
              style: const TextStyle(
                color: _sub,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
          // Avatar
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF131920),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF3A4A60)),
            ),
            child: const Icon(Icons.person, color: Color(0xFF8A9BB5), size: 22),
          ),
          const SizedBox(width: 12),
          // Name + wins + rivalry indicators
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        rival.name,
                        style: const TextStyle(
                          color: _text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (rival.rivalryHeat > 0.6)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: CyraBadge(
                          label: '🔥 HOT'.tr(),
                          accent: const Color(0xFFFF6B35),
                          variant: CyraBadgeVariant.glow,
                        ),
                      ),
                    if (rival.comebackMomentum > 0.3)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: CyraBadge(
                          label: '⚡ FIRED UP'.tr(),
                          accent: const Color(0xFFBB6EFF),
                          variant: CyraBadgeVariant.glow,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '{wins} wins · #{rank} National'.trWith({
                    'wins': rival.wins,
                    'rank': rival.nationalRank,
                  }),
                  style: const TextStyle(
                    color: _sub,
                    fontSize: 11,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // PB + gap
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _fmtTime(rival.personalBest, player.focusEvent),
                style: TextStyle(
                  color: pbColour,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                playerFaster
                    ? '-{gap}s lead'.trWith({
                        'gap': rival.pbGap.abs().toStringAsFixed(2),
                      })
                    : '+{gap}s behind'.trWith({
                        'gap': rival.pbGap.abs().toStringAsFixed(2),
                      }),
                style: TextStyle(
                  color: pbColour.withValues(alpha: 0.8),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showRivalDetails(BuildContext context) {
    final bool playerFaster = player.personalBest < rival.personalBest;
    final Color pbColour = playerFaster ? _green : _red;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xE6091426),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color:
                    (rival.rivalryHeat > 0.6 ? const Color(0xFFFF6B35) : _sub)
                        .withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                      (rival.rivalryHeat > 0.6 ? const Color(0xFFFF6B35) : _sub)
                          .withValues(alpha: 0.15),
                  blurRadius: 32,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFF131920),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: rival.rivalryHeat > 0.6
                              ? const Color(0xFFFF6B35)
                              : const Color(0xFF3A4A60),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.person,
                        color: Colors.white70,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rival.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Rank #{pos} in division · #{rank} National'.trWith(
                              {'pos': position, 'rank': rival.nationalRank},
                            ),
                            style: const TextStyle(
                              color: _sub,
                              fontSize: 12,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                CyraCard(
                  radius: 18,
                  elevation: CyraElevation.e0,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'PERSONAL BEST (PB)'.tr(),
                            style: const TextStyle(
                              color: _sub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _fmtTime(rival.personalBest, player.focusEvent),
                            style: TextStyle(
                              color: pbColour,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              fontFeatures: const [
                                ui.FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white10, height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'SEASON WINS'.tr(),
                            style: const TextStyle(
                              color: _sub,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${rival.wins}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      if (rival.rivalryHeat > 0) ...[
                        const Divider(color: Colors.white10, height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'RIVALRY HEAT'.tr(),
                              style: const TextStyle(
                                color: _sub,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${(rival.rivalryHeat * 100).round()}%',
                              style: const TextStyle(
                                color: Color(0xFFFF6B35),
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                CyraButton(
                  label: 'CLOSE'.tr(),
                  variant: CyraButtonVariant.secondary,
                  expand: true,
                  onPressed: () {
                    HapticService.selection();
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _fmtTime(double t, String event) {
    if (event == 'lj') return '${t.toStringAsFixed(2)}m';
    if (t <= 0) return '—';
    if (t >= 60) {
      final m = t ~/ 60;
      final s = t % 60;
      return '$m:${s.toStringAsFixed(2).padLeft(5, '0')}';
    }
    return '${t.toStringAsFixed(2)}s';
  }
}

// ── Data models ────────────────────────────────────────────────────────────────
class PlayerRankData {
  const PlayerRankData({
    required this.name,
    required this.tier,
    required this.focusEvent,
    required this.nationalRank,
    required this.worldRank,
    required this.personalBest,
    required this.wins,
  });
  final String name, tier, focusEvent;
  final int nationalRank, worldRank, wins;
  final double personalBest;
}

class RivalRowData {
  const RivalRowData({
    required this.id,
    required this.name,
    required this.nationalRank,
    required this.personalBest,
    required this.wins,
    this.pbGap = 0.0,
    this.rivalryHeat = 0.0,
    this.comebackMomentum = 0.0,
    this.personality = '',
  });
  final String id, name, personality;
  final int nationalRank, wins;
  final double personalBest;

  /// seconds: positive = rival is faster, negative = player is faster
  final double pbGap;

  /// 0-1 narrative rivalry intensity
  final double rivalryHeat;

  /// 0-1 comeback boost after player beats them
  final double comebackMomentum;
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    required this.colour,
  });
  final String label, value;
  final Color colour;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFF8A9BB5),
          fontSize: 9,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: TextStyle(
          color: colour,
          fontSize: 15,
          fontWeight: FontWeight.w900,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
