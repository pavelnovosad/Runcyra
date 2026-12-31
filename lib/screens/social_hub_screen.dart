import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../models/challenge_hub_models.dart';
import '../models/social_engagement_models.dart';
import '../models/user_profile.dart';
import '../services/game_mode/unity_runtime_availability_service.dart';
import '../services/game_mode_service.dart';
import '../../services/haptic_service.dart';
import 'social/feed_screen.dart';
import 'unity_world_screen.dart';
import '../widgets/cyra/cyra_route_title.dart';
import '../widgets/cyra/cyra_responsive_action_row.dart';
import '../widgets/cyra/semantic_heading.dart';
import '../theme/app_theme.dart';

class SocialHubScreen extends StatelessWidget {
  const SocialHubScreen({
    super.key,
    required this.social,
    required this.challenges,
    required this.onOpenChallengeForge,
    required this.onOpenGame,
    required this.onOpenAthletics,
    required this.onOpenShareCards,
    required this.onForgeMission,
    this.userName = 'Athlete',
  });

  final SocialEngagementSnapshot social;
  final ChallengeHubSnapshot challenges;
  final VoidCallback onOpenChallengeForge;
  final VoidCallback onOpenGame;
  final VoidCallback onOpenAthletics;
  final VoidCallback onOpenShareCards;
  final VoidCallback onForgeMission;
  final String userName;

  @override
  Widget build(BuildContext context) {
    final rival = social.rival;
    final featuredChallenge = social.teamChallenges.isNotEmpty
        ? social.teamChallenges.first
        : null;
    CommunityFeedEntry? featuredFeed;
    for (final entry in social.communityFeed) {
      if (entry.highlighted) {
        featuredFeed = entry;
        break;
      }
    }
    featuredFeed ??= social.communityFeed.isNotEmpty
        ? social.communityFeed.first
        : null;
    final forge = challenges.forgeCards.isNotEmpty
        ? challenges.forgeCards.first
        : null;
    final battle = challenges.squadBattles.isNotEmpty
        ? challenges.squadBattles.first
        : null;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bgGrouped,
        appBar: AppBar(
          backgroundColor: _bgGrouped,
          foregroundColor: _inkPrimary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Semantics(
            header: true,
            headingLevel: 1,
            child: Text(
              'Social Hub'.tr(),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: _inkPrimary,
              ),
            ),
          ),
          centerTitle: true,
          bottom: TabBar(
            tabs: [
              Tab(text: 'Command Center'.tr()),
              Tab(text: 'Activity Feed'.tr()),
            ],
            indicatorColor: AppTheme.accessibleBlue,
            labelColor: AppTheme.accessibleBlue,
            unselectedLabelColor: _inkSecondary,
            dividerColor: Colors.black.withValues(alpha: 0.06),
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: TabBarView(
          children: [
            // Tab 1: Command Center
            SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _Hero(
                      social: social,
                      challenges: challenges,
                      onOpenShareCards: onOpenShareCards,
                    ),
                    const SizedBox(height: 16),
                    if (rival != null) ...<Widget>[
                      _RivalCard(rival: rival),
                      const SizedBox(height: 12),
                    ],
                    _ClubCard(club: social.club, battle: social.weeklyBattle),
                    const SizedBox(height: 12),
                    _UnityMinigameSection(userName: userName),
                    const SizedBox(height: 12),
                    _MissionCard(
                      mission: social.sharedMission,
                      forge: forge,
                      onForgeMission: onForgeMission,
                      onOpenChallengeForge: onOpenChallengeForge,
                    ),
                    if (battle != null) ...<Widget>[
                      const SizedBox(height: 12),
                      _BattleCard(battle: battle),
                    ],
                    if (featuredChallenge != null) ...<Widget>[
                      const SizedBox(height: 12),
                      _TeamChallengeCard(challenge: featuredChallenge),
                    ],
                    if (featuredFeed != null) ...<Widget>[
                      const SizedBox(height: 12),
                      _CommunityFeedCard(entry: featuredFeed),
                    ],
                    if (social.communityProof.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: social.communityProof
                            .map((item) => _ProofChip(item: item))
                            .toList(growable: false),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: () {
                            HapticService.selection();
                            onOpenChallengeForge();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: _trackOrange,
                            foregroundColor: AppTheme.onSurfaceForBackground(
                              _trackOrange,
                            ),
                            iconColor: AppTheme.onSurfaceForBackground(
                              _trackOrange,
                            ),
                          ),
                          icon: const Icon(Icons.flag_circle_rounded),
                          label: Text('Open challenge forge'.tr()),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            HapticService.selection();
                            onOpenGame();
                          },
                          style:
                              OutlinedButton.styleFrom(
                                foregroundColor: _inkPrimary,
                              ).copyWith(
                                side: AppTheme.focusableBorderSide(
                                  AppTheme.outlinedButtonBorderColor,
                                ),
                              ),
                          icon: const Icon(Icons.sports_score_rounded),
                          label: Text('Open game'.tr()),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            HapticService.selection();
                            onOpenAthletics();
                          },
                          style:
                              OutlinedButton.styleFrom(
                                foregroundColor: _inkPrimary,
                              ).copyWith(
                                side: AppTheme.focusableBorderSide(
                                  AppTheme.outlinedButtonBorderColor,
                                ),
                              ),
                          icon: const Icon(Icons.public_rounded),
                          label: Text('Open athletics'.tr()),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            HapticService.selection();
                            onOpenShareCards();
                          },
                          style:
                              OutlinedButton.styleFrom(
                                foregroundColor: _inkPrimary,
                              ).copyWith(
                                side: AppTheme.focusableBorderSide(
                                  AppTheme.outlinedButtonBorderColor,
                                ),
                              ),
                          icon: const Icon(Icons.ios_share_rounded),
                          label: Text('Open share cards'.tr()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Tab 2: Activity Feed
            const FeedScreen(currentUserId: 'me', hideAppBar: true),
          ],
        ),
      ),
    );
  }
}

