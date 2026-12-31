import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../localization/app_strings.dart';
import '../models/fantasy_athletics_models.dart';
import '../models/top_list_entry.dart';
import '../services/fantasy_athletics_service.dart';
import '../services/haptic_service.dart';
import '../widgets/cyra/cyra.dart';
import 'athlete_spotlight_screen.dart';

class FantasyAthleticsScreen extends StatefulWidget {
  const FantasyAthleticsScreen({
    super.key,
    required this.entries,
    required this.discipline,
  });

  final List<TopListEntry> entries;
  final String discipline;

  @override
  State<FantasyAthleticsScreen> createState() => _FantasyAthleticsScreenState();
}

class _FantasyAthleticsScreenState extends State<FantasyAthleticsScreen> {
  static const String _followedAthletesKey = 'athletics_followed_athletes_v1';
  static const String _fantasyPicksKey = 'athletics_fantasy_picks_v1';

  final FantasyAthleticsService _fantasyService =
      const FantasyAthleticsService();
  Set<String> _followedAthleteIds = <String>{};
  Set<String> _fantasyPickIds = <String>{};
  bool _isLoadingPrefs = true;

  @override
  void initState() {
    super.initState();
    _restorePreferences();
  }

  Future<void> _restorePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final followed = prefs.getStringList(_followedAthletesKey) ?? <String>[];
    final picks = prefs.getStringList(_fantasyPicksKey) ?? <String>[];
    if (!mounted) {
      return;
    }
    setState(() {
      _followedAthleteIds = followed.toSet();
      _fantasyPickIds = picks.toSet();
      _isLoadingPrefs = false;
    });
  }

  FantasyAthleticsSnapshot get _snapshot => _fantasyService.build(
    entries: widget.entries,
    pickedAthleteIds: _fantasyPickIds,
    followedAthleteIds: _followedAthleteIds,
    discipline: widget.discipline,
  );

  Future<void> _toggleFantasyPick(TopListEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final picks = Set<String>.from(
      prefs.getStringList(_fantasyPicksKey) ?? <String>[],
    );
    final wasPicked = picks.contains(entry.athleteId);
    if (wasPicked) {
      HapticService.light();
      picks.remove(entry.athleteId);
    } else {
      if (picks.length >= FantasyAthleticsService.maxTickets) {
        HapticService.heavy();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Lineup is full. Remove one ticket before adding another athlete.'
                    .tr(context),
              ),
            ),
          );
        }
        return;
      }
      HapticService.selection();
      picks.add(entry.athleteId);
    }
    await prefs.setStringList(_fantasyPicksKey, picks.toList()..sort());
    if (!mounted) {
      return;
    }
    setState(() {
      _fantasyPickIds = picks;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasPicked
              ? 'Removed from lineup'.tr(context)
              : 'Added to lineup'.tr(context),
        ),
      ),
    );
  }

  Future<void> _openAthleteSpotlight(String athleteId) async {
    final entry = widget.entries.cast<TopListEntry?>().firstWhere(
      (item) => item?.athleteId == athleteId,
      orElse: () => null,
    );
    if (entry == null) {
      return;
    }
    await Navigator.of(context).push(
      cyraPageRoute<void>(
        routeName: '/athlete_spotlight_screen',
        title: 'Athlete Spotlight',
        builder: (context) => AthleteSpotlightScreen(entry: entry),
      ),
    );
    await _restorePreferences();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Scaffold(
      backgroundColor: AppTheme.shellBackground,
      body: SafeArea(
        child: _isLoadingPrefs
            ? Center(
                child: Semantics(
                  liveRegion: true,
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Loading'.tr(),
                  ),
                ),
              )
            : ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: <Widget>[
                  _buildTopBar(context),
                  const SizedBox(height: 16),
                  _buildHero(snapshot),
                  const SizedBox(height: 18),
                  _buildSuggestion(snapshot),
                  const SizedBox(height: 18),
                  _buildTickets(snapshot),
                ],
              ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Row(
      children: <Widget>[
        CyraFocusableTap(
          useMaterialInk: true,
          onTap: () {
            HapticService.selection();
            Navigator.of(context).pop();
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.shellSurface.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
                width: 1.0,
              ),
              boxShadow: AppElevation.shadows(CyraElevation.e1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.arrow_back_rounded,
                  size: 18,
                  color: AppTheme.shellText,
                ),
                const SizedBox(width: 6),
                Text(
                  'Back'.tr(),
                  style: const TextStyle(
                    color: AppTheme.shellText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        Semantics(
          header: true,
          headingLevel: 1,
          child: Text(
            'Fantasy Athletics'.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Spacer(),
        CyraBadge(
          label: widget.discipline.toUpperCase(),
          accent: AppTheme.goldAccent,
          variant: CyraBadgeVariant.glow,
        ),
      ],
    );
  }

  Widget _buildHero(FantasyAthleticsSnapshot snapshot) {
    return CyraCard(
      elevation: CyraElevation.e2,
      glow: AppTheme.goldAccent.withValues(alpha: 0.16),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            snapshot.headline.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 26,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.summary.tr(),
            style: TextStyle(
              color: AppTheme.shellText.withValues(alpha: 0.74),
              height: 1.42,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _metric(
                title: 'Fantasy pts',
                value: '${snapshot.totalPoints}',
                detail: 'Current board score',
                accent: AppTheme.goldAccent,
              ),
              _metric(
                title: 'Tickets',
                value:
                    '${snapshot.ticketCount}/${FantasyAthleticsService.maxTickets}',
                detail: '${snapshot.availableSlots} slot(s) open',
                accent: AppTheme.cyanAccent,
              ),
              _metric(
                title: 'Leader',
                value: snapshot.leaderLabel,
                detail: 'Current anchor pick',
                accent: AppTheme.purpleAccent,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            snapshot.returnHook.tr(),
            style: const TextStyle(
              color: AppTheme.shellText,
              fontWeight: FontWeight.w700,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            snapshot.nextMove.tr(),
            style: const TextStyle(color: AppTheme.shellMuted, height: 1.38),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestion(FantasyAthleticsSnapshot snapshot) {
    final suggestion = snapshot.suggestion;
    if (suggestion == null) {
      return const SizedBox.shrink();
    }
    return CyraCard(
      elevation: CyraElevation.e1,
      glow: AppTheme.goldAccent.withValues(alpha: 0.12),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CyraBadge(
            label: 'FEATURED TICKET'.tr(context),
            accent: AppTheme.goldAccent,
            variant: CyraBadgeVariant.glow,
          ),
          const SizedBox(height: 10),
          Text(
            '${suggestion.label} • ${suggestion.athleteName}',
            style: const TextStyle(
              color: AppTheme.shellText,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            suggestion.reason,
            style: TextStyle(
              color: AppTheme.shellText.withValues(alpha: 0.76),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          CyraButton(
            onPressed: () {
              final entry = widget.entries.firstWhere(
                (item) => item.athleteId == suggestion.athleteId,
                orElse: () => widget.entries.first,
              );
              _toggleFantasyPick(entry);
            },
            icon: Icons.add_circle_outline_rounded,
            label: 'Draft suggested ticket'.tr(),
            variant: CyraButtonVariant.primary,
            accent: AppTheme.goldAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildTickets(FantasyAthleticsSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        CyraSectionHeader(
          title: 'TICKET BOARD'.tr(),
          subtitle: '{count} ACTIVE FANTASY PICKS'.trWith({
            'count': '${snapshot.tickets.length}',
          }),
          accent: AppTheme.goldAccent,
        ),
        const SizedBox(height: 8),
        Text(
          'Drafting should feel like a return-worthy game loop, not just a tiny control buried inside athletics.'
              .tr(),
          style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
        ),
        const SizedBox(height: 12),
        if (snapshot.tickets.isEmpty)
          CyraCard(
            elevation: CyraElevation.e1,
            padding: const EdgeInsets.all(18),
            child: Text(
              'No fantasy tickets drafted yet. Start with one leader and one watchlist-backed athlete so the board has both safety and tension.'
                  .tr(),
              style: const TextStyle(color: AppTheme.shellMuted, height: 1.4),
            ),
          ),
        ...snapshot.tickets.map(_ticketCard),
      ],
    );
  }

  Widget _ticketCard(FantasyAthleticsTicket ticket) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CyraCard(
        elevation: CyraElevation.e1,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${ticket.athleteName} • #${ticket.rank}',
                    style: const TextStyle(
                      color: AppTheme.shellText,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                CyraBadge(
                  label: '${ticket.points} PTS',
                  accent: AppTheme.goldAccent,
                  variant: CyraBadgeVariant.solid,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${ticket.mark} • ${ticket.countryCode} • ${ticket.venue} • ${ticket.dateLabel}',
              style: const TextStyle(color: AppTheme.shellMuted, height: 1.35),
            ),
            const SizedBox(height: 10),
            Text(
              ticket.reason,
              style: TextStyle(
                color: AppTheme.shellText.withValues(alpha: 0.8),
                height: 1.4,
              ),
            ),
            if (ticket.isWatchlistCarry) ...<Widget>[
              const SizedBox(height: 10),
              CyraBadge(
                label: 'FOLLOWED ATHLETE'.tr(context),
                accent: AppTheme.orangeAccent,
                variant: CyraBadgeVariant.subtle,
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: CyraButton(
                    onPressed: () => _openAthleteSpotlight(ticket.athleteId),
                    icon: Icons.person_search_rounded,
                    label: 'Open athlete'.tr(),
                    variant: CyraButtonVariant.primary,
                    accent: AppTheme.cyanAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: CyraButton(
                    onPressed: () {
                      final entry = widget.entries.firstWhere(
                        (item) => item.athleteId == ticket.athleteId,
                        orElse: () => widget.entries.first,
                      );
                      _toggleFantasyPick(entry);
                    },
                    icon: Icons.remove_circle_outline_rounded,
                    label: 'Remove'.tr(),
                    semanticLabel: 'Remove {name}'.trWith({
                      'name': ticket.athleteName,
                    }),
                    variant: CyraButtonVariant.ghost,
                    accent: AppTheme.danger,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required String detail,
    required Color accent,
  }) {
    return CyraCard(
      elevation: CyraElevation.e1,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(value, style: AppType.metricLarge(color: accent)),
            const SizedBox(height: 4),
            Text(
              title.toUpperCase(),
              style: AppType.eyebrow(color: AppTheme.shellMuted),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              style: TextStyle(
                color: AppTheme.shellText.withValues(alpha: 0.65),
                fontSize: 11.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
