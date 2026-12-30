import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../aws/aws_backup_service.dart';
import '../crash_reporting_service.dart';
import '../security/secure_storage_service.dart';

/// Priority of offline mutations to determine sync behavior under
/// battery and network constraints.
enum MutationPriority {
  /// Critical data that must sync even on low battery (<20%) or mobile data.
  /// Examples: completed workouts, active GPS tracks, biometrics, race finishes.
  critical,

  /// Standard application data that can wait for Wi-Fi or charging.
  /// Examples: athlete profile updates, cosmetic preferences, habit checks.
  normal,

  /// Low priority / non-urgent data deferred to unmetered network.
  /// Examples: social cheers, leaderboard pre-fetch, telemetry.
  low,
}

/// Lifecycle status of an individual queued mutation.
enum MutationStatus {
  /// Waiting in queue to be dispatched.
  pending,

  /// Currently being transmitted to server.
  inFlight,

  /// Failed transiently, waiting for backoff timer to retry.
  failed,

  /// Successfully processed and synced.
  completed,

  /// Reached maximum retry limit (8 attempts). Requires escalation
  /// to the UI status bar / user notice.
  escalated,
}

/// A persistent offline mutation representing an action to be synchronized
/// with the backend server.
class OfflineMutation {
  OfflineMutation({
    required this.id,
    required this.action,
    required this.payload,
    required this.timestamp,
    this.priority = MutationPriority.normal,
    this.retryCount = 0,
    this.status = MutationStatus.pending,
    this.lastError,
    this.lastAttemptAt,
    this.maxRetries = 8,
    this.ownerUserId,
  });

  /// Deterministic unique identifier (e.g., 'workout_20261007_12345').
  /// Used for strict deduplication.
  final String id;

  /// Semantic action name (e.g., 'save_workout', 'update_profile').
  final String action;

  /// Mutation payload data.
  final Map<String, dynamic> payload;

  /// Client timestamp when the mutation occurred locally.
  final DateTime timestamp;

  /// Priority of this mutation.
  final MutationPriority priority;

  /// Number of times synchronization has been attempted.
  final int retryCount;

  /// Current processing status.
  final MutationStatus status;

  /// Error message from the most recent failed attempt.
  final String? lastError;

  /// Timestamp of the most recent sync attempt.
  final DateTime? lastAttemptAt;

  /// Maximum allowed retries before escalation (default: 8).
  final int maxRetries;

  /// Authenticated user ID owning this mutation when enqueued (optional for
  /// backward compatibility with legacy persisted queue entries).
  final String? ownerUserId;

  bool get isCritical => priority == MutationPriority.critical;

  bool get isEscalated =>
      status == MutationStatus.escalated || retryCount >= maxRetries;

  OfflineMutation copyWith({
    String? id,
    String? action,
    Map<String, dynamic>? payload,
    DateTime? timestamp,
    MutationPriority? priority,
    int? retryCount,
    MutationStatus? status,
    String? lastError,
    DateTime? lastAttemptAt,
    int? maxRetries,
    String? ownerUserId,
  }) {
    return OfflineMutation(
      id: id ?? this.id,
      action: action ?? this.action,
      payload: payload ?? this.payload,
      timestamp: timestamp ?? this.timestamp,
      priority: priority ?? this.priority,
      retryCount: retryCount ?? this.retryCount,
      status: status ?? this.status,
      lastError: lastError ?? this.lastError,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      maxRetries: maxRetries ?? this.maxRetries,
      ownerUserId: ownerUserId ?? this.ownerUserId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'action': action,
      'payload': payload,
      'timestamp': timestamp.toIso8601String(),
      'priority': priority.name,
      'retryCount': retryCount,
      'status': status.name,
      'lastError': lastError,
      'lastAttemptAt': lastAttemptAt?.toIso8601String(),
      'maxRetries': maxRetries,
      if (ownerUserId != null) 'ownerUserId': ownerUserId,
    };
  }

