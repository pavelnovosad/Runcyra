import 'dart:convert';

import 'package:athletics_app/models/social/feed_models.dart';
import 'package:athletics_app/services/social/feed_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FeedService.instance.clearCache();
  });

  test(
    'getFeed decodes large (>4KB) cached feed via isolate, sorts descending, and caps at maxCachedEntries',
    () async {
      final base = DateTime(2026, 12, 1, 8, 0);
      final entries = List<Map<String, dynamic>>.generate(
        110,
        (i) => FeedActivityEntry(
          id: 'entry_$i',
          userId: 'user_$i',
          userName: 'Runner $i',
          title: 'Long Morning Tempo Run #$i with detailed telemetry notes',
          activityType: 'running',
          distanceKm: 10.0 + (i % 5),
          duration: Duration(seconds: 3000 + i),
          kudosCount: 2,
          likedByUsers: const <String>['me'],
          timestamp: base.add(Duration(minutes: i)),
          comments: List<String>.generate(
            3,
            (c) => 'Athlete $c: Great pacing and steady heart rate!',
          ),
        ).toJson(),
      );
      final raw = jsonEncode(entries);
      expect(raw.length, greaterThan(4096));

      SharedPreferences.setMockInitialValues(<String, Object>{
        'social_feed_activities_v1': raw,
      });

      final loaded = await FeedService.instance.getFeed();
      expect(loaded.length, equals(FeedService.maxCachedEntries));
      expect(loaded.first.id, equals('entry_109'));
      expect(loaded.last.id, equals('entry_10'));
    },
  );

  test(
    'getFeed discards stale decode result when clearCache runs during read',
    () async {
      final entries = List<Map<String, dynamic>>.generate(
        40,
        (i) => FeedActivityEntry(
          id: 'stale_$i',
          userId: 'u1',
          userName: 'Runner',
          title: 'Run $i with padding payload to trigger isolate decoding',
          activityType: 'running',
          distanceKm: 8.0,
          duration: const Duration(seconds: 2400),
          kudosCount: 0,
          comments: const <String>[],
          likedByUsers: const <String>[],
          timestamp: DateTime(2026, 12, 10, 6, i % 60),
        ).toJson(),
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        'social_feed_activities_v1': jsonEncode(entries),
      });

      final future = FeedService.instance.getFeed();
      FeedService.instance.clearCache();
      final result = await future;
      expect(result, isEmpty);
    },
  );
}
