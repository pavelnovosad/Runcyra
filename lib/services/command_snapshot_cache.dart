import '../models/user_profile.dart';
import 'app_refresh_service.dart';

/// Canonical cache-key derivation for command services scoped by [UserProfile].
String commandProfileCacheKey(UserProfile profile) =>
    '${profile.name}|${profile.level}|${profile.totalXp}|'
    '${profile.unlockedChallenges.length}|${profile.pinnedChallenges.length}';

/// Shared TTL + single-flight + epoch-safe snapshot cache for command services.
///
/// Guarantees:
/// - `forceRefresh: true` bumps [_cacheEpoch] immediately so stale in-flight
///   completions never overwrite newer results.
/// - `whenComplete` checks `identical(_inFlightBuild, future)` before clearing
///   the in-flight reference, preventing overlapping refreshes from dropping a
///   newer request.
/// - Optional [key] isolates snapshots per user profile or input key.
class CommandSnapshotCache<T> {
  CommandSnapshotCache({required this.ttl});

  final Duration ttl;

  T? _cachedSnapshot;
  DateTime? _cachedAt;
  String? _cachedKey;
  Future<T>? _inFlightBuild;
  String? _inFlightKey;
  int _cacheEpoch = 0;

  /// Current cache epoch (incremented on every [clear] or `forceRefresh`).
  int get epoch => _cacheEpoch;

  /// Most recently cached snapshot (if any), ignoring TTL.
  T? get cachedSnapshot => _cachedSnapshot;

  /// Invalidates any cached snapshot and prevents in-flight writes from landing.
  void clear() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cachedAt = null;
    _cachedKey = null;
    _inFlightBuild = null;
    _inFlightKey = null;
  }

  /// Returns a valid cached snapshot, joins an identical in-flight build, or
  /// invokes [compute] with epoch and future-identity safety.
  Future<T> getOrBuild({
    String? key,
    bool forceRefresh = false,
    bool cacheable = true,
    required Future<T> Function(int epoch) compute,
  }) {
    if (!cacheable) {
      return compute(_cacheEpoch);
    }

    if (forceRefresh) {
      _cacheEpoch++;
    } else {
      final snapshot = _cachedSnapshot;
      final cachedAt = _cachedAt;
      if (snapshot != null &&
          cachedAt != null &&
          _cachedKey == key &&
          DateTime.now().difference(cachedAt) < ttl) {
        return Future<T>.value(snapshot);
      }
      final inFlight = _inFlightBuild;
      if (inFlight != null && _inFlightKey == key) {
        return inFlight;
      }
    }

    final epoch = _cacheEpoch;
    late final Future<T> future;
    future = compute(epoch)
        .then((snapshot) {
          if (_cacheEpoch == epoch) {
            _cachedSnapshot = snapshot;
            _cachedAt = DateTime.now();
            _cachedKey = key;
          }
          return snapshot;
        })
        .whenComplete(() {
          if (identical(_inFlightBuild, future)) {
            _inFlightBuild = null;
            _inFlightKey = null;
          }
        });
    _inFlightBuild = future;
    _inFlightKey = key;
    return future;
  }
}

/// Central registry for clearing all initialized command service caches,
/// globally or scoped to one or more [RefreshDomain] values.
class CommandCacheRegistry {
  CommandCacheRegistry._();

  static final List<
    ({CommandSnapshotCache<dynamic> cache, Set<RefreshDomain> domains})
  >
  _entries = [];

  /// Registers [cache] under [domains] and returns it for inline static setup.
  static CommandSnapshotCache<T> register<T>(
    CommandSnapshotCache<T> cache,
    Set<RefreshDomain> domains,
  ) {
    _entries.add((cache: cache, domains: domains));
    return cache;
  }

  /// Clears all registered caches when [domains] is null, empty, or contains
  /// [RefreshDomain.all]; otherwise clears only caches intersecting [domains].
  static void clear({Set<RefreshDomain>? domains}) {
    final clearAll =
        domains == null ||
        domains.isEmpty ||
        domains.contains(RefreshDomain.all);
    for (final entry in _entries) {
      if (clearAll || entry.domains.any(domains.contains)) {
        entry.cache.clear();
      }
    }
  }
}