  factory OfflineMutation.fromJson(Map<String, dynamic> json) {
    return OfflineMutation(
      id: json['id'] as String,
      action: json['action'] as String,
      payload: Map<String, dynamic>.from(json['payload'] as Map),
      timestamp: DateTime.parse(json['timestamp'] as String),
      priority: MutationPriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => MutationPriority.normal,
      ),
      retryCount: (json['retryCount'] as num?)?.toInt() ?? 0,
      status: MutationStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => MutationStatus.pending,
      ),
      lastError: json['lastError'] as String?,
      lastAttemptAt: json['lastAttemptAt'] != null
          ? DateTime.parse(json['lastAttemptAt'] as String)
          : null,
      maxRetries: (json['maxRetries'] as num?)?.toInt() ?? 8,
      ownerUserId: json['ownerUserId'] as String?,
    );
  }

  @override
  String toString() =>
      'OfflineMutation(id: $id, action: $action, priority: ${priority.name}, retries: $retryCount/$maxRetries, status: ${status.name})';
}

/// Policy describing device battery level and network connectivity
/// to gate offline synchronization.
class BatteryNetworkPolicy {
  const BatteryNetworkPolicy({
    this.batteryLevel = 1.0,
    this.isCharging = false,
    this.isCellular = false,
    this.isConnected = true,
  });

  /// Factory for completely unconstrained environment (Wi-Fi, 100% battery).
  const BatteryNetworkPolicy.unconstrained()
    : batteryLevel = 1.0,
      isCharging = false,
      isCellular = false,
      isConnected = true;

  /// Battery level represented as a fraction between 0.0 and 1.0 (e.g. 0.18 = 18%).
  final double batteryLevel;

  /// Whether the device is currently plugged in / charging.
  final bool isCharging;

  /// Whether the active network is metered cellular / mobile data.
  final bool isCellular;

  /// Whether the device has active network connectivity.
  final bool isConnected;

  /// Low battery threshold: below 20% (0.20) and not charging.
  bool get isLowBattery => batteryLevel < 0.20 && !isCharging;

  /// Returns true when conditions are constrained (either low battery or cellular).
  bool get isConstrained => !isConnected || isLowBattery || isCellular;

  /// Determines if a specific mutation is allowed to sync under current conditions.
  /// On constrained conditions (<20% battery or cellular), ONLY critical data syncs.
  bool canSync(OfflineMutation mutation) {
    if (!isConnected) return false;
    if (isConstrained) {
      return mutation.isCritical;
    }
    return true;
  }

  /// Human-readable explanation of why a non-critical sync is deferred.
  String get constraintReason {
    if (!isConnected) return 'offline';
    if (isLowBattery) return 'low_battery';
    if (isCellular) return 'cellular_data';
    return 'none';
  }
}

/// Result of resolving a divergence between client and server data.
enum ConflictResolutionChoice {
  /// Server state was newer; server state won.
  serverWins,

  /// Client state was newer or equal; client state won.
  clientWins,

  /// Merged payload applied.
  merged,
}

/// Audit record capturing conflict details to ensure zero silent data loss.
class ConflictRecord {
  const ConflictRecord({
    required this.conflictId,
    required this.mutationId,
    required this.action,
    required this.clientTimestamp,
    required this.serverTimestamp,
    required this.clientPayload,
    required this.serverPayload,
    required this.resolution,
    required this.reason,
    required this.resolvedAt,
  });

  final String conflictId;
  final String mutationId;
  final String action;
  final DateTime clientTimestamp;
  final DateTime serverTimestamp;
  final Map<String, dynamic> clientPayload;
  final Map<String, dynamic> serverPayload;
  final ConflictResolutionChoice resolution;
  final String reason;
  final DateTime resolvedAt;

  Map<String, dynamic> toJson() {
    return {
      'conflictId': conflictId,
      'mutationId': mutationId,
      'action': action,
      'clientTimestamp': clientTimestamp.toIso8601String(),
      'serverTimestamp': serverTimestamp.toIso8601String(),
      'clientPayload': clientPayload,
      'serverPayload': serverPayload,
      'resolution': resolution.name,
      'reason': reason,
      'resolvedAt': resolvedAt.toIso8601String(),
    };
  }

