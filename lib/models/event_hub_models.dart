class EventHubEventCard {
  const EventHubEventCard({
    required this.venue,
    required this.latestDateLabel,
    required this.athleteId,
    required this.headlineAthlete,
    required this.markLabel,
    required this.countryCode,
    required this.reason,
    required this.isTracked,
    required this.isFollowed,
    required this.resultsLabel,
    required this.signalLabel,
    required this.returnWindowLabel,
    required this.nextActionLine,
  });

  final String venue;
  final String latestDateLabel;
  final String athleteId;
  final String headlineAthlete;
  final String markLabel;
  final String countryCode;
  final String reason;
  final bool isTracked;
  final bool isFollowed;
  final String resultsLabel;
  final String signalLabel;
  final String returnWindowLabel;
  final String nextActionLine;
}

class EventHubRaceRunway {
  const EventHubRaceRunway({
    required this.title,
    required this.countdownLabel,
    required this.surfaceLabel,
    required this.summary,
    required this.fuelCue,
    required this.executionCue,
    required this.checklist,
  });

  final String title;
  final String countdownLabel;
  final String surfaceLabel;
  final String summary;
  final String fuelCue;
  final String executionCue;
  final List<String> checklist;
}

class EventHubSnapshot {
  const EventHubSnapshot({
    required this.headline,
    required this.summary,
    required this.alertHeadline,
    required this.trackedCount,
    required this.watchlistCarryCount,
    required this.featuredVenue,
    required this.raceRunwayCount,
    required this.liveResultCount,
    required this.nextCheckLabel,
    required this.events,
    required this.raceRunway,
  });

  final String headline;
  final String summary;
  final String alertHeadline;
  final int trackedCount;
  final int watchlistCarryCount;
  final String featuredVenue;
  final int raceRunwayCount;
  final int liveResultCount;
  final String nextCheckLabel;
  final List<EventHubEventCard> events;
  final EventHubRaceRunway? raceRunway;
}
