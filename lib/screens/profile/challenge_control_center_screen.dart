import '../../widgets/common/apple_metric_score_card.dart';
import '../../widgets/cyra/modal_semantics_scope.dart';
import '../../widgets/cyra/cyra_refresh_scope.dart';
import 'package:flutter/material.dart';
import '../../widgets/cyra/cyra_focusable_tap.dart';

import '../../models/challenge_hub_models.dart';
import '../../models/user_profile.dart';
import '../../services/challenges/challenge_hub_service.dart';
import '../../localization/app_strings.dart';
import '../../theme/app_theme.dart';

class ChallengeControlCenterScreen extends StatefulWidget {
  const ChallengeControlCenterScreen({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<ChallengeControlCenterScreen> createState() =>
      _ChallengeControlCenterScreenState();
}

class _ChallengeControlCenterScreenState
    extends State<ChallengeControlCenterScreen> {
  final ChallengeHubService _service = ChallengeHubService();

  ChallengeHubSnapshot? _snapshot;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final snapshot = await _service.build(
      profile: widget.profile,
      forceRefresh: forceRefresh,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _snapshot = snapshot;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final accent = _accentFor(snapshot?.momentumScore ?? 0);

    return CyraRefreshScope(
      onRefresh: () => _load(forceRefresh: true),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: DecoratedBox(
          decoration: const BoxDecoration(color: Colors.black),
          child: SafeArea(
            child: _isLoading
                ? Center(
                    child: Semantics(
                      liveRegion: true,
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Loading'.tr(),
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(forceRefresh: true),
                    child: ListView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        _buildTopBar(),
                        const SizedBox(height: 16),
                        if (snapshot != null) ...[
                          _buildHero(snapshot, accent),
                          const SizedBox(height: 18),
                          _buildMissionBoard(snapshot),
                          const SizedBox(height: 18),
                          _buildForgeBoard(snapshot),
                          const SizedBox(height: 18),
                          _buildSquadBattles(snapshot),
                          const SizedBox(height: 18),
                          _buildLanes(snapshot),
                          const SizedBox(height: 18),
                          _buildBadgeWall(snapshot),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        _ghostButton(
          icon: Icons.arrow_back_ios_new_rounded,
          label: '',
          onTap: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Challenge Control Center'.tr(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Spacer(),
        CyraRefreshButton(
          onRefresh: () => _load(forceRefresh: true),
          iconColor: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: 0.12),
          visualSize: 36,
        ),
        const SizedBox(width: 8),
        _ghostButton(
          icon: Icons.add_circle_outline_rounded,
          label: 'Forge',
          onTap: _openForgeSheet,
        ),
      ],
    );
  }

  Widget _buildHero(ChallengeHubSnapshot snapshot, Color accent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Challenges that steer behaviour, not just celebrate it.'
                          .tr(),
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            height: 1.08,
                          ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'This hub is stronger than a normal badge page because it shows active runway, momentum, and the next unlock path across training, nutrition, and habits at the same time.'
                          .tr(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.76),
                        height: 1.48,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _infoChip(
                          icon: Icons.workspace_premium_rounded,
                          label:
                              '${snapshot.totalUnlocked}/${snapshot.totalChallenges} unlocked',
                        ),
                        _infoChip(
                          icon: Icons.rocket_launch_rounded,
                          label: snapshot.momentumLabel,
                        ),
                        _infoChip(
                          icon: Icons.scatter_plot_rounded,
                          label:
                              '${(snapshot.unlockedDensity * 100).round()}% badge density',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _scoreOrb(snapshot.momentumScore, snapshot.momentumLabel, accent),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMissionBoard(ChallengeHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Active mission board',
          'The best next unlocks are surfaced automatically, so the challenge system becomes directional instead of decorative.',
        ),
        const SizedBox(height: 12),
        ...snapshot.activeMissions.map(
          (mission) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 0.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: mission.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(mission.icon, color: mission.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mission.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mission.summary,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.70),
                                  height: 1.4,
                                ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${mission.current}/${mission.target}',
                      style: TextStyle(
                        color: mission.accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: mission.progress,
                    minHeight: 8,
                    color: mission.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
                    semanticsLabel:
                        '${mission.title}: ${mission.current}/${mission.target}',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLanes(ChallengeHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Challenge lanes',
          'Every lane shows category completion, current momentum, and the next unlock candidate so you can see where the system is thin.',
        ),
        const SizedBox(height: 12),
        ...snapshot.lanes.map(
          (lane) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 0.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(lane.category.icon, color: lane.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        lane.category.displayName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${lane.unlocked}/${lane.total}',
                      style: TextStyle(
                        color: lane.accent,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: lane.progress,
                    minHeight: 8,
                    color: lane.accent,
                    backgroundColor: Colors.white.withValues(alpha: 0.10),
                    semanticsLabel:
                        '${lane.category.displayName}: ${lane.unlocked}/${lane.total}',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  lane.momentumLabel,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.76),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (lane.nextChallenge != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Next unlock: {title}'.trWith({
                      'title': lane.nextChallenge!.title,
                    }),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForgeBoard(ChallengeHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Challenge forge',
          'Users can create named missions with their own target, rule, and social weight, which makes this system much stronger than a static badge catalog.',
        ),
        const SizedBox(height: 12),
        if (snapshot.forgeCards.isEmpty)
          _emptyPanel(
            title: 'No forged missions yet',
            body:
                'Launch the first one and the app will track it as a live social push instead of a passive goal note.',
          )
        else
          ...snapshot.forgeCards.map(
            (card) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C1E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.06),
                  width: 0.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: card.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(card.icon, color: card.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              card.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '{window} · {count} participants'.trWith({
                                'window': card.windowLabel,
                                'count': card.participants,
                              }),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.64),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        card.momentumLabel,
                        style: TextStyle(
                          color: card.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    card.summary,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.74),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill(card.accent, '${card.current}/${card.target}'),
                      _pill(card.accent, card.focusArea.replaceAll('_', ' ')),
                      _pill(card.accent, card.consistencyRule),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: card.progress.clamp(0.0, 1.0),
                      minHeight: 8,
                      color: card.accent,
                      backgroundColor: Colors.white.withValues(alpha: 0.10),
                      semanticsLabel:
                          '${card.title}: ${card.current}/${card.target}',
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSquadBattles(ChallengeHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Squad battles',
          'Progress becomes far more engaging when each mission has a live rival surface instead of ending at a percentage bar.',
        ),
        const SizedBox(height: 12),
        if (snapshot.squadBattles.isEmpty)
          _emptyPanel(
            title: 'No battle lane active',
            body:
                'Forged challenges automatically spin up squad-visible battle cards, so every mission can create social pressure.',
          )
        else
          ...snapshot.squadBattles.map(
            (battle) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: battle.accent.withValues(alpha: 0.18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          battle.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                      Text(
                        battle.leadLabel,
                        style: TextStyle(
                          color: battle.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _battleLane(
                          name: battle.leftName,
                          score: battle.leftScore,
                          accent: battle.accent,
                          highlighted: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _battleLane(
                          name: battle.rightName,
                          score: battle.rightScore,
                          accent: Colors.white70,
                          highlighted: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: battle.progress.clamp(0.0, 1.0),
                      minHeight: 8,
                      color: battle.accent,
                      backgroundColor: Colors.white.withValues(alpha: 0.10),
                      semanticsLabel: battle.title,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    battle.summary,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBadgeWall(ChallengeHubSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Spotlight badges',
          'Pinned wins and near unlocks live together, so prestige and progression are visible in the same place.',
        ),
        const SizedBox(height: 12),
        if (snapshot.pinnedChallenges.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var i = 0;
                      i < snapshot.pinnedChallenges.length;
                      i++
                    ) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _badgeCard(
                        snapshot.pinnedChallenges[i],
                        pinned: true,
                        stacked: true,
                      ),
                    ],
                  ],
                );
              }
              return SizedBox(
                height: 162,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: snapshot.pinnedChallenges.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) => _badgeCard(
                    snapshot.pinnedChallenges[index],
                    pinned: true,
                  ),
                ),
              );
            },
          ),
        if (snapshot.pinnedChallenges.isNotEmpty) const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: snapshot.nearUnlocks
              .map((challenge) => _compactBadgeCard(challenge))
              .toList(),
        ),
      ],
    );
  }

  Widget _badgeCard(
    Challenge challenge, {
    required bool pinned,
    bool stacked = false,
  }) {
    return Container(
      width: stacked ? double.infinity : 208,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(colors: challenge.gradient),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: challenge.color.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(challenge.icon, color: Colors.white),
              ),
              const Spacer(),
              if (pinned)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Pinned'.tr(),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          if (stacked) const SizedBox(height: 12) else const Spacer(),
          Text(
            challenge.title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            challenge.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _compactBadgeCard(Challenge challenge) {
    return Container(
      width: 168,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: challenge.color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(challenge.icon, color: challenge.color),
          const SizedBox(height: 10),
          Text(
            challenge.title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            challenge.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.68),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyPanel({required String title, required String body}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.70),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(Color accent, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: accent, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _battleLane({
    required String name,
    required int score,
    required Color accent,
    required bool highlighted,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted
            ? accent.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlighted
              ? accent.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              color: highlighted ? Colors.white : Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$score',
            style: TextStyle(
              color: highlighted ? Colors.white : accent,
              fontWeight: FontWeight.w900,
              fontSize: 26,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          headingLevel: 2,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.68),
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _ghostButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return CyraFocusableTap(
      useMaterialInk: true,
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF8E8E93), width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.88), size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _scoreOrb(int score, String label, Color accent) {
    return AppleScoreOrb(
      score: score,
      label: label,
      accent: accent,
      size: 78,
      strokeWidth: 5.5,
    );
  }

  Future<void> _openForgeSheet() async {
    final titleController = TextEditingController();
    String focusArea = 'training_days';
    String windowLabel = '7-day sprint';
    String consistencyRule = 'No two inactive days in a row';
    double target = 4;
    double participants = 3;

    await showCyraModalBottomSheet<void>(
      context: context,
      semanticLabel: 'Forge a challenge'.tr(context),
      isScrollControlled: true,
      backgroundColor: AppTheme.primaryLightGray,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    headingLevel: 2,
                    child: Text(
                      'Forge a challenge'.tr(),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Create a mission with its own target, social pressure, and consistency rule.'
                        .tr(),
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Challenge name',
                      labelStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: focusArea,
                    dropdownColor: const Color(0xFF111827),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Focus area',
                      labelStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'training_days',
                        child: Text('Training rhythm'.tr()),
                      ),
                      DropdownMenuItem(
                        value: 'streak',
                        child: Text('Streak'.tr()),
                      ),
                      DropdownMenuItem(
                        value: 'protein_days',
                        child: Text('Protein days'.tr()),
                      ),
                      DropdownMenuItem(
                        value: 'hydration_liters',
                        child: Text('Hydration liters'.tr()),
                      ),
                      DropdownMenuItem(
                        value: 'habit_completion',
                        child: Text('Habit completion'.tr()),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) {
                        return;
                      }
                      setSheetState(() => focusArea = value);
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Target: {value}'.trWith({'value': target.round()}),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Semantics(
                    label: 'Challenge target',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          v == v.roundToDouble()
                          ? '${v.round()}'
                          : v.toStringAsFixed(1),
                      value: target,
                      min: 2,
                      max: focusArea == 'habit_completion' ? 100 : 14,
                      divisions: focusArea == 'habit_completion' ? 98 : 12,
                      label: '${target.round()}',
                      onChanged: (value) => setSheetState(() => target = value),
                    ),
                  ),
                  Text(
                    'Participants: {count}'.trWith({
                      'count': participants.round(),
                    }),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Semantics(
                    label: 'Challenge participants',
                    child: Slider(
                      semanticFormatterCallback: (double v) =>
                          v == v.roundToDouble()
                          ? '${v.round()}'
                          : v.toStringAsFixed(1),
                      value: participants,
                      min: 2,
                      max: 12,
                      divisions: 10,
                      label: '${participants.round()}',
                      onChanged: (value) =>
                          setSheetState(() => participants = value),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in const <String>[
                        '7-day sprint',
                        '14-day push',
                        'Weekend burst',
                      ])
                        ChoiceChip(
                          label: Text(option),
                          selected: windowLabel == option,
                          onSelected: (_) =>
                              setSheetState(() => windowLabel = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in const <String>[
                        'No two inactive days in a row',
                        'One recovery day max',
                        'Daily touchpoint required',
                      ])
                        ChoiceChip(
                          label: Text(option),
                          selected: consistencyRule == option,
                          onSelected: (_) =>
                              setSheetState(() => consistencyRule = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        final name = titleController.text.trim().isEmpty
                            ? 'Custom challenge'
                            : titleController.text.trim();
                        await _service.createForgeCard(
                          title: name,
                          focusArea: focusArea,
                          target: target.round(),
                          participants: participants.round(),
                          windowLabel: windowLabel,
                          consistencyRule: consistencyRule,
                        );
                        if (!mounted) {
                          return;
                        }
                        navigator.pop();
                        await _load();
                      },
                      child: Text('Launch forged challenge'.tr()),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Color _accentFor(int score) {
    if (score >= 80) {
      return const Color(0xFF22C55E);
    }
    if (score >= 60) {
      return const Color(0xFF38BDF8);
    }
    return const Color(0xFFF59E0B);
  }
}