  factory ConflictRecord.fromJson(Map<String, dynamic> json) {
    return ConflictRecord(
      conflictId: json['conflictId'] as String,
      mutationId: json['mutationId'] as String,
      action: json['action'] as String,
      clientTimestamp: DateTime.parse(json['clientTimestamp'] as String),
      serverTimestamp: DateTime.parse(json['serverTimestamp'] as String),
      clientPayload: Map<String, dynamic>.from(json['clientPayload'] as Map),
      serverPayload: Map<String, dynamic>.from(json['serverPayload'] as Map),
      resolution: ConflictResolutionChoice.values.firstWhere(
        (e) => e.name == json['resolution'],
        orElse: () => ConflictResolutionChoice.serverWins,
      ),
      reason: json['reason'] as String,
      resolvedAt: DateTime.parse(json['resolvedAt'] as String),
    );
  }
}

/// Output of a conflict resolution operation.
class ConflictResolutionResult {
  const ConflictResolutionResult({
    required this.choice,
    required this.winningPayload,
    required this.conflictRecord,
    required this.clientDataArchived,
  });

  final ConflictResolutionChoice choice;
  final Map<String, dynamic> winningPayload;
  final ConflictRecord conflictRecord;

  /// True when server won, indicating client data was safely archived
  /// into persistent conflict history rather than silently discarded.
  final bool clientDataArchived;
}

/// Reactive snapshot of queue health and status for UI displays.
class QueueStatusSnapshot {
  const QueueStatusSnapshot({
    required this.pendingCount,
    required this.escalatedCount,
    required this.hasEscalated,
    this.statusBarMessage,
    this.lastError,
    this.lastSyncTime,
  });

  final int pendingCount;
  final int escalatedCount;
  final bool hasEscalated;
  final String? statusBarMessage;
  final String? lastError;
  final DateTime? lastSyncTime;

  static const QueueStatusSnapshot idle = QueueStatusSnapshot(
    pendingCount: 0,
    escalatedCount: 0,
    hasEscalated: false,
    statusBarMessage: null,
  );
}

/// Summary result from executing [OfflineMutationQueue.processQueue].
class QueueProcessingSummary {
  const QueueProcessingSummary({
    required this.processedCount,
    required this.succeededCount,
    required this.failedCount,
    required this.deferredCount,
    required this.escalatedCount,
  });

  final int processedCount;
  final int succeededCount;
  final int failedCount;
  final int deferredCount;
  final int escalatedCount;
}

/// Central hardened Offline Mutation Queue service.
///
/// Guarantees:
/// 1. Every offline change survives app restarts (persisted in SharedPreferences).
/// 2. Strict FIFO execution order.
/// 3. Zero duplicate operations (deduplication via unique mutation IDs).
/// 4. Exponential backoff (1s, 2s, 4s, ..., capped at 5 minutes / 300s).
/// 5. Escalation after 8 failed attempts into a visible status state (max_retries_exceeded).
/// 6. Battery & Network awareness: on <20% battery or cellular data, only critical
///    mutations (workouts) sync, non-critical items are deferred.
/// 7. Conflict resolution: Last-Write-Wins based on timestamp with full conflict
///    audit logging to eliminate silent user data loss.
class OfflineMutationQueue {
  OfflineMutationQueue._();
  static final OfflineMutationQueue instance = OfflineMutationQueue._();

  static const String kQueuePrefKey = 'runcyra_offline_mutation_queue_v1';
  static const String kConflictsPrefKey = 'runcyra_offline_conflicts_log_v1';

  static const int maxRetries = 8;
  static const int maxBackoffSeconds = 300; // 5 minutes

  final List<OfflineMutation> _queue = [];
  final List<ConflictRecord> _conflictLog = [];

  bool _isInitialized = false;
  Future<void>? _initFuture;

  final ValueNotifier<QueueStatusSnapshot> statusNotifier =
      ValueNotifier<QueueStatusSnapshot>(QueueStatusSnapshot.idle);

  bool get isInitialized => _isInitialized;
  int get length => _queue.length;
  bool get isEmpty => _queue.isEmpty;
  bool get isNotEmpty => _queue.isNotEmpty;

