import 'dart:async';

import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/services/app_refresh_service.dart';
import 'package:athletics_app/services/command_snapshot_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'forceRefresh bumps epoch and stale in-flight completion never overwrites or clears newer future',
    () async {
      final cache = CommandSnapshotCache<String>(
        ttl: const Duration(minutes: 5),
      );
      final firstCompleter = Completer<String>();
      final secondCompleter = Completer<String>();

      final f1 = cache.getOrBuild(
        key: 'a',
        compute: (_) => firstCompleter.future,
      );
      final f2 = cache.getOrBuild(
        key: 'a',
        forceRefresh: true,
        compute: (_) => secondCompleter.future,
      );

      // An identical non-forced request joins f2, not f1.
      final f2Joined = cache.getOrBuild(
        key: 'a',
        compute: (_) => Future<String>.value('unexpected'),
      );
      expect(identical(f2, f2Joined), isTrue);

      // Stale f1 finishes first: must neither populate cache nor clear f2.
      firstCompleter.complete('stale');
      await f1;
      expect(cache.cachedSnapshot, isNull);

      // Third non-forced request while f2 is still in-flight still joins f2.
      final f2StillJoined = cache.getOrBuild(
        key: 'a',
        compute: (_) => Future<String>.value('unexpected-2'),
      );
      expect(identical(f2, f2StillJoined), isTrue);

      // Now f2 resolves and wins.
      secondCompleter.complete('fresh');
      expect(await f2, 'fresh');
      expect(cache.cachedSnapshot, 'fresh');

      // Subsequent call returns cached fresh result.
      expect(
        await cache.getOrBuild(
          key: 'a',
          compute: (_) => Future<String>.value('later'),
        ),
        'fresh',
      );
    },
  );

  test('CommandCacheRegistry clears domain-scoped and global caches', () async {
    final trainingCache = CommandCacheRegistry.register(
      CommandSnapshotCache<int>(ttl: const Duration(minutes: 5)),
      const {RefreshDomain.training},
    );
    final wellnessCache = CommandCacheRegistry.register(
      CommandSnapshotCache<int>(ttl: const Duration(minutes: 5)),
      const {RefreshDomain.wellness},
    );

    expect(
      await trainingCache.getOrBuild(key: 'k', compute: (_) async => 1),
      1,
    );
    expect(
      await wellnessCache.getOrBuild(key: 'k', compute: (_) async => 2),
      2,
    );

    CommandCacheRegistry.clear(domains: const {RefreshDomain.training});
    expect(trainingCache.cachedSnapshot, isNull);
    expect(wellnessCache.cachedSnapshot, 2);

    CommandCacheRegistry.clear();
    expect(wellnessCache.cachedSnapshot, isNull);
  });

  test(
    'commandProfileCacheKey includes name, level, totalXp, unlocked and pinned counts',
    () {
      final base = UserProfile(
        name: 'Alice',
        totalXp: 1200,
        createdAt: DateTime(2026, 1, 1),
        unlockedChallenges: const ['c1'],
        pinnedChallenges: const ['p1'],
      );
      final pinnedChanged = base.copyWith(pinnedChallenges: const ['p1', 'p2']);
      final xpChanged = base.copyWith(totalXp: 5000);
      expect(
        commandProfileCacheKey(base),
        isNot(equals(commandProfileCacheKey(pinnedChanged))),
      );
      expect(
        commandProfileCacheKey(base),
        isNot(equals(commandProfileCacheKey(xpChanged))),
      );
    },
  );
}
