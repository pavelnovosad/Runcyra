import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/upcoming_meet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UpcomingMeetService Tests', () {
    late UpcomingMeetService service;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      service = UpcomingMeetService();
    });

    test(
      'getUpcomingMeets returns all meets by default sorted by date',
      () async {
        final meets = await service.getUpcomingMeets();
        expect(meets, isNotEmpty);
        expect(meets.length, greaterThanOrEqualTo(10));

        // Verify sorting order
        for (int i = 0; i < meets.length - 1; i++) {
          expect(
            meets[i].date.isBefore(meets[i + 1].date) ||
                meets[i].date.isAtSameMomentAs(meets[i + 1].date),
            isTrue,
          );
        }
      },
    );

    test('getUpcomingMeets filters by query text', () async {
      final meets = await service.getUpcomingMeets(query: 'Bislett');
      expect(meets.length, 1);
      expect(meets.first.name, 'Bislett Games');
      expect(meets.first.venue, 'Oslo, NOR');
    });

    test('getUpcomingMeets filters by query text (case insensitive)', () async {
      final meets = await service.getUpcomingMeets(query: 'doha');
      expect(meets.length, 1);
      expect(meets.first.name, 'Diamond League Doha');
    });

    test('getUpcomingMeets filters by tier', () async {
      final diamondMeets = await service.getUpcomingMeets(tier: 'diamond');
      final championshipMeets = await service.getUpcomingMeets(
        tier: 'championship',
      );
      final goldMeets = await service.getUpcomingMeets(
        tier: 'continental_gold',
      );

      expect(diamondMeets.every((m) => m.tier == 'diamond'), isTrue);
      expect(championshipMeets.every((m) => m.tier == 'championship'), isTrue);
      expect(goldMeets.every((m) => m.tier == 'continental_gold'), isTrue);

      expect(diamondMeets.length, greaterThan(0));
      expect(championshipMeets.length, greaterThan(0));
      expect(goldMeets.length, greaterThan(0));
    });

    test('getUpcomingMeets filters by discipline', () async {
      final poleVaultMeets = await service.getUpcomingMeets(
        discipline: 'Pole Vault',
      );
      expect(poleVaultMeets, isNotEmpty);
      expect(
        poleVaultMeets.every(
          (m) => m.schedule.any((e) => e.discipline == 'Pole Vault'),
        ),
        isTrue,
      );
    });

    test('isMeetReminded returns false by default', () async {
      final isReminded = await service.isMeetReminded('oslo_2026');
      expect(isReminded, isFalse);
    });

    test(
      'toggleMeetReminder toggles reminder status in SharedPreferences',
      () async {
        final meets = await service.getUpcomingMeets(query: 'Bislett');
        final osloMeet = meets.first;

        // Enable reminder
        final firstToggle = await service.toggleMeetReminder(osloMeet);
        expect(firstToggle, isTrue);

        var isReminded = await service.isMeetReminded(osloMeet.id);
        expect(isReminded, isTrue);

        // Disable reminder
        final secondToggle = await service.toggleMeetReminder(osloMeet);
        expect(secondToggle, isFalse);

        isReminded = await service.isMeetReminded(osloMeet.id);
        expect(isReminded, isFalse);
      },
    );
  });
}
