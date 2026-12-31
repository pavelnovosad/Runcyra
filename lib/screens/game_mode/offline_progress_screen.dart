import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../localization/app_strings.dart';

/// Welcome-back screen shown after the player returns from offline.
///
/// Receives an [OfflineProgressData] built from the `offline_progress`
/// Unity bridge message and summarises what happened while away:
///   • Time elapsed
///   • Energy recovered
///   • Sponsor coins earned
///   • Injury recovery progress
///   • Fan change (decay or hold)
///   • Rival movements
class OfflineProgressScreen extends StatefulWidget {
  const OfflineProgressScreen({super.key, required this.data});
  final OfflineProgressData data;

  @override
  State<OfflineProgressScreen> createState() => _OfflineProgressScreenState();
}

class _OfflineProgressScreenState extends State<OfflineProgressScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  // ── Design tokens ─────────────────────────────────────────────────────────
  static const _dark = Color(0xFF0D1117);
  static const _panel = Color(0xFF131920);
  static const _card = Color(0xFF1A2233);
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _orange = Color(0xFFFF6B35);
  static const _red = Color(0xFFFF4466);
  static const _sub = Color(0xFF8A9BB5);
  static const _text = Color(0xFFE8EDF4);

  @override
  void initState() {
    super.initState();
    HapticService.medium();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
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
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: FadeTransition(
        opacity: _fade,
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    _buildElapsedBanner(),
                    const SizedBox(height: 12),
                    if (widget.data.energyGained > 0)
                      _buildGainCard(
                        icon: Icons.bolt,
                        colour: _cyan,
                        label: 'Recovered Energy'.tr(),
                        value: '+${widget.data.energyGained}',
                        sub: '{current}/100 energy now'.trWith({
                          'current': widget.data.energyAfter,
                        }),
                      ),
                    if (widget.data.coinsGained > 0)
                      _buildGainCard(
                        icon: Icons.monetization_on_outlined,
                        colour: _gold,
                        label: 'Sponsor Payout'.tr(),
                        value: '+${widget.data.coinsGained}',
                        sub: 'Weekly contract earnings'.tr(),
                      ),
                    if (widget.data.xpGained > 0)
                      _buildGainCard(
                        icon: Icons.fitness_center,
                        colour: _cyan,
                        label: 'Training Progress'.tr(),
                        value: '+${widget.data.xpGained} XP',
                        sub: 'Your athlete kept training'.tr(),
                      ),
                    if (widget.data.injuryProgress)
                      _buildGainCard(
                        icon: Icons.healing,
                        colour: _green,
                        label: 'Injury Healed'.tr(),
                        value: '✓',
                        sub: 'Fully recovered and ready'.tr(),
                      ),
                    if (!widget.data.injuryProgress &&
                        widget.data.injuryStatus != 'healthy')
                      _buildGainCard(
                        icon: Icons.medical_services_outlined,
                        colour: _orange,
                        label: 'Injury Treatment'.tr(),
                        value: widget.data.injuryStatus,
                        sub: 'Recovery continued while away'.tr(),
                      ),
                    if (widget.data.fanDelta != 0)
                      _buildGainCard(
                        icon: widget.data.fanDelta > 0
                            ? Icons.trending_up
                            : Icons.trending_down,
                        colour: widget.data.fanDelta > 0 ? _green : _red,
                        label: 'Fan Base'.tr(),
                        value:
                            '${widget.data.fanDelta > 0 ? '+' : ''}${widget.data.fanDelta}',
                        sub: '{total} total fans'.trWith({
                          'total': widget.data.fansAfter,
                        }),
                      ),
                    if (widget.data.weeksAdvanced > 0)
                      _buildGainCard(
                        icon: Icons.calendar_month_outlined,
                        colour: _sub,
                        label: 'Weeks Advanced'.tr(),
                        value: '${widget.data.weeksAdvanced}',
                        sub: 'Currently in Week {week} of season'.trWith({
                          'week': widget.data.currentWeek,
                        }),
                      ),
                    if (widget.data.rivalNotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildRivalSection(),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
              _buildContinueButton(context),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────
  Widget _buildHeader() => Container(
    color: _panel,
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _cyan.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: _cyan.withValues(alpha: 0.4)),
          ),
          child: const Icon(Icons.nightlight_round, color: _cyan, size: 24),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              headingLevel: 2,
              child: Text(
                'WELCOME BACK'.tr(),
                style: TextStyle(
                  color: _cyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Semantics(
              header: true,
              headingLevel: 1,
              child: Text(
                'Here\'s what happened'.tr(),
                style: const TextStyle(
                  color: _text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  // ── Elapsed time banner ────────────────────────────────────────────────────
  Widget _buildElapsedBanner() {
    final h = widget.data.elapsedHours;
    final String timeLabel;
    if (h < 1) {
      timeLabel = 'Less than an hour'.tr();
    } else if (h < 24) {
      final hrs = h.round();
      timeLabel = '{n} hour|{n} hours'.trPlural(hrs);
    } else {
      final days = (h / 24).floor();
      final remHours = h.round() - days * 24;
      final daysText = '{n} day|{n} days'.trPlural(days);
      timeLabel = remHours > 0 ? '$daysText $remHours h' : daysText;
    }

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A3A50)),
      ),
      child: Row(
        children: [
          const Icon(Icons.access_time, color: _sub, size: 18),
          const SizedBox(width: 10),
          Text(
            'Away for '.tr(),
            style: const TextStyle(color: _sub, fontSize: 14),
          ),
          Text(
            timeLabel,
            style: const TextStyle(
              color: _text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // ── Individual gain card ───────────────────────────────────────────────────
  Widget _buildGainCard({
    required IconData icon,
    required Color colour,
    required String label,
    required String value,
    required String sub,
  }) => CyraFocusableTap(
    useMaterialInk: true,
    expand: true,
    borderRadius: BorderRadius.circular(14),
    onTap: () => HapticService.selection(),
    child: Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colour.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colour.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: colour, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _sub,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(color: _text, fontSize: 12)),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: colour,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    ),
  );

  // ── Rival section ──────────────────────────────────────────────────────────
  Widget _buildRivalSection() => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF2A3A50)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RIVALS'.tr(),
          style: TextStyle(
            color: _sub,
            fontSize: 10,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        ...widget.data.rivalNotes.map(
          (note) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                const Icon(Icons.person_outline, color: _sub, size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    note,
                    style: const TextStyle(color: _text, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // ── Continue button ────────────────────────────────────────────────────────
  Widget _buildContinueButton(BuildContext context) => Container(
    color: _panel,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
    child: SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _cyan,
          foregroundColor: _dark,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ).withDualContrastFocus(),
        onPressed: () {
          HapticService.selection();
          Navigator.of(context).pop();
        },
        child: Text(
          'CONTINUE'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            fontSize: 15,
          ),
        ),
      ),
    ),
  );
}

// ── Data model ─────────────────────────────────────────────────────────────────
class OfflineProgressData {
  const OfflineProgressData({
    required this.elapsedHours,
    required this.weeksAdvanced,
    required this.currentWeek,
    required this.energyGained,
    required this.energyAfter,
    required this.coinsGained,
    required this.fansAfter,
    required this.fanDelta,
    required this.xpGained,
    required this.injuryProgress,
    required this.injuryStatus,
    required this.rivalNotes,
  });

  final double elapsedHours;
  final int weeksAdvanced;
  final int currentWeek;
  final int energyGained;
  final int energyAfter;
  final int coinsGained;
  final int fansAfter;
  final int fanDelta;
  final int xpGained;
  final bool injuryProgress;
  final String injuryStatus;
  final List<String> rivalNotes;

  factory OfflineProgressData.fromBridge(Map<String, dynamic> p) {
    final rawNotes = p['rivalNotes'] as List<dynamic>? ?? [];
    return OfflineProgressData(
      elapsedHours: (p['elapsedHours'] as num?)?.toDouble() ?? 0,
      weeksAdvanced: (p['weeksAdvanced'] as num?)?.toInt() ?? 0,
      currentWeek: (p['seasonWeek'] as num?)?.toInt() ?? 1,
      energyGained: (p['energyGained'] as num?)?.toInt() ?? 0,
      energyAfter: (p['energyAfter'] as num?)?.toInt() ?? 100,
      coinsGained: (p['coinsGained'] as num?)?.toInt() ?? 0,
      fansAfter: (p['fans'] as num?)?.toInt() ?? 0,
      fanDelta:
          (p['fanDelta'] as num?)?.toInt() ??
          (p['fansGained'] as num?)?.toInt() ??
          0,
      xpGained: (p['xpGained'] as num?)?.toInt() ?? 0,
      injuryProgress: p['injuryProgress'] as bool? ?? false,
      injuryStatus: p['injuryStatus'] as String? ?? 'healthy',
      rivalNotes: rawNotes.map((e) {
        // Unity sends either a plain string or a Map with 'note' (+ 'name', 'severity').
        if (e is Map) return e['note'] as String? ?? e.toString();
        return e.toString();
      }).toList(),
    );
  }
}
