import 'dart:async';
import '../../widgets/cyra/modal_semantics_scope.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/light_surface_accents.dart';
import '../../widgets/effects/effects.dart';
import '../wellness/gym_anatomy_atlas_screen.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_route_title.dart';

/// Dedicated training screen.
///
/// Shows all 6 training types as interactive cards with:
///   - Energy/coin cost
///   - Stat targets (bar preview)
///   - Injury risk indicator
///   - Lock reasons (injured / too fatigued / not enough coins)
///
/// Tapping a card launches the training minigame via `start_training` Unity message.
/// Receives `training_complete` bridge message with outcome to show result overlay.
///
/// Training types mirror TrainingMinigameService.cs:
///   SprintIntervals  → Speed 60%, Strength 25%, Technique 15%
///   TempoRun         → Endurance 70%, Speed 20%, Mental 10%
///   WeightsGym       → Strength 70%, Endurance 15%, Mental 15%
///   TechniqueDrills  → Technique 70%, Speed 15%, Mental 15%
///   RecoverySession  → All stats +5%, injury risk -10% (costs 150 coins)
///   RaceSimulation   → Speed 30%, Endurance 20%, Technique 30%, Mental 20%
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({
    super.key,
    required this.energy,
    required this.morale,
    required this.coins,
    required this.trainingLoad,
    required this.injuryStatus,
  });

  final int energy;
  final int morale;
  final int coins;
  final int trainingLoad;
  final String injuryStatus;

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  // ── Design tokens ─────────────────────────────────────────────────────────────
  static const _panel = Color(0xFF131920);
  static const _cyan = Color(0xFF00D1FA);
  static const _gold = Color(0xFFFFD122);
  static const _green = Color(0xFF44CC88);
  static const _orange = Color(0xFFFF6B35);
  static const _red = Color(0xFFFF4C4C);
  static const _text = Color(0xFFE8EDF4);

  late int _energy;
  late int _morale;
  late int _coins;
  late int _trainingLoad;
  late String _injuryStatus;

  _TrainingOutcome? _lastOutcome;
  _CoachAdvice? _coachAdvice;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _energy = widget.energy;
    _morale = widget.morale;
    _coins = widget.coins;
    _trainingLoad = widget.trainingLoad;
    _injuryStatus = widget.injuryStatus;

    // Listen for training_complete and coach_advice messages from Unity
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);

    // Request coach advice from Unity
    UnityBridge.instance.send('request_coach_advice', {});
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }

  void _onBridgeMessage(Map<String, dynamic> payload) {
    final type = payload['type'] as String? ?? '';

    if (type == 'coach_advice') {
      if (!mounted) return;
      setState(() {
        _coachAdvice = _CoachAdvice(
          phase: payload['phase'] as String? ?? '',
          recommendedType: payload['recommendedType'] as String? ?? '',
          reasoning: payload['reasoning'] as String? ?? '',
          coachQuote: payload['coachQuote'] as String? ?? '',
          loadWarning: payload['loadWarning'] as String? ?? '',
          isRecoveryRequired: payload['isRecoveryRequired'] as bool? ?? false,
          adaptationHeadline: payload['adaptationHeadline'] as String? ?? '',
          progressPercent:
              (payload['progressPercent'] as num?)?.toDouble() ?? 0.0,
          isOnTrack: payload['isOnTrack'] as bool? ?? true,
        );
      });
      return;
    }

    if (type != 'training_complete') return;
    if (!mounted) return;

    final outcome = _TrainingOutcome.fromBridge(payload);
    final newEnergy =
        (payload['energyAfter'] as num?)?.toInt() ??
        (_energy - 20).clamp(0, 100);
    final newMorale = (payload['moraleAfter'] as num?)?.toInt() ?? _morale;
    final newLoad =
        (payload['trainingLoadAfter'] as num?)?.toInt() ??
        (_trainingLoad + 15).clamp(0, 100);
    final newCoins = (payload['coinsAfter'] as num?)?.toInt() ?? _coins;
    final injured = payload['injured'] as bool? ?? false;

    setState(() {
      _lastOutcome = outcome;
      _energy = newEnergy;
      _morale = newMorale;
      _trainingLoad = newLoad;
      _coins = newCoins;
      if (injured) {
        _injuryStatus = payload['injuryStatus'] as String? ?? 'minor';
      }
    });
  }

  // ── Training catalog (mirrors TrainingMinigameService.cs) ─────────────────
  static const _sessions = [
    _TrainingSession(
      id: 'SprintIntervals',
      name: 'Sprint Intervals',
      desc:
          'High-intensity 30m × 10 repeats on the track. Peak speed stimulus.',
      energyCost: 25,
      coinCost: 0,
      injuryRisk: 0.04,
      baseXP: 90,
      statTargets: [
        ('Speed', 0.60, Color(0xFF00D1FA)),
        ('Strength', 0.25, Color(0xFFFF6B35)),
        ('Technique', 0.15, Color(0xFFBB6EFF)),
      ],
      icon: Icons.bolt,
      colour: Color(0xFF00D1FA),
    ),
    _TrainingSession(
      id: 'TempoRun',
      name: 'Tempo Run',
      desc: '30-minute aerobic run at 75% effort. Builds race endurance.',
      energyCost: 18,
      coinCost: 0,
      injuryRisk: 0.02,
      baseXP: 70,
      statTargets: [
        ('Endurance', 0.70, Color(0xFF44CC88)),
        ('Speed', 0.20, Color(0xFF00D1FA)),
        ('Mental', 0.10, Color(0xFFFFD122)),
      ],
      icon: Icons.directions_run,
      colour: Color(0xFF44CC88),
    ),
    _TrainingSession(
      id: 'WeightsGym',
      name: 'Weights & Gym',
      desc: 'Lower body compound lifts (squats, power cleans, deadlifts).',
      energyCost: 20,
      coinCost: 0,
      injuryRisk: 0.03,
      baseXP: 65,
      statTargets: [
        ('Strength', 0.70, Color(0xFFFF6B35)),
        ('Endurance', 0.15, Color(0xFF44CC88)),
        ('Mental', 0.15, Color(0xFFFFD122)),
      ],
      icon: Icons.fitness_center,
      colour: Color(0xFFFF6B35),
    ),
    _TrainingSession(
      id: 'TechniqueDrills',
      name: 'Technique Drills',
      desc: 'A/B drills, wicket runs, block starts with coach feedback.',
      energyCost: 15,
      coinCost: 0,
      injuryRisk: 0.01,
      baseXP: 60,
      statTargets: [
        ('Technique', 0.70, Color(0xFFBB6EFF)),
        ('Speed', 0.15, Color(0xFF00D1FA)),
        ('Mental', 0.15, Color(0xFFFFD122)),
      ],
      icon: Icons.tune,
      colour: Color(0xFFBB6EFF),
    ),
    _TrainingSession(
      id: 'RecoverySession',
      name: 'Physio & Recovery',
      desc:
          'Deep tissue massage and cryotherapy. Restores morale and reduces injury risk.',
      energyCost: 0,
      coinCost: 150,
      injuryRisk: 0.0,
      baseXP: 40,
      statTargets: [
        ('Mental', 0.50, Color(0xFFFFD122)),
        ('Technique', 0.50, Color(0xFFBB6EFF)),
      ],
      icon: Icons.spa,
      colour: Color(0xFF44CC88),
      isRecovery: true,
    ),
    _TrainingSession(
      id: 'RaceSimulation',
      name: 'Race Simulation',
      desc:
          'Full race effort with video analysis. Balanced gains across all stats.',
      energyCost: 30,
      coinCost: 0,
      injuryRisk: 0.05,
      baseXP: 100,
      statTargets: [
        ('Speed', 0.30, Color(0xFF00D1FA)),
        ('Technique', 0.30, Color(0xFFBB6EFF)),
        ('Endurance', 0.20, Color(0xFF44CC88)),
        ('Mental', 0.20, Color(0xFFFFD122)),
      ],
      icon: Icons.flag,
      colour: Color(0xFFFFD122),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildStatusBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_coachAdvice != null) _buildCoachAdviceCard(_coachAdvice!),
                if (_trainingLoad > 75) _buildOvertrainingWarning(),
                _buildAnatomyAtlasBanner(context),
                const SizedBox(height: 10),
                _buildStartBlockBanner(context),
                const SizedBox(height: 14),
                ..._sessions.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TrainingCard(
                      session: s,
                      energy: _energy,
                      coins: _coins,
                      injuryStatus: _injuryStatus,
                      onStart: () => _startTraining(s),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
          if (_lastOutcome != null) _buildOutcomeBanner(_lastOutcome!),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
    backgroundColor: AppTheme.shellBackground,
    foregroundColor: AppTheme.shellText,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    title: Semantics(
      header: true,
      headingLevel: 1,
      child: Text(
        'TRAINING'.tr(),
        style: const TextStyle(
          color: AppTheme.shellText,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.5,
          fontSize: 15,
        ),
      ),
    ),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Row(
          children: [
            Icon(
              Icons.local_fire_department,
              color: AppTheme.resolveLightStatusTone(
                _orange,
                surface: AppTheme.shellBackground,
                isNonText: true,
              ),
              size: 16,
            ),
            const SizedBox(width: 4),
            Text(
              'Load: {load}%'.trWith({'load': _trainingLoad}),
              style: TextStyle(
                color: _trainingLoad > 75
                    ? const Color(0xFFDC2626)
                    : _trainingLoad > 50
                    ? const Color(0xFFC2410C)
                    : AppTheme.shellMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildStatusBar() {
    return Container(
      color: _panel,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          _StatusPill(
            label: '⚡',
            semanticLabel: 'Energy'.tr(),
            value: '$_energy%',
            colour: _energy < 30 ? _red : _green,
          ),
          const SizedBox(width: 16),
          _StatusPill(
            label: '😊',
            semanticLabel: 'Morale'.tr(),
            value: '$_morale%',
            colour: _morale < 30 ? _red : _cyan,
          ),
          const SizedBox(width: 16),
          _StatusPill(
            label: '🪙',
            semanticLabel: 'Coins'.tr(),
            value: '$_coins',
            colour: _gold,
          ),
          const Spacer(),
          if (_injuryStatus != 'healthy')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _red.withValues(alpha: 0.5)),
              ),
              child: Text(
                _injuryStatus.toUpperCase().replaceAll('_', ' '),
                style: const TextStyle(
                  color: _red,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAnatomyAtlasBanner(BuildContext context) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticService.selection();
        Navigator.push(
          context,
          cyraPageRoute(
            routeName: '/gym_anatomy_atlas_screen',
            title: 'Gym Anatomy Atlas',
            builder: (context) => const GymAnatomyAtlasScreen(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.shellSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.shellBorder),
        ),
        child: Row(
          children: [
            const LightSurfaceTintedIconBox(
              icon: Icons.accessibility_new_rounded,
              accent: Color(0xFFFF9F0A),
              surface: AppTheme.shellSurface,
              tintAlpha: 0.12,
              size: 44,
              iconSize: 22,
              borderRadius: 12,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Muscle Atlas & Strength'.tr(context),
                        style: const TextStyle(
                          color: AppTheme.shellText,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 6),
                      LightSurfaceAccentPill(
                        label: 'PRO'.tr(),
                        accent: const Color(0xFFFF9F0A),
                        surface: AppTheme.shellSurface,
                        tintAlpha: 0.15,
                        borderRadius: 6,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Anatomical muscle models, recovery, and strength prep for runners'
                        .tr(context),
                    style: const TextStyle(
                      color: AppTheme.shellMuted,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.shellMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartBlockBanner(BuildContext context) {
    return CyraFocusableTap(
      useMaterialInk: true,
      expand: true,
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        HapticService.selection();
        _openStartBlockModal(context);
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF00D1FA).withValues(alpha: 0.15),
              const Color(0xFFFFB703).withValues(alpha: 0.12),
              const Color(0xFF0D1117).withValues(alpha: 0.85),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF00D1FA).withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00D1FA).withValues(alpha: 0.08),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFF00D1FA).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF00D1FA).withValues(alpha: 0.6),
                ),
              ),
              child: const Icon(
                Icons.speed_rounded,
                color: Color(0xFF00D1FA),
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '3D START BLOCKS & REACTION TIME'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'LAB'.tr(),
                        style: const TextStyle(
                          color: Color(0xFFFFD700),
                          fontWeight: FontWeight.w900,
                          fontSize: 8,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Pedal angle setup, strain gauge force in blocks & reaction start.'
                        .tr(),
                    style: const TextStyle(
                      color: Color(0xFF8A9BB5),
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF00D1FA).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF00D1FA)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TEST'.tr(),
                    style: const TextStyle(
                      color: Color(0xFF00D1FA),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 3),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Color(0xFF00D1FA),
                    size: 9,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openStartBlockModal(BuildContext context) {
    showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Start blocks'.tr(context),
      isScrollControlled: true,
      enableVerticalScroll: true,
      backgroundColor: const Color(0xFF070B18),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        headingLevel: 2,
                        child: Text(
                          '3D OLYMPIC START BLOCKS & REACTION RIG'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close'.tr(ctx),
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () {
                        HapticService.selection();
                        Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Spatial3DStartBlockRig(height: 380),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCoachAdviceCard(_CoachAdvice a) {
    final isWarning = a.isRecoveryRequired || a.loadWarning.isNotEmpty;
    final accentCol = isWarning ? _orange : _cyan;
    final cardSurface = Color.alphaBlend(
      accentCol.withValues(alpha: 0.07),
      AppTheme.shellSurface,
    );
    final accentIcon = AppTheme.resolveLightStatusTone(
      accentCol,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.07,
      isNonText: true,
    );
    final accentText = AppTheme.resolveLightStatusTone(
      accentCol,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.07,
    );
    final statusText = AppTheme.resolveLightStatusTone(
      a.isOnTrack ? _green : _orange,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.07,
    );
    final warningIcon = AppTheme.resolveLightStatusTone(
      _orange,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.07,
      isNonText: true,
    );
    final warningText = AppTheme.resolveLightStatusTone(
      _orange,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.07,
    );
    // Map the C# TrainingType enum name to a friendly label
    final typeLabel = a.recommendedType
        .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[0]}')
        .trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.accentBorderColor(
            accentCol,
            surface: AppTheme.shellSurface,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(
                isWarning ? Icons.medical_services_outlined : Icons.sports,
                color: accentIcon,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                'COACH — {phase}'.trWith({'phase': a.phase.toUpperCase()}),
                style: TextStyle(
                  color: accentText,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(),
              if (a.progressPercent > 0)
                Text(
                  '{percent}% to goal'.trWith({
                    'percent': a.progressPercent.toStringAsFixed(0),
                  }),
                  style: TextStyle(
                    color: statusText,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // Recommendation
          if (typeLabel.isNotEmpty) ...[
            Text(
              'Recommended: {type}'.trWith({'type': typeLabel}),
              style: const TextStyle(
                color: AppTheme.shellText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (a.reasoning.isNotEmpty)
            Text(
              a.reasoning,
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          // Load warning
          if (a.loadWarning.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: warningIcon, size: 14),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    a.loadWarning,
                    style: TextStyle(
                      color: warningText,
                      fontSize: 11,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
          // Coach quote
          if (a.coachQuote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '"${a.coachQuote}"',
              style: const TextStyle(
                color: AppTheme.shellMuted,
                fontSize: 11,
                fontStyle: FontStyle.italic,
                height: 1.3,
              ),
            ),
          ],
          // Adaptation headline
          if (a.adaptationHeadline.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              a.adaptationHeadline,
              style: TextStyle(
                color: statusText,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOvertrainingWarning() {
    final warningSurface = Color.alphaBlend(
      _red.withValues(alpha: 0.08),
      AppTheme.shellSurface,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warningSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.accentBorderColor(
            _red,
            surface: AppTheme.shellSurface,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: AppTheme.resolveLightStatusTone(
              _orange,
              surface: AppTheme.shellSurface,
              tintAlpha: 0.08,
              isNonText: true,
            ),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Training load is high (>75%). Risk of injury elevated. Consider a Recovery session.'
                  .tr(),
              style: TextStyle(
                color: AppTheme.resolveLightStatusTone(
                  _orange,
                  surface: AppTheme.shellSurface,
                  tintAlpha: 0.08,
                ),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutcomeBanner(_TrainingOutcome o) {
    final colour = o.injured
        ? _red
        : o.score >= 3
        ? _green
        : _cyan;
    final bannerSurface = Color.alphaBlend(
      colour.withValues(alpha: 0.12),
      AppTheme.shellSurface,
    );
    final outcomeIcon = AppTheme.resolveLightStatusTone(
      colour,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.12,
      isNonText: true,
    );
    final outcomeText = AppTheme.resolveLightStatusTone(
      colour,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.12,
    );
    final xpText = AppTheme.resolveLightStatusTone(
      _cyan,
      surface: AppTheme.shellSurface,
      tintAlpha: 0.12,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      color: bannerSurface,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                o.injured ? Icons.medical_services : Icons.check_circle,
                color: outcomeIcon,
                size: 18,
              ),
              const SizedBox(width: 8),
              Semantics(
                liveRegion: true,
                container: true,
                child: Text(
                  o.injured ? 'INJURY!'.tr() : 'SESSION COMPLETE'.tr(),
                  style: TextStyle(
                    color: outcomeText,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const Spacer(),
              CyraFocusableTap(
                semanticLabel: 'Close'.tr(),
                excludeSemantics: true,
                onTap: () {
                  HapticService.selection();
                  setState(() => _lastOutcome = null);
                },
                child: const SizedBox(
                  width: 28,
                  height: 28,
                  child: Center(
                    child: Icon(
                      Icons.close,
                      color: AppTheme.shellMuted,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  o.feedback,
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '+${o.xpGained} XP',
                      style: TextStyle(
                        color: xpText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Energy: {energy}%'.trWith({'energy': o.energyAfter}),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Load: {load}%'.trWith({'load': o.trainingLoadAfter}),
                      style: const TextStyle(
                        color: AppTheme.shellMuted,
                        fontSize: 12,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startTraining(_TrainingSession s) async {
    final reasons = _getBlockReasons(s);
    if (reasons.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _panel,
          content: Text(reasons.first, style: const TextStyle(color: _text)),
          duration: const Duration(days: 1),
          showCloseIcon: true,
        ),
      );
      return;
    }
    if (s.coinCost > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: Text('Confirm training purchase?'.tr(dialogContext)),
          content: Text(
            'Start "{name}" for {cost} coins?'.trWith({
              'name': s.name,
              'cost': s.coinCost,
            }, dialogContext),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('Cancel'.tr(dialogContext)),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('Confirm'.tr(dialogContext)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    HapticService.medium();
    UnityBridge.instance.send('start_training', {'trainingType': s.id});
  }

  List<String> _getBlockReasons(_TrainingSession s) {
    final r = <String>[];
    if (_energy <= 10 && !s.isRecovery) {
      r.add('Too fatigued to train (energy ≤ 10)'.tr());
    }
    if (_coins < s.coinCost) {
      r.add(
        'Need {cost} coins (have {coins})'.trWith({
          'cost': '${s.coinCost}',
          'coins': '$_coins',
        }),
      );
    }
    if (_injuryStatus != 'healthy' && !s.isRecovery) {
      r.add('Injured — only Recovery sessions allowed'.tr());
    }
    return r;
  }
}

// ── Training card ──────────────────────────────────────────────────────────────
class _TrainingCard extends StatelessWidget {
  const _TrainingCard({
    required this.session,
    required this.energy,
    required this.coins,
    required this.injuryStatus,
    required this.onStart,
  });
  final _TrainingSession session;
  final int energy, coins;
  final String injuryStatus;
  final VoidCallback onStart;

  static const _text = Color(0xFFE8EDF4);
  static const _sub = Color(0xFF8A9BB5);
  static const _gold = Color(0xFFFFD122);
  static const _red = Color(0xFFFF4C4C);
  static const _green = Color(0xFF44CC88);
  static const _orange = Color(0xFFFF6B35);

  bool get _isBlocked {
    if (energy <= 10 && !session.isRecovery) return true;
    if (coins < session.coinCost) return true;
    if (injuryStatus != 'healthy' && !session.isRecovery) return true;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isBlocked ? const Color(0xFF3A4A60) : session.colour;
    return CyraFocusableTap(
      onTap: onStart,
      child: AnimatedOpacity(
        opacity: _isBlocked ? 0.55 : 1.0,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2233),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(session.icon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.name.tr(),
                          style: const TextStyle(
                            color: _text,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.desc.tr(),
                          style: const TextStyle(
                            color: _sub,
                            fontSize: 11,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // XP badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${session.baseXP} XP',
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Stat bars
              ...session.statTargets.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: Text(
                          t.$1.tr(),
                          style: const TextStyle(color: _sub, fontSize: 10),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: t.$2,
                            backgroundColor: AppTheme.progressTrack,
                            valueColor: AlwaysStoppedAnimation(t.$3),
                            minHeight: 5,
                            semanticsLabel: t.$1.tr(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 36,
                        child: Text(
                          '${(t.$2 * 100).toInt()}%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: t.$3,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Cost + risk row
              Row(
                children: [
                  // Energy cost
                  _CostChip(
                    icon: Icons.bolt,
                    label: session.energyCost < 0
                        ? '+{energy} energy'.trWith({
                            'energy': -session.energyCost,
                          })
                        : '-{energy} energy'.trWith({
                            'energy': session.energyCost,
                          }),
                    colour: session.energyCost < 0 ? _green : _orange,
                  ),
                  const SizedBox(width: 8),
                  if (session.coinCost > 0) ...[
                    _CostChip(
                      icon: Icons.monetization_on,
                      label: '-${session.coinCost}',
                      colour: _gold,
                    ),
                    const SizedBox(width: 8),
                  ],
                  // Injury risk
                  _CostChip(
                    icon: Icons.medical_services,
                    label: session.injuryRisk < 0
                        ? '{risk}% risk'.trWith({
                            'risk': (session.injuryRisk * 100).toInt(),
                          })
                        : '+{risk}% risk'.trWith({
                            'risk': (session.injuryRisk * 100).toInt(),
                          }),
                    colour: session.injuryRisk < 0
                        ? _green
                        : session.injuryRisk > 0.04
                        ? _red
                        : _sub,
                  ),
                  const Spacer(),
                  // Start button
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _isBlocked
                          ? const Color(0xFF1A2233)
                          : accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _isBlocked ? const Color(0xFF3A4A60) : accent,
                      ),
                    ),
                    child: Text(
                      _isBlocked ? 'LOCKED'.tr() : 'START'.tr(),
                      style: TextStyle(
                        color: _isBlocked ? _sub : accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Data ──────────────────────────────────────────────────────────────────────
class _TrainingSession {
  const _TrainingSession({
    required this.id,
    required this.name,
    required this.desc,
    required this.energyCost,
    required this.coinCost,
    required this.injuryRisk,
    required this.baseXP,
    required this.statTargets,
    required this.icon,
    required this.colour,
    this.isRecovery = false,
  });
  final String id, name, desc;
  final int energyCost, coinCost, baseXP;
  final double injuryRisk;
  final List<(String, double, Color)> statTargets;
  final IconData icon;
  final Color colour;
  final bool isRecovery;
}

class _CoachAdvice {
  const _CoachAdvice({
    required this.phase,
    required this.recommendedType,
    required this.reasoning,
    required this.coachQuote,
    required this.loadWarning,
    required this.isRecoveryRequired,
    required this.adaptationHeadline,
    required this.progressPercent,
    required this.isOnTrack,
  });
  final String phase;
  final String recommendedType;
  final String reasoning;
  final String coachQuote;
  final String loadWarning;
  final bool isRecoveryRequired;
  final String adaptationHeadline;
  final double progressPercent;
  final bool isOnTrack;
}

class _TrainingOutcome {
  const _TrainingOutcome({
    required this.score,
    required this.xpGained,
    required this.energyAfter,
    required this.trainingLoadAfter,
    required this.injured,
    required this.feedback,
  });
  final int score, xpGained, energyAfter, trainingLoadAfter;
  final bool injured;
  final String feedback;

  factory _TrainingOutcome.fromBridge(Map<String, dynamic> p) {
    return _TrainingOutcome(
      score: (p['score'] as num?)?.toInt() ?? 0,
      xpGained: (p['xpGained'] as num?)?.toInt() ?? 0,
      energyAfter: (p['energyAfter'] as num?)?.toInt() ?? 0,
      trainingLoadAfter: (p['trainingLoadAfter'] as num?)?.toInt() ?? 0,
      injured: p['injured'] as bool? ?? false,
      feedback: p['feedback'] as String? ?? '',
    );
  }
}

// ── Sub-widgets ────────────────────────────────────────────────────────────────
class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.value,
    required this.colour,
    required this.semanticLabel,
  });
  final String label, value, semanticLabel;
  final Color colour;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    excludeSemantics: true,
    label: '$semanticLabel: $value',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            color: colour,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _CostChip extends StatelessWidget {
  const _CostChip({
    required this.icon,
    required this.label,
    required this.colour,
  });
  final IconData icon;
  final String label;
  final Color colour;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: colour, size: 12),
      const SizedBox(width: 3),
      Text(
        label,
        style: TextStyle(
          color: colour,
          fontSize: 11,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}
