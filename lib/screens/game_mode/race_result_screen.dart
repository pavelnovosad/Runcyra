import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_responsive_action_row.dart';

import '../../widgets/cyra/modal_semantics_scope.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_theme.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

/// Standalone post-race result screen.
///
/// Shown by Navigator.push after the career hub receives a `race_finish`
/// Unity bridge message and the user taps "Full Details" on the result overlay.
///
/// Displays:
///   - Finish time, PB delta, world/national rank
///   - Splits (every 50m for sprints, 200m for middle distance)
///   - Reaction time and peak speed
///   - XP and fan gains with animated bars
///   - Stat level-ups (if any)
///   - Coach tip
///   - Copy-to-clipboard share (generates a formatted text card)
class RaceResultScreen extends StatefulWidget {
  const RaceResultScreen({super.key, required this.result});
  final RaceResultData result;

  @override
  State<RaceResultScreen> createState() => _RaceResultScreenState();
}

class _RaceResultScreenState extends State<RaceResultScreen>
    with TickerProviderStateMixin {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _panel = Color(0xFF131920);
  static const _card = Color(0xFF1A2233);
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _red = Color(0xFFFF4C4C);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  late final AnimationController _heroCtrl;
  late final AnimationController _barsCtrl;
  late final Animation<double> _heroCurve;
  late final Animation<double> _barsCurve;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  // Debrief fields populated from 'race_debrief' bridge message
  String _fanSentiment = '';
  int _fanDelta = 0;
  String _fanNarrative = '';
  String _injuryRisk = '';
  double _injuryRiskPct = 0;
  String _injuryWarning = '';
  String _coachTipDebrief = '';
  List<Map<String, String>> _ctas = const [];
  final ValueNotifier<double> _photoFinishScrubNotifier = ValueNotifier<double>(
    0.5,
  );
  String? _cachedPhotoFinishB64;
  Uint8List? _cachedPhotoFinishBytes;

  Uint8List _getPhotoFinishBytes(String b64) {
    if (_cachedPhotoFinishB64 == b64 && _cachedPhotoFinishBytes != null) {
      return _cachedPhotoFinishBytes!;
    }
    _cachedPhotoFinishB64 = b64;
    _cachedPhotoFinishBytes = base64Decode(b64);
    return _cachedPhotoFinishBytes!;
  }

  @override
  void initState() {
    super.initState();

    _heroCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _barsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _heroCurve = CurvedAnimation(parent: _heroCtrl, curve: Curves.easeOutBack);
    _barsCurve = CurvedAnimation(parent: _barsCtrl, curve: Curves.easeOut);

    if (widget.result.isNewPB || widget.result.place <= 3) {
      HapticService.success();
    }

    // Subscribe to debrief message sent shortly after race_finished
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
  }

  bool _didStartEntryAnim = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didStartEntryAnim) return;
    _didStartEntryAnim = true;
    if (AppMotion.reduced(context)) {
      _heroCtrl.value = 1.0;
      _barsCtrl.value = 1.0;
    } else {
      _heroCtrl.forward();
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) _barsCtrl.forward();
      });
    }
  }

  void _onBridgeMessage(Map<String, dynamic> p) {
    if (p['type'] != 'race_debrief') return;
    if (!mounted) return;
    setState(() {
      _fanSentiment = p['fanSentiment'] as String? ?? '';
      _fanDelta = (p['fanDelta'] as num?)?.toInt() ?? 0;
      _fanNarrative = p['fanNarrative'] as String? ?? '';
      _injuryRisk = p['injuryRiskLabel'] as String? ?? '';
      _injuryRiskPct = (p['injuryRiskPct'] as num?)?.toDouble() ?? 0;
      _injuryWarning = p['injuryWarning'] as String? ?? '';
      _coachTipDebrief = p['coachTipDebrief'] as String? ?? '';
      final rawCtas = p['ctas'] as List<dynamic>? ?? const [];
      _ctas = rawCtas.map((e) {
        final m = e as Map<dynamic, dynamic>;
        return <String, String>{
          'label': m['label'] as String? ?? '',
          'zone': m['zone'] as String? ?? '',
        };
      }).toList();
    });
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _photoFinishScrubNotifier.dispose();
    _heroCtrl.dispose();
    _barsCtrl.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: _buildAppBar(r),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeroCard(r),
          if (r.photoFinishBase64.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildPhotoFinishTimingCard(r),
          ],
          if (r.athleteMudSplatter > 0.0) ...[
            const SizedBox(height: 16),
            _buildGritSplatterCard(r),
          ],
          const SizedBox(height: 16),
          _buildSplitsCard(r),
          const SizedBox(height: 16),
          _buildPhysiologyAndTacticsCard(r),
          const SizedBox(height: 16),
          _buildGainsCard(r),
          if (r.statLevelUps.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildLevelUpsCard(r),
          ],
          const SizedBox(height: 16),
          _buildCoachCard(r),
          if (_fanSentiment.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildFanCard(),
          ],
          if (_injuryRisk.isNotEmpty && _injuryRiskPct > 10) ...[
            const SizedBox(height: 16),
            _buildInjuryRiskCard(),
          ],
          if (_coachTipDebrief.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildDebriefCoachTipCard(),
          ],
          if (_ctas.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildCtaCard(),
          ],
          const SizedBox(height: 16),
          _buildShareButton(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String _formatTimelineOffsetMs(double v) {
    final deltaMs = (v - 0.5) * 80.0;
    if (deltaMs.abs() < 0.2) return '0.0 ms';
    return deltaMs > 0
        ? '+${deltaMs.toStringAsFixed(1)} ms'
        : '${deltaMs.toStringAsFixed(1)} ms';
  }

  PreferredSizeWidget _buildAppBar(RaceResultData r) {
    return AppBar(
      backgroundColor: _panel,
      foregroundColor: _text,
      elevation: 0,
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Text(
          r.eventName.toUpperCase(),
          style: const TextStyle(
            color: _cyan,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            fontSize: 15,
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Center(
            child: Text(
              _tierLabel(r.meetTier),
              style: const TextStyle(
                color: _sub,
                fontSize: 11,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Hero card ─────────────────────────────────────────────────────────────────
  Widget _buildHeroCard(RaceResultData r) {
    final placeColour = r.place == 1
        ? _gold
        : r.place == 2
        ? const Color(0xFFC0C0C0)
        : r.place == 3
        ? const Color(0xFFCD7F32)
        : _sub;
    return ScaleTransition(
      scale: _heroCurve,
      child: _PanelCard(
        child: Column(
          children: [
            // Place + time
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PLACE'.tr(),
                      style: const TextStyle(
                        color: _sub,
                        fontSize: 10,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      '${r.place}${_ordinal(r.place)}',
                      style: TextStyle(
                        color: placeColour,
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                        height: 1,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'of {total}'.trWith({'total': r.numRunners}),
                      style: const TextStyle(
                        color: _sub,
                        fontSize: 12,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (r.isWorldRecord)
                      _Badge(label: 'WORLD RECORD'.tr(), colour: _gold)
                    else if (r.isNewPB)
                      _Badge(label: 'PERSONAL BEST'.tr(), colour: _green),
                    const SizedBox(height: 6),
                    Text(
                      _formatTime(r.finishTime),
                      style: const TextStyle(
                        color: _text,
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    if (r.isNewPB)
                      Text(
                        _formatPBDelta(r.improvement),
                        style: const TextStyle(
                          color: _green,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFF2A3A50), height: 1),
            const SizedBox(height: 16),
            // Stats row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatChipItem(
                  label: 'REACTION'.tr(),
                  value: '${(r.reactionTime * 1000).toStringAsFixed(0)}ms',
                ),
                _StatChipItem(
                  label: 'PEAK SPEED'.tr(),
                  value: '${r.peakSpeed.toStringAsFixed(1)} m/s',
                ),
                _StatChipItem(
                  label: 'WIND'.tr(),
                  value:
                      '${r.windSpeed >= 0 ? "+" : ""}${r.windSpeed.toStringAsFixed(1)} m/s',
                ),
                _StatChipItem(
                  label: 'STATUS'.tr(),
                  value: r.windLegal ? 'LEGAL'.tr() : 'ILLEGAL'.tr(),
                  valueColour: r.windLegal ? _green : _red,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFF2A3A50), height: 1),
            const SizedBox(height: 16),
            // Ranking
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StatChipItem(
                  label: 'NATIONAL RANK'.tr(),
                  value: '#${r.nationalRank}',
                ),
                _StatChipItem(
                  label: 'WORLD RANK'.tr(),
                  value: '#${r.worldRank}',
                ),
                _StatChipItem(
                  label: 'RANKING PTS'.tr(),
                  value: '${r.rankingPoints}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Splits card ───────────────────────────────────────────────────────────────
  Widget _buildSplitsCard(RaceResultData r) {
    if (r.splits.isEmpty) return const SizedBox.shrink();
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'SPLITS'.tr()),
          const SizedBox(height: 12),
          ...r.splits.asMap().entries.map((e) {
            final idx = e.key;
            final split = e.value;
            final label = r.splitLabels.length > idx
                ? r.splitLabels[idx]
                : '${(idx + 1) * 50}m';
            final isLast = idx == r.splits.length - 1;
            final best = r.splits.reduce((a, b) => a < b ? a : b);
            final worst = r.splits.reduce((a, b) => a > b ? a : b);
            final prog = r.splits.length > 1
                ? (split - best) / (worst - best + 0.001)
                : 0.5;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: _sub,
                        fontSize: 11,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: isLast ? null : 1.0 - prog,
                        backgroundColor: AppTheme.progressTrack,
                        valueColor: AlwaysStoppedAnimation(
                          prog < 0.2
                              ? _green
                              : prog > 0.8
                              ? _red
                              : _cyan,
                        ),
                        minHeight: 6,
                        semanticsLabel: '$label: ${_formatSplit(split)}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _formatSplit(split),
                    style: TextStyle(
                      color: split == best
                          ? _green
                          : split == worst
                          ? _red
                          : _text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Physiology & Tactics card ────────────────────────────────────────────────
  Widget _buildPhysiologyAndTacticsCard(RaceResultData r) {
    final hasLactate = r.bloodLactateMmolL > 2.0;
    final hasDraft =
        r.draftingSavingsWatts > 5.0 || r.draftingTimeSavedSec > 0.5;
    final hasBlocks =
        r.startingBlockImpulseNs > 50.0 || r.startingBlockGrade.isNotEmpty;
    final hasWater = r.steeplechaseWaterJumpClearances > 0;

    if (!hasLactate && !hasDraft && !hasBlocks && !hasWater) {
      return const SizedBox.shrink();
    }

    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'BIOMECHANICS & TACTICS'.tr()),
          const SizedBox(height: 12),
          if (hasLactate) ...[
            Row(
              children: [
                const Icon(Icons.water_drop, color: _red, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lactate Acidosis'.tr(),
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ),
                Text(
                  '${r.bloodLactateMmolL.toStringAsFixed(1)} mmol/L (pH ${r.intracellularPh.toStringAsFixed(2)})',
                  style: TextStyle(
                    color: r.bloodLactateMmolL > 14.0 ? _red : _gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (hasBlocks) ...[
            Row(
              children: [
                const Icon(Icons.directions_run, color: _cyan, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Block Reaction & Takeoff'.tr(),
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ),
                Text(
                  '${r.startingBlockReactionMs > 0 ? "${r.startingBlockReactionMs.toStringAsFixed(0)}ms" : "${(r.reactionTime * 1000).toStringAsFixed(0)}ms"} ${r.startingBlockGrade.isNotEmpty ? "(${r.startingBlockGrade})" : ""} · ${r.startingBlockImpulseNs.toStringAsFixed(0)} N·s',
                  style: const TextStyle(
                    color: _cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (hasDraft) ...[
            Row(
              children: [
                const Icon(Icons.air, color: _green, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Slipstream Drafting'.tr(),
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ),
                Text(
                  '-${r.draftingSavingsWatts.toStringAsFixed(0)}W (${r.draftingTimeSavedSec.toStringAsFixed(1)}s in pocket)',
                  style: const TextStyle(
                    color: _green,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (hasWater) ...[
            Row(
              children: [
                const Icon(Icons.pool, color: _cyan, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Water Jump Clearances'.tr(),
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ),
                Text(
                  '${r.steeplechaseWaterJumpClearances} Clean Plants',
                  style: const TextStyle(
                    color: _cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Gains card ────────────────────────────────────────────────────────────────
  Widget _buildGainsCard(RaceResultData r) {
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'GAINS'.tr()),
          const SizedBox(height: 14),
          _AnimatedGainBar(
            label: 'XP',
            value: r.xpGained,
            maxValue: 1000,
            barColour: _cyan,
            anim: _barsCurve,
          ),
          const SizedBox(height: 10),
          _AnimatedGainBar(
            label: 'Fans'.tr(),
            value: r.fansGained,
            maxValue: 500,
            barColour: _gold,
            anim: _barsCurve,
          ),
          const SizedBox(height: 10),
          _AnimatedGainBar(
            label: 'Coins'.tr(),
            value: r.coinsGained,
            maxValue: 1000,
            barColour: _green,
            anim: _barsCurve,
          ),
          if (r.viralMoment) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _gold.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _gold.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt, color: _gold, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'VIRAL MOMENT: {reason}'.trWith({
                        'reason': r.viralReason,
                      }),
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Level-ups card ────────────────────────────────────────────────────────────
  Widget _buildLevelUpsCard(RaceResultData r) {
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'LEVEL UPS'.tr()),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: r.statLevelUps
                .map(
                  (lu) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _cyan.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _cyan.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.arrow_upward, color: _cyan, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          '${lu.stat.tr()} → Lv.${lu.newLevel}',
                          style: const TextStyle(
                            color: _cyan,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  // ── Coach card ────────────────────────────────────────────────────────────────
  Widget _buildCoachCard(RaceResultData r) {
    return _PanelCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _cyan.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: _cyan.withValues(alpha: 0.4)),
            ),
            child: const Icon(Icons.record_voice_over, color: _cyan, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COACH FEEDBACK'.tr(),
                  style: TextStyle(color: _sub, fontSize: 10, letterSpacing: 1),
                ),
                const SizedBox(height: 6),
                Text(
                  r.coachTip,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Fan reaction card ─────────────────────────────────────────────────────────
  Widget _buildFanCard() {
    final deltaStr = _fanDelta >= 0 ? '+$_fanDelta' : '$_fanDelta';
    final isPositive = _fanDelta >= 0;
    final accentCol = _fanSentiment.contains('Ecstatic')
        ? _gold
        : _fanSentiment.contains('Happy')
        ? _green
        : _fanSentiment.contains('Angry')
        ? _red
        : _sub;
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.groups, color: Color(0xFF8A9BB5), size: 16),
              const SizedBox(width: 6),
              Text(
                'FAN REACTION'.tr(),
                style: TextStyle(
                  color: Color(0xFF8A9BB5),
                  fontSize: 10,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              Text(
                '{delta} fans'.trWith({'delta': deltaStr}),
                style: TextStyle(
                  color: isPositive ? _green : _red,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _fanSentiment,
            style: TextStyle(
              color: accentCol,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (_fanNarrative.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _fanNarrative,
              style: const TextStyle(
                color: Color(0xFF8A9BB5),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Injury risk card ──────────────────────────────────────────────────────────
  Widget _buildInjuryRiskCard() {
    final isCritical = _injuryRiskPct > 20;
    final colour = isCritical ? _red : const Color(0xFFFF6B35);
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.medical_services_outlined, color: colour, size: 16),
              const SizedBox(width: 6),
              Text(
                'INJURY RISK'.tr(),
                style: TextStyle(
                  color: colour,
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '$_injuryRisk  ${_injuryRiskPct.toStringAsFixed(0)}%',
                style: TextStyle(
                  color: colour,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (_injuryWarning.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _injuryWarning,
              style: const TextStyle(
                color: Color(0xFFE8EDF4),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Debrief coach tip ────────────────────────────────────────────────────────
  Widget _buildDebriefCoachTipCard() {
    return _PanelCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.record_voice_over_outlined,
            color: Color(0xFF44CC88),
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COACH ANALYSIS'.tr(),
                  style: TextStyle(
                    color: Color(0xFF44CC88),
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _coachTipDebrief,
                  style: const TextStyle(
                    color: Color(0xFFE8EDF4),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Post-race CTA suggestions ─────────────────────────────────────────────────
  Widget _buildCtaCard() {
    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'RECOMMENDED NEXT STEPS'.tr(),
            style: TextStyle(
              color: Color(0xFF8A9BB5),
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ctas.map((cta) {
              final label = cta['label'] ?? '';
              if (label.isEmpty) return const SizedBox.shrink();
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF00D1FA).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF00D1FA).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF00D1FA),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Share button ──────────────────────────────────────────────────────────────
  String _buildShareText(RaceResultData r) {
    final time = r.finishTime.toStringAsFixed(2);
    final place = r.place == 1
        ? '🥇 1st'
        : r.place == 2
        ? '🥈 2nd'
        : r.place == 3
        ? '🥉 3rd'
        : '${r.place}th';
    final pb = r.isNewPB ? ' 🔥 NEW PB' : '';
    final wr = r.isWorldRecord ? ' 🌍 WORLD RECORD' : '';
    final wind = r.windLegal
        ? '${r.windSpeed >= 0 ? '+' : ''}${r.windSpeed.toStringAsFixed(1)}m/s'
        : '${r.windSpeed.toStringAsFixed(1)}m/s (illegal)';
    final tier = _tierLabel(r.meetTier);

    final sb = StringBuffer();
    sb.writeln('🏃 RunCyra Race Result');
    sb.writeln('${r.eventName.toUpperCase()} · $tier');
    sb.writeln('$time s  $place$pb$wr');
    sb.writeln(
      'Wind: $wind  |  Reaction: ${(r.reactionTime * 1000).toStringAsFixed(0)}ms',
    );
    if (r.nationalRank < 999) sb.writeln('National Rank: #${r.nationalRank}');
    if (r.worldRank < 9999) sb.writeln('World Rank:    #${r.worldRank}');
    if (r.isNewPB && r.improvement > 0) {
      sb.writeln('PB improvement: -${r.improvement.toStringAsFixed(2)}s');
    }
    sb.writeln('#RunCyra #Athletics');
    return sb.toString().trim();
  }

  Widget _buildShareButton() {
    final r = widget.result;
    return CyraFocusableTap(
      onTap: () async {
        HapticService.selection();
        final text = _buildShareText(r);
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Color(0xFF131920),
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Color(0xFF44CC88), size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Result copied to clipboard — paste anywhere to share!'
                        .tr(),
                    style: TextStyle(color: Color(0xFFE8EDF4), fontSize: 12),
                  ),
                ],
              ),
              duration: const Duration(seconds: 5),
              showCloseIcon: true,
            ),
          );
        }
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF1A2233),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF00D1FA).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.copy, color: Color(0xFF00D1FA), size: 18),
            SizedBox(width: 8),
            Text(
              'COPY & SHARE'.tr(),
              style: TextStyle(
                color: Color(0xFF00D1FA),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoFinishTimingCard(RaceResultData r) {
    final photoBytes = _getPhotoFinishBytes(r.photoFinishBase64);

    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.photo_camera_front_outlined,
                color: _gold,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                'OFFICIAL TV PHOTO FINISH TIMING'.tr(),
                style: const TextStyle(
                  color: _gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(Icons.fullscreen, color: _cyan, size: 20),
                onPressed: () => _openPhotoFinishFullscreen(r),
                tooltip: 'Fullscreen / Zoom'.tr(context),
              ),
              const SizedBox(width: 8),
              _Badge(label: 'SLIT-SCAN 1000 FPS'.tr(), colour: _cyan),
            ],
          ),
          const SizedBox(height: 12),
          // Slit-scan stitched image with interactive laser hairline
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                onHorizontalDragUpdate: (details) {
                  _photoFinishScrubNotifier.value =
                      (_photoFinishScrubNotifier.value +
                              (details.delta.dx / width))
                          .clamp(0.0, 1.0);
                },
                child: Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _gold.withValues(alpha: 0.06),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Image.memory(
                            photoBytes,
                            fit: BoxFit.cover,
                            cacheWidth: 960,
                            gaplessPlayback: true,
                            semanticLabel: 'Photo finish capture',
                          ),
                        ),
                        // Interactive laser measurement hairline & badge
                        Positioned.fill(
                          child: ValueListenableBuilder<double>(
                            valueListenable: _photoFinishScrubNotifier,
                            builder: (context, scrub, _) {
                              final deltaMs = (scrub - 0.5) * 80.0;
                              final deltaStr = deltaMs.abs() < 0.2
                                  ? '0.0 ms'
                                  : (deltaMs > 0
                                        ? '+${deltaMs.toStringAsFixed(1)} ms'
                                        : '${deltaMs.toStringAsFixed(1)} ms');
                              return Stack(
                                children: [
                                  Positioned(
                                    left: width * scrub - 1,
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 2,
                                      color: Colors.red.withValues(alpha: 0.9),
                                    ),
                                  ),
                                  Positioned(
                                    top: 10,
                                    left: 10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.75,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: _cyan.withValues(alpha: 0.5),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            scrub == 0.5
                                                ? 'FINISH PLANE (100.000m)'
                                                : 'LASER TIMING PLANE',
                                            style: const TextStyle(
                                              color: _cyan,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.red.withValues(
                                                alpha: 0.3,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              deltaStr,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        // World Athletics Rule 19 Torso alignment indicator
                        Positioned(
                          bottom: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'WA TR19: TORSO LINE',
                              style: TextStyle(
                                color: _gold,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          // Interactive scrubber slider for tactile adjustment
          Row(
            children: [
              const Text('–40ms', style: TextStyle(color: _sub, fontSize: 10)),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: _cyan,
                    inactiveTrackColor: Colors.white12,
                    thumbColor: Colors.red,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    trackHeight: 2,
                  ),
                  child: ValueListenableBuilder<double>(
                    valueListenable: _photoFinishScrubNotifier,
                    builder: (context, scrub, _) => Semantics(
                      label: 'Photo finish timeline scrub',
                      child: Slider(
                        semanticFormatterCallback: _formatTimelineOffsetMs,
                        value: scrub,
                        min: 0.0,
                        max: 1.0,
                        onChanged: (val) =>
                            _photoFinishScrubNotifier.value = val,
                      ),
                    ),
                  ),
                ),
              ),
              const Text('+40ms', style: TextStyle(color: _sub, fontSize: 10)),
            ],
          ),
          Text(
            'Official timing cross-validation verified place {place} at exactly {time} seconds.'
                .trWith({
                  'place': r.place,
                  'time': r.finishTime.toStringAsFixed(3),
                }),
            style: const TextStyle(color: _sub, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }

  void _openPhotoFinishFullscreen(RaceResultData r) {
    final photoBytes = _getPhotoFinishBytes(r.photoFinishBase64);
    showDialog<void>(
      context: context,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      builder: (ctx) {
        return ModalSemanticsScope(
          label: '1000 FPS Slit-Scan High Speed Inspector',
          child: Dialog(
            backgroundColor: const Color(0xFF0C1017),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _gold.withValues(alpha: 0.4)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          headingLevel: 3,
                          child: const Text(
                            '1000 FPS SLIT-SCAN HIGH SPEED INSPECTOR',
                            style: TextStyle(
                              color: _gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close'.tr(ctx),
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white70,
                          size: 20,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      return GestureDetector(
                        onHorizontalDragUpdate: (details) {
                          _photoFinishScrubNotifier.value =
                              (_photoFinishScrubNotifier.value +
                                      (details.delta.dx / width))
                                  .clamp(0.0, 1.0);
                        },
                        child: Container(
                          height: 260,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Image.memory(
                                    photoBytes,
                                    fit: BoxFit.cover,
                                    cacheWidth: 960,
                                    gaplessPlayback: true,
                                    semanticLabel: 'Photo finish capture',
                                  ),
                                ),
                                Positioned.fill(
                                  child: ValueListenableBuilder<double>(
                                    valueListenable: _photoFinishScrubNotifier,
                                    builder: (context, scrub, _) {
                                      final deltaMs = (scrub - 0.5) * 80.0;
                                      final deltaStr = deltaMs.abs() < 0.2
                                          ? '0.0 ms'
                                          : (deltaMs > 0
                                                ? '+${deltaMs.toStringAsFixed(1)} ms'
                                                : '${deltaMs.toStringAsFixed(1)} ms');
                                      return Stack(
                                        children: [
                                          Positioned(
                                            left: width * scrub - 1,
                                            top: 0,
                                            bottom: 0,
                                            child: Container(
                                              width: 2,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                          Positioned(
                                            top: 8,
                                            left: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black87,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                border: Border.all(
                                                  color: _cyan.withValues(
                                                    alpha: 0.5,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                'POZICE: $deltaStr | WA TR19 (TRUP)',
                                                style: const TextStyle(
                                                  color: _cyan,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  SliderTheme(
                    data: SliderTheme.of(ctx).copyWith(
                      activeTrackColor: _cyan,
                      inactiveTrackColor: Colors.white12,
                      thumbColor: Colors.red,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 7,
                      ),
                    ),
                    child: ValueListenableBuilder<double>(
                      valueListenable: _photoFinishScrubNotifier,
                      builder: (context, scrub, _) => Semantics(
                        label: 'Race replay timeline scrub',
                        child: Slider(
                          semanticFormatterCallback: _formatTimelineOffsetMs,
                          value: scrub,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (val) =>
                              _photoFinishScrubNotifier.value = val,
                        ),
                      ),
                    ),
                  ),
                  // Single-pointer tap step controls (WCAG 2.2 SC 2.5.7)
                  CyraResponsiveActionRow(
                    alignment: WrapAlignment.center,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          _photoFinishScrubNotifier.value =
                              (_photoFinishScrubNotifier.value - (1.0 / 80.0))
                                  .clamp(0.0, 1.0);
                        },
                        icon: const Icon(
                          Icons.chevron_left_rounded,
                          color: _cyan,
                          size: 18,
                        ),
                        label: const Text(
                          '-1 ms',
                          style: TextStyle(color: _cyan, fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          _photoFinishScrubNotifier.value = 0.5;
                        },
                        child: const Text(
                          '0 ms',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          _photoFinishScrubNotifier.value =
                              (_photoFinishScrubNotifier.value + (1.0 / 80.0))
                                  .clamp(0.0, 1.0);
                        },
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          color: _cyan,
                          size: 18,
                        ),
                        label: const Text(
                          '+1 ms',
                          style: TextStyle(color: _cyan, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'World Athletics TR19: Timing is taken the instant any part of the torso crosses the vertical finish plane.'
                        .tr(ctx),
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGritSplatterCard(RaceResultData r) {
    final double mudPct = r.athleteMudSplatter * 100;
    final double friction = r.athleteMudSplatter * 4.5;
    final double wear = (r.athleteMudSplatter * 125.0).clamp(0.0, 100.0);

    return _PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.dry_cleaning_outlined, color: _cyan, size: 16),
              const SizedBox(width: 8),
              Text(
                'OFFICIAL TV GRIT & WEAR TELEMETRY'.tr(),
                style: TextStyle(
                  color: _cyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              _Badge(
                label: r.athleteMudSplatter > 0.4
                    ? 'HEAVY SOIL TRACK'.tr()
                    : 'LIGHT CLAY SCUFF'.tr(),
                colour: r.athleteMudSplatter > 0.4 ? _red : _gold,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // High-fidelity progress telemetry bar
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _card.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _cyan.withValues(alpha: 0.15)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'SOIL MUD SPLATTER'.tr(),
                      style: const TextStyle(
                        color: _text,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${mudPct.toStringAsFixed(1)}%',
                      style: const TextStyle(
                        color: _cyan,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: r.athleteMudSplatter,
                    backgroundColor: AppTheme.progressTrack,
                    valueColor: const AlwaysStoppedAnimation<Color>(_gold),
                    minHeight: 8,
                    semanticsLabel: 'Mud splatter',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildGritStat(
                      'Aero Drag Penalty'.tr(),
                      '+${friction.toStringAsFixed(2)}%',
                    ),
                    _buildGritStat(
                      'Fabric Wear Factor'.tr(),
                      '${wear.toStringAsFixed(0)}%',
                    ),
                    _buildGritStat(
                      'Spike Scuffs'.tr(),
                      '{count} count'.trWith({
                        'count': (r.athleteMudSplatter * 35).toStringAsFixed(0),
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Mud and dirt splatters from tartan shoes accumulate dynamically in real time on the athlete uniform kit and skin. Heavy splattering indicates a wet, high-effort race.'
                .tr(),
            style: TextStyle(
              color: _sub.withValues(alpha: 0.8),
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGritStat(String label, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: _sub,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          val,
          style: const TextStyle(
            color: _text,
            fontSize: 13,
            fontWeight: FontWeight.bold,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────────
  String _tierLabel(String tier) => switch (tier.toLowerCase()) {
    'local' => 'LOCAL'.tr(),
    'regional' => 'REGIONAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'continental' => 'CONTINENTAL'.tr(),
    'world' => 'WORLD'.tr(),
    'diamond' => 'DIAMOND'.tr(),
    _ => tier.toUpperCase(),
  };
  String _ordinal(int n) => n == 1
      ? 'st'
      : n == 2
      ? 'nd'
      : n == 3
      ? 'rd'
      : 'th';

  String _formatTime(double t) {
    if (t < 60) return '${t.toStringAsFixed(2)}s';
    final mins = t ~/ 60;
    final secs = t % 60;
    return '$mins:${secs.toStringAsFixed(2).padLeft(5, '0')}';
  }

  String _formatSplit(double t) => t < 60
      ? t.toStringAsFixed(2)
      : '${(t ~/ 60)}:${(t % 60).toStringAsFixed(2)}';

  String _formatPBDelta(double delta) {
    if (delta <= 0) return '';
    return '-${delta.toStringAsFixed(3)}s PB';
  }
}

// ── Data model passed from CareerHubScreen ────────────────────────────────────
class RaceResultData {
  const RaceResultData({
    required this.eventName,
    required this.finishTime,
    required this.reactionTime,
    required this.peakSpeed,
    required this.windSpeed,
    required this.windLegal,
    required this.place,
    required this.numRunners,
    required this.meetTier,
    required this.isNewPB,
    required this.isWorldRecord,
    required this.improvement,
    required this.xpGained,
    required this.fansGained,
    required this.coinsGained,
    required this.viralMoment,
    required this.viralReason,
    required this.nationalRank,
    required this.worldRank,
    required this.rankingPoints,
    required this.coachTip,
    this.splits = const [],
    this.splitLabels = const [],
    this.statLevelUps = const [],
    this.photoFinishBase64 = '',
    this.photoFinishLocalPath = '',
    this.athleteMudSplatter = 0.0,
    this.bloodLactateMmolL = 1.2,
    this.intracellularPh = 7.35,
    this.draftingSavingsWatts = 0.0,
    this.draftingTimeSavedSec = 0.0,
    this.startingBlockImpulseNs = 0.0,
    this.startingBlockReactionMs = 0.0,
    this.startingBlockGrade = '',
    this.steeplechaseWaterJumpClearances = 0,
  });

  final String eventName;
  final double finishTime;
  final double reactionTime;
  final double peakSpeed;
  final double windSpeed;
  final bool windLegal;
  final int place;
  final int numRunners;
  final String meetTier;
  final bool isNewPB;
  final bool isWorldRecord;
  final double improvement;
  final int xpGained;
  final int fansGained;
  final int coinsGained;
  final bool viralMoment;
  final String viralReason;
  final int nationalRank;
  final int worldRank;
  final int rankingPoints;
  final String coachTip;
  final List<double> splits;
  final List<String> splitLabels;
  final List<StatLevelUp> statLevelUps;
  final String photoFinishBase64;
  final String photoFinishLocalPath;
  final double athleteMudSplatter;
  final double bloodLactateMmolL;
  final double intracellularPh;
  final double draftingSavingsWatts;
  final double draftingTimeSavedSec;
  final double startingBlockImpulseNs;
  final double startingBlockReactionMs;
  final String startingBlockGrade;
  final int steeplechaseWaterJumpClearances;

  factory RaceResultData.fromBridgePayload(Map<String, dynamic> p) {
    return RaceResultData(
      eventName: p['discipline'] as String? ?? '',
      finishTime: (p['finishTime'] as num?)?.toDouble() ?? 0,
      reactionTime: (p['reactionTime'] as num?)?.toDouble() ?? 0.15,
      peakSpeed: (p['peakSpeed'] as num?)?.toDouble() ?? 10,
      windSpeed: (p['windSpeed'] as num?)?.toDouble() ?? 0,
      windLegal: p['windLegal'] as bool? ?? true,
      place: (p['place'] as num?)?.toInt() ?? 1,
      numRunners: (p['numRunners'] as num?)?.toInt() ?? 8,
      meetTier: p['meetTier'] as String? ?? 'local',
      isNewPB: p['isPB'] as bool? ?? false,
      isWorldRecord: p['isWR'] as bool? ?? false,
      improvement: (p['improvement'] as num?)?.toDouble() ?? 0,
      xpGained: (p['xpGained'] as num?)?.toInt() ?? 0,
      fansGained: (p['fansGained'] as num?)?.toInt() ?? 0,
      coinsGained: (p['coinsGained'] as num?)?.toInt() ?? 0,
      viralMoment: p['viralMoment'] as bool? ?? false,
      viralReason: p['viralReason'] as String? ?? '',
      nationalRank: (p['nationalRank'] as num?)?.toInt() ?? 999,
      worldRank: (p['worldRank'] as num?)?.toInt() ?? 9999,
      rankingPoints: (p['rankingPoints'] as num?)?.toInt() ?? 0,
      coachTip: p['coachTip'] as String? ?? 'Keep pushing.',
      splits:
          (p['splits'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          [],
      splitLabels:
          (p['splitLabels'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      statLevelUps:
          (p['statLevelUps'] as List<dynamic>?)?.map((e) {
            final m = e as Map<dynamic, dynamic>;
            return StatLevelUp(
              stat: m['stat'] as String? ?? '',
              newLevel: (m['newLevel'] as num?)?.toInt() ?? 1,
            );
          }).toList() ??
          [],
      photoFinishBase64: p['photoFinishBase64'] as String? ?? '',
      photoFinishLocalPath: p['photoFinishLocalPath'] as String? ?? '',
      athleteMudSplatter: (p['athleteMudSplatter'] as num?)?.toDouble() ?? 0.0,
      bloodLactateMmolL: (p['bloodLactateMmolL'] as num?)?.toDouble() ?? 1.2,
      intracellularPh: (p['intracellularPh'] as num?)?.toDouble() ?? 7.35,
      draftingSavingsWatts:
          (p['draftingSavingsWatts'] as num?)?.toDouble() ?? 0.0,
      draftingTimeSavedSec:
          (p['draftingTimeSavedSec'] as num?)?.toDouble() ?? 0.0,
      startingBlockImpulseNs:
          (p['startingBlockImpulseNs'] as num?)?.toDouble() ?? 0.0,
      startingBlockReactionMs:
          (p['startingBlockReactionMs'] as num?)?.toDouble() ?? 0.0,
      startingBlockGrade: p['startingBlockGrade'] as String? ?? '',
      steeplechaseWaterJumpClearances:
          (p['steeplechaseWaterJumpClearances'] as num?)?.toInt() ?? 0,
    );
  }
}

class StatLevelUp {
  const StatLevelUp({required this.stat, required this.newLevel});
  final String stat;
  final int newLevel;
}

// ── Shared sub-widgets ─────────────────────────────────────────────────────────
class _PanelCard extends StatelessWidget {
  const _PanelCard({required this.child});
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

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.colour});
  final String label;
  final Color colour;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: colour.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: colour.withValues(alpha: 0.5)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: colour,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _StatChipItem extends StatelessWidget {
  const _StatChipItem({
    required this.label,
    required this.value,
    this.valueColour = const Color(0xFFE8EDF4),
  });
  final String label, value;
  final Color valueColour;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFF8A9BB5),
          fontSize: 9,
          letterSpacing: 0.8,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        value,
        style: TextStyle(
          color: valueColour,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

class _AnimatedGainBar extends AnimatedWidget {
  const _AnimatedGainBar({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.barColour,
    required Animation<double> anim,
  }) : super(listenable: anim);

  final String label;
  final int value;
  final int maxValue;
  final Color barColour;

  @override
  Widget build(BuildContext context) {
    final a = listenable as Animation<double>;
    final progress = (value / maxValue).clamp(0.0, 1.0) * a.value;
    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF8A9BB5), fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppTheme.progressTrack,
              valueColor: AlwaysStoppedAnimation(barColour),
              minHeight: 8,
              semanticsLabel: '$label: +$value',
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '+$value',
          style: TextStyle(
            color: barColour,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
