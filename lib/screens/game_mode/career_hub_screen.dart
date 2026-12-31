import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../localization/app_strings.dart';
import '../../services/game_mode/unity_bridge.dart';
import '../../services/haptic_service.dart';
import '../../widgets/app_cinematic_background.dart';
import '../../widgets/cyra/cyra.dart';
import 'daily_challenges_screen.dart';
import 'decathlon_hub_screen.dart';
import 'diamond_league_screen.dart';
import 'season_end_screen.dart';
import 'shoe_lab_screen.dart';

/// RunCyra Career Hub — Flutter-side career overview screen.
///
/// Receives live state from Unity via the message bridge and presents:
///   - Athlete stats panel (speed/endurance/strength/technique/mental)
///   - Season progress (current week, next meet, fan count)
///   - Equipment loadout (equipped items + quick-equip button)
///   - Daily challenges strip (3 challenges + weekly)
///   - Post-race result card (appears after Unity sends race_finish event)
///   - Quick actions: Train / Race / Shop / Recovery
///
/// Unity → Flutter bridge events handled (subscribed via UnityBridge.instance.stream):
///   race_finish        — shows post-race result card
///   state_update       — refreshes all panels
///   week_advance       — updates week/energy/coins, shows summary snackbar
///   season_end         — pushes SeasonEndScreen fullscreen
///   achievement        — shows achievement toast
///   facility_upgraded  — updates coins, shows upgrade snackbar
///   sponsor_signed     — updates coins
///   challenge_claimed  — updates coins
///   career_narrative   — slides in narrative banner (priority ≥ 5, auto-dismiss 12 s)
class CareerHubScreen extends StatefulWidget {
  const CareerHubScreen({super.key, this.athleteName = 'Athlete'});

  final String athleteName;

  @override
  State<CareerHubScreen> createState() => _CareerHubScreenState();
}

