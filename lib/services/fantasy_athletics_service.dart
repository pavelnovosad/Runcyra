import 'package:intl/intl.dart';

import '../models/fantasy_athletics_models.dart';
import '../models/top_list_entry.dart';

class FantasyAthleticsService {
  const FantasyAthleticsService();

  static const int maxTickets = 3;

  FantasyAthleticsSnapshot build({
    required List<TopListEntry> entries,
    required Set<String> pickedAthleteIds,
    required Set<String> followedAthleteIds,
    required String discipline,
  }) {
    if (entries.isEmpty) {
      return const FantasyAthleticsSnapshot(
        headline: 'Fantasy Athletics',
        summary:
            'Load a ranking first so the fantasy layer has real results to draft from.',
        totalPoints: 0,
        ticketCount: 0,
        availableSlots: maxTickets,
        returnHook: 'No live tickets yet.',
        nextMove: 'Sync a discipline leaderboard to unlock picks.',
        leaderLabel: '--',
        tickets: <FantasyAthleticsTicket>[],
        suggestion: null,
      );
    }

    final pickedEntries =
        entries
            .where((entry) => pickedAthleteIds.contains(entry.athleteId))
            .toList(growable: false)
          ..sort((a, b) {
            final rankCompare = a.rank.compareTo(b.rank);
            if (rankCompare != 0) return rankCompare;
            return b.date.compareTo(a.date);
          });

    final tickets = pickedEntries
        .take(maxTickets)
        .map(
          (entry) => FantasyAthleticsTicket(
            athleteId: entry.athleteId,
            athleteName: entry.athleteName,
            rank: entry.rank,
            mark: entry.mark,
            countryCode: entry.countryCode,
            venue: entry.venue,
            dateLabel: DateFormat('d MMM').format(entry.date),
            points: _pointsFor(
              entry: entry,
              followedAthleteIds: followedAthleteIds,
            ),
            reason: _reasonFor(
              entry: entry,
              followedAthleteIds: followedAthleteIds,
            ),
            isWatchlistCarry: followedAthleteIds.contains(entry.athleteId),
          ),
        )
        .toList(growable: false);

    final totalPoints = tickets.fold<int>(
      0,
      (sum, ticket) => sum + ticket.points,
    );
    final availableSlots = (maxTickets - tickets.length).clamp(0, maxTickets);
    final leader = tickets.isNotEmpty ? tickets.first : null;

    final suggestionEntry = entries.firstWhere(
      (entry) => !pickedAthleteIds.contains(entry.athleteId),
      orElse: () => entries.first,
    );
    final suggestion =
        pickedAthleteIds.length >= maxTickets ||
            pickedAthleteIds.contains(suggestionEntry.athleteId)
        ? null
        : FantasyAthleticsSuggestion(
            athleteId: suggestionEntry.athleteId,
            athleteName: suggestionEntry.athleteName,
            label: suggestionEntry.rank == 1 ? 'Chalk leader' : 'Fresh upside',
            reason: suggestionEntry.rank == 1
                ? 'The current #1 is the cleanest fantasy anchor in $discipline if you still have an open slot.'
                : 'Fresh results in ${suggestionEntry.venue} make this a live upside ticket instead of a stale name pick.',
          );

    final summary = tickets.isEmpty
        ? 'Pick up to $maxTickets athletes from the current leaderboard and turn live results into a return-worthy points lane.'
        : '$discipline fantasy is now live with ${tickets.length} ticket${tickets.length == 1 ? '' : 's'} worth $totalPoints points based on current rank, freshness, and watchlist carry.';

    return FantasyAthleticsSnapshot(
      headline: 'Fantasy Athletics',
      summary: summary,
      totalPoints: totalPoints,
      ticketCount: tickets.length,
      availableSlots: availableSlots,
      returnHook: tickets.isEmpty
          ? 'No live fantasy pressure yet.'
          : leader == null
          ? 'Your tickets are live.'
          : '${leader.athleteName} is leading your board with ${leader.points} pts.',
      nextMove: tickets.isEmpty
          ? 'Start with one leader and one personal watchlist pick so the board has both safety and tension.'
          : availableSlots > 0
          ? 'One slot is still open. Add a contrarian or watchlist-backed ticket before the next refresh.'
          : 'Your card is full. The next move is to check whether a fresh venue or tracked athlete should replace the weakest ticket.',
      leaderLabel: leader == null
          ? '--'
          : '${leader.athleteName} • ${leader.points} pts',
      tickets: tickets,
      suggestion: suggestion,
    );
  }

  int _pointsFor({
    required TopListEntry entry,
    required Set<String> followedAthleteIds,
  }) {
    final freshnessDays = DateTime.now().difference(entry.date).inDays;
    final freshnessBonus = freshnessDays <= 3
        ? 18
        : freshnessDays <= 10
        ? 10
        : 4;
    final watchlistBonus = followedAthleteIds.contains(entry.athleteId) ? 8 : 0;
    final rankBase = switch (entry.rank) {
      1 => 64,
      2 => 54,
      3 => 46,
      4 => 38,
      5 => 32,
      _ => (30 - ((entry.rank - 5) * 2)).clamp(8, 28),
    };
    return rankBase + freshnessBonus + watchlistBonus;
  }

  String _reasonFor({
    required TopListEntry entry,
    required Set<String> followedAthleteIds,
  }) {
    if (followedAthleteIds.contains(entry.athleteId) && entry.rank <= 3) {
      return 'Watchlist carry plus podium rank makes this your most personal high-value ticket.';
    }
    if (entry.rank == 1) {
      return 'Current world lead keeps this ticket stable even if you are drafting the obvious favorite.';
    }
    if (entry.rank <= 3) {
      return 'Podium-level form keeps this pick live without needing a fantasy-only narrative.';
    }
    return 'Fresh placement gives this ticket enough upside to matter if the leaderboard keeps moving.';
  }
}
