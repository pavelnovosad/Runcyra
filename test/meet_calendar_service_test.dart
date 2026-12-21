import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/meet_data.dart';
import 'package:athletics_app/services/meet_calendar_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MeetCalendarService and MeetData Tests', () {
    late MeetCalendarService service;
    final pivotDate = DateTime(2026, 6, 12, 12, 0, 0); // Friday, 12th June 2026

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      MeetCalendarService.clearCache();
      service = const MeetCalendarService();
    });

    test('getMeets anchors dates correctly relative to pivotDate', () {
      final meets = service.getMeets(pivotDate);
      expect(meets, isNotEmpty);

      // We expect 7 meets in total
      expect(meets.length, 7);

      // Verify that the Prague Odlozil meet is scheduled on the pivot date (live today)
      final liveMeets = meets.where((m) => m.isLive(pivotDate)).toList();
      expect(liveMeets.length, 1);
      expect(liveMeets.first.id, 'meet_prague_odlozil');

      // Verify completed meets (Czech Championships, Golden Spike Ostrava)
      final completedMeets = meets
          .where((m) => m.isCompleted(pivotDate))
          .toList();
      expect(completedMeets.length, 2);
      expect(
        completedMeets.map((m) => m.id),
        containsAll(['meet_czech_championships', 'meet_ostrava_golden_spike']),
      );

      // Verify upcoming meets (Monaco, London, Zurich, Brussels)
      final upcomingMeets = meets
          .where((m) => m.isUpcoming(pivotDate))
          .toList();
      expect(upcomingMeets.length, 4);
      expect(
        upcomingMeets.map((m) => m.id),
        containsAll([
          'meet_monaco_herculis',
          'meet_london_gp',
          'meet_zurich_weltklasse',
          'meet_brussels_memorial',
        ]),
      );
    });

    test('isCompleted / isLive / isUpcoming statuses map correctly', () {
      final now = DateTime(2026, 6, 12, 12, 0, 0);

      // Meet completed 15 days ago
      final completedMeet = MeetData(
        id: 'completed',
        name: 'Past Meet',
        venue: 'Stadium',
        countryCode: 'CZE',
        date: now.subtract(const Duration(days: 15)),
        tier: MeetTier.regional,
        events: const ['100m'],
        schedule: const {'100m': '12:00'},
        weather: 'Sunny',
      );

      // Meet live today
      final liveMeet = MeetData(
        id: 'live',
        name: 'Live Meet',
        venue: 'Stadium',
        countryCode: 'CZE',
        date: now,
        tier: MeetTier.regional,
        events: const ['100m'],
        schedule: const {'100m': '12:00'},
        weather: 'Sunny',
      );

      // Meet upcoming in 5 days
      final upcomingMeet = MeetData(
        id: 'upcoming',
        name: 'Upcoming Meet',
        venue: 'Stadium',
        countryCode: 'CZE',
        date: now.add(const Duration(days: 5)),
        tier: MeetTier.regional,
        events: const ['100m'],
        schedule: const {'100m': '12:00'},
        weather: 'Sunny',
      );

      expect(completedMeet.isCompleted(now), isTrue);
      expect(completedMeet.isLive(now), isFalse);
      expect(completedMeet.isUpcoming(now), isFalse);

      expect(liveMeet.isCompleted(now), isFalse);
      expect(liveMeet.isLive(now), isTrue);
      expect(liveMeet.isUpcoming(now), isFalse);

      expect(upcomingMeet.isCompleted(now), isFalse);
      expect(upcomingMeet.isLive(now), isFalse);
      expect(upcomingMeet.isUpcoming(now), isTrue);
    });

    test('Alert management functions correctly in SharedPreferences', () async {
      const meetId = 'meet_monaco_herculis';

      // 1. Initial status: no alert
      expect(await service.hasAlert(meetId), isFalse);
      expect(await service.getAlerts(), isEmpty);

      // 2. Toggle alert to active
      final isSet = await service.toggleAlert(meetId);
      expect(isSet, isTrue);
      expect(await service.hasAlert(meetId), isTrue);
      expect(await service.getAlerts(), contains(meetId));

      // 3. Toggle alert to inactive
      final isSet2 = await service.toggleAlert(meetId);
      expect(isSet2, isFalse);
      expect(await service.hasAlert(meetId), isFalse);
      expect(await service.getAlerts(), isEmpty);

      // 4. Set again, then clear alerts
      await service.toggleAlert(meetId);
      expect(await service.hasAlert(meetId), isTrue);
      await service.clearAlerts();
      expect(await service.hasAlert(meetId), isFalse);
      expect(await service.getAlerts(), isEmpty);
    });

    test('MeetData serialization (toJson and fromJson) works correctly', () {
      final meet = MeetData(
        id: 'serial_test',
        name: 'Serial Meet',
        venue: 'Serial Arena',
        countryCode: 'SRL',
        date: DateTime(2026, 7, 20, 10, 0, 0),
        tier: MeetTier.diamondLeague,
        events: const ['100m', 'Javelin Throw'],
        schedule: const {'100m': '18:00', 'Javelin Throw': '19:00'},
        weather: 'Sunny, 25°C',
        results: const {
          '100m': [
            MeetResultEntry(
              rank: 1,
              athleteName: 'Akani Simbine',
              mark: '9.93',
              countryCode: 'RSA',
            ),
            MeetResultEntry(
              rank: 2,
              athleteName: 'Zdeněk Stromšík',
              mark: '10.25',
              countryCode: 'CZE',
            ),
          ],
        },
      );

      final json = meet.toJson();
      final parsed = MeetData.fromJson(json);

      expect(parsed.id, meet.id);
      expect(parsed.name, meet.name);
      expect(parsed.venue, meet.venue);
      expect(parsed.countryCode, meet.countryCode);
      expect(parsed.date.isAtSameMomentAs(meet.date), isTrue);
      expect(parsed.tier, meet.tier);
      expect(parsed.events, meet.events);
      expect(parsed.schedule, meet.schedule);
      expect(parsed.weather, meet.weather);
      expect(parsed.results, isNotNull);
      expect(parsed.results!['100m']!.length, 2);
      expect(parsed.results!['100m']!.first.athleteName, 'Akani Simbine');
      expect(parsed.results!['100m']!.first.mark, '9.93');
      expect(parsed.results!['100m']!.first.rank, 1);
    });
  });
}
