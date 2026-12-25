import 'dart:convert';

import 'package:athletics_app/models/social/feed_models.dart';
import 'package:athletics_app/services/social/feed_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

FeedActivityEntry _sampleEntry(String id) {
  return FeedActivityEntry(
    id: id,
    userId: 'user_1',
    userName: 'Runner One',
    title: 'Tempo Run',
    activityType: 'running',
    distanceKm: 10.0,
    duration: const Duration(minutes: 45),
    kudosCount: 0,
    comments: const <String>[],
    likedByUsers: const <String>[],
    timestamp: DateTime(2026, 12, 20, 8, 0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FeedService.instance.clearCache();
  });

  test(
    'Batch 486 cacheFeed aborts write when clearCache runs before commit',
    () async {
      final entries = List<FeedActivityEntry>.generate(
        12,
        (i) => _sampleEntry('e_$i'),
      );
      final future = FeedService.instance.cacheFeed(entries);
      FeedService.instance.clearCache();
      await future;

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('social_feed_activities_v1'), isNull);
      expect(await FeedService.instance.getFeed(), isEmpty);
    },
  );

  test(
    'Batch 486 publishActivity, toggleKudos, and addComment abort on concurrent clearCache',
    () async {
      final seeded = _sampleEntry('seed_1');
      SharedPreferences.setMockInitialValues(<String, Object>{
        'social_feed_activities_v1': jsonEncode(<Map<String, dynamic>>[
          seeded.toJson(),
        ]),
      });

      final publishFuture = FeedService.instance.publishActivity(
        _sampleEntry('new_1'),
      );
      FeedService.instance.clearCache();
      await publishFuture;

      final kudosFuture = FeedService.instance.toggleKudos('seed_1', 'user_1');
      FeedService.instance.clearCache();
      await kudosFuture;

      final commentFuture = FeedService.instance.addComment(
        'seed_1',
        'Nice run!',
      );
      FeedService.instance.clearCache();
      await commentFuture;

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('social_feed_activities_v1');
      final decoded = (jsonDecode(raw!) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(decoded.length, equals(1));
      expect(decoded.first['id'], equals('seed_1'));
      expect(decoded.first['kudosCount'], equals(0));
      expect(decoded.first['comments'], isEmpty);
    },
  );
}
