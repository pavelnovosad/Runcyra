import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../localization/app_strings.dart';
import '../models/top_list_entry.dart';
import '../services/haptic_service.dart';
import '../widgets/app_cinematic_background.dart';
import '../widgets/cyra/cyra.dart';
import '../widgets/effects/glow_effect.dart';

class MeetRadarScreen extends StatelessWidget {
  const MeetRadarScreen({
    super.key,
    required this.entries,
    required this.onOpenAthlete,
    required this.onOpenEventHub,
  });

  final List<TopListEntry> entries;
  final ValueChanged<TopListEntry> onOpenAthlete;
  final VoidCallback onOpenEventHub;

  @override
  Widget build(BuildContext context) {
    final sortedByDate = List<TopListEntry>.from(entries)
      ..sort((a, b) => b.date.compareTo(a.date));
    final freshest = sortedByDate.first;
    final latestVenueEntries = sortedByDate
        .where((entry) => entry.venue == freshest.venue)
        .take(6)
        .toList(growable: false);
    final countryLeaders = <String, int>{};
    for (final entry in entries.take(16)) {
      countryLeaders.update(
        entry.countryCode,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
    }
    final hottestCountry = countryLeaders.entries.isEmpty
        ? null
        : (countryLeaders.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value)))
              .first;

    return CyraScaffold(
      routeTitle: 'Meet Radar',
      variant: AppBackgroundVariant.race,
      hueShift: 0.5,
      body: CustomScrollView(
        physics: AppMotion.bouncingScroll,
        slivers: [
          CyraSliverNavigationBar(
            largeTitle: 'Meet Radar'.tr(),
            eyebrow: 'LIVE ATHLETICS TRACKER',
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _Hero(
                  freshestVenue: freshest.venue.isEmpty
                      ? 'Unknown'.tr()
                      : freshest.venue,
                  latestMark: DateFormat('d MMM').format(freshest.date),
                  hottestCountry: hottestCountry?.key ?? '--',
                ),
                const SizedBox(height: 18),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.builder(
              itemCount: latestVenueEntries.length,
              itemBuilder: (context, index) {
                final entry = latestVenueEntries[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MeetEntryCard(
                    entry: entry,
                    onOpenAthlete: onOpenAthlete,
                  ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              child: CyraButton(
                onPressed: () {
                  HapticService.selection();
                  onOpenEventHub();
                },
                icon: Icons.radar_rounded,
                label: 'Open Event Hub'.tr(),
                variant: CyraButtonVariant.primary,
                accent: const Color(0xFF38BDF8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.freshestVenue,
    required this.latestMark,
    required this.hottestCountry,
  });

  final String freshestVenue;
  final String latestMark;
  final String hottestCountry;

  @override
  Widget build(BuildContext context) {
    return GlowingBorder(
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              AppTheme.shellText,
              Color(0xFF1D4ED8),
              Color(0xFF111827),
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'This is the editorial layer behind the list.'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Meet Radar turns raw leaderboard rows into a quick venue briefing so the athletics tab feels alive, recent, and worth reopening.'
                  .tr(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.76),
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Metric(label: 'fresh venue', value: freshestVenue),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Metric(label: 'latest mark', value: latestMark),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Metric(label: 'hot country', value: hottestCountry),
                ),
              ],
            ),
          ],
        ),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.tr(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontFeatures: [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MeetEntryCard extends StatelessWidget {
  const _MeetEntryCard({required this.entry, required this.onOpenAthlete});

  final TopListEntry entry;
  final ValueChanged<TopListEntry> onOpenAthlete;

  @override
  Widget build(BuildContext context) {
    return CyraCard(
      elevation: CyraElevation.e1,
      radius: 20,
      padding: const EdgeInsets.all(18),
      onTap: () {
        HapticService.selection();
        onOpenAthlete(entry);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.athleteName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.35),
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${entry.mark} • ${entry.countryCode} • ${DateFormat('d MMM').format(entry.date)}',
            style: TextStyle(
              color: const Color(0xFF38BDF8),
              fontWeight: FontWeight.w700,
              fontSize: 14,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            entry.rank == 1
                ? 'This is the freshest winning mark in the current filtered world.'
                      .tr()
                : 'Fresh venue signal from {venue} keeps this list feeling alive instead of static.'
                      .trWith({'venue': entry.venue}),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}
