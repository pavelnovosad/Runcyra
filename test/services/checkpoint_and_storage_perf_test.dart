import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/activity_recording_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OfflineMutationQueue dirty-write guard', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized(healthy: true);
      OfflineMutationQueue.instance.resetForTesting();
    });

    test('processQueue skips persistence when queue is empty', () async {
      await OfflineMutationQueue.instance.init();
      // Remove key after init to confirm processQueue does not rewrite it
      await SecureStorageService.instance.remove(
        OfflineMutationQueue.kQueuePrefKey,
      );

      final summary = await OfflineMutationQueue.instance.processQueue(
        executor: (_) async => true,
      );
      expect(summary.processedCount, 0);
      expect(
        SecureStorageService.instance.getString(
          OfflineMutationQueue.kQueuePrefKey,
        ),
        isNull,
      );
    });

    test(
      'processQueue skips persistence when all items are deferred',
      () async {
        await OfflineMutationQueue.instance.init();
        await OfflineMutationQueue.instance.enqueue(
          OfflineMutation(
            id: 'mut_deferred_1',
            action: 'update_profile',
            payload: const {'name': 'Runner'},
            timestamp: DateTime.now(),
            priority: MutationPriority.normal,
          ),
        );
        await SecureStorageService.instance.remove(
          OfflineMutationQueue.kQueuePrefKey,
        );

        final summary = await OfflineMutationQueue.instance.processQueue(
          executor: (_) async => true,
          policy: const BatteryNetworkPolicy(isConnected: false),
        );
        expect(summary.deferredCount, 1);
        expect(
          SecureStorageService.instance.getString(
            OfflineMutationQueue.kQueuePrefKey,
          ),
          isNull,
        );
      },
    );
  });

  group('SecureStorageService legacy purge cache', () {
    test(
      'putAndPurgeLegacy removes existing legacy key once and skips missing keys',
      () async {
        SharedPreferences.setMockInitialValues({'legacy_key': 'old_val'});
        SecureStorageService.instance.setMockInitialized(healthy: true);

        await SecureStorageService.instance.putAndPurgeLegacy(
          'legacy_key',
          'new1',
        );
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey('legacy_key'), isFalse);
        expect(SecureStorageService.instance.getString('legacy_key'), 'new1');

        // Re-saving must update secure storage without throwing
        await SecureStorageService.instance.putAndPurgeLegacy(
          'legacy_key',
          'new2',
        );
        expect(SecureStorageService.instance.getString('legacy_key'), 'new2');
      },
    );
  });

  group('ActivityRecordingService checkpoint guard', () {
    test('saveCheckpointNow skips redundant save when not recording', () async {
      SecureStorageService.instance.setMockInitialized(healthy: true);
      final service = ActivityRecordingService();
      await service.saveCheckpointNow();
      expect(service.isRecording, isFalse);
    });
  });
}
