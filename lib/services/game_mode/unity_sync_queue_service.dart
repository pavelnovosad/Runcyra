import '../../models/pending_sync_transaction.dart';
import '../json_local_store.dart';

class UnitySyncQueueService {
  UnitySyncQueueService._();
  static final UnitySyncQueueService instance = UnitySyncQueueService._();

  static const String _syncQueueKey = 'unity_pending_sync_queue';
  final JsonLocalListStore<PendingSyncTransaction> _store =
      JsonLocalListStore<PendingSyncTransaction>(
        key: _syncQueueKey,
        fromJson: PendingSyncTransaction.fromJson,
        toJson: (item) => item.toJson(),
      );
  int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _store.clearCache();
  }

  /// Retrieve all transactions in the queue (raw-list-validated cache).
  Future<List<PendingSyncTransaction>> getTransactions() => _store.load();

  /// Add a new transaction to the queue
  Future<void> addTransaction(PendingSyncTransaction transaction) async {
    final epoch = _cacheEpoch;
    final transactions = await getTransactions();
    if (epoch != _cacheEpoch) return;

    // Check if transaction already exists to prevent duplicate entries
    if (transactions.any(
      (t) => t.id == transaction.id || t.workoutId == transaction.workoutId,
    )) {
      return;
    }

    transactions.add(transaction);
    await _saveTransactions(transactions, expectedEpoch: epoch);
  }

  /// Batch-remove all transactions whose ids are in [processedIds] (single write).
  Future<void> removeProcessedIds(Set<String> processedIds) async {
    if (processedIds.isEmpty) return;
    final epoch = _cacheEpoch;
    final transactions = await getTransactions();
    if (epoch != _cacheEpoch) return;
    final remaining = transactions
        .where((t) => !t.isProcessed && !processedIds.contains(t.id))
        .toList();
    if (remaining.length != transactions.length) {
      await _saveTransactions(remaining, expectedEpoch: epoch);
    }
  }

  Future<void> _saveTransactions(
    List<PendingSyncTransaction> list, {
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    await _store.save(list);
  }
}
