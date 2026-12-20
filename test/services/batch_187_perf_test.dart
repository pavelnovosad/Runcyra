import 'package:athletics_app/models/pending_sync_transaction.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/game_mode/unity_sync_queue_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    UnitySyncQueueService.instance.clearCache();
  });

  group('Batch 187 Unity sync queue caching & batch removal', () {
    test(
      'caches transactions in memory, removes processed ids in one batch, and clears on clearLocalData',
      () async {
        final queue = UnitySyncQueueService.instance;
        final now = DateTime(2026, 12, 20, 10, 0);

        await queue.addTransaction(
          PendingSyncTransaction(
            id: 'tx_1',
            workoutId: 'w_1',
            calories: 400,
            distance: 8.0,
            timestamp: now,
            hmacSignature: 'sig1',
          ),
        );
        await queue.addTransaction(
          PendingSyncTransaction(
            id: 'tx_2',
            workoutId: 'w_2',
            calories: 550,
            distance: 10.5,
            timestamp: now.add(const Duration(minutes: 1)),
            hmacSignature: 'sig2',
          ),
        );
        await queue.addTransaction(
          PendingSyncTransaction(
            id: 'tx_3',
            workoutId: 'w_3',
            calories: 250,
            distance: 5.0,
            timestamp: now.add(const Duration(minutes: 2)),
            hmacSignature: 'sig3',
          ),
        );

        final all1 = await queue.getTransactions();
        expect(all1.length, 3);

        // Batch-remove tx_1 and tx_3 in a single write
        await queue.removeProcessedIds({'tx_1', 'tx_3'});
        final afterBatch = await queue.getTransactions();
        expect(afterBatch.length, 1);
        expect(afterBatch.first.id, 'tx_2');

        // Sign-out clear wipes in-memory cache and storage
        await AwsBackupService.instance.clearLocalData();
        final afterClear = await queue.getTransactions();
        expect(afterClear, isEmpty);
      },
    );
  });
}