const Color _bgGrouped = Color(0xFFF2F2F7);
const Color _inkPrimary = Color(0xFF1C1C1E);
const Color _inkSecondary = Color(0xFF6C6C70);
const Color _accentBlue = Color(0xFF007AFF);
const Color _trackOrange = Color(0xFFFF5E3A);
const Color _accentAmber = Color(0xFFD97706);

class _Hero extends StatelessWidget {
  const _Hero({
    required this.social,
    required this.challenges,
    required this.onOpenShareCards,
  });

  final SocialEngagementSnapshot social;
  final ChallengeHubSnapshot challenges;
  final VoidCallback onOpenShareCards;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            social.sharedMission.title.tr(),
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            social.sharedMission.summary.tr(),
            style: const TextStyle(
              color: _inkSecondary,
              height: 1.45,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _HeroMetric(
                  label: 'Momentum',
                  value: '${challenges.momentumScore}%',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroMetric(
                  label: 'Members',
                  value: '${social.sharedMission.membersJoined}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroMetric(
                  label: 'Club rank',
                  value: '#${social.club.position}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () {
              HapticService.selection();
              onOpenShareCards();
            },
            style: FilledButton.styleFrom(
              backgroundColor: _accentBlue,
              foregroundColor: AppTheme.onSurfaceForBackground(_accentBlue),
              iconColor: AppTheme.onSurfaceForBackground(_accentBlue),
            ),
            icon: const Icon(Icons.ios_share_rounded),
            label: Text('Open share cards'.tr()),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgGrouped,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.tr(),
            style: const TextStyle(
              color: _inkPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _RivalCard extends StatelessWidget {
  const _RivalCard({required this.rival});

  final SocialRivalSnapshot rival;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: rival.displayName,
      badge: rival.tensionLabel,
      accent: const Color(0xFFEF4444),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(rival.summary.tr(), style: _bodyStyle()),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _InlineMetric(
                  label: 'Rank',
                  value: rival.rankLabel,
                  accent: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineMetric(
                  label: 'OVR gap',
                  value: '${rival.overallGap}',
                  accent: const Color(0xFFEF4444),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineMetric(
                  label: 'XP gap',
                  value: '${rival.xpGap}',
                  accent: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClubCard extends StatelessWidget {
  const _ClubCard({required this.club, required this.battle});

  final ClubStandingSnapshot club;
  final WeeklyBattleSnapshot battle;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: club.clubName,
      badge: club.seasonLabel,
      accent: const Color(0xFF8B5CF6),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(club.summary.tr(), style: _bodyStyle()),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _InlineMetric(
                  label: 'Position',
                  value: '#${club.position}',
                  accent: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineMetric(
                  label: 'Score',
                  value: '${club.score}',
                  accent: const Color(0xFF22C55E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineMetric(
                  label: 'Gap',
                  value: '${club.gapToNext}',
                  accent: const Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: battle.progress.clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(999),
            backgroundColor: AppTheme.progressTrackColor,
            valueColor: const AlwaysStoppedAnimation<Color>(_accentBlue),
            semanticsLabel: battle.title,
          ),
          const SizedBox(height: 8),
          Text(
            '${battle.title} • ${battle.progressLabel} • ${battle.targetLabel}',
            style: _bodyStyle(),
          ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.mission,
    required this.forge,
    required this.onForgeMission,
    required this.onOpenChallengeForge,
  });

  final SharedMissionSnapshot mission;
  final ChallengeForgeCard? forge;
  final VoidCallback onForgeMission;
  final VoidCallback onOpenChallengeForge;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: mission.title,
      badge: mission.windowLabel,
      accent: const Color(0xFF22C55E),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(mission.summary.tr(), style: _bodyStyle()),
          const SizedBox(height: 12),
          if (forge != null) ...<Widget>[
            LinearProgressIndicator(
              value: forge!.progress.clamp(0.0, 1.0),
              minHeight: 8,
              borderRadius: BorderRadius.circular(999),
              backgroundColor: AppTheme.progressTrackColor,
              valueColor: AlwaysStoppedAnimation<Color>(forge!.accent),
              semanticsLabel: forge!.title,
            ),
            const SizedBox(height: 8),
            Text(
              '{title} • {current}/{target} • {participants} athletes'.trWith({
                'title': forge!.title,
                'current': forge!.current,
                'target': forge!.target,
                'participants': forge!.participants,
              }),
              style: _bodyStyle(),
            ),
            const SizedBox(height: 6),
            Text(forge!.consistencyRule.tr(), style: _bodyStyle()),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () {
                  HapticService.selection();
                  onForgeMission();
                },
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text('Forge mission'.tr()),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  HapticService.selection();
                  onOpenChallengeForge();
                },
                icon: const Icon(Icons.flag_circle_rounded),
                label: Text('Open challenge forge'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BattleCard extends StatelessWidget {
  const _BattleCard({required this.battle});

  final SquadBattleCard battle;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: battle.title,
      badge: battle.leadLabel,
      accent: battle.accent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(battle.summary.tr(), style: _bodyStyle()),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _InlineMetric(
                  label: battle.leftName,
                  value: '${battle.leftScore}',
                  accent: battle.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InlineMetric(
                  label: battle.rightName,
                  value: '${battle.rightScore}',
                  accent: const Color(0xFFF59E0B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TeamChallengeCard extends StatelessWidget {
  const _TeamChallengeCard({required this.challenge});

  final TeamChallengePulse challenge;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: challenge.title,
      badge: challenge.rewardLabel,
      accent: const Color(0xFF38BDF8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LinearProgressIndicator(
            value: challenge.progress.clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(999),
            backgroundColor: AppTheme.progressTrackColor,
            valueColor: const AlwaysStoppedAnimation<Color>(_accentBlue),
            semanticsLabel: challenge.title,
          ),
          const SizedBox(height: 8),
          Text(
            '${challenge.progressLabel} • ${challenge.summary}',
            style: _bodyStyle(),
          ),
        ],
      ),
    );
  }
}

class _CommunityFeedCard extends StatelessWidget {
  const _CommunityFeedCard({required this.entry});

  final CommunityFeedEntry entry;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: entry.headline,
      badge: entry.contextLabel,
      accent: const Color(0xFFF59E0B),
      body: Text(entry.detail.tr(), style: _bodyStyle()),
    );
  }
}

class _ProofChip extends StatelessWidget {
  const _ProofChip({required this.item});

  final CommunityProofItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.badge.tr(),
            style: const TextStyle(
              color: AppTheme.accessibleBlue,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.headline.tr(),
            style: const TextStyle(
              color: _inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(item.detail.tr(), style: _bodyStyle(size: 12.5)),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.badge,
    required this.accent,
    required this.body,
  });

  final String title;
  final String badge;
  final Color accent;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraResponsiveActionRow(
            spaceBetween: true,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: <Widget>[
              SemanticHeading(
                level: 2,
                child: Text(
                  title.tr(),
                  style: const TextStyle(
                    color: _inkPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge.tr(),
                  style: TextStyle(
                    color: AppTheme.resolveLightStatusTone(
                      accent,
                      surface: Colors.white,
                      tintAlpha: 0.12,
                    ),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          body,
        ],
      ),
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgGrouped,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value.tr(),
            style: TextStyle(
              color: AppTheme.resolveLightForeground(
                accent,
                AppTheme.shellBackground,
                minRatio: 4.5,
              ),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _bodyStyle({double alpha = 1.0, double size = 13.5}) {
  return TextStyle(
    color: _inkSecondary.withValues(alpha: alpha),
    fontSize: size,
    height: 1.45,
  );
}

class _UnityMinigameSection extends StatefulWidget {
  const _UnityMinigameSection({required this.userName});

  final String userName;

  @override
  State<_UnityMinigameSection> createState() => _UnityMinigameSectionState();
}

class _UnityMinigameSectionState extends State<_UnityMinigameSection> {
  bool _unityAvailable = false;
  bool _launching = false;

  @override
  void initState() {
    super.initState();
    _checkAvailability();
  }

  Future<void> _checkAvailability() async {
    final available = await UnityRuntimeAvailabilityService.instance
        .isAvailable();
    if (!mounted) return;
    setState(() => _unityAvailable = available);
  }

  Future<void> _launchMinigame(UnityHostedMinigame minigame) async {
    if (!_unityAvailable || _launching) return;
    HapticService.selection();
    setState(() => _launching = true);
    try {
      final profile = await UserProfileService().getProfile();
      final name = profile.name.trim().isNotEmpty
          ? profile.name
          : widget.userName;
      final athlete = await GameModeService().getAthlete(profileName: name);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        cyraPageRoute<void>(
          routeName: minigame == UnityHostedMinigame.relayRace
              ? '/relay_race_screen'
              : '/combined_events_screen_loader',
          title: minigame == UnityHostedMinigame.relayRace
              ? 'Relay Race'
              : 'Combined Events Screen Loader',
          builder: (context) => UnityWorldScreen(
            athlete: athlete,
            initialAtmosphereKey: 'day',
            initialMinigame: minigame,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _launching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _unityAvailable && !_launching;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RelayRaceCard(
          enabled: enabled,
          onTap: () => _launchMinigame(UnityHostedMinigame.relayRace),
        ),
        const SizedBox(height: 12),
        _CombinedEventsCard(
          enabled: enabled,
          onTap: () => _launchMinigame(UnityHostedMinigame.combinedEvents),
        ),
      ],
    );
  }
}

class _RelayRaceCard extends StatelessWidget {
  const _RelayRaceCard({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '4x100m Relay Race'.tr(context),
      badge: enabled ? 'RELAY RACE' : 'iOS 3D',
      accent: _trackOrange,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Run relays with your teammates. Test your reaction time and precision on the baton handoff to beat your rivals!'
                .tr(context),
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (!enabled) ...[
            const SizedBox(height: 8),
            Text(
              'Requires 3D Arena (iOS)'.tr(context),
              style: const TextStyle(
                color: _inkSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: enabled ? onTap : null,
            icon: const Icon(Icons.groups_rounded),
            label: Text('START RELAY'.tr(context)),
            style: ElevatedButton.styleFrom(
              backgroundColor: _trackOrange,
              foregroundColor: AppTheme.onSurfaceForBackground(_trackOrange),
              iconColor: AppTheme.onSurfaceForBackground(_trackOrange),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).withDualContrastFocus(),
          ),
        ],
      ),
    );
  }
}

class _CombinedEventsCard extends StatelessWidget {
  const _CombinedEventsCard({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Combined Events (Decathlon / Heptathlon)'.tr(context),
      badge: enabled ? 'COMBINED EVENTS' : 'iOS 3D',
      accent: _accentAmber,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Show your versatility across ten or seven track and field events. Test your reactions, speed, and technique to beat your rivals!'
                .tr(context),
            style: const TextStyle(
              color: _inkSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          if (!enabled) ...[
            const SizedBox(height: 8),
            Text(
              'Requires 3D Arena (iOS)'.tr(context),
              style: const TextStyle(
                color: _inkSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: enabled ? onTap : null,
            icon: const Icon(Icons.emoji_events_rounded),
            label: Text('START COMBINED'.tr(context)),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentAmber,
              foregroundColor: AppTheme.onSurfaceForBackground(_accentAmber),
              iconColor: AppTheme.onSurfaceForBackground(_accentAmber),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ).withDualContrastFocus(),
          ),
        ],
      ),
    );
  }
}
