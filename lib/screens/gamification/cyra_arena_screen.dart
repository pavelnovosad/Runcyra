import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_strings.dart';
import '../../models/gamification/streak_wager_models.dart';
import '../../models/gamification/weekly_league_models.dart';
import '../../models/user_profile.dart';
import '../../services/gamification/streak_wager_service.dart';
import '../../services/gamification/weekly_league_service.dart';
import '../../services/preferences/unit_preferences_service.dart';
import '../../services/training/training_service.dart';
import '../../widgets/gamification/streak_wager_modal.dart';
import '../../widgets/cyra/cyra_focus_visibility_scope.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import '../../theme/app_theme.dart';

/// Duolingo-inspired, Apple-tactile Cyra Arena screen.
/// Combines competitive League Podiums, Promotion/Relegation tension,
/// and the high-stakes "Double or Nothing" Discipline Wager.
class CyraArenaScreen extends StatefulWidget {
  final UserProfile? profile;

  const CyraArenaScreen({super.key, this.profile});

  @override
  State<CyraArenaScreen> createState() => _CyraArenaScreenState();
}

class _CyraArenaScreenState extends State<CyraArenaScreen> {
  final WeeklyLeagueService _leagueService = WeeklyLeagueService.instance;
  final StreakWagerService _wagerService = StreakWagerService.instance;
  final UserProfileService _profileService = UserProfileService();

