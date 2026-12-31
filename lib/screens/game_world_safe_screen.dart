import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../models/game_mode_athlete.dart';
import '../services/game_mode/shop_preferences.dart';
import '../services/game_mode/unity_bridge.dart';
import '../services/game_mode_service.dart';
import '../services/haptic_service.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/game/stadium_guide_dialog.dart';
import '../widgets/game_mode/race_simulator_screen.dart';
import '../widgets/game_mode/world_types.dart';
import 'game_mode/achievements_screen.dart';
import 'game_mode/currency_vault_screen.dart';
import 'game_mode/equipment_shop_screen.dart';
import 'game_mode/guild_fortress_screen.dart';
import 'game_mode/physio_rehab_screen.dart';
import 'game_mode/rhythm_runner_screen.dart';
import 'game_mode/talent_tree_screen.dart';
import 'nutrition/recipe_hub_screen.dart';
import 'wellness/hrv_breathing_screen.dart';

class GameWorldSafeScreen extends StatefulWidget {
  const GameWorldSafeScreen({
    super.key,
    required this.athlete,
    required this.initialAtmosphereKey,
    this.isTab = false,
  });

  final GameModeAthlete athlete;
  final String initialAtmosphereKey;
  final bool isTab;

  @override
  State<GameWorldSafeScreen> createState() => _GameWorldSafeScreenState();
}

class _GameWorldSafeScreenState extends State<GameWorldSafeScreen> {
  static const List<String> _atmosphereOrder = <String>[
    'day',
    'dusk',
    'night',
    'rain',
  ];

  late GameModeAthlete _athlete;
  late String _atmosphereKey;
  Set<String> _equippedIds = const <String>{};

  @override
  void initState() {
    super.initState();
    _athlete = widget.athlete;
    _atmosphereKey = widget.initialAtmosphereKey;
    unawaited(_loadEquippedIds());
  }

