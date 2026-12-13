import 'package:intl/intl.dart';

import '../models/event_hub_models.dart';
import '../models/top_list_entry.dart';
import '../models/training_session.dart';

class EventHubService {
  const EventHubService();

  EventHubSnapshot build({
    required List<TopListEntry> entries,
    required Set<String> followedAthleteIds,
    required Set<String> trackedVenues,
    required String discipline,
    List<TrainingSession> scheduledSessions = const <TrainingSession>[],
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final futureRaces =
        scheduledSessions
            .where(
              (session) => session.isRace && !session.dateTime.isBefore(clock),
            )
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final raceRunway = futureRaces.isEmpty
        ? null
        : _buildRaceRunway(
            race: futureRaces.first,
            now: clock,
            discipline: discipline,
          );

    if (entries.isEmpty) {
      return EventHubSnapshot(
        headline: 'Event hub is waiting for meet data.',
        summary:
            'Sync a ranking first so the athletics layer has real venue signals to watch.',
        alertHeadline: 'No meet alerts yet.',
        trackedCount: 0,
        watchlistCarryCount: 0,
        featuredVenue: '--',
        raceRunwayCount: futureRaces.length,
        liveResultCount: 0,
        nextCheckLabel: raceRunway?.countdownLabel ?? '--',
        events: <EventHubEventCard>[],
        raceRunway: raceRunway,
      );
    }

    final groups = <String, List<TopListEntry>>{};
    for (final entry in entries) {
      final key = entry.venue.trim().isEmpty
          ? 'Unknown venue'
          : entry.venue.trim();
      groups.putIfAbsent(key, () => <TopListEntry>[]).add(entry);
    }

    final groupedCards =
        groups.entries
            .map((group) {
              final venueEntries = List<TopListEntry>.from(group.value)
                ..sort((a, b) => b.date.compareTo(a.date));
              final freshest = venueEntries.first;
              final watchlistHits = venueEntries
                  .where(
                    (entry) => followedAthleteIds.contains(entry.athleteId),
                  )
                  .length;
              final winnerCount = venueEntries
                  .where((entry) => entry.rank == 1)
                  .length;
              final tracked =
                  trackedVenues.contains(group.key) || watchlistHits > 0;
              final freshnessDays = _freshnessDays(clock, freshest.date);
              final signalLabel = _signalLabel(freshnessDays, tracked: tracked);
              final returnWindowLabel = _returnWindowLabel(
                freshnessDays,
                tracked: tracked,
                watchlistHits: watchlistHits,
              );

              return (
                freshestDate: freshest.date,
                freshnessDays: freshnessDays,
                card: EventHubEventCard(
                  venue: group.key,
                  latestDateLabel: DateFormat('d MMM').format(freshest.date),
                  athleteId: freshest.athleteId,
                  headlineAthlete: freshest.athleteName,
                  markLabel: freshest.mark,
                  countryCode: freshest.countryCode,
                  reason: watchlistHits > 0
                      ? '$watchlistHits watchlist signal${watchlistHits == 1 ? '' : 's'} are live here, so this venue can pull you back without generic browsing.'
                      : winnerCount > 1
                      ? '$winnerCount winning marks clustered here make this a stronger event signal than a one-off result.'
                      : 'Fresh marks in $discipline keep this venue relevant for the current filter.',
                  isTracked: tracked,
                  isFollowed: followedAthleteIds.contains(freshest.athleteId),
                  resultsLabel: watchlistHits > 0
                      ? 'Watchlist-linked results'
                      : 'Fresh results',
                  signalLabel: signalLabel,
                  returnWindowLabel: returnWindowLabel,
                  nextActionLine: _nextActionLine(
                    discipline: discipline,
                    freshnessDays: freshnessDays,
                    tracked: tracked,
                    watchlistHits: watchlistHits,
                    venue: group.key,
                  ),
                ),
              );
            })
            .toList(growable: false)
          ..sort((a, b) {
            if (a.card.isTracked != b.card.isTracked) {
              return a.card.isTracked ? -1 : 1;
            }
            if (a.freshnessDays != b.freshnessDays) {
              return a.freshnessDays.compareTo(b.freshnessDays);
            }
            return b.freshestDate.compareTo(a.freshestDate);
          });
    final cards = groupedCards.map((item) => item.card).toList(growable: false);

    final trackedCount = cards.where((card) => card.isTracked).length;
    final watchlistCarryCount = cards
        .where((card) => card.resultsLabel == 'Watchlist-linked results')
        .length;
    final liveResultCount = groupedCards
        .where((item) => item.freshnessDays <= 1)
        .length;
    final featuredVenue = cards.first.venue;

    final alertHeadline = _alertHeadline(
      trackedCount: trackedCount,
      watchlistCarryCount: watchlistCarryCount,
      liveResultCount: liveResultCount,
      raceRunwayCount: futureRaces.length,
      raceRunway: raceRunway,
    );

    return EventHubSnapshot(
      headline: 'Event Hub',
      summary:
          'Turn rankings into return-worthy meet memory: tracked venues, watchlist-linked result signals, and a clearer reason to come back than random scrolling.',
      alertHeadline: alertHeadline,
      trackedCount: trackedCount,
      watchlistCarryCount: watchlistCarryCount,
      featuredVenue: featuredVenue,
      raceRunwayCount: futureRaces.length,
      liveResultCount: liveResultCount,
      nextCheckLabel:
          raceRunway?.countdownLabel ??
          (liveResultCount > 0
              ? 'Tonight'
              : trackedCount > 0
              ? 'This week'
              : '--'),
      events: cards.take(4).toList(growable: false),
      raceRunway: raceRunway,
    );
  }

  EventHubRaceRunway _buildRaceRunway({
    required TrainingSession race,
    required DateTime now,
    required String discipline,
  }) {
    final days = race.dateTime.difference(now).inDays;
    final countdownLabel = _countdownLabel(days);
    final title = race.resolvedTrainingTag ?? race.displayTitle;
    final isToday = !_isAfterDay(race.dateTime, now);
    final surfaceLabel = race.distance > 0
        ? '${race.distance.toStringAsFixed(race.distance >= 10 ? 0 : 1)} km race signal'
        : '${race.activityType.displayName} race lane';
    final summary = isToday
        ? 'Race execution is live now, so the event hub should collapse into a simple runway: protect calm, fuel early enough, and stop browsing for extra certainty.'
        : days <= 3
        ? '$title is close enough that freshness matters more than extra proving. Keep the event layer focused on readiness, kit, and execution.'
        : '$title is the next real checkpoint. Use the event hub to hold one clear runway instead of scattering attention across random meets.';
    final fuelCue = days <= 1
        ? 'Fuel cue: protect carbs, hydration, and gut simplicity before the start window.'
        : days <= 3
        ? 'Fuel cue: lock the carb and hydration approach now so race week does not become guesswork.'
        : 'Fuel cue: decide the pre-race carb, fluid, and post-race recovery touch before the week gets noisy.';
    final executionCue = race.activityType.isRunningLike
        ? 'Execution cue: open controlled, stay patient through the middle, and only spend what the plan can support.'
        : 'Execution cue: keep the first phase calm enough that the real effort can happen late, not in the opening surge.';

    return EventHubRaceRunway(
      title: title,
      countdownLabel: countdownLabel,
      surfaceLabel: '$surfaceLabel • $discipline',
      summary: summary,
      fuelCue: fuelCue,
      executionCue: executionCue,
      checklist: <String>[
        isToday
            ? 'Check warm-up and kit once'
            : 'Review kit and start logistics',
        days <= 1
            ? 'Protect hydration and easy carbs'
            : 'Keep the next recovery night clean',
        isToday
            ? 'Use one mental cue, not ten'
            : 'Choose the one execution cue to carry in',
      ],
    );
  }

  String _alertHeadline({
    required int trackedCount,
    required int watchlistCarryCount,
    required int liveResultCount,
    required int raceRunwayCount,
    required EventHubRaceRunway? raceRunway,
  }) {
    if (trackedCount == 0 && raceRunway == null) {
      return 'Track one venue or follow one athlete to create event-return alerts.';
    }
    final trackedLine = trackedCount == 0
        ? 'No tracked meet lanes yet'
        : '$trackedCount tracked meet lane${trackedCount == 1 ? '' : 's'} are active with $watchlistCarryCount watchlist-linked result signal${watchlistCarryCount == 1 ? '' : 's'}.';
    final resultLine = liveResultCount > 0
        ? '$liveResultCount live result lane${liveResultCount == 1 ? '' : 's'} should be checked again tonight.'
        : 'No same-day result pressure is active right now.';
    final runwayLine = raceRunwayCount > 0
        ? '$raceRunwayCount race runway${raceRunwayCount == 1 ? '' : 's'} are already sitting in the athlete calendar.'
        : 'No race runway is locked yet.';
    return '$trackedLine $resultLine $runwayLine';
  }

  static int _freshnessDays(DateTime now, DateTime date) {
    final startNow = DateTime(now.year, now.month, now.day);
    final startThen = DateTime(date.year, date.month, date.day);
    return startNow.difference(startThen).inDays;
  }

  static String _signalLabel(int freshnessDays, {required bool tracked}) {
    if (freshnessDays <= 1) {
      return tracked ? 'Live tracked lane' : 'Live result';
    }
    if (freshnessDays <= 3) {
      return tracked ? 'Follow-up window' : 'Fresh lane';
    }
    if (tracked) {
      return 'Warm tracked lane';
    }
    return 'Background lane';
  }

  static String _returnWindowLabel(
    int freshnessDays, {
    required bool tracked,
    required int watchlistHits,
  }) {
    if (watchlistHits > 0 && freshnessDays <= 1) {
      return 'Recheck tonight';
    }
    if (freshnessDays <= 1) {
      return 'Tonight';
    }
    if (freshnessDays <= 3) {
      return 'Next 24h';
    }
    if (tracked) {
      return 'This week';
    }
    return 'Keep warm';
  }

  static String _nextActionLine({
    required String discipline,
    required int freshnessDays,
    required bool tracked,
    required int watchlistHits,
    required String venue,
  }) {
    if (watchlistHits > 0 && freshnessDays <= 1) {
      return 'A followed athlete already moved in $venue, so this lane deserves one more check before tomorrow.';
    }
    if (freshnessDays <= 1) {
      return 'Fresh result energy is still alive here. Check tonight if this venue keeps owning the $discipline story.';
    }
    if (tracked) {
      return 'This venue is part of your memory now. Keep it only if it still serves the season instead of becoming stale clutter.';
    }
    return 'Useful signal, but not a real return lane yet. Track it only if this venue keeps showing up with repeated marks.';
  }

  static String _countdownLabel(int days) {
    if (days <= 0) return 'Race day';
    if (days == 1) return 'T-1 day';
    return 'T-$days days';
  }

  static bool _isAfterDay(DateTime left, DateTime right) {
    final startLeft = DateTime(left.year, left.month, left.day);
    final startRight = DateTime(right.year, right.month, right.day);
    return startLeft.isAfter(startRight);
  }
}