  /// Unmodifiable view of currently queued mutations (FIFO order).
  List<OfflineMutation> get mutations => List.unmodifiable(_queue);

  /// Unmodifiable view of recorded conflict history.
  List<ConflictRecord> get conflicts => List.unmodifiable(_conflictLog);

  /// True if any queued mutation has exceeded max retries and requires escalation.
  bool get hasEscalatedMutations => _queue.any((m) => m.isEscalated);

  /// Status message for the UI status bar / warning banner.
  String? get statusBarMessage => statusNotifier.value.statusBarMessage;

  /// Initializes the queue and conflict logs from persistent storage.
  Future<void> init() {
    if (_isInitialized) return Future.value();
    return _initFuture ??= _doInit();
  }

  static const int _isolateThresholdChars = 4096;

  static List<dynamic> _decodeJsonListIsolate(String raw) =>
      json.decode(raw) as List<dynamic>;

  static String _encodeMutationsIsolate(List<OfflineMutation> items) =>
      json.encode(items.map((m) => m.toJson()).toList(growable: false));

  static String _encodeConflictsIsolate(List<ConflictRecord> items) =>
      json.encode(items.map((c) => c.toJson()).toList(growable: false));

  bool _epochsMatch({
    int? expectedWipeEpoch,
    int? expectedCacheEpoch,
    int? expectedStorageEpoch,
  }) {
    if (expectedWipeEpoch != null &&
        expectedWipeEpoch != AwsBackupService.instance.wipeEpoch) {
      return false;
    }
    if (expectedCacheEpoch != null && expectedCacheEpoch != _cacheEpoch) {
      return false;
    }
    if (expectedStorageEpoch != null &&
        expectedStorageEpoch != SecureStorageService.instance.clearEpoch) {
      return false;
    }
    return true;
  }