  @override
  void didUpdateWidget(covariant GameWorldSafeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.athlete != oldWidget.athlete &&
        widget.athlete.raceCount >= _athlete.raceCount) {
      _athlete = widget.athlete;
    }
    if (widget.initialAtmosphereKey != oldWidget.initialAtmosphereKey) {
      _atmosphereKey = widget.initialAtmosphereKey;
    }
  }

  void _cycleAtmosphere() {
    final idx = _atmosphereOrder.indexOf(_atmosphereKey.toLowerCase());
    final next = _atmosphereOrder[(idx + 1) % _atmosphereOrder.length];
    HapticService.selection();
    setState(() {
      _atmosphereKey = next;
    });
    final preset = switch (next) {
      'dusk' => 'golden_hour',
      'night' => 'night',
      _ => 'day',
    };
    final wetness = next == 'rain' ? 0.78 : 0.06;
    final tempC = switch (next) {
      'rain' => 15.5,
      'night' => 18.5,
      'dusk' => 21.0,
      _ => 24.0,
    };
    unawaited(UnityBridge.instance.setStadiumLightingPreset(preset));
    unawaited(
      UnityBridge.instance.setTrackAndWeatherState(
        wetness: wetness,
        temperatureCelsius: tempC,
        headwindMps: 0.0,
      ),
    );
  }

  Future<void> _loadEquippedIds() async {
    final ids = await ShopPreferences.loadEquippedIds();
    if (!mounted) return;
    setState(() {
      _equippedIds = ids;
    });
  }

  Future<void> _openArenaRace() async {
    HapticService.selection();
    final outcome = await Navigator.of(context).push<RaceSimulationOutcome>(
      cyraPageRoute<RaceSimulationOutcome>(
        routeName: '/race_simulator_screen',
        title: 'Race Simulator',
        builder: (context) => RaceSimulatorScreen(
          plan: RaceSimulationPlan(
            athlete: _athlete,
            event: _athlete.focusEvent,
            strategy: _athlete.raceStrategy,
            meetName: 'Olympic Stadium'.tr(context),
            meetLocation: 'Athletics Arena'.tr(context),
            meetSpotlight: 'Arena Race'.tr(context),
            meetDifficulty: 3,
            prestigeBase: 15,
            fansBase: 45,
            timestamp: DateTime.now(),
            equippedIds: _equippedIds,
            atmosphereKey: _atmosphereKey,
          ),
        ),
      ),
    );
    if (outcome == null || !mounted) return;
    final updated = _athlete.applyRaceOutcome(
      result: outcome.result,
      placement: outcome.placement,
      energyDelta: outcome.energyDelta,
      moraleDelta: outcome.moraleDelta,
      formDelta: outcome.formDelta,
      prestigeDelta: outcome.prestigeDelta,
      fansDelta: outcome.fansDelta,
    );
    setState(() {
      _athlete = updated;
    });
    unawaited(GameModeService().saveAthlete(updated));
  }

  Future<void> _openPhysioClinic() async {
    HapticService.selection();
    await Navigator.of(context).push<void>(
      cyraPageRoute<void>(
        routeName: '/physio_rehab_screen',
        title: 'Physio Rehab',
        builder: (context) => PhysioRehabScreen(
          athlete: _athlete,
          onAthleteUpdated: (updated) {
            if (!mounted) return;
            setState(() {
              _athlete = updated;
            });
          },
        ),
      ),
    );
  }

  Future<void> _openRhythmTunnel() async {
    HapticService.selection();
    await Navigator.of(context).push<void>(
      cyraPageRoute<void>(
        routeName: '/rhythm_runner_screen',
        title: 'Rhythm Runner',
        builder: (context) => RhythmRunnerScreen(
          athlete: _athlete,
          onAthleteUpdated: (updated) {
            if (!mounted) return;
            setState(() {
              _athlete = updated;
            });
          },
        ),
      ),
    );
  }

  Future<void> _openHrvStudio() async {
    HapticService.selection();
    await Navigator.of(context).push<void>(
      cyraPageRoute<void>(
        routeName: '/hrv_breathing_screen',
        title: 'HRV Breathing',
        builder: (context) => HrvBreathingScreen(
          onSessionCompleted: (hrvIndex, _) {
            if (!mounted) return;
            final updated = _athlete.applyHrvSession(hrvIndex: hrvIndex);
            setState(() {
              _athlete = updated;
            });
            unawaited(GameModeService().saveAthlete(updated));
          },
        ),
      ),
    );
  }

  Future<void> _cycleStrategy() async {
    HapticService.selection();
    final updated = _athlete.cycleRaceStrategy();
    setState(() {
      _athlete = updated;
    });
    await GameModeService().saveAthlete(updated);
  }

  Future<void> _cycleFocusDiscipline() async {
    HapticService.selection();
    final updated = _athlete.cycleFocusEvent();
    setState(() {
      _athlete = updated;
    });
    await GameModeService().saveAthlete(updated);
  }

  Future<void> _triggerWarmupActivation() async {
    HapticService.medium();
    final updated = _athlete.applyWarmupActivation();
    setState(() {
      _athlete = updated;
    });
    unawaited(
      UnityBridge.instance.playAthleteAnimation('Anim_WarmupDynamicLegSwing'),
    );
    await GameModeService().saveAthlete(updated);
  }

  Future<void> _triggerCryoRecoveryBoost() async {
    HapticService.medium();
    final updated = _athlete.applyCryoRecoveryBoost();
    setState(() {
      _athlete = updated;
    });
    unawaited(
      UnityBridge.instance.playAthleteAnimation('Anim_ExhaustedHandsOnKnees'),
    );
    await GameModeService().saveAthlete(updated);
  }

  Future<void> _openTalentLab() async {
    HapticService.selection();
    await Navigator.of(context).push<void>(
      cyraPageRoute<void>(
        routeName: '/talent_tree_screen',
        title: 'Talent Tree',
        builder: (context) => TalentTreeScreen(
          athlete: _athlete,
          onAthleteSaved: (updated) {
            if (!mounted) return;
            setState(() {
              _athlete = updated;
            });
          },
        ),
      ),
    );
  }

  Future<void> _openEquipmentShop() async {
    HapticService.selection();
    await Navigator.of(context).push<void>(
      cyraPageRoute<void>(
        routeName: '/equipment_shop_screen',
        title: 'Equipment Shop',
        builder: (context) => EquipmentShopScreen(
          initialCoins: 15000 + _athlete.prestige * 250,
          initialPrestige: _athlete.prestige,
          equippedIds: _equippedIds,
        ),
      ),
    );
    await _loadEquippedIds();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_athlete.runnerKitColorValue);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.white.withValues(alpha: 0.88),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        automaticallyImplyLeading:
            !widget.isTab && Navigator.of(context).canPop(),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.5,
              ),
            ),
          ),
        ),
        title: Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Game World'.tr(context),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Arena Guide'.tr(context),
              icon: const Icon(
                Icons.help_outline_rounded,
                color: AppTheme.shellText,
                size: 21,
              ),
              onPressed: () => StadiumGuideDialog.show(context),
            ),
          ),
        ],
      ),
      body: CyraFocusVisibilityScope(
        topObscuredHeight: MediaQuery.paddingOf(context).top + kToolbarHeight,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + kToolbarHeight + 16,
            16,
            bottomInset + 80,
          ),
          children: <Widget>[
            // Minimalist Athlete Hero Card
            _buildAthleteCard(context, accent),
            const SizedBox(height: 16),

            // Primary Quick Action - Start Race Simulator
            _buildQuickRaceBanner(context, accent),
            const SizedBox(height: 24),

            // Section Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CAMPUS ZONES'.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    '{count} zones'
                        .tr(context)
                        .replaceAll(
                          '{count}',
                          '${GameWorldZone.values.length}',
                        ),
                    style: const TextStyle(
                      color: Color(0xFF6C6C70),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Grouped Editorial List of Campus Zones
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  children: [
                    for (var i = 0; i < GameWorldZone.values.length; i++) ...[
                      _ZoneTile(
                        zone: GameWorldZone.values[i],
                        athlete: _athlete,
                        accent: _zoneColor(GameWorldZone.values[i], accent),
                        onArenaTap: _openArenaRace,
                        onShopTap: _openEquipmentShop,
                        onClinicTap: _openPhysioClinic,
                        onTunnelTap: _openRhythmTunnel,
                        onTempleTap: _openHrvStudio,
                        onLabTap: _openTalentLab,
                      ),
                      if (i < GameWorldZone.values.length - 1)
                        const Divider(
                          height: 1,
                          thickness: 0.5,
                          color: Color(0xFFE5E5EA),
                          indent: 52,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAthleteCard(BuildContext context, Color accent) {
    final atmosphereLabel = _atmosphereLabel(context, _atmosphereKey);
    return Semantics(
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: [
                Expanded(
                  child: CyraFocusableTap(
                    behavior: HitTestBehavior.opaque,
                    onTap: _cycleStrategy,
                    onLongPress: _cycleFocusDiscipline,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _athlete.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_athlete.focusEvent} • ${'Tactic: {strategy}'.tr(context).replaceAll('{strategy}', _localizedStrategyLabel(context, _athlete.raceStrategy))}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Cycle focus discipline'.tr(context),
                  onPressed: _cycleFocusDiscipline,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: const Icon(
                    Icons.swap_horiz_rounded,
                    size: 20,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                const SizedBox(width: 4),
                CyraFocusableTap(
                  onTap: _cycleAtmosphere,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _atmosphereIcon(_atmosphereKey),
                          size: 13,
                          color: _atmosphereKey == 'rain'
                              ? AppTheme.blueAccent
                              : const Color(0xFFFF5E3A),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          atmosphereLabel,
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
            const SizedBox(height: 14),

            // Flat Editorial Metrics Strip
            Row(
              children: [
                Expanded(
                  child: CyraFocusableTap(
                    behavior: HitTestBehavior.opaque,
                    onTap: _triggerCryoRecoveryBoost,
                    child: _metricItem(
                      'Energy'.tr(context),
                      '${_athlete.energy}%',
                      const Color(0xFF111111),
                    ),
                  ),
                ),
                _divider(),
                Expanded(
                  child: CyraFocusableTap(
                    behavior: HitTestBehavior.opaque,
                    onTap: _triggerWarmupActivation,
                    child: _metricItem(
                      'Form'.tr(context),
                      '${_athlete.form}%',
                      const Color(0xFF111111),
                    ),
                  ),
                ),
                _divider(),
                Expanded(
                  child: _metricItem(
                    'Prestige'.tr(context),
                    '${_athlete.prestige}',
                    const Color(0xFF111111),
                  ),
                ),
                _divider(),
                Expanded(
                  child: _metricItem(
                    'Wins'.tr(context),
                    '${_athlete.wins}',
                    const Color(0xFF111111),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickRaceBanner(BuildContext context, Color accent) {
    return Semantics(
      button: true,
      container: true,
      label: cyraJoinSemanticParts([
        'Launch Arena Race'.tr(context),
        'Race Simulator'.tr(context),
      ]),
      onTap: _openArenaRace,
      child: Material(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          excludeFromSemantics: true,
          onTap: _openArenaRace,
          borderRadius: BorderRadius.circular(18),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFFF5E3A),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Launch Arena Race'.tr(context),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Race Simulator'.tr(context),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white70,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _localizedStrategyLabel(BuildContext context, String strategy) {
    switch (strategy.trim().toLowerCase()) {
      case 'balanced':
        return 'Balanced'.tr(context);
      case 'aggressive':
        return 'Aggressive'.tr(context);
      case 'conservative':
        return 'Conservative'.tr(context);
      case 'negative split':
        return 'Negative split'.tr(context);
      case 'front runner':
        return 'Front runner'.tr(context);
      case 'kick':
      case 'finisher':
        return 'Kick finish'.tr(context);
      default:
        return strategy.tr(context);
    }
  }

  Widget _metricItem(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF6C6C70),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _divider() {
    return Container(width: 0.5, height: 24, color: const Color(0xFFE5E5EA));
  }

  static IconData _atmosphereIcon(String key) {
    return switch (key.toLowerCase()) {
      'dawn' => Icons.wb_twilight_rounded,
      'day' => Icons.wb_sunny_rounded,
      'dusk' => Icons.wb_twilight_rounded,
      'night' => Icons.nightlight_round,
      'rain' => Icons.water_drop_rounded,
      _ => Icons.wb_sunny_rounded,
    };
  }

  static String _atmosphereLabel(BuildContext context, String key) {
    return switch (key.toLowerCase()) {
      'dawn' => 'DAWN'.tr(context),
      'day' => 'DAY'.tr(context),
      'dusk' => 'DUSK'.tr(context),
      'night' => 'NIGHT'.tr(context),
      'rain' => 'RAIN'.tr(context),
      _ => key.toUpperCase().tr(context),
    };
  }

  static Color _zoneColor(GameWorldZone zone, Color accent) {
    return switch (zone) {
      GameWorldZone.stadium => const Color(0xFFFF5A5F),
      GameWorldZone.lab => const Color(0xFF2ED6FF),
      GameWorldZone.shop => const Color(0xFFFFB703),
      GameWorldZone.museum => accent,
      GameWorldZone.clinic => const Color(0xFF10B981),
      GameWorldZone.kitchen => const Color(0xFFF97316),
      GameWorldZone.tunnel => const Color(0xFF38BDF8),
      GameWorldZone.vault => const Color(0xFFEC4899),
      GameWorldZone.temple => const Color(0xFFA855F7),
      GameWorldZone.guild => const Color(0xFF6366F1),
    };
  }
}

class _ZoneTile extends StatelessWidget {
  const _ZoneTile({
    required this.zone,
    required this.athlete,
    required this.accent,
    required this.onArenaTap,
    required this.onShopTap,
    required this.onClinicTap,
    required this.onTunnelTap,
    required this.onTempleTap,
    required this.onLabTap,
  });

  final GameWorldZone zone;
  final GameModeAthlete athlete;
  final Color accent;
  final VoidCallback onArenaTap;
  final VoidCallback onShopTap;
  final VoidCallback onClinicTap;
  final VoidCallback onTunnelTap;
  final VoidCallback onTempleTap;
  final VoidCallback onLabTap;

  @override
  Widget build(BuildContext context) {
    final title = switch (zone) {
      GameWorldZone.stadium => 'Olympic Stadium'.tr(context),
      GameWorldZone.lab => 'Talent Lab'.tr(context),
      GameWorldZone.shop => 'Boutique & Spikes'.tr(context),
      GameWorldZone.museum => 'Hall of Records & Trophies'.tr(context),
      GameWorldZone.clinic => 'Recovery Clinic'.tr(context),
      GameWorldZone.kitchen => 'Nutrition Kitchen'.tr(context),
      GameWorldZone.tunnel => 'Rhythm Tunnel'.tr(context),
      GameWorldZone.vault => 'Altitude Chamber & Vault'.tr(context),
      GameWorldZone.temple => 'Breath & HRV Studio'.tr(context),
      GameWorldZone.guild => 'Guild Fortress'.tr(context),
    };

    final body = switch (zone) {
      GameWorldZone.stadium =>
        'Sprints, jumps, and throws with certified rules.'.tr(context),
      GameWorldZone.lab =>
        'Training tree for attributes and physiological skills.'.tr(context),
      GameWorldZone.shop => 'Exclusive gear, aero kits, and racing spikes.'.tr(
        context,
      ),
      GameWorldZone.museum => 'Personal bests, medals, and seasonal awards.'.tr(
        context,
      ),
      GameWorldZone.clinic =>
        'Muscle tension relief and breathing exercises.'.tr(context),
      GameWorldZone.kitchen =>
        'Fueling plans, glucose tracking, and sports supplementation.'.tr(
          context,
        ),
      GameWorldZone.tunnel =>
        'Cadence and stride frequency training with a metronome.'.tr(context),
      GameWorldZone.vault =>
        'Hypoxic training to stimulate erythropoietin production.'.tr(context),
      GameWorldZone.temple => 'Deep focus and resonant breathing (HRV).'.tr(
        context,
      ),
      GameWorldZone.guild => 'Team battles, shared experience, and support.'.tr(
        context,
      ),
    };

    final (IconlyGlyph glyph, VoidCallback onTap) = switch (zone) {
      GameWorldZone.stadium => (IconlyGlyph.trophy, onArenaTap),
      GameWorldZone.lab => (IconlyGlyph.flask, onLabTap),
      GameWorldZone.shop => (IconlyGlyph.shoe, onShopTap),
      GameWorldZone.museum => (
        IconlyGlyph.spark,
        () {
          HapticService.selection();
          Navigator.of(context).push<void>(
            cyraPageRoute<void>(
              routeName: '/achievements_screen',
              title: 'Achievements',
              builder: (context) => AchievementsScreen(
                data: AchievementsData.fromGameState(
                  wins: athlete.wins,
                  fans: athlete.fans,
                  prestige: athlete.prestige,
                  hasPb: athlete.raceHistory.isNotEmpty,
                ),
              ),
            ),
          );
        },
      ),
      GameWorldZone.clinic => (IconlyGlyph.heart, onClinicTap),
      GameWorldZone.kitchen => (
        IconlyGlyph.flame,
        () {
          HapticService.selection();
          Navigator.of(context).push<void>(
            cyraPageRoute<void>(
              routeName: '/recipe_hub_screen',
              title: 'Recipe Hub',
              builder: (context) =>
                  RecipeHubScreen(selectedDate: DateTime.now()),
            ),
          );
        },
      ),
      GameWorldZone.tunnel => (IconlyGlyph.stopwatch, onTunnelTap),
      GameWorldZone.vault => (
        IconlyGlyph.bolt,
        () {
          HapticService.selection();
          Navigator.of(context).push<void>(
            cyraPageRoute<void>(
              routeName: '/currency_vault_screen',
              title: 'Currency Vault',
              builder: (context) => const CurrencyVaultScreen(),
            ),
          );
        },
      ),
      GameWorldZone.temple => (IconlyGlyph.moon, onTempleTap),
      GameWorldZone.guild => (
        IconlyGlyph.user,
        () {
          HapticService.selection();
          Navigator.of(context).push<void>(
            cyraPageRoute<void>(
              routeName: '/guild_fortress_screen',
              title: 'Guild Fortress',
              builder: (context) => const GuildFortressScreen(),
            ),
          );
        },
      ),
    };

    return Semantics(
      button: true,
      container: true,
      label: cyraJoinSemanticParts([title, body]),
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          excludeFromSemantics: true,
          onTap: onTap,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  IconlyIcon(
                    glyph: glyph,
                    style: IconlyStyle.light,
                    color: const Color(0xFF111111),
                    size: 20,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Color(0xFF111111),
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF6C6C70),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFAEAEB2),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