class _CareerHubScreenState extends State<CareerHubScreen>
    with TickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────────
  _CareerState _career = const _CareerState();
  _RaceResult? _lastResult;
  bool _showResultCard = false;

  /// Narrative moment received from Unity after a race (null = none pending).
  Map<String, dynamic>? _narrativeMoment;

  late AnimationController _resultCardCtrl;
  late Animation<double> _resultCardAnim;

  late AnimationController _narrativeCtrl;
  late Animation<double> _narrativeAnim;

  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  // ── RunCyra design colours ────────────────────────────────────────────────
  static const Color _cyan = AppTheme.cyanAccent;
  static const Color _gold = AppTheme.goldAccent;
  static const Color _panel = AppTheme.shellSurface;
  static const Color _muted = AppTheme.shellMuted;

  @override
  void initState() {
    super.initState();
    _resultCardCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _resultCardAnim = CurvedAnimation(
      parent: _resultCardCtrl,
      curve: Curves.easeOutCubic,
    );

    _narrativeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _narrativeAnim = CurvedAnimation(
      parent: _narrativeCtrl,
      curve: Curves.easeOutBack,
    );

    // Subscribe directly to the Unity bridge so this screen always receives
    // state_update, week_advance, season_end, etc. regardless of navigation state.
    _bridgeSub = UnityBridge.instance.stream.listen(handleUnityMessage);

    // Request a fresh state snapshot from Unity on first mount
    unawaited(UnityBridge.instance.send('request_state', {}));
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _resultCardCtrl.dispose();
    _narrativeCtrl.dispose();
    super.dispose();
  }

  // ── Bridge message handler (call from game_world_screen) ──────────────────
  void handleUnityMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    switch (type) {
      case 'race_finish':
        _handleRaceFinish(msg);
        break;
      case 'state_update':
        _handleStateUpdate(msg);
        break;
      case 'week_advance':
        _handleWeekAdvance(msg);
        break;
      case 'achievement':
        _showAchievementToast(
          msg['title'] as String? ?? '',
          msg['body'] as String? ?? '',
        );
        break;
      case 'career_narrative':
        _handleCareerNarrative(msg);
        break;
      case 'sponsor_signed':
        setState(() {
          _career = _career.copyWith(
            coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
            contractId: msg['contractId'] as String? ?? _career.contractId,
          );
        });
        break;
      case 'sponsor_expired':
        setState(() {
          _career = _career.copyWith(
            coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
            contractId: '',
          );
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Color(0xFF1E2530),
              behavior: SnackBarBehavior.floating,
              content: Row(
                children: [
                  Icon(
                    Icons.handshake_outlined,
                    color: Colors.orangeAccent,
                    size: 20,
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Sponsor contract has ended — find a new deal!'.tr(),
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ],
              ),
              duration: Duration(seconds: 5),
            ),
          );
        }
        break;
      case 'challenge_claimed':
        setState(() {
          _career = _career.copyWith(
            coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
          );
        });
        break;
      case 'facility_upgraded':
        setState(() {
          _career = _career.copyWith(
            coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
          );
        });
        _showFacilityUpgradeToast(
          msg['facilityId'] as String? ?? '',
          (msg['newLevel'] as num?)?.toInt() ?? 0,
        );
        break;
      case 'training_complete':
      case 'training_result':
        // Update hub state after training so energy/morale/trainingLoad stay in sync
        setState(() {
          _career = _career.copyWith(
            energy: (msg['energyAfter'] as num?)?.toInt() ?? _career.energy,
            morale: (msg['moraleAfter'] as num?)?.toInt() ?? _career.morale,
            trainingLoad:
                (msg['trainingLoadAfter'] as num?)?.toInt() ??
                _career.trainingLoad,
            coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
            injuryStatus:
                msg['injuryStatus'] as String? ?? _career.injuryStatus,
          );
        });
        break;
      case 'shop_result':
        // Update coins after equipment purchase
        setState(() {
          _career = _career.copyWith(
            coins:
                (msg['coinsAfter'] as num?)?.toInt() ??
                (msg['coins'] as num?)?.toInt() ??
                _career.coins,
          );
        });
        break;
      case 'season_end':
        _handleSeasonEnd(msg);
        break;
    }
  }

  Future<void> _handleSeasonEnd(Map<String, dynamic> msg) async {
    if (!mounted) return;
    final data = SeasonEndData.fromBridge(msg);
    await Navigator.of(context).push(
      cyraPageRoute(
        routeName: '/season_end_screen',
        title: 'Season End',
        builder: (_) => SeasonEndScreen(data: data),
        fullscreenDialog: true,
      ),
    );
    // Season state has already advanced in Unity (EndSeason ran before sending
    // the season_end event). Refresh the hub with the new season's state.
    if (mounted) {
      unawaited(UnityBridge.instance.send('request_state', {}));
    }
  }

  void _handleCareerNarrative(Map<String, dynamic> msg) {
    // Only display narratives with priority ≥ 5 (skip trivial daily-challenge beats)
    final priority = (msg['priority'] as num?)?.toInt() ?? 0;
    if (priority < 5) return;
    if (!mounted) return;
    setState(() => _narrativeMoment = msg);
    if (AppMotion.reduced(context)) {
      _narrativeCtrl.value = 1.0;
    } else {
      _narrativeCtrl.forward(from: 0);
    }
    // Auto-dismiss after 12 seconds — reverse animation then clear state
    Future<void>.delayed(const Duration(seconds: 12), () {
      if (mounted && _narrativeMoment == msg) {
        if (AppMotion.reduced(context)) {
          setState(() => _narrativeMoment = null);
        } else {
          _narrativeCtrl.reverse().then((_) {
            if (mounted && _narrativeMoment == msg) {
              setState(() => _narrativeMoment = null);
            }
          });
        }
      }
    });
  }

  void _handleRaceFinish(Map<String, dynamic> msg) {
    final result = _RaceResult(
      event: msg['discipline'] as String? ?? '100m',
      finishTime: (msg['finishTime'] as num?)?.toDouble() ?? 0.0,
      place: (msg['place'] as num?)?.toInt() ?? 0,
      isPB: msg['isPB'] as bool? ?? false,
      isWR: msg['isWR'] as bool? ?? false,
      reactionTime: (msg['reactionTime'] as num?)?.toDouble() ?? 0.0,
      rankingPoints: (msg['rankingPoints'] as num?)?.toInt() ?? 0,
    );
    if (result.place <= 3 || result.isPB || result.isWR) {
      HapticService.success();
    } else {
      HapticService.medium();
    }
    setState(() {
      _lastResult = result;
      _showResultCard = true;
    });
    if (AppMotion.reduced(context)) {
      _resultCardCtrl.value = 1.0;
    } else {
      _resultCardCtrl.forward(from: 0);
    }
  }

  void _handleStateUpdate(Map<String, dynamic> msg) {
    setState(() {
      _career = _CareerState(
        season: (msg['season'] as num?)?.toInt() ?? _career.season,
        week: (msg['seasonWeek'] as num?)?.toInt() ?? _career.week,
        fans: (msg['fans'] as num?)?.toInt() ?? _career.fans,
        coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
        prestige: (msg['prestige'] as num?)?.toInt() ?? _career.prestige,
        energy: (msg['energy'] as num?)?.toInt() ?? _career.energy,
        morale: (msg['morale'] as num?)?.toInt() ?? _career.morale,
        trainingLoad:
            (msg['trainingLoad'] as num?)?.toInt() ?? _career.trainingLoad,
        nationalRank:
            (msg['nationalRank'] as num?)?.toInt() ?? _career.nationalRank,
        worldRank: (msg['worldRank'] as num?)?.toInt() ?? _career.worldRank,
        raceWins: (msg['raceWins'] as num?)?.toInt() ?? _career.raceWins,
        nextMeet: (msg['nextMeetId'] as String?)?.isNotEmpty == true
            ? msg['nextMeetId'] as String
            : (msg['activeMeetId'] as String?)?.isNotEmpty == true
            ? msg['activeMeetId'] as String
            : _career.nextMeet,
        injuryStatus: msg['injuryStatus'] as String? ?? _career.injuryStatus,
        tier: msg['currentTier'] as String? ?? _career.tier,
        contractId: msg['currentContractId'] as String? ?? _career.contractId,
        speedLevel: (msg['speedLevel'] as num?)?.toInt() ?? _career.speedLevel,
        enduranceLevel:
            (msg['enduranceLevel'] as num?)?.toInt() ?? _career.enduranceLevel,
        strengthLevel:
            (msg['strengthLevel'] as num?)?.toInt() ?? _career.strengthLevel,
        techniqueLevel:
            (msg['techniqueLevel'] as num?)?.toInt() ?? _career.techniqueLevel,
        mentalLevel:
            (msg['mentalLevel'] as num?)?.toInt() ?? _career.mentalLevel,
      );
    });
  }

  void _handleWeekAdvance(Map<String, dynamic> msg) {
    if (!mounted) return;
    HapticService.medium();
    setState(() {
      _career = _career.copyWith(
        week: (msg['newWeek'] as num?)?.toInt() ?? _career.week,
        season: (msg['season'] as num?)?.toInt() ?? _career.season,
        energy: (msg['energyAfter'] as num?)?.toInt() ?? _career.energy,
        morale: (msg['moraleAfter'] as num?)?.toInt() ?? _career.morale,
        trainingLoad:
            (msg['trainingLoadAfter'] as num?)?.toInt() ?? _career.trainingLoad,
        coins: (msg['coins'] as num?)?.toInt() ?? _career.coins,
        fans: (msg['fans'] as num?)?.toInt() ?? _career.fans,
        prestige: (msg['prestige'] as num?)?.toInt() ?? _career.prestige,
        injuryStatus: msg['injuryStatus'] as String? ?? _career.injuryStatus,
        nextMeet: (msg['nextMeetId'] as String?)?.isNotEmpty == true
            ? msg['nextMeetId'] as String
            : (msg['activeMeetId'] as String?)?.isNotEmpty == true
            ? msg['activeMeetId'] as String
            : _career.nextMeet,
      );
    });

    // Show a brief summary snackbar so the player knows what happened
    final summary = msg['summary'] as String? ?? '';
    if (summary.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _panel,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Row(
            children: [
              Icon(
                Icons.calendar_today,
                color: AppTheme.ensureContrast(_cyan, _panel),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  summary,
                  style: TextStyle(
                    color: AppTheme.onSurfaceForBackground(_panel),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _showAchievementToast(String title, String body) {
    HapticService.heavy();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _panel,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(
              Icons.emoji_events,
              color: AppTheme.ensureContrast(_gold, _panel),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppTheme.ensureContrast(_gold, _panel),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    body,
                    style: TextStyle(
                      color: AppTheme.onSurfaceForBackground(_panel),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showFacilityUpgradeToast(String facilityId, int newLevel) {
    if (!mounted) return;
    HapticService.success();
    final name = switch (facilityId) {
      'gym' => 'Gym'.tr(),
      'recovery' => 'Recovery Center'.tr(),
      'lab' => 'Biomechanics Lab'.tr(),
      'coachOffice' => 'Coach Office'.tr(),
      'nutritionCenter' => 'Nutrition Center'.tr(),
      'travelOffice' => 'Travel Office'.tr(),
      'mediaCenter' => 'Media Center'.tr(),
      _ => facilityId,
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _panel,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(
              Icons.upgrade_rounded,
              color: AppTheme.ensureContrast(_cyan, _panel),
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '{name} Upgraded'.trWith({'name': name}),
                    style: TextStyle(
                      color: AppTheme.ensureContrast(_cyan, _panel),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    'Now Level {level}'.trWith({'level': newLevel}),
                    style: TextStyle(
                      color: AppTheme.onSurfaceForBackground(_panel),
                      fontSize: 12,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: CyraFocusVisibilityScope(
          topObscuredHeight: kToolbarHeight,
          child: Stack(
            children: [
              // Main scroll content
              InertBackgroundScope(
                inert: _showResultCard && _lastResult != null,
                child: CustomScrollView(
                  physics: AppMotion.bouncingScroll,
                  slivers: [
                    _buildHeader(),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          const SizedBox(height: 12),
                          _buildSeasonCard(),
                          const SizedBox(height: 12),
                          _buildStatsPanel(),
                          const SizedBox(height: 12),
                          _buildQuickActions(),
                          const SizedBox(height: 12),
                          _buildNavGrid(),
                          const SizedBox(height: 12),
                          _buildChallengesStrip(),
                          const SizedBox(height: 24),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),

              // Post-race result card overlay
              if (_showResultCard && _lastResult != null) _buildResultOverlay(),

              // Career narrative banner (slides in from bottom; z-order above result card)
              if (_narrativeMoment != null)
                _buildNarrativeCard(_narrativeMoment!),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────
  SliverAppBar _buildHeader() {
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    return SliverAppBar(
      backgroundColor: Colors.transparent,
      expandedHeight: 80.0 * (1.0 + (textScale - 1.0) * 0.85),
      pinned: true,
      scrolledUnderElevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        expandedTitleScale: textScale > 1.25 ? 1.0 : 1.5,
        background: const AppTopChromeVeil(tint: Color(0xFF08111D)),
        titlePadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [_cyan, _cyan.withValues(alpha: 0.4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(
                Icons.directions_run,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 1,
                    child: Text(
                      widget.athleteName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    'Season {season} · Week {week}'.trWith({
                      'season': _career.season,
                      'week': _career.week,
                    }),
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            // Fan counter
            _StatChip(
              icon: Icons.people,
              value: _formatNumber(_career.fans),
              color: _cyan,
            ),
            const SizedBox(width: 8),
            _StatChip(
              icon: Icons.monetization_on,
              value: _formatNumber(_career.coins),
              color: _gold,
            ),
          ],
        ),
      ),
    );
  }

  // ── Season card ────────────────────────────────────────────────────────────
  Widget _buildSeasonCard() => CyraCard(
    tone: CyraCardTone.dark,
    padding: const EdgeInsets.all(18),
    radius: 22,
    elevation: CyraElevation.e1,
    child: Column(
      children: [
        Row(
          children: [
            const Icon(Icons.calendar_today, color: _cyan, size: 18),
            const SizedBox(width: 8),
            Text(
              'Season Progress'.tr().toUpperCase(),
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 0.8,
              ),
            ),
            const Spacer(),
            CyraBadge(
              label: _career.injuryStatus == 'healthy'
                  ? 'HEALTHY'.tr()
                  : '⚠ ${_career.injuryStatus.toUpperCase()}',
              accent: _career.injuryStatus == 'healthy'
                  ? AppTheme.success
                  : AppTheme.danger,
              variant: CyraBadgeVariant.glow,
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Season week progress bar
        CyraProgressBar(
          progress: _career.week / 20.0,
          accent: _cyan,
          height: 6,
          showGlow: true,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Week {week} / 20'.trWith({'week': _career.week}),
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            const Spacer(),
            if (_career.nextMeet.isNotEmpty)
              Text(
                'Next: {meet}'.trWith({
                  'meet': _formatMeetId(_career.nextMeet),
                }),
                style: const TextStyle(
                  color: _cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        if (_career.nationalRank < 9999) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.leaderboard, color: _gold, size: 14),
              const SizedBox(width: 4),
              Text(
                'National Rank: #{rank}'.trWith({'rank': _career.nationalRank}),
                style: const TextStyle(
                  color: _gold,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Prestige {value}'.trWith({'value': _career.prestige}),
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontFeatures: [ui.FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        CyraFocusableTap(
          useMaterialInk: true,
          expand: true,
          onTap: () {
            HapticService.selection();
            Navigator.of(context).push<void>(
              cyraPageRoute<void>(
                routeName: '/diamond_league_screen',
                title: 'Diamond League',
                builder: (context) => const DiamondLeagueScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _gold.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.emoji_events, color: _gold, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'DIAMOND LEAGUE CIRCUIT'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  'Standings'.tr(),
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: _gold,
                  size: 10,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // ── Stats panel ────────────────────────────────────────────────────────────
  Widget _buildStatsPanel() => CyraCard(
    tone: CyraCardTone.dark,
    padding: const EdgeInsets.all(16),
    radius: 22,
    elevation: CyraElevation.e1,
    child: Column(
      children: [
        const _SectionHeader(
          title: 'Athlete Stats',
          icon: Icons.bar_chart,
          accent: AppTheme.cyanAccent,
        ),
        const SizedBox(height: 12),
        _StatBar(label: 'Speed'.tr(), level: _career.speedLevel, color: _cyan),
        _StatBar(
          label: 'Endurance'.tr(),
          level: _career.enduranceLevel,
          color: Colors.green,
        ),
        _StatBar(
          label: 'Strength'.tr(),
          level: _career.strengthLevel,
          color: Colors.orange,
        ),
        _StatBar(
          label: 'Technique'.tr(),
          level: _career.techniqueLevel,
          color: Colors.purple[300]!,
        ),
        _StatBar(
          label: 'Mental'.tr(),
          level: _career.mentalLevel,
          color: Colors.pink[300]!,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _EnergyBar(
              label: 'Energy'.tr(),
              value: _career.energy,
              color: Colors.blue[300]!,
            ),
            const SizedBox(width: 8),
            _EnergyBar(
              label: 'Morale'.tr(),
              value: _career.morale,
              color: Colors.amber[300]!,
            ),
          ],
        ),
      ],
    ),
  );

  // ── Quick actions ──────────────────────────────────────────────────────────
  Widget _buildQuickActions() => Row(
    children: [
      _ActionButton(
        label: 'RACE'.tr(),
        icon: Icons.flag,
        color: _cyan,
        onTap: () {
          HapticService.selection();
          Navigator.of(context).pop(); // go back to game world
        },
      ),
      const SizedBox(width: 8),
      _ActionButton(
        label: 'TRAIN'.tr(),
        icon: Icons.fitness_center,
        color: Colors.green[400]!,
        onTap: () {
          HapticService.selection();
          _openTrainingSheet();
        },
      ),
      const SizedBox(width: 8),
      _ActionButton(
        label: 'SHOP'.tr(),
        icon: Icons.shopping_bag,
        color: _gold,
        onTap: () {
          HapticService.selection();
          Navigator.of(context).pushNamed('/game/shop');
        },
      ),
      const SizedBox(width: 8),
      _ActionButton(
        label: 'STATS'.tr(),
        icon: Icons.insights,
        color: Colors.purple[300]!,
        onTap: () {
          HapticService.selection();
          _openStatsSheet();
        },
      ),
    ],
  );

  // ── Secondary nav grid ─────────────────────────────────────────────────────
  Widget _buildNavGrid() {
    final stateArgs = <String, dynamic>{
      'energy': _career.energy,
      'morale': _career.morale,
      'coins': _career.coins,
      'trainingLoad': _career.trainingLoad,
      'injuryStatus': _career.injuryStatus,
      'prestige': _career.prestige,
      'fans': _career.fans,
      'seasonWins': _career.raceWins,
      'speedLevel': _career.speedLevel,
      'enduranceLevel': _career.enduranceLevel,
      'strengthLevel': _career.strengthLevel,
      'techniqueLevel': _career.techniqueLevel,
      'mentalLevel': _career.mentalLevel,
      'currentContractId': _career.contractId,
      'currentTier': _career.tier,
      // Stats screen & rivals needs
      'nationalRank': _career.nationalRank,
      'worldRank': _career.worldRank,
      // Calendar needs
      'season': _career.season,
      'seasonWeek': _career.week,
    };
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 2.3 / (1.0 + (textScale - 1.0) * 1.4),
      children: [
        _NavTile(
          icon: Icons.calendar_month_outlined,
          label: 'Calendar'.tr(),
          color: _cyan,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/calendar', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.people_outline,
          label: 'Rivals'.tr(),
          color: Colors.purple.shade300,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/rivals', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.handshake_outlined,
          label: 'Sponsor'.tr(),
          color: _gold,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/sponsor', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.military_tech_outlined,
          label: 'Achievements'.tr(),
          color: Colors.amber.shade400,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/achievements', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.fitness_center,
          label: 'Training'.tr(),
          color: Colors.green.shade400,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/training', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.insights,
          label: 'Full Stats'.tr(),
          color: Colors.indigo.shade300,
          onTap: () {
            HapticService.selection();
            Navigator.of(
              context,
            ).pushNamed('/game/stats', arguments: stateArgs);
          },
        ),
        _NavTile(
          icon: Icons.view_in_ar_outlined,
          label: 'Shoe Lab'.tr(),
          color: Color(0xFF30D158),
          onTap: () {
            HapticService.selection();
            Navigator.of(context).push(
              cyraPageRoute<void>(
                routeName: '/shoe_lab_screen',
                title: 'Shoe Lab',
                builder: (_) => const ShoeLabScreen(),
              ),
            );
          },
        ),
        _NavTile(
          icon: Icons.workspace_premium_outlined,
          label: 'Combined Events'.tr(),
          color: Colors.orangeAccent.shade200,
          onTap: () {
            HapticService.selection();
            Navigator.of(context).push(
              cyraPageRoute<void>(
                routeName: '/decathlon_hub_screen',
                title: 'Decathlon Hub',
                builder: (_) => const DecathlonHubScreen(),
              ),
            );
          },
        ),
        _NavTile(
          icon: Icons.diamond_outlined,
          label: 'Diamond League'.tr(),
          color: Colors.lightBlueAccent.shade200,
          onTap: () {
            HapticService.selection();
            Navigator.of(context).push(
              cyraPageRoute<void>(
                routeName: '/diamond_league_screen',
                title: 'Diamond League',
                builder: (_) => const DiamondLeagueScreen(),
              ),
            );
          },
        ),
      ],
    );
  }

  List<ChallengeData> _buildDailyChallengesSeed() {
    return [
      ChallengeData(
        id: 'c1',
        type: 'daily',
        label: 'Lightning Reflex'.tr(),
        desc: 'Hold race-ready body'.tr(),
        progress: 70,
        target: 100,
        xpReward: 200,
        coinReward: 50,
        completed: false,
        claimable: false,
      ),
      ChallengeData(
        id: 'c2',
        type: 'daily',
        label: 'Full Send'.tr(),
        desc: 'Keep the fans moving'.tr(),
        progress: 30,
        target: 100,
        xpReward: 180,
        coinReward: 40,
        completed: false,
        claimable: false,
      ),
      ChallengeData(
        id: 'c3',
        type: 'daily',
        label: 'Clean Start'.tr(),
        desc: 'In Form'.tr(),
        progress: 100,
        target: 100,
        xpReward: 120,
        coinReward: 30,
        completed: false,
        claimable: true,
      ),
      ChallengeData(
        id: 'c4',
        type: 'weekly',
        label: 'Diamond League'.tr(),
        desc: 'Win your first career race.'.tr(),
        progress: 1,
        target: 3,
        xpReward: 500,
        coinReward: 150,
        completed: false,
        claimable: false,
      ),
    ];
  }

  // ── Challenge strip ────────────────────────────────────────────────────────
  Widget _buildChallengesStrip() => CyraCard(
    tone: CyraCardTone.dark,
    padding: const EdgeInsets.all(16),
    radius: 22,
    elevation: CyraElevation.e1,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const _SectionHeader(
              title: 'Daily Challenges',
              icon: Icons.local_fire_department,
              accent: AppTheme.goldAccent,
            ),
            CyraFocusableTap(
              onTap: () {
                HapticService.selection();
                Navigator.of(context).push(
                  cyraPageRoute<void>(
                    routeName: '/daily_challenges_screen',
                    title: 'Daily Challenges',
                    builder: (_) => DailyChallengesScreen(
                      challenges: _buildDailyChallengesSeed(),
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View all'.tr(),
                      style: const TextStyle(
                        color: _cyan,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right, size: 14, color: _cyan),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Placeholder rows — real data comes from Unity bridge state_update
        ...List.generate(
          3,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ChallengeRow(
              title: i == 0
                  ? 'Lightning Reflex'.tr()
                  : i == 1
                  ? 'Full Send'.tr()
                  : 'Clean Start'.tr(),
              progress: i == 0
                  ? 0.7
                  : i == 1
                  ? 0.3
                  : 1.0,
              completed: i == 2,
              xpReward: [200, 180, 120][i],
            ),
          ),
        ),
      ],
    ),
  );

  // ── Result overlay ─────────────────────────────────────────────────────────
  void _dismissResultOverlay() {
    if (AppMotion.reduced(context)) {
      setState(() => _showResultCard = false);
    } else {
      _resultCardCtrl.reverse().then((_) {
        if (mounted) setState(() => _showResultCard = false);
      });
    }
  }

  Widget _buildResultOverlay() {
    final r = _lastResult!;
    return AccessibleInTreeOverlayScope(
      semanticLabel: 'Race result'.tr(),
      isModal: true,
      onDismiss: _dismissResultOverlay,
      child: CyraFocusableTap(
        onTap: _dismissResultOverlay,
        child: Container(
          color: Colors.black.withValues(alpha: 0.7),
          alignment: Alignment.center,
          child: FadeTransition(
            opacity: _resultCardAnim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.3),
                end: Offset.zero,
              ).animate(_resultCardAnim),
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _panel,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: r.isWR
                        ? _gold
                        : r.isPB
                        ? _cyan
                        : Colors.white.withValues(alpha: 0.1),
                    width: r.isWR || r.isPB ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Badge
                    if (r.isWR || r.isPB)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (r.isWR ? _gold : _cyan).withValues(
                            alpha: 0.2,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          r.isWR
                              ? '🌍 WORLD RECORD'.tr()
                              : '⚡ PERSONAL BEST'.tr(),
                          style: TextStyle(
                            color: r.isWR ? _gold : _cyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text(
                      r.event.toUpperCase(),
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatTime(r.finishTime, r.event),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _ResultPill(
                          label: _ordinal(r.place),
                          color: _placeColor(r.place),
                        ),
                        const SizedBox(width: 8),
                        _ResultPill(
                          label: 'RT {time}s'.trWith({
                            'time': r.reactionTime.toStringAsFixed(3),
                          }),
                          color: _muted,
                        ),
                        const SizedBox(width: 8),
                        _ResultPill(
                          label: '+{points} pts'.trWith({
                            'points': '${r.rankingPoints}',
                          }),
                          color: _cyan,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Tap anywhere to dismiss'.tr(),
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Career narrative banner ────────────────────────────────────────────────
  Widget _buildNarrativeCard(Map<String, dynamic> moment) {
    final headline = moment['headline'] as String? ?? '';
    final body = moment['body'] as String? ?? '';
    final ctaLabel = moment['ctaLabel'] as String? ?? '';
    final ctaZone = moment['ctaZone'] as String? ?? '';
    final type = moment['narrativeType'] as String? ?? '';

    // Accent colour derived from narrative type for instant visual parsing
    final accent = type.contains('world') || type.contains('qualif')
        ? _gold
        : type.contains('pb') ||
              type.contains('record') ||
              type.contains('best')
        ? _cyan
        : type.contains('comeback') || type.contains('upset')
        ? Colors.purple[300]!
        : Colors.green[300]!;

    void dismiss() {
      if (AppMotion.reduced(context)) {
        if (mounted) setState(() => _narrativeMoment = null);
      } else {
        _narrativeCtrl.reverse().then((_) {
          if (mounted) setState(() => _narrativeMoment = null);
        });
      }
    }

    return Positioned(
      left: 16,
      right: 16,
      bottom: 24,
      child: AccessibleInTreeOverlayScope(
        semanticLabel: headline.isNotEmpty ? headline : 'Career update'.tr(),
        isModal: false,
        onDismiss: dismiss,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1.4),
            end: Offset.zero,
          ).animate(_narrativeAnim),
          child: FadeTransition(
            opacity: _narrativeAnim,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: accent.withValues(alpha: 0.55),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.18),
                    blurRadius: 24,
                    spreadRadius: 2,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Header row ───────────────────────────────────────────────
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _narrativeIcon(type),
                          color: accent,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            headline,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                      CyraFocusableTap(
                        semanticLabel: 'Close'.tr(),
                        onTap: dismiss,
                        excludeSemantics: true,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8, top: 2),
                          child: Icon(
                            Icons.close_rounded,
                            color: _muted,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  // ── Body ─────────────────────────────────────────────────────
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.only(left: 44),
                      child: Text(
                        body,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                  // ── CTA button ───────────────────────────────────────────────
                  if (ctaLabel.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.only(left: 44),
                      child: CyraFocusableTap(
                        onTap: () {
                          dismiss();
                          if (ctaZone.isNotEmpty) {
                            Navigator.of(context).pushNamed('/game/$ctaZone');
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            ctaLabel,
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Maps a narrative type string to an appropriate icon.
  IconData _narrativeIcon(String type) {
    if (type.contains('world') || type.contains('qualif')) {
      return Icons.public;
    }
    if (type.contains('record') ||
        type.contains('pb') ||
        type.contains('best')) {
      return Icons.bolt;
    }
    if (type.contains('podium') || type.contains('win')) {
      return Icons.emoji_events;
    }
    if (type.contains('comeback')) {
      return Icons.trending_up;
    }
    if (type.contains('upset')) {
      return Icons.whatshot;
    }
    if (type.contains('fan')) {
      return Icons.people;
    }
    if (type.contains('season')) {
      return Icons.calendar_month;
    }
    if (type.contains('injury')) {
      return Icons.healing;
    }
    if (type.contains('phase') || type.contains('transition')) {
      return Icons.route;
    }
    return Icons.star_rounded;
  }

  void _openTrainingSheet() {
    HapticService.selection();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Training'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Container(
          decoration: BoxDecoration(
            color: _panel.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: const _TrainingSheet(),
        ),
      ),
    );
  }

  void _openStatsSheet() {
    HapticService.selection();
    showCyraModalBottomSheet(
      context: context,
      semanticLabel: 'Stats'.tr(context),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Container(
          decoration: BoxDecoration(
            color: _panel.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: _StatsHistorySheet(career: _career),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  String _formatNumber(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return n.toString();
  }

  String _formatMeetId(String id) => id
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  String _formatTime(double t, String event) {
    if (event == '800m' || event == '1500m') {
      int min = (t / 60).floor();
      double sec = t - min * 60;
      return '$min:${sec.toStringAsFixed(2).padLeft(5, '0')}';
    }
    return t.toStringAsFixed(2);
  }

  String _ordinal(int n) => n == 1
      ? '1st'.tr()
      : n == 2
      ? '2nd'.tr()
      : n == 3
      ? '3rd'.tr()
      : '{n}th'.trWith({'n': '$n'});

  Color _placeColor(int place) => place == 1
      ? _gold
      : place == 2
      ? Colors.grey[300]!
      : place == 3
      ? Colors.orange
      : _muted;
}

// ── Data models ───────────────────────────────────────────────────────────────
class _CareerState {
  const _CareerState({
    this.season = 1,
    this.week = 1,
    this.fans = 0,
    this.coins = 0,
    this.prestige = 0,
    this.energy = 62,
    this.morale = 58,
    this.trainingLoad = 0,
    this.nationalRank = 9999,
    this.worldRank = 9999,
    this.raceWins = 0,
    this.nextMeet = '',
    this.injuryStatus = 'healthy',
    this.tier = 'local',
    this.contractId = '',
    this.speedLevel = 1,
    this.enduranceLevel = 1,
    this.strengthLevel = 1,
    this.techniqueLevel = 1,
    this.mentalLevel = 1,
  });

  final int season, week, fans, coins, prestige, energy, morale, trainingLoad;
  final int nationalRank, worldRank, raceWins;
  final String nextMeet, injuryStatus, tier, contractId;
  final int speedLevel,
      enduranceLevel,
      strengthLevel,
      techniqueLevel,
      mentalLevel;

  _CareerState copyWith({
    int? season,
    int? week,
    int? fans,
    int? coins,
    int? prestige,
    int? energy,
    int? morale,
    int? trainingLoad,
    int? nationalRank,
    int? worldRank,
    int? raceWins,
    String? nextMeet,
    String? injuryStatus,
    String? tier,
    String? contractId,
    int? speedLevel,
    int? enduranceLevel,
    int? strengthLevel,
    int? techniqueLevel,
    int? mentalLevel,
  }) => _CareerState(
    season: season ?? this.season,
    week: week ?? this.week,
    fans: fans ?? this.fans,
    coins: coins ?? this.coins,
    prestige: prestige ?? this.prestige,
    energy: energy ?? this.energy,
    morale: morale ?? this.morale,
    trainingLoad: trainingLoad ?? this.trainingLoad,
    nationalRank: nationalRank ?? this.nationalRank,
    worldRank: worldRank ?? this.worldRank,
    raceWins: raceWins ?? this.raceWins,
    nextMeet: nextMeet ?? this.nextMeet,
    injuryStatus: injuryStatus ?? this.injuryStatus,
    tier: tier ?? this.tier,
    contractId: contractId ?? this.contractId,
    speedLevel: speedLevel ?? this.speedLevel,
    enduranceLevel: enduranceLevel ?? this.enduranceLevel,
    strengthLevel: strengthLevel ?? this.strengthLevel,
    techniqueLevel: techniqueLevel ?? this.techniqueLevel,
    mentalLevel: mentalLevel ?? this.mentalLevel,
  );
}

class _RaceResult {
  const _RaceResult({
    required this.event,
    required this.finishTime,
    required this.place,
    required this.isPB,
    required this.isWR,
    required this.reactionTime,
    required this.rankingPoints,
  });
  final String event;
  final double finishTime;
  final int place, rankingPoints;
  final bool isPB, isWR;
  final double reactionTime;
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────
// ── Nav tile (secondary navigation grid) ──────────────────────────────────────
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CyraCard(
    tone: CyraCardTone.dark,
    radius: 16,
    elevation: CyraElevation.e1,
    padding: const EdgeInsets.symmetric(horizontal: 4),
    onTap: onTap,
    child: Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon, this.accent});
  final String title;
  final IconData icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accent ?? AppTheme.cyanAccent;
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: effectiveAccent,
            borderRadius: BorderRadius.circular(2),
            boxShadow: [
              BoxShadow(
                color: effectiveAccent.withValues(alpha: 0.6),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        Icon(icon, color: effectiveAccent, size: 16),
        const SizedBox(width: 8),
        Semantics(
          header: true,
          headingLevel: 3,
          child: Text(
            title.tr().toUpperCase(),
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.value,
    required this.color,
  });
  final IconData icon;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.22)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.level,
    required this.color,
  });
  final String label;
  final int level;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            label.toUpperCase(),
            style: AppType.eyebrow(color: AppTheme.textSecondary),
          ),
        ),
        Expanded(
          child: CyraProgressBar(
            progress: level / 100.0,
            accent: color,
            height: 6,
            showGlow: true,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 28,
          child: Text(
            '$level',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

class _EnergyBar extends StatelessWidget {
  const _EnergyBar({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final int value;
  final Color color;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label.toUpperCase(),
              style: AppType.eyebrow(color: AppTheme.textSecondary),
            ),
            const Spacer(),
            Text(
              '$value%',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        CyraProgressBar(
          progress: value / 100.0,
          accent: color,
          height: 6,
          showGlow: true,
        ),
      ],
    ),
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: CyraCard(
      tone: CyraCardTone.dark,
      radius: 16,
      elevation: CyraElevation.e1,
      glow: color.withValues(alpha: 0.15),
      padding: const EdgeInsets.symmetric(vertical: 12),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ChallengeRow extends StatelessWidget {
  const _ChallengeRow({
    required this.title,
    required this.progress,
    required this.completed,
    required this.xpReward,
  });
  final String title;
  final double progress;
  final bool completed;
  final int xpReward;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        completed ? Icons.check_circle : Icons.radio_button_unchecked,
        color: completed ? Colors.green[400] : const Color(0xFF5B7288),
        size: 18,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: completed ? AppTheme.textSecondary : Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                decoration: completed ? TextDecoration.lineThrough : null,
              ),
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: completed ? 1.0 : progress,
                backgroundColor: AppTheme.progressTrack,
                valueColor: AlwaysStoppedAnimation<Color>(
                  completed ? Colors.green[400]! : const Color(0xFF00D1FA),
                ),
                minHeight: 3,
                semanticsLabel: title,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF00D1FA).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '+{xp} XP'.trWith({'xp': '$xpReward'}),
          style: const TextStyle(
            color: Color(0xFF00D1FA),
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}

class _ResultPill extends StatelessWidget {
  const _ResultPill({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      ),
    ),
  );
}

// ── Training sheet ─────────────────────────────────────────────────────────────
class _TrainingSheet extends StatelessWidget {
  const _TrainingSheet();
  static const _cyan = Color(0xFF00D1FA);
  static const _items = [
    ('Sprint Intervals', Icons.bolt, Color(0xFF5AC8FA), 'Speed +60%', 25, true),
    (
      'Tempo Run',
      Icons.directions_run,
      Colors.green,
      'Endurance +70%',
      18,
      true,
    ),
    (
      'Weights & Gym',
      Icons.fitness_center,
      Colors.orange,
      'Strength +70%',
      20,
      true,
    ),
    (
      'Technique Drills',
      Icons.precision_manufacturing,
      Colors.purple,
      'Technique +70%',
      15,
      true,
    ),
    ('Recovery Session', Icons.spa, Colors.blue, 'All stats +5%', 150, false),
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            'Choose Training'.tr(),
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(_items.length, (i) {
          final (name, icon, color, stat, cost, isEnergy) = _items[i];
          final costText = isEnergy
              ? '{n} energy'.trWith({'n': '$cost'})
              : '{n} coins'.trWith({'n': '$cost'});
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            title: Text(
              name.tr(),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            subtitle: Text(
              '${stat.tr()} · $costText',
              style: const TextStyle(
                color: Color(0xFF5B7288),
                fontSize: 12,
                fontFeatures: [ui.FontFeature.tabularFigures()],
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _cyan.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _cyan.withValues(alpha: 0.3)),
              ),
              child: Text(
                'SELECT'.tr(),
                style: const TextStyle(
                  color: _cyan,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            onTap: () {
              HapticService.selection();
              Navigator.pop(context);
            },
          );
        }),
        const SizedBox(height: 12),
      ],
    ),
  );
}

// ── Stats history sheet ────────────────────────────────────────────────────────
class _StatsHistorySheet extends StatelessWidget {
  const _StatsHistorySheet({required this.career});
  final _CareerState career;

  @override
  Widget build(BuildContext context) => AccessibleDraggableSheet(
    expand: false,
    initialChildSize: 0.7,
    builder: (_, ctrl) => SingleChildScrollView(
      controller: ctrl,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            headingLevel: 2,
            child: Text(
              'Stats History'.tr(),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(height: 20),
          _statRow('Speed'.tr(), career.speedLevel),
          _statRow('Endurance'.tr(), career.enduranceLevel),
          _statRow('Strength'.tr(), career.strengthLevel),
          _statRow('Technique'.tr(), career.techniqueLevel),
          _statRow('Mental'.tr(), career.mentalLevel),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Career Summary'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                _careerRow('Prestige Level'.tr(), '${career.prestige}'),
                _careerRow('National Rank'.tr(), '#${career.nationalRank}'),
                _careerRow('Fan Count'.tr(), '${career.fans}'),
                _careerRow('Season'.tr(), '${career.season}'),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _statRow(String label, int level) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: const TextStyle(color: Color(0xFF5B7288), fontSize: 13),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: level / 100.0,
              backgroundColor: AppTheme.progressTrack,
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF00D1FA),
              ),
              minHeight: 8,
              semanticsLabel: '$label: $level',
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 32,
          child: Text(
            '$level',
            style: const TextStyle(
              color: Color(0xFF00D1FA),
              fontSize: 13,
              fontWeight: FontWeight.bold,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _careerRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF5B7288), fontSize: 13),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            fontFeatures: [ui.FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}
