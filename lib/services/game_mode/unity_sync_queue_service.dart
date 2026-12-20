import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/pending_sync_transaction.dart';

class UnitySyncQueueService {
  UnitySyncQueueService._();
  static final UnitySyncQueueService instance = UnitySyncQueueService._();

  static const String _syncQueueKey = 'unity_pending_sync_queue';
  List<PendingSyncTransaction>? _cachedTransactions;
  int _cacheEpoch = 0;

  void clearCache() {
    _cacheEpoch++;
    _cachedTransactions = null;
  }

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  /// Retrieve all transactions in the queue (in-memory cached).
  Future<List<PendingSyncTransaction>> getTransactions() async {
    final cached = _cachedTransactions;
    if (cached != null) {
      return List<PendingSyncTransaction>.from(cached);
    }
    final epoch = _cacheEpoch;
    final prefs = await _prefs();
    final rawList = prefs.getStringList(_syncQueueKey) ?? [];

    final transactions = <PendingSyncTransaction>[];
    for (final raw in rawList) {
      try {
        final Map<String, dynamic> decoded =
            jsonDecode(raw) as Map<String, dynamic>;
        transactions.add(PendingSyncTransaction.fromJson(decoded));
      } catch (_) {
        // Skip malformed entries
      }
    }
    if (epoch == _cacheEpoch) {
      _cachedTransactions = List<PendingSyncTransaction>.unmodifiable(
        transactions,
      );
    }
    return List<PendingSyncTransaction>.from(transactions);
  }

  /// Add a new transaction to the queue
  Future<void> addTransaction(PendingSyncTransaction transaction) async {
    final transactions = await getTransactions();

    // Check if transaction already exists to prevent duplicate entries
    if (transactions.any(
      (t) => t.id == transaction.id || t.workoutId == transaction.workoutId,
    )) {
      return;
    }

    transactions.add(transaction);
    await _saveTransactions(transactions);
  }

  /// Mark a specific transaction as processed
  Future<void> markAsProcessed(String id) async {
    final transactions = await getTransactions();
    final index = transactions.indexWhere((t) => t.id == id);
    if (index >= 0) {
      transactions[index] = transactions[index].copyWith(isProcessed: true);
      await _saveTransactions(transactions);
    }
  }

  /// Batch-remove all transactions whose ids are in [processedIds] (single write).
  Future<void> removeProcessedIds(Set<String> processedIds) async {
    if (processedIds.isEmpty) return;
    final transactions = await getTransactions();
    final remaining = transactions
        .where((t) => !t.isProcessed && !processedIds.contains(t.id))
        .toList();
    if (remaining.length != transactions.length) {
      await _saveTransactions(remaining);
    }
  }

  /// Clear all transactions that have been successfully processed
  Future<void> clearProcessedTransactions() async {
    final transactions = await getTransactions();
    final remaining = transactions.where((t) => !t.isProcessed).toList();
    if (remaining.length != transactions.length) {
      await _saveTransactions(remaining);
    }
  }

  Future<void> _saveTransactions(List<PendingSyncTransaction> list) async {
    final epoch = _cacheEpoch;
    final prefs = await _prefs();
    final rawList = list.map((t) => jsonEncode(t.toJson())).toList();
    await prefs.setStringList(_syncQueueKey, rawList);
    if (epoch == _cacheEpoch) {
      _cachedTransactions = List<PendingSyncTransaction>.unmodifiable(list);
    }
  }
}
