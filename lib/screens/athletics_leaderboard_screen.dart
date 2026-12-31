import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../localization/app_strings.dart';
import '../models/top_list_entry.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/leaderboard/athletics_leaderboard_card.dart';

class AthleticsLeaderboardScreen extends StatelessWidget {
  const AthleticsLeaderboardScreen({
    super.key,
    required this.entries,
    required this.discipline,
    required this.gender,
    required this.environment,
    required this.year,
    required this.followedAthleteIds,
    required this.fantasyPickIds,
    required this.onOpenAthlete,
    required this.onToggleFollow,
    required this.onToggleFantasy,
    required this.onOpenWatchlist,
    required this.onOpenMeetRadar,
  });

  final List<TopListEntry> entries;
  final String discipline;
  final String gender;
  final String environment;
  final String year;
  final Set<String> followedAthleteIds;
  final Set<String> fantasyPickIds;
  final ValueChanged<TopListEntry> onOpenAthlete;
  final ValueChanged<TopListEntry> onToggleFollow;
  final ValueChanged<TopListEntry> onToggleFantasy;
  final VoidCallback onOpenWatchlist;
  final VoidCallback onOpenMeetRadar;

  @override
  Widget build(BuildContext context) {
    final leader = entries.first;
    final podium = entries.take(3).toList(growable: false);
    final uniqueCountries = entries.map((entry) => entry.countryCode).toSet();

    return CyraScaffold(
      routeTitle: 'Athletics Leaderboard',
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Athletics Leaderboard'.tr(),
            eyebrow:
                '${gender.toUpperCase()} • ${discipline.toUpperCase()} • $year',
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _Hero(
                  leader: leader,
                  discipline: discipline,
                  gender: gender,
                  environment: environment,
                  year: year,
                  entriesCount: entries.length,
                  countriesCount: uniqueCountries.length,
                ),
                const SizedBox(height: 24),
                CyraSectionHeader(
                  title: 'PODIUM CONTENDERS'.tr(),
                  subtitle: 'CURRENT WORLD TOP 3'.tr(),
                  accent: AppTheme.goldAccent,
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 360 ||
                        MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < podium.length; i++) ...[
                            if (i > 0) const SizedBox(height: 12),
                            AthleticsLeaderboardPodiumCard(
                              entry: podium[i],
                              width: null,
                              isFollowed: followedAthleteIds.contains(
                                podium[i].athleteId,
                              ),
                              onTap: () => onOpenAthlete(podium[i]),
                            ),
                          ],
                        ],
                      );
                    }
                    return SizedBox(
                      height: 172,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: podium.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final entry = podium[index];
                          return AthleticsLeaderboardPodiumCard(
                            entry: entry,
                            isFollowed: followedAthleteIds.contains(
                              entry.athleteId,
                            ),
                            onTap: () => onOpenAthlete(entry),
                          );
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CyraButton(
                        onPressed: onOpenMeetRadar,
                        icon: Icons.radar_rounded,
                        label: 'Meet Radar'.tr(),
                        variant: CyraButtonVariant.primary,
                        accent: AppTheme.cyanAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CyraButton(
                        onPressed: onOpenWatchlist,
                        icon: Icons.groups_rounded,
                        label: 'Watchlist'.tr(),
                        variant: CyraButtonVariant.ghost,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                CyraSectionHeader(
                  title: 'RANKED DIVISION'.tr(),
                  subtitle: '{count} ATHLETES COMPETING'.trWith({
                    'count': '${entries.length}',
                  }),
                  accent: AppTheme.cyanAccent,
                ),
                const SizedBox(height: 12),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AthleticsLeaderboardEntryCard(
                    entry: entry,
                    isFollowed: followedAthleteIds.contains(entry.athleteId),
                    isFantasyPicked: fantasyPickIds.contains(entry.athleteId),
                    onOpenAthlete: () => onOpenAthlete(entry),
                    onToggleFollow: () => onToggleFollow(entry),
                    onToggleFantasy: () => onToggleFantasy(entry),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.leader,
    required this.discipline,
    required this.gender,
    required this.environment,
    required this.year,
    required this.entriesCount,
    required this.countriesCount,
  });

  final TopListEntry leader;
  final String discipline;
  final String gender;
  final String environment;
  final String year;
  final int entriesCount;
  final int countriesCount;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.goldAccent.withValues(alpha: 0.16),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              CyraBadge(
                label: '${gender.toUpperCase()} ${discipline.toUpperCase()}',
                accent: AppTheme.goldAccent,
                variant: CyraBadgeVariant.glow,
              ),
              CyraBadge(
                label: environment.toUpperCase(),
                accent: AppTheme.cyanAccent,
                variant: CyraBadgeVariant.subtle,
              ),
              CyraBadge(
                label: year,
                accent: AppTheme.shellMuted,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'This is the main athletics destination.'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '{athlete} owns the current spotlight lead with {mark} from {venue}. Reopening this board should feel like checking a live athletics cover, not a static table.'
                .trWith(<String, Object?>{
                  'athlete': leader.athleteName,
                  'mark': leader.mark,
                  'venue': leader.venue,
                }),
            style: TextStyle(
              color: AppTheme.shellText.withValues(alpha: 0.78),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(label: 'entries', value: '$entriesCount'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(label: 'countries', value: '$countriesCount'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Metric(
                  label: 'latest mark',
                  value: DateFormat('d MMM').format(leader.date),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr().toUpperCase(),
            style: AppType.eyebrow(color: AppTheme.shellMuted),
          ),
          const SizedBox(height: 4),
          Text(
            value.tr(),
            style: AppType.metricMedium(
              color: AppTheme.shellText,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}
