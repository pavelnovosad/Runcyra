class FantasyAthleticsTicket {
  const FantasyAthleticsTicket({
    required this.athleteId,
    required this.athleteName,
    required this.rank,
    required this.mark,
    required this.countryCode,
    required this.venue,
    required this.dateLabel,
    required this.points,
    required this.reason,
    required this.isWatchlistCarry,
  });

  final String athleteId;
  final String athleteName;
  final int rank;
  final String mark;
  final String countryCode;
  final String venue;
  final String dateLabel;
  final int points;
  final String reason;
  final bool isWatchlistCarry;
}

class FantasyAthleticsSuggestion {
  const FantasyAthleticsSuggestion({
    required this.athleteId,
    required this.athleteName,
    required this.label,
    required this.reason,
  });

  final String athleteId;
  final String athleteName;
  final String label;
  final String reason;
}

class FantasyAthleticsSnapshot {
  const FantasyAthleticsSnapshot({
    required this.headline,
    required this.summary,
    required this.totalPoints,
    required this.ticketCount,
    required this.availableSlots,
    required this.returnHook,
    required this.nextMove,
    required this.leaderLabel,
    required this.tickets,
    required this.suggestion,
  });

  final String headline;
  final String summary;
  final int totalPoints;
  final int ticketCount;
  final int availableSlots;
  final String returnHook;
  final String nextMove;
  final String leaderLabel;
  final List<FantasyAthleticsTicket> tickets;
  final FantasyAthleticsSuggestion? suggestion;
}
