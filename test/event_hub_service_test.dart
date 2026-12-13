import 'package:athletics_app/models/top_list_entry.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/event_hub_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventHubService', () {
    test('prioritizes tracked and watchlist-linked venues', () {
      final service = EventHubService();

      final snapshot = service.build(
        entries: <TopListEntry>[
          _entry(
            athleteId: 'a1',
            athleteName: 'Sprinter One',
            venue: 'Ostrava',
            rank: 1,
            daysAgo: 1,
          ),
          _entry(
            athleteId: 'a2',
            athleteName: 'Sprinter Two',
            venue: 'Ostrava',
            rank: 2,
            daysAgo: 2,
          ),
          _entry(
            athleteId: 'a3',
            athleteName: 'Runner Three',
            venue: 'Doha',
            rank: 1,
            daysAgo: 0,
          ),
        ],
        followedAthleteIds: <String>{'a1'},
        trackedVenues: <String>{'Doha'},
        discipline: '100m',
        scheduledSessions: <TrainingSession>[
          _raceSession(daysFromNow: 2, tag: 'National Trials', distanceKm: 0.1),
        ],
        now: DateTime(2026, 5, 22, 9),
      );

      expect(snapshot.trackedCount, 2);
      expect(snapshot.raceRunwayCount, 1);
      expect(snapshot.raceRunway, isNotNull);
      expect(snapshot.raceRunway!.countdownLabel, 'T-2 days');
      expect(snapshot.nextCheckLabel, 'T-2 days');
      expect(snapshot.events.first.venue, anyOf('Ostrava', 'Doha'));
      expect(
        snapshot.events.map((event) => event.venue),
        containsAll(<String>['Ostrava', 'Doha']),
      );
      expect(snapshot.alertHeadline, contains('tracked meet lane'));
      expect(snapshot.events.first.signalLabel, isNotEmpty);
      expect(snapshot.events.first.nextActionLine, isNotEmpty);
      expect(
        snapshot.events
            .firstWhere((event) => event.venue == 'Ostrava')
            .athleteId,
        'a1',
      );
      expect(
        snapshot.events
            .firstWhere((event) => event.venue == 'Ostrava')
            .isFollowed,
        isTrue,
      );
    });

    test('creates setup prompt when nothing is tracked yet', () {
      final service = EventHubService();

      final snapshot = service.build(
        entries: <TopListEntry>[
          _entry(
            athleteId: 'b1',
            athleteName: 'Athlete One',
            venue: 'Rome',
            rank: 1,
            daysAgo: 3,
          ),
        ],
        followedAthleteIds: <String>{},
        trackedVenues: <String>{},
        discipline: '1500m',
        now: DateTime(2026, 5, 22, 9),
      );

      expect(snapshot.trackedCount, 0);
      expect(snapshot.alertHeadline, contains('Track one venue'));
      expect(snapshot.events.first.resultsLabel, 'Fresh results');
      expect(snapshot.events.first.returnWindowLabel, 'Next 24h');
      expect(snapshot.events.first.isFollowed, isFalse);
    });

    test('builds same-day runway and live reminder pressure', () {
      final service = EventHubService();

      final snapshot = service.build(
        entries: <TopListEntry>[
          _entry(
            athleteId: 'c1',
            athleteName: 'Closer Four',
            venue: 'Prague',
            rank: 1,
            daysAgo: 0,
          ),
        ],
        followedAthleteIds: <String>{'c1'},
        trackedVenues: <String>{},
        discipline: '800m',
        scheduledSessions: <TrainingSession>[
          _raceSession(daysFromNow: 0, tag: 'City Meet', distanceKm: 0.8),
        ],
        now: DateTime(2026, 5, 22, 9),
      );

      expect(snapshot.liveResultCount, 1);
      expect(snapshot.raceRunway, isNotNull);
      expect(snapshot.raceRunway!.countdownLabel, 'Race day');
      expect(snapshot.events.first.returnWindowLabel, 'Recheck tonight');
      expect(snapshot.alertHeadline, contains('checked again tonight'));
    });
  });
}

TopListEntry _entry({
  required String athleteId,
  required String athleteName,
  required String venue,
  required int rank,
  required int daysAgo,
}) {
  return TopListEntry(
    rank: rank,
    mark: '10.12',
    athleteName: athleteName,
    athleteId: athleteId,
    countryCode: 'CZE',
    venue: venue,
    date: DateTime(2026, 5, 22).subtract(Duration(days: daysAgo)),
    discipline: '100m',
    ageCategory: 'senior',
    environment: 'outdoor',
    year: '2026',
  );
}

TrainingSession _raceSession({
  required int daysFromNow,
  required String tag,
  required double distanceKm,
}) {
  return TrainingSession(
    id: 'race_$tag',
    dateTime: DateTime(2026, 5, 22, 18).add(Duration(days: daysFromNow)),
    distance: distanceKm,
    duration: const Duration(minutes: 18),
    heartRateZone: 4,
    paceZone: 4,
    perceivedExertion: 8,
    activityType: ActivityType.running,
    isRace: true,
    trainingTag: tag,
  );
}
