import 'package:athletics_app/models/top_list_entry.dart';
import 'package:athletics_app/services/fantasy_athletics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FantasyAthleticsService', () {
    test('scores picked tickets and surfaces a suggestion', () {
      final service = FantasyAthleticsService();

      final snapshot = service.build(
        entries: <TopListEntry>[
          _entry(
            athleteId: 'a1',
            athleteName: 'Asha Philip',
            rank: 1,
            venue: 'Doha',
            daysAgo: 1,
          ),
          _entry(
            athleteId: 'a2',
            athleteName: 'Dina Asher-Smith',
            rank: 3,
            venue: 'Rome',
            daysAgo: 2,
          ),
          _entry(
            athleteId: 'a3',
            athleteName: 'Julien Alfred',
            rank: 5,
            venue: 'Oslo',
            daysAgo: 6,
          ),
        ],
        pickedAthleteIds: const <String>{'a2'},
        followedAthleteIds: const <String>{'a2'},
        discipline: '100m',
      );

      expect(snapshot.ticketCount, 1);
      expect(snapshot.totalPoints, greaterThan(0));
      expect(snapshot.tickets.first.athleteId, 'a2');
      expect(snapshot.tickets.first.isWatchlistCarry, isTrue);
      expect(snapshot.suggestion, isNotNull);
      expect(snapshot.suggestion!.athleteId, 'a1');
      expect(snapshot.nextMove, contains('slot'));
    });

    test('shows full-board guidance when all tickets are used', () {
      final service = FantasyAthleticsService();

      final snapshot = service.build(
        entries: <TopListEntry>[
          _entry(
            athleteId: 'a1',
            athleteName: 'Athlete 1',
            rank: 1,
            venue: 'Doha',
            daysAgo: 1,
          ),
          _entry(
            athleteId: 'a2',
            athleteName: 'Athlete 2',
            rank: 2,
            venue: 'Rome',
            daysAgo: 2,
          ),
          _entry(
            athleteId: 'a3',
            athleteName: 'Athlete 3',
            rank: 4,
            venue: 'Paris',
            daysAgo: 3,
          ),
        ],
        pickedAthleteIds: const <String>{'a1', 'a2', 'a3'},
        followedAthleteIds: const <String>{},
        discipline: '100m',
      );

      expect(snapshot.ticketCount, 3);
      expect(snapshot.availableSlots, 0);
      expect(snapshot.suggestion, isNull);
      expect(snapshot.nextMove, contains('replace'));
    });
  });
}

TopListEntry _entry({
  required String athleteId,
  required String athleteName,
  required int rank,
  required String venue,
  required int daysAgo,
}) {
  return TopListEntry(
    rank: rank,
    mark: '10.${90 - rank}',
    athleteName: athleteName,
    athleteId: athleteId,
    countryCode: 'GBR',
    venue: venue,
    date: DateTime.now().subtract(Duration(days: daysAgo)),
    discipline: '100m',
    ageCategory: 'senior',
    environment: 'outdoor',
    year: '2026',
  );
}
