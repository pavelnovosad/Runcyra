import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/social/feed_models.dart';
import 'package:athletics_app/services/live/live_beacon_service.dart';
import 'package:athletics_app/services/social/feed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'FeedActivityEntry preserves backwards-compatible JSON and contextual fields',
    () {
      final legacyJson = {
        'id': 'a1',
        'userId': 'u1',
        'userName': 'Petr',
        'title': 'Ranní běh',
        'activityType': 'running',
        'distanceKm': 10.0,
        'durationSeconds': 2800,
        'kudosCount': 2,
        'comments': ['Super!'],
        'likedByUsers': ['u2', 'u3'],
        'timestamp': '2026-11-25T08:00:00.000',
      };

      final entry = FeedActivityEntry.fromJson(legacyJson);
      expect(entry.highlightBadge, isNull);
      expect(entry.tonnageKg, isNull);
      expect(entry.isSyncedRemote, isFalse);

      final enhanced = entry.copyWith(
        highlightBadge: 'Nový PR 10 km',
        tonnageKg: 4200,
        averagePaceLabel: '4:40 /km',
      );
      final roundTrip = FeedActivityEntry.fromJson(enhanced.toJson());
      expect(roundTrip.highlightBadge, equals('Nový PR 10 km'));
      expect(roundTrip.tonnageKg, equals(4200));
      expect(roundTrip.averagePaceLabel, equals('4:40 /km'));
    },
  );

  test(
    'FeedService publishes, toggles kudos, and adds comments offline cleanly',
    () async {
      await FeedService.instance.cacheFeed([]);
      final entry = FeedActivityEntry(
        id: 'feed_test_1',
        userId: 'u_me',
        userName: 'Pavel',
        title: 'Tempo 8 km',
        activityType: 'running',
        distanceKm: 8.0,
        duration: const Duration(minutes: 34),
        kudosCount: 0,
        comments: const [],
        likedByUsers: const [],
        timestamp: DateTime.now(),
        highlightBadge: 'Decoupling 1.5 %',
      );

      await FeedService.instance.publishActivity(entry);
      await FeedService.instance.toggleKudos('feed_test_1', 'u_friend');
      await FeedService.instance.addComment('feed_test_1', 'Skvělé tempo!');

      final feed = await FeedService.instance.getFeed();
      final loaded = feed.firstWhere((e) => e.id == 'feed_test_1');
      expect(loaded.kudosCount, equals(1));
      expect(loaded.comments, contains('Skvělé tempo!'));
    },
  );

  test('LiveBeaconService start, update, and stop lifecycle', () {
    final session = LiveBeaconService.instance.startBeacon(
      athleteName: 'Pavel',
      activityType: 'running',
    );
    expect(session.isActive, isTrue);
    expect(session.shareUrl, startsWith('https://runcyra.app/live/'));

    LiveBeaconService.instance.updatePosition(
      lat: 50.0755,
      lng: 14.4378,
      distanceKm: 3.4,
      elapsed: const Duration(minutes: 15),
      force: true,
    );
    expect(
      LiveBeaconService.instance.activeBeacon.value?.distanceKm,
      equals(3.4),
    );
    expect(
      LiveBeaconService.instance.activeBeacon.value?.lastLatitude,
      equals(50.0755),
    );

    LiveBeaconService.instance.stopBeacon();
    expect(LiveBeaconService.instance.activeBeacon.value, isNull);
  });
}
