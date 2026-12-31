import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/cyra/cyra.dart';

/// Sponsor deals screen.
///
/// Shows the player's active contract and three available deal tiers.
/// Mirrors SponsorContractService.cs qualification thresholds.
///
/// Tiers:
///   No Sponsor    — prestige 0-2
///   Local Deal    — prestige ≥ 3, fans ≥ 0
///   National Deal — prestige ≥ 6, fans ≥ 500
///   World Deal    — prestige ≥ 12, fans ≥ 1,500
///
/// Benefits per tier (weekly):
///   Local:    +50 coins/week, common equipment access, +0% XP
///   National: +150 coins/week, rare equipment access, +5% XP
///   World:    +400 coins/week, epic equipment access, +10% XP, media appearances
class SponsorScreen extends StatelessWidget {
  const SponsorScreen({super.key, required this.state});
  final SponsorState state;

  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _gold = Color(0xFFFFD122);
  static const _sub = Color(0xFF8A9BB5);
  static const _text = Color(0xFFE8EDF4);

  @override
  Widget build(BuildContext context) {
    return CyraScaffold(
      routeTitle: 'Sponsors',
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'SPONSORS'.tr(),
            eyebrow: 'ATHLETE ENDORSEMENTS'.tr(),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildActiveContract(context),
                  const SizedBox(height: 20),
                  CyraSectionHeader(
                    title: 'AVAILABLE DEALS'.tr(),
                    accent: _gold,
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: _deals.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SponsorCard(deal: _deals[i], playerState: state),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              child: _buildRequirementsNote(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveContract(BuildContext context) {
    final active = _deals.where((d) => d.id == state.contractId).firstOrNull;
    Widget card = CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      elevation: CyraElevation.e2,
      glow: active != null ? _gold.withValues(alpha: 0.25) : null,
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _gold.withValues(alpha: 0.35)),
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: _gold,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CyraBadge(
                  label: 'ACTIVE CONTRACT'.tr(),
                  accent: _gold,
                  variant: CyraBadgeVariant.glow,
                ),
                const SizedBox(height: 6),
                Text(
                  active?.name ?? 'No Sponsor'.tr(),
                  style: const TextStyle(
                    color: _text,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                if (active != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '+{coins} coins/week · {bonus}% XP'.trWith({
                      'coins': active.coinsPerWeek,
                      'bonus': active.xpBonus,
                    }),
                    style: TextStyle(
                      color: _gold.withValues(alpha: 0.9),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return card;
  }

  Widget _buildRequirementsNote(BuildContext context) {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 22,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOUR ATHLETE PROFILE'.tr(),
            style: const TextStyle(
              color: _sub,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _ProfileRow(label: 'Prestige'.tr(), value: '${state.prestige}'),
          _ProfileRow(label: 'Fans'.tr(), value: _fmt(state.fans)),
          _ProfileRow(label: 'Race Wins'.tr(), value: '${state.raceWins}'),
        ],
      ),
    );
  }

  // ── Deal catalog ──────────────────────────────────────────────────────────────
  static const _deals = [
    _SponsorDeal(
      id: 'sponsor_local_deal',
      name: 'TrackStart Co.',
      tier: 'Local',
      desc:
          'A local athletics equipment company. Good first deal to kickstart your profile.',
      coinsPerWeek: 50,
      xpBonus: 0,
      equipAccess: 'Common equipment only',
      requirePrestige: 3,
      requireFans: 0,
      colour: Color(0xFF8A9BB5),
    ),
    _SponsorDeal(
      id: 'sponsor_national_deal',
      name: 'NationalStride Pro',
      tier: 'National',
      desc:
          'A recognised national brand. Media coverage and better gear included.',
      coinsPerWeek: 150,
      xpBonus: 5,
      equipAccess: 'Rare equipment access',
      requirePrestige: 6,
      requireFans: 500,
      colour: Color(0xFF4FA8FF),
    ),
    _SponsorDeal(
      id: 'sponsor_world_deal',
      name: 'WorldElite Athletics',
      tier: 'World',
      desc:
          'Elite global sponsorship. Championship gear, media tours, full backing.',
      coinsPerWeek: 400,
      xpBonus: 10,
      equipAccess: 'Epic + Championship equipment',
      requirePrestige: 12,
      requireFans: 1500,
      colour: Color(0xFFFFD122),
    ),
  ];

  String _fmt(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '$n';
  }
}

// ── Sponsor deal card ──────────────────────────────────────────────────────────
class _SponsorCard extends StatelessWidget {
  const _SponsorCard({required this.deal, required this.playerState});
  final _SponsorDeal deal;
  final SponsorState playerState;

  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);
  static const _green = Color(0xFF44CC88);

  bool get _unlocked =>
      playerState.prestige >= deal.requirePrestige &&
      playerState.fans >= deal.requireFans;

  bool get _active => playerState.contractId == deal.id;

  @override
  Widget build(BuildContext context) {
    final colour = _unlocked ? deal.colour : const Color(0xFF3A4A60);

    Widget card = CyraCard(
      tone: CyraCardTone.dark,
      radius: 22,
      elevation: _active ? CyraElevation.e2 : CyraElevation.e1,
      glow: _active ? colour.withValues(alpha: 0.35) : null,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              CyraBadge(
                label: _tierName(deal.tier),
                accent: colour,
                variant: _active
                    ? CyraBadgeVariant.glow
                    : CyraBadgeVariant.subtle,
              ),
              const Spacer(),
              if (_active)
                CyraBadge(
                  label: 'ACTIVE'.tr(),
                  icon: Icons.check_circle_rounded,
                  accent: _green,
                  variant: CyraBadgeVariant.glow,
                )
              else if (!_unlocked)
                Row(
                  children: [
                    Icon(
                      Icons.lock_rounded,
                      color: AppTheme.textSecondary,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'LOCKED'.tr(),
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            deal.name,
            style: TextStyle(
              color: _unlocked ? _text : _sub,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            deal.desc.tr(),
            style: const TextStyle(color: _sub, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 14),
          // Benefits row
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Pill(
                label: '+{coins}🪙/week'.trWith({
                  'coins': '${deal.coinsPerWeek}',
                }),
                colour: const Color(0xFFFFD122),
              ),
              if (deal.xpBonus > 0)
                _Pill(
                  label: '+{bonus}% XP'.trWith({'bonus': '${deal.xpBonus}'}),
                  colour: const Color(0xFF00D1FA),
                ),
              _Pill(label: deal.equipAccess.tr(), colour: colour),
            ],
          ),
          // Requirements
          if (!_unlocked) ...[
            const SizedBox(height: 14),
            const Divider(color: Color(0xFF2A3A50), height: 1),
            const SizedBox(height: 10),
            Text(
              'REQUIREMENTS'.tr(),
              style: TextStyle(
                color: _sub.withValues(alpha: 0.7),
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _ReqItem(
                  label: 'Prestige {prestige}'.trWith({
                    'prestige': deal.requirePrestige,
                  }),
                  met: playerState.prestige >= deal.requirePrestige,
                ),
                const SizedBox(width: 12),
                if (deal.requireFans > 0)
                  _ReqItem(
                    label: '{fans} fans'.trWith({
                      'fans': _fmtFans(deal.requireFans),
                    }),
                    met: playerState.fans >= deal.requireFans,
                  ),
              ],
            ),
          ],
          // Sign button
          if (_unlocked && !_active) ...[
            const SizedBox(height: 16),
            CyraButton(
              label: 'SIGN DEAL'.tr(),
              variant: CyraButtonVariant.primary,
              accent: deal.colour,
              expand: true,
              onPressed: () => _sign(context),
            ),
          ],
        ],
      ),
    );

    return card;
  }

  Future<void> _sign(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text('Sign sponsor contract?'.tr(dialogContext)),
        content: Text(
          'Commit to "{name}" under the listed contract terms?'.trWith({
            'name': deal.name,
          }, dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel'.tr(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Sign contract'.tr(dialogContext)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    HapticService.success();
    UnityBridge.instance.send('sign_sponsor', {'contractId': deal.id});
    Navigator.of(context).pop({'action': 'signed', 'contractId': deal.id});
  }

  static String _tierName(String t) => switch (t.toLowerCase()) {
    'local' => 'LOCAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'world' => 'WORLD'.tr(),
    _ => t.toUpperCase(),
  };

  static String _fmtFans(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';
}

// ── Data models ────────────────────────────────────────────────────────────────
class SponsorState {
  const SponsorState({
    required this.contractId,
    required this.prestige,
    required this.fans,
    required this.raceWins,
  });
  final String contractId;
  final int prestige;
  final int fans;
  final int raceWins;
}

class _SponsorDeal {
  const _SponsorDeal({
    required this.id,
    required this.name,
    required this.tier,
    required this.desc,
    required this.coinsPerWeek,
    required this.xpBonus,
    required this.equipAccess,
    required this.requirePrestige,
    required this.requireFans,
    required this.colour,
  });
  final String id, name, tier, desc, equipAccess;
  final int coinsPerWeek, xpBonus, requirePrestige, requireFans;
  final Color colour;
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8A9BB5),
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFFE8EDF4),
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.colour});
  final String label;
  final Color colour;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: colour.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: colour.withValues(alpha: 0.35)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: colour,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _ReqItem extends StatelessWidget {
  const _ReqItem({required this.label, required this.met});
  final String label;
  final bool met;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        met ? Icons.check_circle_rounded : Icons.cancel_rounded,
        color: met ? const Color(0xFF44CC88) : const Color(0xFFFF4C4C),
        size: 15,
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: TextStyle(
          color: met ? const Color(0xFF44CC88) : const Color(0xFF8A9BB5),
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
