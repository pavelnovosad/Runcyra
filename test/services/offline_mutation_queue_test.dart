import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/offline/offline_mutation_queue.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late OfflineMutationQueue queue;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    queue = OfflineMutationQueue.instance;
    queue.resetForTesting();
    await queue.init();
  });

  group('OfflineMutationQueue - Persistence & Strict FIFO', () {
    test(
      'Mutations are preserved across restarts and dequeued in strict FIFO order',
      () async {
        final now = DateTime(2026, 10, 7, 12, 0, 0);

        final mut1 = OfflineMutation(
          id: 'mut_workout_001',
          action: 'save_workout',
          payload: {'distance': 5000, 'duration': 1500},
          timestamp: now,
          priority: MutationPriority.critical,
        );

        final mut2 = OfflineMutation(
          id: 'mut_profile_002',
          action: 'update_profile',
          payload: {'bio': 'Marathon runner'},
          timestamp: now.add(const Duration(minutes: 1)),
          priority: MutationPriority.normal,
        );

        final mut3 = OfflineMutation(
          id: 'mut_cosmetic_003',
          action: 'set_theme',
          payload: {'theme': 'neon_gold'},
          timestamp: now.add(const Duration(minutes: 2)),
          priority: MutationPriority.low,
        );

        // Enqueue 3 items in order
        expect(await queue.enqueue(mut1), isTrue);
        expect(await queue.enqueue(mut2), isTrue);
        expect(await queue.enqueue(mut3), isTrue);
        expect(queue.length, equals(3));
        expect(queue.peek()?.id, equals('mut_workout_001'));

        // Simulate app restart by clearing memory state and re-initializing from SharedPreferences
        queue.resetForTesting();
        expect(queue.length, equals(0));
        await queue.init();

        // State is recovered from persistent storage
        expect(queue.length, equals(3));
        expect(queue.peek()?.id, equals('mut_workout_001'));

        // Dequeue in strict FIFO order
        final item1 = await queue.dequeue();
        expect(item1?.id, equals('mut_workout_001'));
        expect(item1?.action, equals('save_workout'));
        expect(queue.length, equals(2));

        final item2 = await queue.dequeue();
        expect(item2?.id, equals('mut_profile_002'));
        expect(queue.length, equals(1));

        final item3 = await queue.dequeue();
        expect(item3?.id, equals('mut_cosmetic_003'));
        expect(queue.isEmpty, isTrue);

        final item4 = await queue.dequeue();
        expect(item4, isNull);
      },
    );
  });

  group('OfflineMutationQueue - Strict Deduplication', () {
    test('Rejects duplicate mutations with identical ID', () async {
      final now = DateTime(2026, 10, 7, 14, 0, 0);

      final original = OfflineMutation(
        id: 'mut_duplicate_check',
        action: 'sync_training_session',
        payload: {'lap': 1, 'km': 10.0},
        timestamp: now,
      );

      final duplicate = OfflineMutation(
        id: 'mut_duplicate_check', // Same deterministic ID
        action: 'sync_training_session_retry',
        payload: {'lap': 2, 'km': 10.5},
        timestamp: now.add(const Duration(seconds: 10)),
      );

      final addedFirst = await queue.enqueue(original);
      expect(addedFirst, isTrue);
      expect(queue.length, equals(1));

      // Attempting to enqueue duplicate ID must return false
      final addedDuplicate = await queue.enqueue(duplicate);
      expect(addedDuplicate, isFalse);
      expect(queue.length, equals(1));

      // Verify stored item retains original attributes
      expect(queue.peek()?.id, equals('mut_duplicate_check'));
      expect(queue.peek()?.action, equals('sync_training_session'));
    });
  });

  group('OfflineMutationQueue - Exponential Backoff Policy', () {
    test(
      'Calculates exponential backoff progression capped at 5 minutes (300s)',
      () {
        // 1s, 2s, 4s, 8s, 16s, 32s, 64s, 128s, 256s, capped at 300s
        expect(queue.calculateBackoff(0), equals(const Duration(seconds: 1)));
        expect(queue.calculateBackoff(1), equals(const Duration(seconds: 1)));
        expect(queue.calculateBackoff(2), equals(const Duration(seconds: 2)));
        expect(queue.calculateBackoff(3), equals(const Duration(seconds: 4)));
        expect(queue.calculateBackoff(4), equals(const Duration(seconds: 8)));
        expect(queue.calculateBackoff(5), equals(const Duration(seconds: 16)));
        expect(queue.calculateBackoff(6), equals(const Duration(seconds: 32)));
        expect(queue.calculateBackoff(7), equals(const Duration(seconds: 64)));
        expect(queue.calculateBackoff(8), equals(const Duration(seconds: 128)));
        expect(queue.calculateBackoff(9), equals(const Duration(seconds: 256)));
        expect(
          queue.calculateBackoff(10),
          equals(const Duration(seconds: 300)),
        ); // Capped at 5 min
        expect(
          queue.calculateBackoff(25),
          equals(const Duration(seconds: 300)),
        ); // Always capped
      },
    );
  });

  group('OfflineMutationQueue - Retry Escalation (Max 8 Attempts)', () {
    test(
      'Escalates to max_retries_exceeded error state after 8 failed attempts',
      () async {
        final now = DateTime(2026, 10, 7, 10, 0, 0);

        final mutation = OfflineMutation(
          id: 'failing_mutation_001',
          action: 'cloud_sync_vital_stats',
          payload: {
            'hr_zones': [120, 150, 180],
          },
          timestamp: now,
          priority: MutationPriority.critical,
        );

        await queue.enqueue(mutation);
        expect(queue.hasEscalatedMutations, isFalse);
        expect(queue.statusNotifier.value.hasEscalated, isFalse);

        var simulatedNow = now;

        // Fail 7 times sequentially with backoff advancement
        for (int i = 1; i <= 7; i++) {
          final summary = await queue.processQueue(
            executor: (m) async => false, // Always fail
            now: simulatedNow,
          );
          expect(summary.failedCount, equals(1));
          expect(queue.hasEscalatedMutations, isFalse);

          final current = queue.peek()!;
          expect(current.retryCount, equals(i));
          expect(current.status, equals(MutationStatus.failed));

          // Advance simulated time past backoff delay
          final backoff = queue.calculateBackoff(current.retryCount);
          simulatedNow = simulatedNow
              .add(backoff)
              .add(const Duration(seconds: 1));
        }

        // 8th failure -> Must escalate!
        final summary8 = await queue.processQueue(
          executor: (m) async => false,
          now: simulatedNow,
        );

        expect(summary8.failedCount, equals(1));
        expect(summary8.escalatedCount, equals(1));

        final escalatedItem = queue.peek()!;
        expect(escalatedItem.retryCount, equals(8));
        expect(escalatedItem.status, equals(MutationStatus.escalated));
        expect(escalatedItem.isEscalated, isTrue);

        // Verify queue escalation status bar message
        expect(queue.hasEscalatedMutations, isTrue);
        expect(queue.statusNotifier.value.hasEscalated, isTrue);
        expect(queue.statusBarMessage, contains('max_retries_exceeded'));
        expect(queue.statusBarMessage, contains('cloud_sync_vital_stats'));

        // Next execution run should skip already escalated item
        final summaryAfterEscalation = await queue.processQueue(
          executor: (m) async => false,
          now: simulatedNow.add(const Duration(hours: 1)),
        );
        expect(summaryAfterEscalation.processedCount, equals(0));
        expect(summaryAfterEscalation.escalatedCount, equals(1));
      },
    );
  });

  group('OfflineMutationQueue - Battery & Network Aware Sync Policy', () {
    test(
      'On low battery (<20%) or cellular data, only critical mutations sync while others are deferred',
      () async {
        final now = DateTime(2026, 10, 7, 8, 0, 0);

        final criticalWorkout = OfflineMutation(
          id: 'workout_critical',
          action: 'save_workout',
          payload: {'distance_km': 42.195},
          timestamp: now,
          priority: MutationPriority.critical,
        );

        final nonCriticalProfile = OfflineMutation(
          id: 'profile_normal',
          action: 'update_avatar_border',
          payload: {'border_color': 'cyan'},
          timestamp: now.add(const Duration(seconds: 1)),
          priority: MutationPriority.normal,
        );

        final lowSocial = OfflineMutation(
          id: 'social_low',
          action: 'send_cheer',
          payload: {'target': 'runner_42'},
          timestamp: now.add(const Duration(seconds: 2)),
          priority: MutationPriority.low,
        );

        await queue.enqueue(criticalWorkout);
        await queue.enqueue(nonCriticalProfile);
        await queue.enqueue(lowSocial);
        expect(queue.length, equals(3));

        final processedActions = <String>[];

        // 1. Constrained by low battery (18%, not charging)
        const lowBatteryPolicy = BatteryNetworkPolicy(
          batteryLevel: 0.18, // < 20%
          isCharging: false,
          isCellular: false,
          isConnected: true,
        );
        expect(lowBatteryPolicy.isLowBattery, isTrue);
        expect(lowBatteryPolicy.isConstrained, isTrue);

        final summaryBattery = await queue.processQueue(
          executor: (m) async {
            processedActions.add(m.id);
            return true;
          },
          policy: lowBatteryPolicy,
          now: now,
        );

        // Only critical workout processed! Non-critical items deferred.
        expect(summaryBattery.succeededCount, equals(1));
        expect(summaryBattery.deferredCount, equals(2));
        expect(processedActions, equals(['workout_critical']));
        expect(queue.length, equals(2)); // Only normal and low remain in queue

        // 2. Constrained by cellular / mobile data (even with 80% battery)
        const cellularPolicy = BatteryNetworkPolicy(
          batteryLevel: 0.80,
          isCharging: false,
          isCellular: true, // Metered mobile data
          isConnected: true,
        );
        expect(cellularPolicy.isConstrained, isTrue);

        final summaryCellular = await queue.processQueue(
          executor: (m) async {
            processedActions.add(m.id);
            return true;
          },
          policy: cellularPolicy,
          now: now.add(const Duration(seconds: 5)),
        );

        // No critical items in queue, so remaining 2 non-critical items are deferred
        expect(summaryCellular.processedCount, equals(0));
        expect(summaryCellular.deferredCount, equals(2));
        expect(queue.length, equals(2));

        // 3. Unconstrained (Wi-Fi and sufficient battery) -> Remaining items sync!
        const unconstrainedPolicy = BatteryNetworkPolicy.unconstrained();
        expect(unconstrainedPolicy.isConstrained, isFalse);

        final summaryUnconstrained = await queue.processQueue(
          executor: (m) async {
            processedActions.add(m.id);
            return true;
          },
          policy: unconstrainedPolicy,
          now: now.add(const Duration(seconds: 10)),
        );

        expect(summaryUnconstrained.succeededCount, equals(2));
        expect(
          processedActions,
          equals(['workout_critical', 'profile_normal', 'social_low']),
        );
        expect(queue.isEmpty, isTrue);
      },
    );
  });

  group(
    'OfflineMutationQueue - Conflict Resolution & Audit History (Zero Data Loss)',
    () {
      test(
        'Server newer: server wins (LWW) and client data is preserved in persistent conflict audit history',
        () async {
          final clientTime = DateTime(2026, 10, 7, 15, 0, 0);
          final serverTime = DateTime(2026, 10, 7, 15, 5, 0); // 5 minutes newer

          final clientMutation = OfflineMutation(
            id: 'conflict_test_001',
            action: 'update_personal_best',
            payload: {'10k_pb': '00:38:12', 'shoes': 'Alphafly 3'},
            timestamp: clientTime,
          );

          final serverData = {
            '10k_pb': '00:37:45',
            'shoes': 'Vaporfly 3',
            'verified_by': 'race_timing_chip',
          };

          final result = await queue.resolveConflict(
            clientMutation: clientMutation,
            serverData: serverData,
            serverTimestamp: serverTime,
          );

          // Server state won because server timestamp is newer
          expect(result.choice, equals(ConflictResolutionChoice.serverWins));
          expect(result.winningPayload, equals(serverData));
          expect(result.clientDataArchived, isTrue);

          // Verify conflict audit log preserved the client payload without silent loss
          final history = await queue.getConflictHistory();
          expect(history.length, equals(1));

          final record = history.first;
          expect(record.mutationId, equals('conflict_test_001'));
          expect(
            record.resolution,
            equals(ConflictResolutionChoice.serverWins),
          );
          expect(
            record.clientPayload,
            equals({'10k_pb': '00:38:12', 'shoes': 'Alphafly 3'}),
          );
          expect(record.serverPayload, equals(serverData));
          expect(record.clientTimestamp, equals(clientTime));
          expect(record.serverTimestamp, equals(serverTime));
          expect(record.reason, contains('Server timestamp'));
          expect(record.reason, contains('safely preserved in audit history'));

          // Verify conflicts persist across simulated app restart
          queue.resetForTesting();
          await queue.init();
          final reloadedHistory = await queue.getConflictHistory();
          expect(reloadedHistory.length, equals(1));
          expect(
            reloadedHistory.first.clientPayload['10k_pb'],
            equals('00:38:12'),
          );
        },
      );

      test(
        'Client newer: client wins (LWW) and conflict is recorded in audit log',
        () async {
          final clientTime = DateTime(2026, 10, 7, 16, 10, 0);
          final serverTime = DateTime(
            2026,
            10,
            7,
            16,
            0,
            0,
          ); // 10 minutes older

          final clientMutation = OfflineMutation(
            id: 'conflict_test_002',
            action: 'update_weight',
            payload: {'weight_kg': 68.4},
            timestamp: clientTime,
          );

          final serverData = {'weight_kg': 69.1};

          final result = await queue.resolveConflict(
            clientMutation: clientMutation,
            serverData: serverData,
            serverTimestamp: serverTime,
          );

          expect(result.choice, equals(ConflictResolutionChoice.clientWins));
          expect(result.winningPayload, equals({'weight_kg': 68.4}));
          expect(result.clientDataArchived, isFalse);

          final history = await queue.getConflictHistory();
          expect(history.length, equals(1));
          expect(
            history.first.resolution,
            equals(ConflictResolutionChoice.clientWins),
          );
          expect(history.first.reason, contains('Client timestamp'));
        },
      );
    },
  );

  group('OfflineMutationQueue - Management Helpers', () {
    test('Remove by ID and clear queue operate properly', () async {
      final now = DateTime(2026, 10, 7, 11, 0, 0);

      await queue.enqueue(
        OfflineMutation(
          id: 'item_a',
          action: 'action_a',
          payload: {},
          timestamp: now,
        ),
      );
      await queue.enqueue(
        OfflineMutation(
          id: 'item_b',
          action: 'action_b',
          payload: {},
          timestamp: now,
        ),
      );

      expect(queue.length, equals(2));

      final removed = await queue.remove('item_a');
      expect(removed, isTrue);
      expect(queue.length, equals(1));
      expect(queue.peek()?.id, equals('item_b'));

      final removedMissing = await queue.remove('non_existent');
      expect(removedMissing, isFalse);

      await queue.clear();
      expect(queue.isEmpty, isTrue);
    });
  });
}