  Future<void> _doInit() async {
    final initCacheEpoch = _cacheEpoch;
    final initWipeEpoch = AwsBackupService.instance.wipeEpoch;
    try {
      final storage = SecureStorageService.instance;
      // Read queue and conflict log concurrently instead of sequentially.
      final queueFuture = storage.getStringMigrated(kQueuePrefKey);
      final conflictsFuture = storage.getStringMigrated(kConflictsPrefKey);
      final rawQueue = await queueFuture;
      final rawConflicts = await conflictsFuture;

      if (!_epochsMatch(
        expectedWipeEpoch: initWipeEpoch,
        expectedCacheEpoch: initCacheEpoch,
      )) {
        return;
      }

      if (rawQueue != null && rawQueue.isNotEmpty) {
        final List<dynamic> decoded = rawQueue.length >= _isolateThresholdChars
            ? await compute(_decodeJsonListIsolate, rawQueue)
            : _decodeJsonListIsolate(rawQueue);
        if (!_epochsMatch(
          expectedWipeEpoch: initWipeEpoch,
          expectedCacheEpoch: initCacheEpoch,
        )) {
          return;
        }
        _queue.clear();
        final Set<String> seenIds = <String>{};
        for (final item in decoded) {
          try {
            final mutation = OfflineMutation.fromJson(
              item as Map<String, dynamic>,
            );
            // Strict deduplication on reload: keep first occurrence
            if (!seenIds.contains(mutation.id)) {
              seenIds.add(mutation.id);
              _queue.add(mutation);
            }
          } catch (e) {
            debugPrint(
              '[OfflineMutationQueue] Error parsing mutation item: $e',
            );
          }
        }
      }

      if (rawConflicts != null && rawConflicts.isNotEmpty) {
        final List<dynamic> decodedConflicts =
            rawConflicts.length >= _isolateThresholdChars
            ? await compute(_decodeJsonListIsolate, rawConflicts)
            : _decodeJsonListIsolate(rawConflicts);
        if (!_epochsMatch(
          expectedWipeEpoch: initWipeEpoch,
          expectedCacheEpoch: initCacheEpoch,
        )) {
          return;
        }
        _conflictLog.clear();
        for (final item in decodedConflicts) {
          try {
            _conflictLog.add(
              ConflictRecord.fromJson(item as Map<String, dynamic>),
            );
          } catch (e) {
            debugPrint('[OfflineMutationQueue] Error parsing conflict log: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('[OfflineMutationQueue] Encrypted storage load error: $e');
    }
    if (!_epochsMatch(
      expectedWipeEpoch: initWipeEpoch,
      expectedCacheEpoch: initCacheEpoch,
    )) {
      return;
    }
    _isInitialized = true;
    _updateStatus();
    debugPrint(
      '[OfflineMutationQueue] Initialized: ${_queue.length} mutations, ${_conflictLog.length} conflicts.',
    );
  }

  /// Enqueues a new mutation with strict deduplication and FIFO order.
  /// Returns `true` if enqueued, or `false` if rejected as a duplicate or stale
  /// across a sign-out / local-wipe epoch boundary.
  Future<bool> enqueue(
    OfflineMutation mutation, {
    int? expectedWipeEpoch,
    int? expectedCacheEpoch,
    int? expectedStorageEpoch,
  }) async {
    final targetWipeEpoch =
        expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    final targetCacheEpoch = expectedCacheEpoch ?? _cacheEpoch;
    final targetStorageEpoch =
        expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;

    if (!_epochsMatch(
      expectedWipeEpoch: targetWipeEpoch,
      expectedCacheEpoch: targetCacheEpoch,
      expectedStorageEpoch: targetStorageEpoch,
    )) {
      return false;
    }

    await init();

    if (!_epochsMatch(
      expectedWipeEpoch: targetWipeEpoch,
      expectedCacheEpoch: targetCacheEpoch,
      expectedStorageEpoch: targetStorageEpoch,
    )) {
      return false;
    }

    // Deduplication check: reject if an operation with the same ID already exists
    final exists = _queue.any((m) => m.id == mutation.id);
    if (exists) {
      debugPrint(
        '[OfflineMutationQueue] Deduplicated: Mutation ${mutation.id} already exists in queue.',
      );
      return false;
    }

    // Append to end of queue to maintain strict FIFO order
    _queue.add(mutation);
    await _persistQueue(
      expectedWipeEpoch: targetWipeEpoch,
      expectedCacheEpoch: targetCacheEpoch,
      expectedStorageEpoch: targetStorageEpoch,
    );
    if (!_epochsMatch(
      expectedWipeEpoch: targetWipeEpoch,
      expectedCacheEpoch: targetCacheEpoch,
      expectedStorageEpoch: targetStorageEpoch,
    )) {
      return false;
    }
    _updateStatus();
    return true;
  }

  /// Peeks at the head of the queue (oldest pending mutation, FIFO) without removing.
  OfflineMutation? peek() {
    if (_queue.isEmpty) return null;
    return _queue.first;
  }

  /// Dequeues and removes the oldest mutation from the head of the queue (FIFO).
  Future<OfflineMutation?> dequeue() async {
    await init();
    if (_queue.isEmpty) return null;
    final removed = _queue.removeAt(0);
    await _persistQueue();
    _updateStatus();
    return removed;
  }

  /// Removes a specific mutation by its unique ID.
  Future<bool> remove(String id) async {
    await init();
    final index = _queue.indexWhere((m) => m.id == id);
    if (index == -1) return false;
    _queue.removeAt(index);
    await _persistQueue();
    _updateStatus();
    return true;
  }

  /// Clears all mutations from the queue.
  Future<void> clear() async {
    await init();
    _queue.clear();
    await _persistQueue();
    _updateStatus();
  }

  /// Computes the exponential backoff delay based on the retry attempt:
  /// - Attempt 1: 1s
  /// - Attempt 2: 2s
  /// - Attempt 3: 4s
  /// - Attempt 4: 8s
  /// - Attempt 5: 16s
  /// - Attempt 6: 32s
  /// - Attempt 7: 64s
  /// - Attempt 8: 128s
  /// - Capped at max 300s (5 minutes).
  Duration calculateBackoff(int retryCount) {
    if (retryCount <= 0) return const Duration(seconds: 1);
    final exponent = retryCount - 1;
    // Guard against shift overflow
    final clampedExponent = exponent > 30 ? 30 : exponent;
    final seconds = 1 * (1 << clampedExponent);
    final cappedSeconds = math.min(seconds, maxBackoffSeconds);
    return Duration(seconds: cappedSeconds);
  }

  /// Resolves conflicts between client and server states using Last-Write-Wins (LWW).
  ///
  /// Guarantees:
  /// - Server timestamp strictly newer -> Server wins. Client data is archived
  ///   into the persistent conflict history so user data is NEVER lost silently.
  /// - Client timestamp newer or equal -> Client wins.
  Future<ConflictResolutionResult> resolveConflict({
    required OfflineMutation clientMutation,
    required Map<String, dynamic> serverData,
    required DateTime serverTimestamp,
    String? reasonNotes,
  }) async {
    await init();

    final clientTimestamp = clientMutation.timestamp;
    final bool serverWins = serverTimestamp.isAfter(clientTimestamp);

    final resolutionChoice = serverWins
        ? ConflictResolutionChoice.serverWins
        : ConflictResolutionChoice.clientWins;

    final defaultReason = serverWins
        ? 'Server timestamp (${serverTimestamp.toIso8601String()}) is newer than client (${clientTimestamp.toIso8601String()}). Server state chosen (LWW); client payload safely preserved in audit history.'
        : 'Client timestamp (${clientTimestamp.toIso8601String()}) is newer than or equal to server (${serverTimestamp.toIso8601String()}). Client mutation applied (LWW).';

    final conflictRecord = ConflictRecord(
      conflictId:
          'conflict_${clientMutation.id}_${DateTime.now().microsecondsSinceEpoch}',
      mutationId: clientMutation.id,
      action: clientMutation.action,
      clientTimestamp: clientTimestamp,
      serverTimestamp: serverTimestamp,
      clientPayload: clientMutation.payload,
      serverPayload: serverData,
      resolution: resolutionChoice,
      reason: reasonNotes ?? defaultReason,
      resolvedAt: DateTime.now(),
    );

    await recordConflict(conflictRecord);

    return ConflictResolutionResult(
      choice: resolutionChoice,
      winningPayload: serverWins ? serverData : clientMutation.payload,
      conflictRecord: conflictRecord,
      clientDataArchived: serverWins,
    );
  }

  /// Appends a conflict record to the persistent audit history.
  Future<void> recordConflict(ConflictRecord conflict) async {
    await init();
    _conflictLog.add(conflict);
    await _persistConflicts();
  }

  /// Retrieves the persisted conflict audit history.
  Future<List<ConflictRecord>> getConflictHistory() async {
    await init();
    return List.unmodifiable(_conflictLog);
  }

  /// Clears the conflict history log.
  Future<void> clearConflictHistory() async {
    await init();
    _conflictLog.clear();
    await _persistConflicts();
  }

  /// Processes queued mutations sequentially in strict FIFO order, respecting:
  /// - Battery & Network policy (defers non-critical when low battery or on mobile data)
  /// - Exponential backoff delays
  /// - Max retry escalation (escalates after 8 failed attempts)
  Future<QueueProcessingSummary> processQueue({
    required Future<bool> Function(OfflineMutation mutation) executor,
    BatteryNetworkPolicy policy = const BatteryNetworkPolicy.unconstrained(),
    DateTime? now,
  }) async {
    final startWipeEpoch = AwsBackupService.instance.wipeEpoch;
    final startCacheEpoch = _cacheEpoch;
    final startStorageEpoch = SecureStorageService.instance.clearEpoch;

    await init();

    if (!_epochsMatch(
      expectedWipeEpoch: startWipeEpoch,
      expectedCacheEpoch: startCacheEpoch,
      expectedStorageEpoch: startStorageEpoch,
    )) {
      return const QueueProcessingSummary(
        processedCount: 0,
        succeededCount: 0,
        failedCount: 0,
        deferredCount: 0,
        escalatedCount: 0,
      );
    }

    final currentTime = now ?? DateTime.now();
    if (_queue.isEmpty) {
      return const QueueProcessingSummary(
        processedCount: 0,
        succeededCount: 0,
        failedCount: 0,
        deferredCount: 0,
        escalatedCount: 0,
      );
    }

    int processed = 0;
    int succeeded = 0;
    int failed = 0;
    int deferred = 0;
    int escalated = 0;
    bool dirty = false;

    // Snapshot current keys to iterate safely while preserving FIFO
    final itemsToProcess = List<OfflineMutation>.from(_queue);

    for (final mutation in itemsToProcess) {
      if (!_epochsMatch(
        expectedWipeEpoch: startWipeEpoch,
        expectedCacheEpoch: startCacheEpoch,
        expectedStorageEpoch: startStorageEpoch,
      )) {
        return QueueProcessingSummary(
          processedCount: processed,
          succeededCount: succeeded,
          failedCount: failed,
          deferredCount: deferred,
          escalatedCount: escalated,
        );
      }

      // 1. Check Battery & Network constraints
      if (!policy.canSync(mutation)) {
        deferred++;
        continue;
      }

      // 2. Check if already escalated
      if (mutation.isEscalated) {
        escalated++;
        continue;
      }

      // 3. Check exponential backoff delay
      if (mutation.lastAttemptAt != null) {
        final backoff = calculateBackoff(mutation.retryCount);
        final elapsed = currentTime.difference(mutation.lastAttemptAt!);
        if (elapsed < backoff) {
          // Backoff timer not yet expired
          deferred++;
          continue;
        }
      }

      // 4. Execute mutation
      processed++;
      bool success = false;
      String? errorMessage;

      try {
        success = await executor(mutation);
      } catch (e, st) {
        success = false;
        errorMessage = e.toString();
        CrashReportingService.instance.recordError(
          e,
          st,
          reason:
              'OfflineMutationQueue executor exception for ${mutation.action}',
          customContext: {'mutationId': mutation.id, 'action': mutation.action},
        );
      }

      if (!_epochsMatch(
        expectedWipeEpoch: startWipeEpoch,
        expectedCacheEpoch: startCacheEpoch,
        expectedStorageEpoch: startStorageEpoch,
      )) {
        return QueueProcessingSummary(
          processedCount: processed,
          succeededCount: succeeded,
          failedCount: failed,
          deferredCount: deferred,
          escalatedCount: escalated,
        );
      }

      final currentIndex = _queue.indexWhere((m) => m.id == mutation.id);
      if (currentIndex == -1) {
        // Mutation was removed externally
        continue;
      }

      if (success) {
        succeeded++;
        dirty = true;
        // Successfully synced: remove from queue (FIFO dequeue)
        _queue.removeAt(currentIndex);
      } else {
        failed++;
        dirty = true;
        final newRetryCount = mutation.retryCount + 1;
        final bool shouldEscalate = newRetryCount >= maxRetries;

        final updatedMutation = mutation.copyWith(
          retryCount: newRetryCount,
          lastAttemptAt: currentTime,
          lastError: errorMessage ?? 'Sync executor returned false',
          status: shouldEscalate
              ? MutationStatus.escalated
              : MutationStatus.failed,
        );

        _queue[currentIndex] = updatedMutation;

        if (shouldEscalate) {
          escalated++;
          CrashReportingService.instance.recordError(
            'Offline mutation exceeded max retries: ${mutation.action} (${mutation.id})',
            null,
            reason: 'max_retries_exceeded',
            severity: ErrorSeverity.warning,
            customContext: {
              'mutationId': mutation.id,
              'action': mutation.action,
            },
          );
        }
      }
    }

    if (dirty &&
        _epochsMatch(
          expectedWipeEpoch: startWipeEpoch,
          expectedCacheEpoch: startCacheEpoch,
          expectedStorageEpoch: startStorageEpoch,
        )) {
      await _persistQueue(
        expectedWipeEpoch: startWipeEpoch,
        expectedCacheEpoch: startCacheEpoch,
        expectedStorageEpoch: startStorageEpoch,
      );
      if (_epochsMatch(
        expectedWipeEpoch: startWipeEpoch,
        expectedCacheEpoch: startCacheEpoch,
        expectedStorageEpoch: startStorageEpoch,
      )) {
        _updateStatus(lastSyncTime: currentTime);
      }
    }

    return QueueProcessingSummary(
      processedCount: processed,
      succeededCount: succeeded,
      failedCount: failed,
      deferredCount: deferred,
      escalatedCount: escalated,
    );
  }

  void _updateStatus({DateTime? lastSyncTime}) {
    final pendingCount = _queue.length;
    final escalatedItems = _queue.where((m) => m.isEscalated).toList();
    final hasEscalated = escalatedItems.isNotEmpty;

    String? statusMessage;
    if (hasEscalated) {
      final item = escalatedItems.first;
      statusMessage =
          'max_retries_exceeded: Synchronizace selhala po $maxRetries pokusech (${item.action}: ${item.id}).';
    }

    statusNotifier.value = QueueStatusSnapshot(
      pendingCount: pendingCount,
      escalatedCount: escalatedItems.length,
      hasEscalated: hasEscalated,
      statusBarMessage: statusMessage,
      lastError: escalatedItems.isNotEmpty
          ? escalatedItems.first.lastError
          : null,
      lastSyncTime: lastSyncTime ?? statusNotifier.value.lastSyncTime,
    );
  }

  Future<void> _persistQueue({
    int? expectedWipeEpoch,
    int? expectedCacheEpoch,
    int? expectedStorageEpoch,
  }) async {
    try {
      final wipeEpoch =
          expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
      final epoch = expectedCacheEpoch ?? _cacheEpoch;
      final storageEpoch =
          expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;
      if (!_epochsMatch(
        expectedWipeEpoch: wipeEpoch,
        expectedCacheEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      )) {
        return;
      }
      final snapshot = List<OfflineMutation>.from(_queue, growable: false);
      final encoded = snapshot.length >= 20
          ? await compute(_encodeMutationsIsolate, snapshot)
          : _encodeMutationsIsolate(snapshot);
      if (!_epochsMatch(
        expectedWipeEpoch: wipeEpoch,
        expectedCacheEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      )) {
        return;
      }
      await SecureStorageService.instance.putAndPurgeLegacy(
        kQueuePrefKey,
        encoded,
        expectedEpoch: storageEpoch,
      );
    } catch (e) {
      debugPrint('[OfflineMutationQueue] Failed to persist queue: $e');
    }
  }

  Future<void> _persistConflicts({
    int? expectedWipeEpoch,
    int? expectedCacheEpoch,
    int? expectedStorageEpoch,
  }) async {
    try {
      final wipeEpoch =
          expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
      final epoch = expectedCacheEpoch ?? _cacheEpoch;
      final storageEpoch =
          expectedStorageEpoch ?? SecureStorageService.instance.clearEpoch;
      if (!_epochsMatch(
        expectedWipeEpoch: wipeEpoch,
        expectedCacheEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      )) {
        return;
      }
      final snapshot = List<ConflictRecord>.from(_conflictLog, growable: false);
      final encoded = snapshot.length >= 20
          ? await compute(_encodeConflictsIsolate, snapshot)
          : _encodeConflictsIsolate(snapshot);
      if (!_epochsMatch(
        expectedWipeEpoch: wipeEpoch,
        expectedCacheEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
      )) {
        return;
      }
      await SecureStorageService.instance.putAndPurgeLegacy(
        kConflictsPrefKey,
        encoded,
        expectedEpoch: storageEpoch,
      );
    } catch (e) {
      debugPrint('[OfflineMutationQueue] Failed to persist conflicts: $e');
    }
  }

  int _cacheEpoch = 0;

  int get cacheEpoch => _cacheEpoch;

  /// Clears all in-memory queued mutations and conflict history (used on sign-out).
  void resetInMemoryState() {
    _cacheEpoch++;
    _queue.clear();
    _conflictLog.clear();
    _isInitialized = false;
    _initFuture = null;
    statusNotifier.value = QueueStatusSnapshot.idle;
  }

  @visibleForTesting
  void resetForTesting() => resetInMemoryState();
}
