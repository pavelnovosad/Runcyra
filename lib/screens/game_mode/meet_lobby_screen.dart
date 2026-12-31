import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../widgets/cyra/cyra.dart';
import '../../widgets/effects/effects.dart';

/// Meet lobby / pre-race screen.
///
/// Shown when the player initiates a meet from the calendar or career hub.
/// Displays:
///   • Meet identity (name, tier, round, event)
///   • Stadium + weather conditions
///   • Player readiness (energy, morale, training load)
///   • Rivals / start list preview
///   • Lane assignment
///   • Race / Enter buttons
///
/// Sends `{'type':'start_meet','meetId':id,'round':round}` to Unity on confirm.
class MeetLobbyScreen extends StatefulWidget {
  const MeetLobbyScreen({super.key, required this.data});
  final MeetLobbyData data;

  @override
  State<MeetLobbyScreen> createState() => _MeetLobbyScreenState();
}

class _MeetLobbyScreenState extends State<MeetLobbyScreen>
    with SingleTickerProviderStateMixin {
  // ── Design tokens ─────────────────────────────────────────────────────────
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _orange = Color(0xFFFF6B35);
  static const _red = Color(0xFFFF4466);
  static const _sub = Color(0xFF8A9BB5);
  static const _text = Color(0xFFE8EDF4);

  // Bridge send is done via UnityBridge.instance.send()

  late final AnimationController _ctrl;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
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

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return CyraScaffold(
      routeTitle: 'Meet Lobby',
      bottomNavigationBar: _buildBottomBar(context, d),
      body: FadeTransition(
        opacity: _fade,
        child: CustomScrollView(
          physics: AppMotion.bouncingScroll,
          slivers: [
            CyraSliverNavigationBar(
              largeTitle: d.meetName,
              eyebrow: '{event} · Week {week}'.trWith({
                'event': d.eventName.toUpperCase(),
                'week': d.week,
              }),
              actions: [
                CyraBadge(
                  label: _tierLabel(d.tier),
                  variant: CyraBadgeVariant.glow,
                  accent: _tierColor(d.tier),
                ),
                const SizedBox(width: 6),
                CyraBadge(
                  label: _roundLabel(d.round),
                  variant: CyraBadgeVariant.subtle,
                  accent: _cyan,
                ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              sliver: SliverList(
                delegate: SliverChildListDelegate.fixed([
                  _buildConditionsBanner(d),
                  const SizedBox(height: 14),
                  _buildReadinessCard(d),
                  const SizedBox(height: 14),
                  _buildLaneCard(d),
                  if (d.startList.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildStartListCard(d),
                  ],
                  const SizedBox(height: 14),
                  _buildTipsCard(d),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Conditions banner ──────────────────────────────────────────────────────
  Widget _buildConditionsBanner(MeetLobbyData d) => CyraCard(
    tone: CyraCardTone.dark,
    radius: 22,
    elevation: CyraElevation.e1,
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _weatherColor(d.weather).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _weatherColor(d.weather).withValues(alpha: 0.28),
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            _weatherIcon(d.weather),
            color: _weatherColor(d.weather),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _weatherLabel(d.weather).tr(),
                style: const TextStyle(
                  color: _text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                d.conditionsHeadline.isNotEmpty
                    ? d.conditionsHeadline
                    : '${d.stadiumName} · ${UnitPreferencesService.instance.formatTemperature(d.temperatureC, decimals: 0)}${d.altitudeMetres >= 100 ? ' · ${UnitPreferencesService.instance.formatElevation(d.altitudeMetres, decimals: 0)}' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _sub,
                  fontSize: 12,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        // Wind reading
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                Icon(
                  d.windSpeed > 0 ? Icons.arrow_forward : Icons.arrow_back,
                  color: _windColor(d.windSpeed),
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  '${d.windSpeed > 0 ? '+' : ''}${d.windSpeed.toStringAsFixed(1)} m/s',
                  style: TextStyle(
                    color: _windColor(d.windSpeed),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (!d.windLegal) ...[
              const SizedBox(height: 4),
              CyraBadge(
                label: 'WIND-AIDED'.tr(),
                variant: CyraBadgeVariant.glow,
                accent: _red,
              ),
            ],
          ],
        ),
      ],
    ),
  );

  // ── Readiness card ─────────────────────────────────────────────────────────
  Widget _buildReadinessCard(MeetLobbyData d) {
    final energyOk = d.energy >= 30;
    final moraleOk = d.morale >= 30;
    final loadOk = d.trainingLoad <= 75;
    final injured = d.injuryStatus != 'healthy';

    Color overallColor;
    String overallLabel;
    if (!energyOk || injured) {
      overallColor = _red;
      overallLabel = injured ? 'INJURED — RACE RISK' : 'LOW ENERGY';
    } else if (!moraleOk || !loadOk) {
      overallColor = _orange;
      overallLabel = 'BELOW PEAK';
    } else {
      overallColor = _green;
      overallLabel = 'RACE READY';
    }

    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 24,
      elevation: CyraElevation.e1,
      glow: overallColor.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SemanticHeading(
                level: 2,
                child: Text(
                  'READINESS'.tr(),
                  style: const TextStyle(
                    color: _sub,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              CyraBadge(
                label: overallLabel.tr(),
                variant: CyraBadgeVariant.glow,
                accent: overallColor,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ReadinessRow(
            label: 'Energy'.tr(),
            value: d.energy,
            max: 100,
            warnBelow: 30,
          ),
          _ReadinessRow(
            label: 'Morale'.tr(),
            value: d.morale,
            max: 100,
            warnBelow: 30,
          ),
          _ReadinessRow(
            label: 'Load'.tr(),
            value: d.trainingLoad,
            max: 100,
            warnAbove: 75,
            invertBar: true,
          ),
          if (injured) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _red.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.medical_services_outlined,
                    color: _red,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Injury: {status} — performance penalty applies'.trWith({
                        'status': _injuryLabel(d.injuryStatus),
                      }),
                      style: const TextStyle(
                        color: _red,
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

  // ── Lane card ──────────────────────────────────────────────────────────────
  Widget _buildLaneCard(MeetLobbyData d) => CyraCard(
    tone: CyraCardTone.dark,
    radius: 24,
    elevation: CyraElevation.e1,
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: _cyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _cyan.withValues(alpha: 0.4),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                '${d.lane}',
                style: const TextStyle(
                  color: _cyan,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LANE'.tr(),
                    style: const TextStyle(
                      color: _sub,
                      fontSize: 10,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Lane {lane}'.trWith({'lane': d.lane}),
                    style: const TextStyle(
                      color: _text,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _laneComment(d.lane),
                    style: const TextStyle(color: _sub, fontSize: 12),
                  ),
                ],
              ),
            ),
            // Heat number
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'HEAT'.tr(),
                  style: const TextStyle(
                    color: _sub,
                    fontSize: 10,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${d.heat}',
                  style: const TextStyle(
                    color: _text,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        CyraButton(
          variant: CyraButtonVariant.secondary,
          expand: true,
          icon: Icons.stadium_outlined,
          accent: _cyan,
          label: '3D STADIUM & LANE TACTICS (LANE {lane})'.trWith({
            'lane': '${d.lane}',
          }),
          onPressed: () {
            HapticService.selection();
            _openStadium3DModal(context, d.lane);
          },
        ),
        if (d.eventName.toLowerCase().contains('relay') ||
            d.eventName.contains('4x')) ...[
          const SizedBox(height: 10),
          CyraButton(
            variant: CyraButtonVariant.secondary,
            expand: true,
            icon: Icons.swap_horiz,
            accent: _gold,
            label: '3D RELAY EXCHANGE KINEMATICS'.tr(),
            onPressed: () {
              HapticService.selection();
              _openRelay3DModal(context);
            },
          ),
        ] else if (d.eventName.toLowerCase().contains('hurdle') ||
            d.eventName.contains('60m h') ||
            d.eventName.contains('100m h') ||
            d.eventName.contains('110m h') ||
            d.eventName.contains('400m h')) ...[
          const SizedBox(height: 10),
          CyraButton(
            variant: CyraButtonVariant.secondary,
            expand: true,
            icon: Icons.flight_takeoff,
            accent: _orange,
            label: '3D HURDLE CLEARANCE KINEMATICS'.tr(),
            onPressed: () {
              HapticService.selection();
              _openHurdle3DModal(context);
            },
          ),
        ],
      ],
    ),
  );

  void _openStadium3DModal(BuildContext context, int lane) {
    CyraModal.showBottomSheet<void>(
      context: context,
      title: '3D OLYMPIC STADIUM & LANE TACTICS (LANE {lane})'.trWith({
        'lane': '$lane',
      }),
      accent: _cyan,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Spatial3DStadiumTrack(initialLane: lane, height: 380),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  void _openRelay3DModal(BuildContext context) {
    CyraModal.showBottomSheet<void>(
      context: context,
      title: '3D RELAY EXCHANGE ZONE & SPRINT KINEMATICS'.tr(),
      accent: _gold,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [Spatial3DRelayExchange(height: 390), SizedBox(height: 12)],
      ),
    );
  }

  void _openHurdle3DModal(BuildContext context) {
    CyraModal.showBottomSheet<void>(
      context: context,
      title: '3D HURDLE TRAJECTORY & FLIGHT KINEMATICS'.tr(),
      accent: _orange,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Spatial3DHurdleKinematics(height: 390),
          SizedBox(height: 12),
        ],
      ),
    );
  }

  // ── Start list ─────────────────────────────────────────────────────────────
  Widget _buildStartListCard(MeetLobbyData d) => CyraCard(
    tone: CyraCardTone.dark,
    radius: 24,
    elevation: CyraElevation.e1,
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'START LIST'.tr(),
          style: const TextStyle(
            color: _sub,
            fontSize: 11,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        ...d.startList.map(
          (a) => _buildAthleteRow(a, a.name == 'You' || a.isPlayer),
        ),
      ],
    ),
  );

  Widget _buildAthleteRow(StartListEntry a, bool isPlayer) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: isPlayer
          ? _cyan.withValues(alpha: 0.10)
          : Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: isPlayer
            ? _cyan.withValues(alpha: 0.35)
            : AppTheme.controlBorder,
      ),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 24,
          child: Text(
            '${a.lane}',
            style: TextStyle(
              color: isPlayer ? _cyan : _sub,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            a.name,
            style: TextStyle(
              color: isPlayer ? _cyan : _text,
              fontSize: 14,
              fontWeight: isPlayer ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          _formatPB(a.personalBestMs, widget.data.eventName),
          style: TextStyle(
            color: isPlayer ? _cyan : _sub,
            fontSize: 13,
            fontWeight: isPlayer ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
        if (a.isRival) ...[
          const SizedBox(width: 8),
          CyraBadge(
            label: 'RIVAL'.tr(),
            variant: CyraBadgeVariant.glow,
            accent: _orange,
          ),
        ],
      ],
    ),
  );

  // ── Tips card ──────────────────────────────────────────────────────────────
  Widget _buildTipsCard(MeetLobbyData d) {
    final tips = _buildTips(d);
    if (tips.isEmpty) return const SizedBox.shrink();
    return CyraCard(
      tone: CyraCardTone.dark,
      radius: 22,
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COACH NOTES'.tr(),
            style: const TextStyle(
              color: _sub,
              fontSize: 11,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          ...tips.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: _cyan, size: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t,
                      style: const TextStyle(
                        color: _text,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Race docked bottom bar ─────────────────────────────────────────────────
  Widget _buildBottomBar(BuildContext context, MeetLobbyData d) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF070B18).withValues(alpha: 0.94),
      border: Border(
        top: BorderSide(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
    ),
    padding: EdgeInsets.fromLTRB(
      16,
      12,
      16,
      12 + MediaQuery.paddingOf(context).bottom,
    ),
    child: Row(
      children: [
        Expanded(
          flex: 1,
          child: CyraButton(
            label: 'BACK'.tr(),
            variant: CyraButtonVariant.secondary,
            onPressed: () {
              HapticService.selection();
              Navigator.of(context).pop();
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: CyraButton(
            label: 'ENTER RACE'.tr(),
            icon: Icons.flash_on_rounded,
            variant: CyraButtonVariant.primary,
            onPressed: () => _startMeet(context, d),
          ),
        ),
      ],
    ),
  );

  // ── Actions ────────────────────────────────────────────────────────────────
  Future<void> _startMeet(BuildContext context, MeetLobbyData d) async {
    HapticService.heavy();
    final payload = {
      'type': 'start_meet',
      'meetId': d.meetId,
      'round': d.round,
      'heat': d.heat,
      'lane': d.lane,
      'event': d.eventName,
    };
    await UnityBridge.instance.send('start_meet', {
      'meetId': d.meetId,
      'round': d.round,
      'heat': d.heat,
      'lane': d.lane,
    });
    if (context.mounted) Navigator.of(context).pop(payload);
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  static Color _tierColor(String t) => switch (t) {
    'diamond' => const Color(0xFF00D1FA),
    'world' => const Color(0xFFFFD122),
    'continental' => const Color(0xFFAA55FF),
    'national' => const Color(0xFFFF6B35),
    'regional' => const Color(0xFF44CC88),
    _ => const Color(0xFF8A9BB5),
  };

  static String _tierLabel(String t) => switch (t) {
    'diamond' => 'DIAMOND'.tr(),
    'world' => 'WORLD'.tr(),
    'continental' => 'CONTINENTAL'.tr(),
    'national' => 'NATIONAL'.tr(),
    'regional' => 'REGIONAL'.tr(),
    _ => 'LOCAL'.tr(),
  };

  static String _roundLabel(String r) => switch (r) {
    'heat' => 'HEAT'.tr(),
    'semi' => 'SEMI-FINAL'.tr(),
    'final' => 'FINAL'.tr(),
    _ => r.toUpperCase(),
  };

  static IconData _weatherIcon(String w) => switch (w) {
    'rain' => Icons.water_drop_outlined,
    'cold' => Icons.ac_unit,
    'hot' => Icons.wb_sunny_outlined,
    'night' => Icons.nightlight_round,
    'overcast' => Icons.cloud_outlined,
    'windy' => Icons.air,
    _ => Icons.wb_sunny_outlined,
  };

  static Color _weatherColor(String w) => switch (w) {
    'rain' => const Color(0xFF4FA8FF),
    'cold' => const Color(0xFF8BBFFF),
    'hot' => const Color(0xFFFF8C00),
    'night' => const Color(0xFF8A9BB5),
    _ => const Color(0xFFFFD122),
  };

  static String _weatherLabel(String w) => switch (w) {
    'rain' => 'Weather: Rainy',
    'cold' => 'Weather: Cold',
    'hot' => 'Weather: Hot & Humid',
    'night' => 'Weather: Night Session',
    'overcast' => 'Weather: Overcast',
    'windy' => 'Weather: Windy',
    _ => 'Weather: Clear',
  };

  static Color _windColor(double w) {
    if (w.abs() > 2.0) return _red;
    if (w.abs() > 1.0) return _orange;
    return _green;
  }

  static String _injuryLabel(String s) => switch (s) {
    'minor' => 'Injury: Minor'.tr(),
    'moderate' => 'Injury: Moderate'.tr(),
    'major' => 'Injury: Major'.tr(),
    'career_threatening' => 'Injury: Career-Threatening'.tr(),
    _ => s,
  };

  static String _laneComment(int lane) => switch (lane) {
    1 || 8 => 'Inside/Outside — blind on bends'.tr(),
    4 || 5 => 'Prime draw — centre'.tr(),
    _ => 'Mid-pack view'.tr(),
  };

  static String _formatPB(int ms, String event) {
    if (ms <= 0) return '–';
    if (event == '800m' || event == '1500m') {
      final min = ms ~/ 60000;
      final sec = (ms % 60000) / 1000;
      return '$min:${sec.toStringAsFixed(2).padLeft(5, '0')}';
    }
    return (ms / 1000).toStringAsFixed(2);
  }

  List<String> _buildTips(MeetLobbyData d) {
    final tips = <String>[];
    if (d.tacticalCue.isNotEmpty) {
      tips.add(d.tacticalCue);
    }
    if (d.energy < 50) {
      tips.add(
        d.energy < 30
            ? 'Energy below 50 — expect a significant performance penalty.'.tr()
            : 'Energy below 50 — expect a mild performance penalty.'.tr(),
      );
    }
    if (d.trainingLoad > 75) {
      tips.add('Overtraining load detected — muscles are fatigued.'.tr());
    }
    if (d.windSpeed > 1.5) {
      tips.add(
        'Tailwind of +{wind} m/s — great for fast times, times may be wind-assisted.'
            .trWith({'wind': d.windSpeed.toStringAsFixed(1)}),
      );
    }
    if (d.windSpeed < -1.0) {
      tips.add(
        'Headwind of {wind} m/s — expect slower times than usual.'.trWith({
          'wind': d.windSpeed.toStringAsFixed(1),
        }),
      );
    }
    if (d.round == 'semi' || d.round == 'final') {
      tips.add(
        'This is {round} — top 2 qualify. Give it everything!'.trWith({
          'round': _roundLabel(d.round),
        }),
      );
    }
    if (d.injuryStatus != 'healthy') {
      tips.add(
        'Racing while injured carries re-injury risk. Consider resting.'.tr(),
      );
    }
    return tips;
  }
}

// ── Helper widgets ─────────────────────────────────────────────────────────────
class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
    required this.label,
    required this.value,
    required this.max,
    this.warnBelow,
    this.warnAbove,
    this.invertBar = false,
  });
  final String label;
  final int value, max;
  final int? warnBelow, warnAbove;
  final bool invertBar;

  static const _orange = Color(0xFFFF6B35);
  static const _red = Color(0xFFFF4466);
  static const _cyan = Color(0xFF00D1FA);
  static const _sub = Color(0xFF8A9BB5);

  @override
  Widget build(BuildContext context) {
    Color barColor = _cyan;
    if (warnBelow != null && value < warnBelow!) {
      barColor = value < (warnBelow! ~/ 2) ? _red : _orange;
    }
    if (warnAbove != null && value > warnAbove!) {
      barColor = _orange;
    }

    final barValue = max > 0 ? (value / max).clamp(0.0, 1.0) : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 55,
            child: Text(
              label,
              style: const TextStyle(color: _sub, fontSize: 11),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LiquidWaveProgressIndicator(
              value: invertBar ? 1.0 - barValue : barValue,
              height: 8,
              borderRadius: 4.0,
              glowColor: barColor,
              waveColor: barColor.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 30,
            child: Text(
              '$value',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: barColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Data models ────────────────────────────────────────────────────────────────
class StartListEntry {
  const StartListEntry({
    required this.lane,
    required this.name,
    required this.personalBestMs,
    this.isPlayer = false,
    this.isRival = false,
  });
  final int lane;
  final String name;
  final int personalBestMs;
  final bool isPlayer;
  final bool isRival;

  factory StartListEntry.fromMap(Map<String, dynamic> m) => StartListEntry(
    lane: (m['lane'] as num?)?.toInt() ?? 1,
    name: m['name'] as String? ?? 'Athlete',
    personalBestMs: (m['pbMs'] as num?)?.toInt() ?? 0,
    isPlayer: m['isPlayer'] as bool? ?? false,
    isRival: m['isRival'] as bool? ?? false,
  );
}

class MeetLobbyData {
  const MeetLobbyData({
    required this.meetId,
    required this.meetName,
    required this.tier,
    required this.round,
    required this.heat,
    required this.week,
    required this.eventName,
    required this.lane,
    required this.stadiumName,
    required this.weather,
    required this.windSpeed,
    this.temperatureC = 20,
    this.altitudeMetres = 0,
    this.windLegal = true,
    this.conditionsHeadline = '',
    this.tacticalCue = '',
    required this.energy,
    required this.morale,
    required this.trainingLoad,
    required this.injuryStatus,
    required this.startList,
  });

  final String meetId;
  final String meetName;
  final String tier;
  final String round; // 'heat' | 'semi' | 'final'
  final int heat;
  final int week;
  final String eventName;
  final int lane;
  final String stadiumName;
  final String weather;
  final double windSpeed; // m/s, negative = headwind
  final double temperatureC;
  final double altitudeMetres;
  final bool windLegal;
  final String conditionsHeadline;
  final String tacticalCue;
  final int energy;
  final int morale;
  final int trainingLoad;
  final String injuryStatus;
  final List<StartListEntry> startList;

  factory MeetLobbyData.fromBridge(Map<String, dynamic> p) {
    final rawList = p['startList'] as List<dynamic>? ?? [];
    return MeetLobbyData(
      meetId: p['meetId'] as String? ?? '',
      meetName: _formatMeetName(p['meetId'] as String? ?? ''),
      tier: p['currentTier'] as String? ?? 'local',
      round: p['round'] as String? ?? 'final',
      heat: (p['heat'] as num?)?.toInt() ?? 1,
      week: (p['seasonWeek'] as num?)?.toInt() ?? 1,
      eventName: p['eventName'] as String? ?? '100m',
      lane: (p['lane'] as num?)?.toInt() ?? 4,
      stadiumName: p['stadiumName'] as String? ?? 'Local Stadium',
      weather: p['weather'] as String? ?? 'clear',
      windSpeed: (p['windSpeed'] as num?)?.toDouble() ?? 0.0,
      temperatureC: (p['temperatureC'] as num?)?.toDouble() ?? 20.0,
      altitudeMetres: (p['altitudeMetres'] as num?)?.toDouble() ?? 0.0,
      windLegal: p['windLegal'] as bool? ?? true,
      conditionsHeadline: p['conditionsHeadline'] as String? ?? '',
      tacticalCue: p['tacticalCue'] as String? ?? '',
      energy: (p['energy'] as num?)?.toInt() ?? 100,
      morale: (p['morale'] as num?)?.toInt() ?? 80,
      trainingLoad: (p['trainingLoad'] as num?)?.toInt() ?? 20,
      injuryStatus: p['injuryStatus'] as String? ?? 'healthy',
      startList: rawList
          .map((e) => StartListEntry.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static String _formatMeetName(String id) => id
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}
