import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/app_mode_icon.dart';
import '../../widgets/cyra/cyra_card.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/semantic_heading.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/effects/liquid_wave_progress.dart';
import '../../localization/app_strings.dart';

/// Athlete stats screen.
///
/// Shows:
///   - 5 stat XP bars (Speed/Endurance/Strength/Technique/Mental)
///     with current level, XP progress to next level, and level-up hint
///   - Personal best table per event
///   - Career totals (races, wins, podiums, medals)
///   - Radar chart representation (6-axis: the 5 stats + Prestige)
///
/// XP formula mirrors AthleteXPService.cs:
///   Level N costs 200×N XP. Display: "Lv.{n} · {current}/{next} XP"
///
/// On init, sends `request_stats` to Unity and refreshes when
/// `stats_data` arrives.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.data});
  final AthleteStatsData data;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);

  late AthleteStatsData _data;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    unawaited(UnityBridge.instance.send('request_stats', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if (type == 'stats_data' && mounted) {
      setState(() => _data = AthleteStatsData.fromBridge(msg));
    }
  }

  AthleteStatsData get data => _data;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: _text,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: const AppTopChromeVeil(tint: Color(0xFF08111D)),
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: PremiumIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back'.tr(context),
            onPressed: () {
              HapticService.selection();
              Navigator.of(context).maybePop();
            },
            accent: _cyan,
            background: const Color(0xFF09111D),
          ),
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'ATHLETE STATISTICS'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              fontSize: 15,
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _gold.withValues(alpha: 0.22)),
                ),
                child: Text(
                  'Prestige {prestige}'.trWith({'prestige': data.prestige}),
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: CyraFocusVisibilityScope(
          topObscuredHeight: MediaQuery.paddingOf(context).top + kToolbarHeight,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + kToolbarHeight + 16,
              16,
              28,
            ),
            children: [
              _buildHeroCard(),
              const SizedBox(height: 16),
              _buildRadar(context),
              const SizedBox(height: 16),
              _buildStatBars(context),
              const SizedBox(height: 16),
              _buildPBTable(),
              const SizedBox(height: 16),
              _buildCareerTotals(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      glow: _cyan.withValues(alpha: 0.25),
      padding: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _cyan.withValues(alpha: 0.16),
              _green.withValues(alpha: 0.12),
              const Color(0xFF050A12).withValues(alpha: 0.92),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Athlete Profile'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Statistics reflect the living performance identity of your athlete. Every second and watt from real training counts here.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _HeroPill(
                  label: 'Prestige {prestige}'.trWith({
                    'prestige': data.prestige,
                  }),
                  accent: _gold,
                ),
                _HeroPill(
                  label: '#{rank} National'.trWith({'rank': data.nationalRank}),
                  accent: _cyan,
                ),
                _HeroPill(
                  label: '{count} Fans'.trWith({'count': _fmtFans(data.fans)}),
                  accent: _green,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Radar chart (custom painter) ──────────────────────────────────────────────
  Widget _buildRadar(BuildContext context) {
    return _Panel(
      child: Column(
        children: [
          _SectionLabel(text: 'ABILITY PROFILE'.tr()),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: Semantics(
              image: true,
              label:
                  'Ability profile radar chart: speed ${data.speedLevel}, endurance ${data.enduranceLevel}, strength ${data.strengthLevel}, technique ${data.techniqueLevel}, mental ${data.mentalLevel}, prestige ${data.prestige}',
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: _RadarPainter(
                    values: [
                      data.speedLevel / 20.0,
                      data.enduranceLevel / 20.0,
                      data.strengthLevel / 20.0,
                      data.techniqueLevel / 20.0,
                      data.mentalLevel / 20.0,
                      data.prestige / 100.0,
                    ],
                    labels: [
                      'Speed'.tr(),
                      'Endurance'.tr(),
                      'Strength'.tr(),
                      'Technique'.tr(),
                      'Mental'.tr(),
                      'PRESTIGE'.tr(),
                    ],
                  ),
                  size: const Size.fromHeight(200),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Stat XP bars ──────────────────────────────────────────────────────────────
  Widget _buildStatBars(BuildContext context) {
    final stats = [
      (
        'Speed'.tr(),
        data.speedLevel,
        data.speedXP,
        data.speedXPNext,
        const Color(0xFF00D1FA),
      ),
      (
        'Endurance'.tr(),
        data.enduranceLevel,
        data.enduranceXP,
        data.enduranceXPNext,
        const Color(0xFF44CC88),
      ),
      (
        'Strength'.tr(),
        data.strengthLevel,
        data.strengthXP,
        data.strengthXPNext,
        const Color(0xFFFF6B35),
      ),
      (
        'Technique'.tr(),
        data.techniqueLevel,
        data.techniqueXP,
        data.techniqueXPNext,
        const Color(0xFFBB6EFF),
      ),
      (
        'Mental'.tr(),
        data.mentalLevel,
        data.mentalXP,
        data.mentalXPNext,
        const Color(0xFFFFD122),
      ),
    ];

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'SKILL LEVELS & EXPERIENCE'.tr()),
          const SizedBox(height: 16),
          ...stats.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _XPBar(
                label: s.$1,
                level: s.$2,
                xp: s.$3,
                xpNext: s.$4,
                colour: s.$5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Personal bests ────────────────────────────────────────────────────────────
  Widget _buildPBTable() {
    if (data.personalBests.isEmpty) return const SizedBox.shrink();
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'PERSONAL BESTS'.tr()),
          const SizedBox(height: 14),
          Semantics(
            role: SemanticsRole.table,
            container: true,
            explicitChildNodes: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  role: SemanticsRole.row,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: _tableHeader('EVENT'.tr())),
                      Expanded(
                        flex: 4,
                        child: _tableHeader('TIME / MARK'.tr()),
                      ),
                      Expanded(flex: 3, child: _tableHeader('SEASON'.tr())),
                    ],
                  ),
                ),
                ...data.personalBests.map(
                  (pb) => Semantics(
                    role: SemanticsRole.row,
                    container: true,
                    explicitChildNodes: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: _tableCell(pb.event.toUpperCase()),
                        ),
                        Expanded(
                          flex: 4,
                          child: _tableCell(
                            _fmtTime(pb.time, pb.event),
                            bold: true,
                            colour: _cyan,
                          ),
                        ),
                        Expanded(flex: 3, child: _tableCell('S${pb.season}')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Career totals ─────────────────────────────────────────────────────────────
  Widget _buildCareerTotals() {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'CAREER TOTALS'.tr()),
          const SizedBox(height: 14),
          Builder(
            builder: (context) {
              final textScale = MediaQuery.textScalerOf(
                context,
              ).scale(1.0).clamp(1.0, 2.0);
              return GridView.count(
                crossAxisCount: textScale >= 1.5 ? 2 : 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.5 / (1.0 + (textScale - 1.0) * 1.15),
                children: [
                  _TotalCell(label: 'Races'.tr(), value: '${data.racesRun}'),
                  _TotalCell(
                    label: 'Wins'.tr(),
                    value: '${data.raceWins}',
                    colour: _gold,
                  ),
                  _TotalCell(
                    label: 'Podiums'.tr(),
                    value: '${data.podiumFinishes}',
                    colour: _cyan,
                  ),
                  _TotalCell(
                    label: '🥇',
                    semanticLabel: 'Gold medals'.tr(),
                    value: '${data.goldMedals}',
                    colour: _gold,
                  ),
                  _TotalCell(
                    label: '🥈',
                    semanticLabel: 'Silver medals'.tr(),
                    value: '${data.silverMedals}',
                  ),
                  _TotalCell(
                    label: '🥉',
                    semanticLabel: 'Bronze medals'.tr(),
                    value: '${data.bronzeMedals}',
                    colour: const Color(0xFFCD7F32),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              spacing: 12,
              runSpacing: 8,
              children: [
                _InfoChip(
                  label: 'National'.tr(),
                  value: '#${data.nationalRank}',
                ),
                _InfoChip(label: 'World'.tr(), value: '#${data.worldRank}'),
                _InfoChip(label: 'Fans'.tr(), value: _fmtFans(data.fans)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Table helpers ─────────────────────────────────────────────────────────────
  Widget _tableHeader(String s) => Semantics(
    role: SemanticsRole.columnHeader,
    container: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        s,
        style: const TextStyle(color: _sub, fontSize: 9, letterSpacing: 1),
      ),
    ),
  );

  Widget _tableCell(String s, {bool bold = false, Color colour = _text}) =>
      Semantics(
        role: SemanticsRole.cell,
        container: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text(
            s,
            style: TextStyle(
              color: colour,
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
      );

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

  static String _fmtFans(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}k' : '$n';
}

// ── XP Bar ─────────────────────────────────────────────────────────────────────
class _XPBar extends StatelessWidget {
  const _XPBar({
    required this.label,
    required this.level,
    required this.xp,
    required this.xpNext,
    required this.colour,
  });
  final String label;
  final int level, xp, xpNext;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final progress = xpNext > 0 ? (xp / xpNext).clamp(0.0, 1.0) : 0.0;
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      borderRadius: BorderRadius.circular(10),
      onTap: () => HapticService.selection(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFE8EDF4),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colour.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colour.withValues(alpha: 0.24)),
                  ),
                  child: Text(
                    'Lv.$level',
                    style: TextStyle(
                      color: colour,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LiquidWaveProgressIndicator(
              value: progress,
              height: 8,
              borderRadius: 4.0,
              glowColor: colour,
              waveColor: colour.withValues(alpha: 0.65),
            ),
            const SizedBox(height: 4),
            Text(
              '$xp / $xpNext XP',
              style: const TextStyle(
                color: Color(0xFF8A9BB5),
                fontSize: 10,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Radar painter ──────────────────────────────────────────────────────────────
class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.values, required this.labels});
  final List<double> values;
  final List<String> labels;

  static const _cyan = Color(0xFF00D1FA);
  static const _grey = Color(0xFF2A3A50);
  static const _sub = Color(0xFF8A9BB5);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = (size.shortestSide / 2) * 0.65;
    final n = values.length;
    final angleStep = (3.14159265 * 2) / n;

    // Grid rings
    final gridPaint = Paint()
      ..color = _grey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (int i = 0; i < n; i++) {
        final angle = i * angleStep - 3.14159265 / 2;
        final rr = r * ring / 4;
        final x = cx + rr * _cos(angle);
        final y = cy + rr * _sin(angle);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Spokes
    final spokePaint = Paint()
      ..color = _grey
      ..strokeWidth = 0.5;
    for (int i = 0; i < n; i++) {
      final angle = i * angleStep - 3.14159265 / 2;
      canvas.drawLine(
        Offset(cx, cy),
        Offset(cx + r * _cos(angle), cy + r * _sin(angle)),
        spokePaint,
      );
    }

    // Value polygon
    final fillPaint = Paint()
      ..color = _cyan.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = _cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final path = Path();
    for (int i = 0; i < n; i++) {
      final angle = i * angleStep - 3.14159265 / 2;
      final rv = r * values[i].clamp(0.0, 1.0);
      final x = cx + rv * _cos(angle);
      final y = cy + rv * _sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    // Dots + labels
    final dotPaint = Paint()..color = _cyan;
    const textStyle = TextStyle(color: _sub, fontSize: 10);
    for (int i = 0; i < n; i++) {
      final angle = i * angleStep - 3.14159265 / 2;
      final rv = r * values[i].clamp(0.0, 1.0);
      final dx = cx + rv * _cos(angle);
      final dy = cy + rv * _sin(angle);
      canvas.drawCircle(Offset(dx, dy), 3, dotPaint);

      // Label at tip of spoke
      final lx = cx + (r + 18) * _cos(angle);
      final ly = cy + (r + 18) * _sin(angle);
      final tp = (TextPainter(
        text: TextSpan(text: labels[i], style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout());
      tp.paint(canvas, Offset(lx - tp.width / 2, ly - tp.height / 2));
    }
  }

  double _cos(double a) => math.cos(a);
  double _sin(double a) => math.sin(a);

  @override
  bool shouldRepaint(_RadarPainter old) => old.values != values;
}

// ── Data model ─────────────────────────────────────────────────────────────────
class AthleteStatsData {
  const AthleteStatsData({
    required this.speedLevel,
    required this.speedXP,
    required this.speedXPNext,
    required this.enduranceLevel,
    required this.enduranceXP,
    required this.enduranceXPNext,
    required this.strengthLevel,
    required this.strengthXP,
    required this.strengthXPNext,
    required this.techniqueLevel,
    required this.techniqueXP,
    required this.techniqueXPNext,
    required this.mentalLevel,
    required this.mentalXP,
    required this.mentalXPNext,
    required this.prestige,
    required this.racesRun,
    required this.raceWins,
    required this.podiumFinishes,
    required this.goldMedals,
    required this.silverMedals,
    required this.bronzeMedals,
    required this.nationalRank,
    required this.worldRank,
    required this.fans,
    required this.personalBests,
  });

  final int speedLevel, speedXP, speedXPNext;
  final int enduranceLevel, enduranceXP, enduranceXPNext;
  final int strengthLevel, strengthXP, strengthXPNext;
  final int techniqueLevel, techniqueXP, techniqueXPNext;
  final int mentalLevel, mentalXP, mentalXPNext;
  final int prestige;
  final int racesRun, raceWins, podiumFinishes;
  final int goldMedals, silverMedals, bronzeMedals;
  final int nationalRank, worldRank, fans;
  final List<PBEntry> personalBests;

  factory AthleteStatsData.fromBridge(Map<String, dynamic> p) {
    int lvl(String key) => (p[key] as num?)?.toInt() ?? 1;
    int val(String key) => (p[key] as num?)?.toInt() ?? 0;
    // AthleteXPService: XPRequiredForLevel(level) = 200 * level
    // e.g. level 1 needs 200 XP, level 2 needs 400 XP, etc.
    int xpNext(int l) => 200 * l;
    return AthleteStatsData(
      speedLevel: lvl('speedLevel'),
      speedXP: val('speedXP'),
      speedXPNext: xpNext(lvl('speedLevel')),
      enduranceLevel: lvl('enduranceLevel'),
      enduranceXP: val('enduranceXP'),
      enduranceXPNext: xpNext(lvl('enduranceLevel')),
      strengthLevel: lvl('strengthLevel'),
      strengthXP: val('strengthXP'),
      strengthXPNext: xpNext(lvl('strengthLevel')),
      techniqueLevel: lvl('techniqueLevel'),
      techniqueXP: val('techniqueXP'),
      techniqueXPNext: xpNext(lvl('techniqueLevel')),
      mentalLevel: lvl('mentalLevel'),
      mentalXP: val('mentalXP'),
      mentalXPNext: xpNext(lvl('mentalLevel')),
      prestige: val('prestige'),
      racesRun: val('racesRun'),
      raceWins: val('raceWins'),
      podiumFinishes: val('podiumFinishes'),
      goldMedals: val('goldMedals'),
      silverMedals: val('silverMedals'),
      bronzeMedals: val('bronzeMedals'),
      nationalRank: (p['nationalRank'] as num?)?.toInt() ?? 999,
      worldRank: (p['worldRank'] as num?)?.toInt() ?? 9999,
      fans: val('fans'),
      personalBests: (p['personalBests'] as List<dynamic>? ?? [])
          .map((e) => PBEntry.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PBEntry {
  const PBEntry({
    required this.event,
    required this.time,
    required this.season,
  });
  final String event;
  final double time;
  final int season;
  factory PBEntry.fromMap(Map<String, dynamic> m) => PBEntry(
    event: m['event'] as String? ?? '',
    time: (m['time'] as num?)?.toDouble() ?? 0,
    season: (m['season'] as num?)?.toInt() ?? 1,
  );
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => CyraCard(
    tone: CyraCardTone.dark,
    radius: 20,
    padding: const EdgeInsets.all(16),
    child: child,
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => SemanticHeading(
    level: 2,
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

class _TotalCell extends StatelessWidget {
  const _TotalCell({
    required this.label,
    required this.value,
    this.colour = const Color(0xFFE8EDF4),
    this.semanticLabel,
  });
  final String label, value;
  final Color colour;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) => CyraFocusableTap(
    useMaterialInk: true,
    expand: true,
    borderRadius: BorderRadius.circular(16),
    semanticLabel: semanticLabel == null ? null : '$semanticLabel: $value',
    excludeSemantics: semanticLabel != null,
    onTap: () => HapticService.selection(),
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF101827).withValues(alpha: 0.94),
            const Color(0xFF182335).withValues(alpha: 0.88),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF8A9BB5), fontSize: 10),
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
    ),
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: const TextStyle(color: Color(0xFF8A9BB5), fontSize: 10),
      ),
      const SizedBox(height: 2),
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
  );
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.label, required this.accent});

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: accent.withValues(alpha: 0.24)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: accent,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      ),
    ),
  );
}
