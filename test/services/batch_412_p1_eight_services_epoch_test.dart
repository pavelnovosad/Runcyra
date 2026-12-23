import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/social/feed_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized(healthy: true);
  });

  group('Batch 412 P1 4c62d7d5 epoch guards across services', () {
    test(
      'SecureStorageService.put and putAndPurgeLegacy abort on stale epoch',
      () async {
        final storage = SecureStorageService.instance;
        final staleEpoch = storage.clearEpoch;
        storage.bumpClearEpoch();

        await storage.put('stale_key', 'secret', expectedEpoch: staleEpoch);
        await storage.putAndPurgeLegacy(
          'stale_legacy_key',
          'secret',
          expectedEpoch: staleEpoch,
        );
        expect(storage.getString('stale_key'), isNull);
        expect(storage.getString('stale_legacy_key'), isNull);

        await storage.put('fresh_key', 'ok', expectedEpoch: storage.clearEpoch);
        expect(storage.getString('fresh_key'), 'ok');
      },
    );

    test(
      'TrainingPlanService.markCoachDataChanged aborts on stale epoch',
      () async {
        final service = TrainingPlanService();
        final staleEpoch = TrainingPlanService.cacheEpoch;
        TrainingPlanService.clearCache();

        await service.markCoachDataChanged(
          'Prior user leaked plan',
          expectedEpoch: staleEpoch,
        );
        expect(
          SecureStorageService.instance.getString('coach_replan_reason_v1'),
          isNull,
        );
        expect(
          SecureStorageService.instance.getString('coach_data_changed_at_v1'),
          isNull,
        );
      },
    );

    test('clearCache / resetInMemoryState increment epochs cleanly', () {
      final t0 = TrainingService.cacheEpoch;
      TrainingService.clearCache();
      expect(TrainingService.cacheEpoch, greaterThan(t0));

      final sr0 = SavedRoutesService.cacheEpoch;
      SavedRoutesService.clearCache();
      expect(SavedRoutesService.cacheEpoch, greaterThan(sr0));

      final q = OfflineMutationQueue.instance;
      final q0 = q.cacheEpoch;
      q.resetInMemoryState();
      expect(q.cacheEpoch, greaterThan(q0));

      final feed = FeedService.instance;
      final f0 = feed.cacheEpoch;
      feed.clearCache();
      expect(feed.cacheEpoch, greaterThan(f0));
    });
  });
}
