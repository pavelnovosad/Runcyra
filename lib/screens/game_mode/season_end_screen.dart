import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';

/// Season-end summary screen.
///
/// Pushed by CareerHubScreen when Unity sends a `season_end` bridge message.
/// Shows: tier result (promoted / held / relegated), performance stats,
/// XP/coin bonuses, coach message, and a "Start Next Season" button.
class SeasonEndScreen extends StatefulWidget {
  const SeasonEndScreen({super.key, required this.data});
  final SeasonEndData data;

  @override
  State<SeasonEndScreen> createState() => _SeasonEndScreenState();
}

class _SeasonEndScreenState extends State<SeasonEndScreen>
    with SingleTickerProviderStateMixin {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _dark = Color(0xFF0D1117);
  static const _panel = Color(0xFF131920);

  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _red = Color(0xFFFF4C4C);
  static const _purple = Color(0xFFBB6EFF);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _scale = Tween<double>(
      begin: 0.92,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));

    if (widget.data.promoted) HapticService.heavy();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _ctrl.value = 1.0;
    } else if (_ctrl.status == AnimationStatus.dismissed) {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 12),
                      _buildTierCard(d),
                      const SizedBox(height: 16),
                      _buildStatsGrid(d),
                      const SizedBox(height: 16),
                      _buildBonusCard(d),
                      const SizedBox(height: 16),
                      _buildCoachCard(d),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
                _buildActionBar(d),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Tier card ─────────────────────────────────────────────────────────────────
  Widget _buildTierCard(SeasonEndData d) {
    final Color accent = d.promoted
        ? _green
        : d.relegated
        ? _red
        : _cyan;
    final String headline = d.promoted
        ? 'PROMOTED'.tr()
        : d.relegated
        ? 'RELEGATED'.tr()
        : 'SEASON COMPLETE'.tr();
    final String sub = d.promoted
        ? 'Moving up to {tier}'.trWith({'tier': _tierName(d.nextTier)})
        : d.relegated
        ? 'Dropping to {tier}'.trWith({'tier': _tierName(d.nextTier)})
        : 'Staying in {tier}'.trWith({'tier': _tierName(d.tier)});

    final cardSurface = Color.alphaBlend(
      accent.withValues(alpha: 0.08),
      AppTheme.shellSurface,
    );
    final accentText = AppTheme.resolveLightStatusTone(
      accent,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.08,
    );
    final accentIcon = AppTheme.resolveLightStatusTone(
      accent,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.08,
      isNonText: true,
    );
    return ScaleTransition(
      scale: _scale,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.accentBorderColor(
              accent,
              surface: AppTheme.shellSurface,
            ),
            width: 2,
          ),
        ),
        child: Column(
          children: [
            // Season badge
            Text(
              'SEASON {season}'.trWith({'season': d.season}),
              style: TextStyle(
                color: accentText,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            // Result icon
            Icon(
              d.promoted
                  ? Icons.arrow_upward_rounded
                  : d.relegated
                  ? Icons.arrow_downward_rounded
                  : Icons.check_circle_outline,
              color: accentIcon,
              size: 52,
            ),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                headline,
                style: TextStyle(
                  color: accentText,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              sub,
              style: const TextStyle(color: AppTheme.shellMuted, fontSize: 14),
            ),
            const SizedBox(height: 20),
            // Tier transition
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                _TierChip(label: _tierName(d.tier), active: false),
                Icon(Icons.arrow_forward_rounded, color: accentIcon, size: 18),
                _TierChip(
                  label: _tierName(d.nextTier),
                  active: true,
                  colour: accent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Stats grid ────────────────────────────────────────────────────────────────
  Widget _buildStatsGrid(SeasonEndData d) {
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    return _Panel(
      child: Column(
        children: [
          _SectionLabel(text: 'SEASON STATS'.tr()),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: textScale >= 1.5 ? 2 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 1.4 / (1.0 + (textScale - 1.0) * 1.35),
            children: [
              _StatCell(label: 'MEETS'.tr(), value: '${d.meetsCompleted}'),
              _StatCell(
                label: 'WINS'.tr(),
                value: '${d.winsThisSeason}',
                colour: _gold,
              ),
              _StatCell(
                label: 'PODIUMS'.tr(),
                value: '${d.podiumsThisSeason}',
                colour: _cyan,
              ),
              _StatCell(
                label: 'FANS GAINED'.tr(),
                value: '+${_fmt(d.fansGained)}',
                colour: _purple,
              ),
              _StatCell(
                label: 'PB SET'.tr(),
                value: d.newPBThisSeason ? 'YES'.tr() : 'NO'.tr(),
                colour: d.newPBThisSeason ? _green : _sub,
              ),
              _StatCell(
                label: 'NEXT TIER'.tr(),
                value: _tierAbbrev(d.nextTier),
                colour: d.promoted
                    ? _green
                    : d.relegated
                    ? _red
                    : _sub,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Bonus card ────────────────────────────────────────────────────────────────
  Widget _buildBonusCard(SeasonEndData d) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'SEASON BONUSES'.tr()),
          const SizedBox(height: 14),
          _BonusRow(
            icon: Icons.bolt,
            label: 'XP Bonus'.tr(),
            value: '+${d.xpBonus} XP',
            colour: _cyan,
          ),
          const SizedBox(height: 10),
          _BonusRow(
            icon: Icons.monetization_on,
            label: 'Coin Bonus'.tr(),
            value: '+${d.coinsBonus}',
            colour: _gold,
          ),
          if (d.promoted) ...[
            const SizedBox(height: 10),
            _BonusRow(
              icon: Icons.emoji_events,
              label: 'Promotion Bonus'.tr(),
              value: '+50% XP applied'.tr(),
              colour: _green,
            ),
          ],
        ],
      ),
    );
  }

  // ── Coach card ────────────────────────────────────────────────────────────────
  Widget _buildCoachCard(SeasonEndData d) {
    return _Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _cyan.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: _cyan.withValues(alpha: 0.4)),
            ),
            child: const Icon(Icons.record_voice_over, color: _cyan, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COACH'.tr(),
                  style: TextStyle(
                    color: _sub,
                    fontSize: 10,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  d.coachMessage,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Action bar ────────────────────────────────────────────────────────────────
  Widget _buildActionBar(SeasonEndData d) {
    return Container(
      decoration: const BoxDecoration(
        color: _panel,
        border: Border(top: BorderSide(color: Color(0x2A00E5FF))),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: double.infinity,
          minHeight: 52,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: _cyan.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _cyan,
              foregroundColor: _dark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ).withDualContrastFocus(),
            onPressed: () {
              HapticService.medium();
              Navigator.of(context).pop({'action': 'start_next_season'});
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.rocket_launch_rounded, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'START SEASON {season}'.trWith({'season': d.season + 1}),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────
  String _tierName(String t) => switch (t.toLowerCase()) {
    'local' => 'LOCAL'.tr(),
    'regional' => 'REGIONAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'continental' => 'CONTINENTAL'.tr(),
    'world' => 'WORLD'.tr(),
    'diamond' => 'DIAMOND'.tr(),
    _ => t.toUpperCase(),
  };

  String _tierAbbrev(String t) => switch (t.toLowerCase()) {
    'local' => 'LOC',
    'regional' => 'REG',
    'national' => 'NAT',
    'continental' => 'CON',
    'world' => 'WLD',
    'diamond' => 'DIA',
    _ => t.substring(0, 3).toUpperCase(),
  };

  String _fmt(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '$n';
  }
}

// ── Data model ─────────────────────────────────────────────────────────────────
class SeasonEndData {
  const SeasonEndData({
    required this.season,
    required this.tier,
    required this.nextTier,
    required this.promoted,
    required this.relegated,
    required this.meetsCompleted,
    required this.winsThisSeason,
    required this.podiumsThisSeason,
    required this.newPBThisSeason,
    required this.fansGained,
    required this.coinsBonus,
    required this.xpBonus,
    required this.coachMessage,
  });

  final int season;
  final String tier;
  final String nextTier;
  final bool promoted;
  final bool relegated;
  final int meetsCompleted;
  final int winsThisSeason;
  final int podiumsThisSeason;
  final bool newPBThisSeason;
  final int fansGained;
  final int coinsBonus;
  final int xpBonus;
  final String coachMessage;

  factory SeasonEndData.fromBridge(Map<String, dynamic> p) => SeasonEndData(
    season: (p['season'] as num?)?.toInt() ?? 1,
    tier: p['tier'] as String? ?? 'local',
    nextTier: p['nextTier'] as String? ?? 'local',
    promoted: (p['promoted'] as bool?) ?? false,
    relegated: (p['relegated'] as bool?) ?? false,
    meetsCompleted: (p['meetsCompleted'] as num?)?.toInt() ?? 0,
    winsThisSeason: (p['winsThisSeason'] as num?)?.toInt() ?? 0,
    podiumsThisSeason: (p['podiumsThisSeason'] as num?)?.toInt() ?? 0,
    newPBThisSeason: (p['newPBThisSeason'] as bool?) ?? false,
    fansGained: (p['fansGained'] as num?)?.toInt() ?? 0,
    coinsBonus: (p['coinsBonus'] as num?)?.toInt() ?? 0,
    xpBonus: (p['xpBonus'] as num?)?.toInt() ?? 0,
    coachMessage: p['coachMessage'] as String? ?? '',
  );
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFF131920),
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    headingLevel: 2,
    child: Text(
      text,
      style: const TextStyle(
        color: Color(0xFF8A9BB5),
        fontSize: 10,
        letterSpacing: 1.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _TierChip extends StatelessWidget {
  const _TierChip({
    required this.label,
    required this.active,
    this.colour = const Color(0xFF00D1FA),
  });
  final String label;
  final bool active;
  final Color colour;
  @override
  Widget build(BuildContext context) {
    final activeBg = Color.alphaBlend(
      colour.withValues(alpha: 0.15),
      AppTheme.shellSurface,
    );
    final activeBorder = AppTheme.accentBorderColor(
      colour,
      surface: AppTheme.shellSurface,
    );
    final activeLabel = AppTheme.resolveLightStatusTone(
      colour,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.15,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: active ? activeBg : const Color(0xFF1A2233),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? activeBorder : const Color(0xFF3A4A60),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? activeLabel : const Color(0xFF8A9BB5),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
    this.colour = const Color(0xFFE8EDF4),
  });
  final String label, value;
  final Color colour;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFF1A2233),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8A9BB5),
            fontSize: 9,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: colour,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _BonusRow extends StatelessWidget {
  const _BonusRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.colour,
  });
  final IconData icon;
  final String label, value;
  final Color colour;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: colour, size: 18),
      const SizedBox(width: 10),
      Text(
        label,
        style: const TextStyle(color: Color(0xFF8A9BB5), fontSize: 13),
      ),
      const Spacer(),
      Text(
        value,
        style: TextStyle(
          color: colour,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
