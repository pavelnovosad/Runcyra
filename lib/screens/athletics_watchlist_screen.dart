import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../localization/app_strings.dart';
import '../models/top_list_entry.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';

class AthleticsWatchlistScreen extends StatelessWidget {
  const AthleticsWatchlistScreen({
    super.key,
    required this.entries,
    required this.discipline,
    required this.trackedVenuesCount,
    required this.onOpenAthlete,
    required this.onOpenEventHub,
    required this.onOpenFantasy,
    required this.onToggleFollow,
  });

  final List<TopListEntry> entries;
  final String discipline;
  final int trackedVenuesCount;
  final ValueChanged<TopListEntry> onOpenAthlete;
  final VoidCallback onOpenEventHub;
  final VoidCallback onOpenFantasy;
  final ValueChanged<TopListEntry> onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final bestTracked = entries.first;
    final freshestTracked = List<TopListEntry>.from(entries)
      ..sort((a, b) => b.date.compareTo(a.date));

    return CyraScaffold(
      routeTitle: 'Athletics Watchlist',
      variant: AppBackgroundVariant.athletics,
      hueShift: 0.33,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Athletics Watchlist'.tr(),
            eyebrow:
                '${discipline.toUpperCase()} • ${entries.length} ATHLETES TRACKED',
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _Hero(
                  trackedCount: entries.length,
                  discipline: discipline,
                  bestRank: bestTracked.rank,
                  freshestDate: freshestTracked.first.date,
                  trackedVenuesCount: trackedVenuesCount,
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: CyraButton(
                        onPressed: onOpenEventHub,
                        icon: Icons.radar_rounded,
                        label: 'Event Hub'.tr(),
                        variant: CyraButtonVariant.primary,
                        accent: AppTheme.cyanAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CyraButton(
                        onPressed: onOpenFantasy,
                        icon: Icons.emoji_events_rounded,
                        label: 'Fantasy'.tr(),
                        variant: CyraButtonVariant.ghost,
                        accent: AppTheme.goldAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                CyraSectionHeader(
                  title: 'WATCHLIST ROSTER'.tr(),
                  subtitle: '${entries.length} ATHLETES TRACKED'.tr(),
                  accent: AppTheme.purpleAccent,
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
                  child: _WatchlistEntryCard(
                    entry: entry,
                    onOpenAthlete: onOpenAthlete,
                    onToggleFollow: onToggleFollow,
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
    required this.trackedCount,
    required this.discipline,
    required this.bestRank,
    required this.freshestDate,
    required this.trackedVenuesCount,
  });

  final int trackedCount;
  final String discipline;
  final int bestRank;
  final DateTime freshestDate;
  final int trackedVenuesCount;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.purpleAccent.withValues(alpha: 0.16),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraBadge(
            label:
                '{n} tracked athlete|{n} tracked athletes|{n} tracked athletes'
                    .trPlural(trackedCount)
                    .toUpperCase(),
            accent: AppTheme.purpleAccent,
            variant: CyraBadgeVariant.glow,
          ),
          const SizedBox(height: 12),
          Text(
            'This is where athletics stops being generic and starts feeling like your own return loop.'
                .tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'The watchlist should show the strongest and freshest signals from the names you already care about, not ask you to rediscover them in the full rankings every time.'
                .tr(),
            style: TextStyle(
              color: AppTheme.shellText.withValues(alpha: 0.76),
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(label: 'discipline', value: discipline),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(label: 'best rank', value: '#$bestRank'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: 'freshest',
                  value: DateFormat('d MMM').format(freshestDate),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(label: 'venues', value: '$trackedVenuesCount'),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.shellSurface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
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

class _WatchlistEntryCard extends StatelessWidget {
  const _WatchlistEntryCard({
    required this.entry,
    required this.onOpenAthlete,
    required this.onToggleFollow,
  });

  final TopListEntry entry;
  final ValueChanged<TopListEntry> onOpenAthlete;
  final ValueChanged<TopListEntry> onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final rankAccent = entry.rank == 1
        ? AppTheme.goldAccent
        : entry.rank == 2
        ? const Color(0xFFE2E8F0)
        : entry.rank == 3
        ? const Color(0xFFCD7F32)
        : AppTheme.cyanAccent;

    return CyraCard(
      elevation: CyraElevation.e1,
      onTap: () => onOpenAthlete(entry),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: [
                        CyraBadge(
                          label: '#${entry.rank}',
                          accent: rankAccent,
                          variant: entry.rank <= 3
                              ? CyraBadgeVariant.glow
                              : CyraBadgeVariant.solid,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.athleteName,
                            style: const TextStyle(
                              color: AppTheme.shellText,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${entry.mark} • ${entry.countryCode} • ${entry.venue}',
                      style: TextStyle(
                        color: AppTheme.shellText.withValues(alpha: 0.72),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              CyraBadge(
                label: DateFormat('d MMM').format(entry.date),
                accent: AppTheme.shellMuted,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            entry.rank <= 3
                ? 'This athlete is currently carrying a podium-level signal in your watchlist.'
                      .tr()
                : 'This athlete stays in your field of view even when they are not leading the list, which is what makes the athletics layer feel personal.'
                      .tr(),
            style: const TextStyle(
              color: AppTheme.shellMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: CyraButton(
                  onPressed: () => onOpenAthlete(entry),
                  icon: Icons.open_in_new_rounded,
                  label: 'Open athlete'.tr(),
                  variant: CyraButtonVariant.primary,
                  accent: AppTheme.cyanAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CyraButton(
                  onPressed: () => onToggleFollow(entry),
                  icon: Icons.favorite_border_rounded,
                  label: 'Unfollow'.tr(),
                  variant: CyraButtonVariant.ghost,
                  accent: AppTheme.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