  UserProfile? _profile;
  LeagueCohort? _cohort;
  StreakWager? _activeWager;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    UnitPreferencesService.instance.isImperialNotifier.addListener(
      _onUnitPreferenceChanged,
    );
    _loadData();
  }

  @override
  void dispose() {
    UnitPreferencesService.instance.isImperialNotifier.removeListener(
      _onUnitPreferenceChanged,
    );
    super.dispose();
  }

  void _onUnitPreferenceChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final sessions = await TrainingService().getAllTrainingSessions();
      await _wagerService.syncWagerProgress(
        sessions: sessions,
        profileService: _profileService,
      );
      final profile = await _profileService.getProfile();
      final cohort = await _leagueService.getCohort(profile: profile);
      final wager = await _wagerService.getActiveWager();

      if (mounted) {
        setState(() {
          _profile = profile;
          _cohort = cohort;
          _activeWager = wager;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[CyraArenaScreen] Error loading arena data: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cohort = _cohort;
    final tier = cohort?.tier ?? LeagueTier.bronze;
    final wager = _activeWager;

    return CyraRefreshScope(
      onRefresh: _loadData,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0B0E), // Deep OLED stage
        appBar: _buildDuolingoAppBar(tier),
        body: CyraFocusVisibilityScope(
          bottomObscuredHeight: 96.0,
          child: _isLoading && cohort == null
              ? Center(
                  child: Semantics(
                    liveRegion: true,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'Loading'.tr(),
                      color: const Color(0xFFFFD700),
                    ),
                  ),
                )
              : Stack(
                  children: [
                    RefreshIndicator(
                      color: const Color(0xFFFFD700),
                      backgroundColor: AppTheme.primaryLightGray,
                      onRefresh: _loadData,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                        children: [
                          // 1. DUOLINGO LEAGUE LADDER (Breadcrumbs of tiers)
                          _buildLeagueLadder(tier),
                          const SizedBox(height: 16),

                          // 2. DUOLINGO "DOUBLE OR NOTHING" DISCIPLINE WAGER
                          _buildDuolingoWagerCard(wager),
                          const SizedBox(height: 20),

                          // 3. DUOLINGO COMPETITIVE NUDGE (Rival ahead / gap alert)
                          if (cohort != null && cohort.currentUser != null)
                            _buildRivalryNudgeBanner(cohort),

                          const SizedBox(height: 16),

                          // 4. DUOLINGO TOP 3 PODIUM (Stupně vítězů)
                          if (cohort != null && cohort.participants.length >= 3)
                            _buildTop3Podium(cohort, tier),

                          const SizedBox(height: 20),

                          // 5. 30-RUNNER LIVE COHORT LEADERBOARD
                          if (cohort != null)
                            _buildCohortStandings(cohort, tier),
                        ],
                      ),
                    ),

                    // DUOLINGO FLOATING STICKY USER POSITION
                    if (cohort != null && cohort.currentUser != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: _buildStickyUserBar(cohort.currentUser!, tier),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // APP BAR (Duolingo Style: Chunky, Clean & Gem Bank)
  // ---------------------------------------------------------------------------

  PreferredSizeWidget _buildDuolingoAppBar(LeagueTier tier) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      leading: IconButton(
        tooltip: 'Back'.tr(context),
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.08),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 0.8,
            ),
          ),
          child: const Center(
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
        ),
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).pop();
        },
      ),
      title: Semantics(
        header: true,
        headingLevel: 1,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4.5,
              ),
              decoration: BoxDecoration(
                color: tier.color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: tier.color.withValues(alpha: 0.40),
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(tier.icon, color: tier.color, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    tier.displayName.toUpperCase(),
                    style: TextStyle(
                      color: tier.color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      centerTitle: true,
      actions: [
        CyraRefreshButton(
          onRefresh: _loadData,
          iconColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.08),
          visualSize: 36,
        ),
        if (_profile != null)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLightGray,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFFF9F0A).withValues(alpha: 0.28),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: Color(0xFFFF9F0A),
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_profile!.totalXp}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Text(
                      'XP',
                      style: TextStyle(
                        color: Color(0xFFFF9F0A),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 1. LEAGUE LADDER (Duolingo League Hierarchy Stepper)
  // ---------------------------------------------------------------------------

  Widget _buildLeagueLadder(LeagueTier currentTier) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: LeagueTier.values.map((t) {
          final isCurrent = t == currentTier;
          final isPast = t.index < currentTier.index;
          final darkerColor =
              Color.lerp(t.color, Colors.black, 0.45) ?? Colors.black;

          return Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: isCurrent ? 38 : 28,
                height: isCurrent ? 38 : 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCurrent
                      ? t.color
                      : (isPast
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.white.withValues(alpha: 0.04)),
                  border: Border.all(
                    color: isCurrent
                        ? Colors.white
                        : (isPast
                              ? t.color.withValues(alpha: 0.4)
                              : Colors.white.withValues(alpha: 0.08)),
                    width: isCurrent ? 2.5 : 1.0,
                  ),
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: darkerColor,
                            offset: const Offset(0, 3),
                            blurRadius: 0,
                          ),
                          BoxShadow(
                            color: t.color.withValues(alpha: 0.45),
                            blurRadius: 12,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : (isPast
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  offset: const Offset(0, 2),
                                  blurRadius: 0,
                                ),
                              ]
                            : null),
                ),
                child: Center(
                  child: Icon(
                    isPast ? Icons.check_rounded : t.icon,
                    size: isCurrent ? 18 : (isPast ? 14 : 12),
                    color: isCurrent
                        ? Colors.black
                        : (isPast ? t.color : Colors.white24),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                t.shortName,
                style: TextStyle(
                  color: isCurrent ? t.color : const Color(0xFF8E8E93),
                  fontSize: 10.5,
                  fontWeight: isCurrent ? FontWeight.w900 : FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. DUOLINGO "DOUBLE OR NOTHING" STREAK WAGER (Chunky 3D Card)
  // ---------------------------------------------------------------------------

  Widget _buildDuolingoWagerCard(StreakWager? wager) {
    final bool hasActive = wager != null && wager.isActive;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: hasActive
              ? const Color(0xFFFF9F0A).withValues(alpha: 0.40)
              : Colors.white.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (hasActive ? const Color(0xFFFF9F0A) : Colors.black)
                .withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner row with Duolingo style badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5E3A).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFF5E3A).withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    child: const Center(
                      child: ExcludeSemantics(
                        child: Text('🔥', style: TextStyle(fontSize: 20)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            header: true,
                            headingLevel: 2,
                            child: Text(
                              'DISCIPLINE WAGER'.tr(context),
                              style: const TextStyle(
                                color: Color(0xFF8E8E93),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFFF9F0A,
                              ).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'DOUBLE OR NOTHING',
                              style: TextStyle(
                                color: Color(0xFFFF9F0A),
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (hasActive
                                ? 'Weekly challenge in progress'
                                : 'Double your XP for consistency')
                            .tr(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (hasActive)
            _buildActiveWagerDuolingoContent(wager)
          else
            _buildNewWagerDuolingoOffer(),
        ],
      ),
    );
  }

  Widget _buildActiveWagerDuolingoContent(StreakWager wager) {
    final isDone = wager.isTargetMet;
    final target = wager.targetWorkouts;
    final done = wager.completedWorkouts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Reward Pill Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    '💰 At stake: '.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${wager.wagerAmount} XP',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    '🎯 Payout (2×): '.tr(context),
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '+${wager.potentialReward} XP',
                    style: const TextStyle(
                      color: Color(0xFF30D158),
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Duolingo-style workout checkpoint bubbles
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(target, (i) {
            final isCompleted = i < done;
            final isNext = i == done && !isDone;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < target - 1 ? 8 : 0),
                child: Semantics(
                  label: isCompleted
                      ? 'Day {day}: completed'.trWith({'day': '${i + 1}'})
                      : (isNext
                            ? 'Day {day}: next workout'.trWith({
                                'day': '${i + 1}',
                              })
                            : 'Day {day}: upcoming'.trWith({
                                'day': '${i + 1}',
                              })),
                  excludeSemantics: true,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? const Color(0xFF30D158).withValues(alpha: 0.18)
                          : (isNext
                                ? const Color(
                                    0xFFFF9F0A,
                                  ).withValues(alpha: 0.14)
                                : Colors.white.withValues(alpha: 0.04)),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isCompleted
                            ? const Color(0xFF30D158).withValues(alpha: 0.6)
                            : (isNext
                                  ? const Color(
                                      0xFFFF9F0A,
                                    ).withValues(alpha: 0.5)
                                  : Colors.white.withValues(alpha: 0.10)),
                        width: isNext ? 1.5 : 1.0,
                      ),
                    ),
                    child: Center(
                      child: isCompleted
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF30D158),
                              size: 24,
                            )
                          : (isNext
                                ? const Text(
                                    '🏃',
                                    style: TextStyle(fontSize: 18),
                                  )
                                : Text(
                                    '${i + 1}',
                                    style: const TextStyle(
                                      color: Color(0xFF636366),
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),

        // Motivational status
        Row(
          children: [
            Icon(
              isDone ? Icons.celebration_rounded : Icons.timer_outlined,
              color: isDone ? const Color(0xFF30D158) : const Color(0xFFFF9F0A),
              size: 15,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isDone
                    ? 'Congrats! Discipline goal complete. +{xp} XP arrives Sunday at 23:59.'
                          .tr(context)
                          .replaceAll('{xp}', '${wager.potentialReward}')
                    : '{count} workouts left before Sunday to win.'
                          .tr(context)
                          .replaceAll('{count}', '${wager.remainingWorkouts}'),
                style: TextStyle(
                  color: isDone
                      ? const Color(0xFF30D158)
                      : const Color(0xFFE5E5EA),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (done == 0) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                final cancelled = await _wagerService.cancelActiveWager(
                  _profileService,
                );
                if (cancelled && mounted) {
                  await _loadData();
                }
              },
              icon: const Icon(
                Icons.undo_rounded,
                size: 16,
                color: Color(0xFFFF9F0A),
              ),
              label: Text(
                'Cancel wager & refund XP'.tr(context),
                style: const TextStyle(
                  color: Color(0xFFFF9F0A),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNewWagerDuolingoOffer() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Wager your XP that you will complete this week\'s planned workouts. Keep your streak and win double back on Sunday (Double or Nothing).'
              .tr(context),
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),

        // Duolingo chunky 3D button with satisfying physical click
        _Duolingo3DButton(
          backgroundColor: const Color(0xFFFF9F0A),
          shadowColor: const Color(0xFFB84500),
          height: 52,
          borderRadius: 16,
          onTap: () {
            final profile = _profile;
            if (profile != null) {
              StreakWagerModal.show(
                context,
                profile: profile,
                onWagerPlaced: (wager) {
                  setState(() => _activeWager = wager);
                  _loadData();
                },
              );
            }
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: Colors.white,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Wager XP on weekly discipline'.tr(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. DUOLINGO COMPETITIVE NUDGE (Rival ahead / gap alert)
  // ---------------------------------------------------------------------------

  Widget _buildRivalryNudgeBanner(LeagueCohort cohort) {
    final user = cohort.currentUser!;
    final rank = user.rank;
    final isTop = rank == 1;

    // Find runner ahead if not #1
    LeagueParticipant? rivalAhead;
    if (!isTop && rank > 1 && rank <= cohort.participants.length) {
      rivalAhead = cohort.participants[rank - 2];
    }

    final double kmToCatch = rivalAhead != null
        ? math.max(0.1, rivalAhead.weeklyKm - user.weeklyKm)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF30D158).withValues(alpha: 0.28),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF30D158).withValues(alpha: 0.15),
            ),
            child: const Center(
              child: Icon(
                Icons.trending_up_rounded,
                color: Color(0xFF30D158),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: isTop
                ? Text(
                    '👑 You are #1 in your cohort! Hold your lead to win the division cup.'
                        .tr(context),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                      children: [
                        TextSpan(text: 'Only '.tr(context)),
                        TextSpan(
                          text: UnitPreferencesService.instance.formatDistance(
                            kmToCatch,
                            decimals: 1,
                          ),
                          style: const TextStyle(
                            color: Color(0xFF30D158),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: ' to #{rank} ({name})! Go for a run today.'
                              .tr(context)
                              .replaceAll('{rank}', '${rank - 1}')
                              .replaceAll(
                                '{name}',
                                rivalAhead?.name ?? 'rival'.tr(context),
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

  // ---------------------------------------------------------------------------
  // 4. DUOLINGO TOP 3 PODIUM (Stupně vítězů)
  // ---------------------------------------------------------------------------

  Widget _buildTop3Podium(LeagueCohort cohort, LeagueTier tier) {
    final first = cohort.participants[0];
    final second = cohort.participants[1];
    final third = cohort.participants[2];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PODIUM'.tr(context),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: Color(0xFFFF9F0A),
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    cohort.formattedTimeRemaining,
                    style: const TextStyle(
                      color: Color(0xFFFF9F0A),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Podium visual representation: [2nd] [1st] [3rd]
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 2nd Place (Silver)
              Expanded(
                child: _buildPodiumColumn(
                  runner: second,
                  rank: 2,
                  height: 85,
                  color: const Color(0xFFD1D5DB),
                  trophy: '🥈',
                ),
              ),
              const SizedBox(width: 10),

              // 1st Place (Gold - Tallest)
              Expanded(
                child: _buildPodiumColumn(
                  runner: first,
                  rank: 1,
                  height: 115,
                  color: const Color(0xFFFFD700),
                  trophy: '👑',
                  isFirst: true,
                ),
              ),
              const SizedBox(width: 10),

              // 3rd Place (Bronze)
              Expanded(
                child: _buildPodiumColumn(
                  runner: third,
                  rank: 3,
                  height: 70,
                  color: const Color(0xFFCD7F32),
                  trophy: '🥉',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumColumn({
    required LeagueParticipant runner,
    required int rank,
    required double height,
    required Color color,
    required String trophy,
    bool isFirst = false,
  }) {
    final darkerColor = Color.lerp(color, Colors.black, 0.45) ?? Colors.black;

    return Column(
      children: [
        // Trophy emoji / crown
        ExcludeSemantics(
          child: Text(trophy, style: TextStyle(fontSize: isFirst ? 26 : 20)),
        ),
        const SizedBox(height: 4),

        // Avatar with chunky Duolingo 3D border
        Container(
          width: isFirst ? 48 : 40,
          height: isFirst ? 48 : 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.25),
            border: Border.all(color: color, width: isFirst ? 2.5 : 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isFirst ? 0.40 : 0.20),
                blurRadius: isFirst ? 14 : 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              runner.name.isNotEmpty ? runner.name[0].toUpperCase() : '?',
              style: TextStyle(
                color: Colors.white,
                fontSize: isFirst ? 19 : 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),

        // Name
        Text(
          runner.isCurrentUser ? 'TY' : runner.name.split(' ').first,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: runner.isCurrentUser ? color : Colors.white,
            fontSize: 12.5,
            fontWeight: runner.isCurrentUser
                ? FontWeight.w900
                : FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),

        // Kilometers in Duolingo pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            UnitPreferencesService.instance.formatDistance(
              runner.weeklyKm,
              decimals: 1,
            ),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // 3D Podium base with Duolingo styled physical bevel
        Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: isFirst ? 0.35 : 0.22),
                color.withValues(alpha: isFirst ? 0.18 : 0.10),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(color: color, width: 2.0),
              left: BorderSide(color: color.withValues(alpha: 0.5), width: 1.0),
              right: BorderSide(
                color: color.withValues(alpha: 0.5),
                width: 1.0,
              ),
              bottom: BorderSide(color: darkerColor, width: 4.0),
            ),
            boxShadow: [
              BoxShadow(
                color: darkerColor.withValues(alpha: 0.35),
                offset: const Offset(0, 4),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: isFirst ? 36 : 28,
                height: isFirst ? 36 : 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: [
                    BoxShadow(
                      color: darkerColor,
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: isFirst ? 18 : 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. 30-RUNNER LIVE COHORT LEADERBOARD
  // ---------------------------------------------------------------------------

  Widget _buildCohortStandings(LeagueCohort cohort, LeagueTier tier) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.primaryLightGray,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  cohort.participants.length <= 1
                      ? 'SOLO WEEKLY TARGET'.tr(context)
                      : 'DIVISION STANDINGS ({count} RUNNERS)'.trWith({
                          'count': cohort.participants.length.toString(),
                        }, context),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  cohort.participants.length <= 1
                      ? 'Earn {xp} XP to promote'.trWith({
                          'xp': WeeklyLeagueService.soloPromotionXpThreshold(
                            tier,
                          ).toString(),
                        }, context)
                      : 'TOP 5 promote'.tr(context),
                  style: const TextStyle(
                    color: Color(0xFF30D158),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          // Runners list
          Column(
            children: List.generate(cohort.participants.length, (index) {
              final participant = cohort.participants[index];
              final isLast = index == cohort.participants.length - 1;
              final isPromotionDivider = index == 4; // Between rank 5 and 6
              final isRelegationDivider = index == 24; // Between rank 25 and 26

              return Column(
                children: [
                  _buildRunnerRow(participant, tier),
                  if (isPromotionDivider)
                    _buildDuolingoZoneDivider(
                      label: 'PROMOTION ZONE (TOP 5) ⬆️'.tr(context),
                      color: const Color(0xFF30D158),
                      icon: Icons.keyboard_double_arrow_up_rounded,
                    )
                  else if (isRelegationDivider)
                    _buildDuolingoZoneDivider(
                      label: 'RELEGATION ZONE (BOTTOM 5) ⬇️'.tr(context),
                      color: const Color(0xFFFF453A),
                      icon: Icons.keyboard_double_arrow_down_rounded,
                    )
                  else if (!isLast)
                    Divider(
                      height: 1,
                      thickness: 0.5,
                      color: Colors.white.withValues(alpha: 0.04),
                      indent: 58,
                    ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildRunnerRow(LeagueParticipant runner, LeagueTier tier) {
    final isUser = runner.isCurrentUser;
    final isTop3 = runner.rank <= 3;
    final Color rankColor = runner.rank == 1
        ? const Color(0xFFFFD700)
        : (runner.rank == 2
              ? const Color(0xFFD1D5DB)
              : (runner.rank == 3
                    ? const Color(0xFFCD7F32)
                    : const Color(0xFF8E8E93)));

    final bool isPromotion = runner.rank <= 5;
    final bool isRelegation = runner.rank >= 26;

    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isUser ? 8 : 0,
        vertical: isUser ? 3 : 0,
      ),
      decoration: isUser
          ? BoxDecoration(
              color: const Color(0xFF1B2A32),
              borderRadius: BorderRadius.circular(14),
              border: Border(
                top: BorderSide(
                  color: tier.color.withValues(alpha: 0.8),
                  width: 1.5,
                ),
                left: BorderSide(
                  color: tier.color.withValues(alpha: 0.5),
                  width: 1.0,
                ),
                right: BorderSide(
                  color: tier.color.withValues(alpha: 0.5),
                  width: 1.0,
                ),
                bottom: BorderSide(
                  color:
                      Color.lerp(tier.color, Colors.black, 0.45) ??
                      Colors.black,
                  width: 3.5,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: tier.color.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            )
          : null,
      padding: EdgeInsets.symmetric(
        horizontal: isUser ? 14 : 16,
        vertical: isUser ? 10 : 12,
      ),
      child: Row(
        children: [
          // Rank Badge with Duolingo pill
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isTop3
                  ? rankColor.withValues(alpha: 0.15)
                  : (isUser
                        ? tier.color.withValues(alpha: 0.15)
                        : Colors.transparent),
              border: isTop3 || isUser
                  ? Border.all(
                      color: isTop3
                          ? rankColor.withValues(alpha: 0.4)
                          : tier.color.withValues(alpha: 0.4),
                      width: 1.0,
                    )
                  : null,
            ),
            child: Center(
              child: Text(
                '${runner.rank}',
                style: TextStyle(
                  color: isTop3
                      ? rankColor
                      : (isPromotion
                            ? const Color(0xFF58CC02)
                            : (isRelegation
                                  ? const Color(0xFFFF4B4B)
                                  : const Color(0xFF8E8E93))),
                  fontSize: 14.5,
                  fontWeight: isTop3 || isUser
                      ? FontWeight.w900
                      : FontWeight.w700,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Avatar / Initials with Duolingo chunky ring
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isUser
                  ? tier.color.withValues(alpha: 0.28)
                  : Colors.white.withValues(alpha: 0.06),
              border: Border.all(
                color: isUser
                    ? tier.color
                    : (isTop3
                          ? rankColor
                          : Colors.white.withValues(alpha: 0.14)),
                width: isUser || isTop3 ? 2.0 : 1.0,
              ),
            ),
            child: Center(
              child: Text(
                runner.name.isNotEmpty ? runner.name[0].toUpperCase() : 'R',
                style: TextStyle(
                  color: isUser
                      ? tier.color
                      : (isTop3 ? rankColor : Colors.white),
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Name and optional streak
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    runner.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isUser ? Colors.white : const Color(0xFFE5E5EA),
                      fontSize: 14,
                      fontWeight: isUser ? FontWeight.w900 : FontWeight.w600,
                    ),
                  ),
                ),
                if (isUser) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: tier.color,
                      borderRadius: BorderRadius.circular(6),
                      boxShadow: [
                        BoxShadow(
                          color: Color.lerp(tier.color, Colors.black, 0.45)!,
                          offset: const Offset(0, 1.5),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Text(
                      'YOU'.tr(context),
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Kilometers
          Text(
            UnitPreferencesService.instance.formatDistance(
              runner.weeklyKm,
              decimals: 1,
            ),
            style: TextStyle(
              color: isUser ? Colors.white : const Color(0xFFE5E5EA),
              fontSize: 14,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDuolingoZoneDivider({
    required String label,
    required Color color,
    required IconData icon,
  }) {
    final darkerColor = Color.lerp(color, Colors.black, 0.45) ?? Colors.black;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          top: BorderSide(color: color.withValues(alpha: 0.6), width: 1.0),
          left: BorderSide(color: color.withValues(alpha: 0.6), width: 1.0),
          right: BorderSide(color: color.withValues(alpha: 0.6), width: 1.0),
          bottom: BorderSide(color: darkerColor, width: 3.0),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // DUOLINGO FLOATING STICKY USER STATUS BAR
  // ---------------------------------------------------------------------------

  Widget _buildStickyUserBar(LeagueParticipant currentUser, LeagueTier tier) {
    final isTop5 = currentUser.rank <= 5;
    final isRelegation = currentUser.rank >= 26;
    final statusColor = isTop5
        ? const Color(0xFF58CC02)
        : (isRelegation ? const Color(0xFFFF4B4B) : const Color(0xFFFFC800));
    final darkerBorder =
        Color.lerp(statusColor, Colors.black, 0.45) ?? Colors.black;
    final statusText =
        (isTop5
                ? 'Promotion zone'
                : (isRelegation ? 'Relegation zone' : 'Safe zone'))
            .tr(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2A32),
        borderRadius: BorderRadius.circular(18),
        border: Border(
          top: BorderSide(
            color: statusColor.withValues(alpha: 0.8),
            width: 1.5,
          ),
          left: BorderSide(
            color: statusColor.withValues(alpha: 0.6),
            width: 1.5,
          ),
          right: BorderSide(
            color: statusColor.withValues(alpha: 0.6),
            width: 1.5,
          ),
          bottom: BorderSide(color: darkerBorder, width: 4.0),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.6),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: statusColor.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Rank Medallion
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: statusColor, width: 1.5),
            ),
            child: Center(
              child: Text(
                '#${currentUser.rank}',
                style: TextStyle(
                  color: statusColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [ui.FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // User Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'YOU'.tr(context),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusText.toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  (isTop5
                          ? 'Keep the pace, promotion is yours!'
                          : (isRelegation
                                ? 'Add mileage to avoid relegation!'
                                : 'Safe spot — push for the TOP 5!'))
                      .tr(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Stats
          Text(
            UnitPreferencesService.instance.formatDistance(
              currentUser.weeklyKm,
              decimals: 1,
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DUOLINGO TACTILE 3D BUTTON (Feather UI Component)
// -----------------------------------------------------------------------------

class _Duolingo3DButton extends StatefulWidget {
  final Widget child;
  final Color backgroundColor;
  final Color shadowColor;
  final VoidCallback onTap;
  final double height;
  final double borderRadius;

  const _Duolingo3DButton({
    required this.child,
    required this.backgroundColor,
    required this.shadowColor,
    required this.onTap,
    this.height = 50.0,
    this.borderRadius = 16.0,
  });

  @override
  State<_Duolingo3DButton> createState() => _Duolingo3DButtonState();
}

class _Duolingo3DButtonState extends State<_Duolingo3DButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const depth = 4.0;
    return CyraFocusableTap(
      onTapDown: (_) {
        setState(() => _pressed = true);
        HapticFeedback.lightImpact();
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 70),
        height: widget.height,
        margin: EdgeInsets.only(
          top: _pressed ? depth : 0,
          bottom: _pressed ? 0 : depth,
        ),
        decoration: BoxDecoration(
          color: widget.backgroundColor,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          boxShadow: _pressed
              ? []
              : [
                  BoxShadow(
                    color: widget.shadowColor,
                    offset: const Offset(0, depth),
                    blurRadius: 0,
                  ),
                ],
        ),
        child: Center(child: widget.child),
      ),
    );
  }
}
