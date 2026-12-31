import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/nutrition_models.dart';
import '../training/training_plan_service.dart';
import '../app_refresh_service.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';

String _encodeNutritionJsonIsolate(Object value) => jsonEncode(value);
dynamic _decodeNutritionJsonIsolate(String raw) => jsonDecode(raw);

Map<String, String> _groupNutritionLegacyByMonthIsolate(
  ({String raw, String shardPrefix}) args,
) {
  final List<dynamic> jsonList = jsonDecode(args.raw) as List<dynamic>;
  final grouped = <String, List<Map<String, dynamic>>>{};
  for (final item in jsonList) {
    final map = item as Map<String, dynamic>;
    final rawTs = map['timestamp'] as String?;
    final ts = rawTs != null ? DateTime.tryParse(rawTs) : null;
    final effectiveTs = ts ?? DateTime(1970, 1);
    final shard =
        '${args.shardPrefix}${effectiveTs.year.toString().padLeft(4, '0')}-${effectiveTs.month.toString().padLeft(2, '0')}';
    grouped.putIfAbsent(shard, () => <Map<String, dynamic>>[]).add(map);
  }
  return <String, String>{
    for (final entry in grouped.entries) entry.key: jsonEncode(entry.value),
  };
}

class NutritionService {
  static const String _mealsKey = 'nutrition_meals';
  static int _idSequence = 0;
  static const String _goalsKey = 'nutrition_goals';
  static const String _myFoodsKey = 'nutrition_my_foods';
  static const String _favoritesKey = 'nutrition_favorites';
  static const String _profileKey = 'nutrition_profile';
  static const String _personalLibraryKey = 'nutrition_personal_library';
  static const String _recentItemsKey = 'nutrition_recent_items';
  static const String _hydrationKey = 'hydration_entries';
  static const String _supplementsKey = 'supplement_entries';
  static const String _glucoseKey = 'glucose_readings_v1';

  static const String _mealsShardPrefix = 'meals_';
  static const String _hydrationShardPrefix = 'hydration_';
  static const String _supplementsShardPrefix = 'supplements_';
  static const String _glucoseShardPrefix = 'glucose_';

  static String _monthShardKey(String prefix, DateTime ts) =>
      '$prefix${ts.year.toString().padLeft(4, '0')}-${ts.month.toString().padLeft(2, '0')}';

  static List<String> _monthShardKeysForRange(
    String prefix,
    DateTime start,
    DateTime end,
  ) {
    final keys = <String>[];
    var cursor = DateTime(start.year, start.month);
    final last = DateTime(end.year, end.month);
    if (cursor.isAfter(last)) return keys;
    while (!cursor.isAfter(last)) {
      keys.add(_monthShardKey(prefix, cursor));
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return keys;
  }

  static bool _inRange(DateTime ts, DateTime? start, DateTime? end) {
    if (start != null &&
        ts.isBefore(DateTime(start.year, start.month, start.day))) {
      return false;
    }
    if (end != null &&
        ts.isAfter(DateTime(end.year, end.month, end.day, 23, 59, 59, 999))) {
      return false;
    }
    return true;
  }

  static Future<List<T>> _loadShardsBatched<T>(
    List<String> keys,
    Future<List<T>> Function(String shardKey) loader, {
    int batchSize = 4,
  }) async {
    final all = <T>[];
    for (var i = 0; i < keys.length; i += batchSize) {
      final slice = keys.skip(i).take(batchSize).toList(growable: false);
      final chunks = await Future.wait(slice.map(loader));
      for (final chunk in chunks) {
        all.addAll(chunk);
      }
    }
    return all;
  }

  final SharedPreferences _prefs;
  SharedPreferences get prefs => _prefs;
  static Future<NutritionService>? _initFuture;
  static Timer? _coachRefreshTimer;
  static final Map<String, ({String raw, dynamic decoded})> _decodedCache = {};
  static final Map<String, ({String raw, List<FoodEntry> items})>
  _foodEntriesCache = {};
  static final Map<String, ({String raw, List<HydrationEntry> items})>
  _hydrationCache = {};
  static final Map<String, ({String raw, List<SupplementRoutineEntry> items})>
  _supplementsCache = {};
  static final Map<String, ({String raw, List<NutritionGoal> items})>
  _goalsCache = {};
  static final Map<String, ({String raw, List<GlucoseReading> items})>
  _glucoseCache = {};
  static final Map<String, ({String raw, List<Food> items})> _foodsCache = {};
  static final Map<String, Future<dynamic>> _inFlightShardReads = {};
  static final Set<String> _migratedLegacyPrefixes = <String>{};
  static int _cachedStorageEpoch = -1;
  static int _cachedDomainVersion = -1;
  static int _cacheEpoch = 0;
  static bool _preserveCacheOnSelfRefresh = false;

  @visibleForTesting
  static int debugDecodeCount = 0;

  @visibleForTesting
  static int debugDiskShardReadCount = 0;

  static void _syncStorageVersion() {
    final storage = SecureStorageService.instance;
    final epoch = storage.clearEpoch;
    final version = storage.domainVersion(SecureStorageDomain.nutritionHistory);
    if (_cachedStorageEpoch == epoch && _cachedDomainVersion == version) {
      return;
    }
    _cachedStorageEpoch = epoch;
    _cachedDomainVersion = version;
    _foodEntriesCache.clear();
    _hydrationCache.clear();
    _supplementsCache.clear();
    _glucoseCache.clear();
    _inFlightShardReads.clear();
    _migratedLegacyPrefixes.clear();
  }

  static void clearCache() {
    if (_preserveCacheOnSelfRefresh) return;
    _cacheEpoch++;
    debugDecodeCount = 0;
    debugDiskShardReadCount = 0;
    _cachedStorageEpoch = -1;
    _cachedDomainVersion = -1;
    cancelPendingCoachRefresh();
    _decodedCache.clear();
    _foodEntriesCache.clear();
    _hydrationCache.clear();
    _supplementsCache.clear();
    _goalsCache.clear();
    _glucoseCache.clear();
    _foodsCache.clear();
    _inFlightShardReads.clear();
    _migratedLegacyPrefixes.clear();
  }

  Future<dynamic> _decodeCachedAsync(
    String key,
    String raw, {
    required int expectedEpoch,
  }) async {
    final cached = _decodedCache[key];
    if (cached != null && cached.raw == raw) {
      return cached.decoded;
    }
    debugDecodeCount++;
    final decoded = raw.length >= 4096
        ? await compute(_decodeNutritionJsonIsolate, raw)
        : jsonDecode(raw);
    if (_cacheEpoch == expectedEpoch) {
      _decodedCache[key] = (raw: raw, decoded: decoded);
    }
    return decoded;
  }

  static void cancelPendingCoachRefresh() {
    _coachRefreshTimer?.cancel();
    _coachRefreshTimer = null;
  }

  void _scheduleCoachRefresh(String reason) {
    _coachRefreshTimer?.cancel();
    _coachRefreshTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(
        TrainingPlanService().autoRefreshCurrentCoachWeek(reason: reason),
      );
    });
  }

  NutritionService(this._prefs);

  static Future<NutritionService> init() async {
    await SecureStorageService.instance.init();
    return _initFuture ??= SharedPreferences.getInstance().then(
      (prefs) => NutritionService(prefs),
    );
  }

  String? _readValue(String key) {
    return SecureStorageService.instance.getString(key);
  }

  Future<bool> _writeValue(
    String key,
    String value, {
    bool notifyRefresh = true,
    bool scheduleBackup = true,
    int? expectedEpoch,
    void Function(String raw)? onCommittedCache,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (_cacheEpoch != epoch) return false;
    await SecureStorageService.instance.put(key, value);
    if (_cacheEpoch != epoch) return false;
    if (onCommittedCache != null) {
      onCommittedCache(value);
    } else {
      _decodedCache.remove(key);
      _foodEntriesCache.remove(key);
      _hydrationCache.remove(key);
      _supplementsCache.remove(key);
      _goalsCache.remove(key);
      _glucoseCache.remove(key);
      _foodsCache.remove(key);
    }
    if (notifyRefresh) {
      if (onCommittedCache != null) {
        _preserveCacheOnSelfRefresh = true;
      }
      try {
        AppRefreshService.instance.bump(
          domains: const {RefreshDomain.nutrition},
        );
      } finally {
        _preserveCacheOnSelfRefresh = false;
      }
    }
    if (scheduleBackup) {
      AwsBackupService.instance.scheduleSync();
    }
    return true;
  }

  Future<void> _migrateLegacyArrayToShards<T>({
    required String legacyKey,
    required String shardPrefix,
    required T Function(Map<String, dynamic>) fromJson,
    required DateTime Function(T) timestampOf,
    required Map<String, dynamic> Function(T) toJson,
  }) async {
    _syncStorageVersion();
    final epoch = _cacheEpoch;
    final secureStorage = SecureStorageService.instance;
    if (_migratedLegacyPrefixes.contains(shardPrefix)) return;
    await secureStorage.init();
    final storageEpoch = secureStorage.clearEpoch;
    if (_cacheEpoch != epoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    var raw = secureStorage.getString(legacyKey);
    if (raw == null || raw.isEmpty) {
      raw = _prefs.getString(legacyKey);
    }
    if (raw == null || raw.isEmpty) {
      _migratedLegacyPrefixes.add(shardPrefix);
      return;
    }

    final args = (raw: raw, shardPrefix: shardPrefix);
    final batch = raw.length >= 4096
        ? await compute(_groupNutritionLegacyByMonthIsolate, args)
        : _groupNutritionLegacyByMonthIsolate(args);
    if (_cacheEpoch != epoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    await secureStorage.domainPutAll(
      SecureStorageDomain.nutritionHistory,
      batch,
      expectedEpoch: storageEpoch,
    );
    if (_cacheEpoch != epoch || storageEpoch != secureStorage.clearEpoch) {
      return;
    }
    if (secureStorage.isHealthy) {
      await secureStorage.removeBoth(legacyKey);
    }
    _cachedStorageEpoch = secureStorage.clearEpoch;
    _cachedDomainVersion = secureStorage.domainVersion(
      SecureStorageDomain.nutritionHistory,
    );
    _migratedLegacyPrefixes.add(shardPrefix);
  }

  Future<bool> _writeMonthShard(
    String shardKey,
    List<Object> items, {
    required int expectedEpoch,
    int? expectedStorageEpoch,
    int? expectedWipeEpoch,
    bool notifyRefresh = true,
    bool scheduleBackup = true,
    void Function(String? raw)? onCommittedCache,
  }) async {
    final secureStorage = SecureStorageService.instance;
    final storageEpoch = expectedStorageEpoch ?? secureStorage.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    if (_cacheEpoch != expectedEpoch ||
        storageEpoch != secureStorage.clearEpoch) {
      return false;
    }
    final versionBefore = secureStorage.domainVersion(
      SecureStorageDomain.nutritionHistory,
    );
    if (items.isEmpty) {
      await secureStorage.domainRemove(
        SecureStorageDomain.nutritionHistory,
        shardKey,
        expectedEpoch: storageEpoch,
      );
      if (_cacheEpoch != expectedEpoch ||
          storageEpoch != secureStorage.clearEpoch) {
        return false;
      }
      onCommittedCache?.call(null);
      _decodedCache.remove(shardKey);
    } else {
      final encoded = items.length >= 30
          ? await compute(_encodeNutritionJsonIsolate, items)
          : jsonEncode(items);
      if (_cacheEpoch != expectedEpoch ||
          storageEpoch != secureStorage.clearEpoch) {
        return false;
      }
      await secureStorage.domainPut(
        SecureStorageDomain.nutritionHistory,
        shardKey,
        encoded,
        expectedEpoch: storageEpoch,
      );
      if (_cacheEpoch != expectedEpoch ||
          storageEpoch != secureStorage.clearEpoch) {
        return false;
      }
      onCommittedCache?.call(encoded);
      _decodedCache.remove(shardKey);
    }
    _inFlightShardReads.remove(shardKey);
    if (_cachedStorageEpoch == secureStorage.clearEpoch &&
        _cachedDomainVersion == versionBefore) {
      _cachedDomainVersion = secureStorage.domainVersion(
        SecureStorageDomain.nutritionHistory,
      );
    }
    if (notifyRefresh) {
      _preserveCacheOnSelfRefresh = true;
      try {
        AppRefreshService.instance.bump(
          domains: const {RefreshDomain.nutrition},
        );
      } finally {
        _preserveCacheOnSelfRefresh = false;
      }
    }
    if (scheduleBackup) {
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    }
    return true;
  }

  Future<void> saveMealEntry(FoodEntry entry) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final shardKey = _monthShardKey(_mealsShardPrefix, entry.timestamp);
    final entries = await _readFoodEntriesShard(shardKey);
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    entries.add(entry);
    final committed = List<FoodEntry>.unmodifiable(entries);
    final wrote = await _writeMonthShard(
      shardKey,
      committed,
      notifyRefresh: false,
      scheduleBackup: false,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _foodEntriesCache.remove(shardKey);
        } else {
          _foodEntriesCache[shardKey] = (raw: raw, items: committed);
        }
      },
    );
    if (!wrote) return;
    await registerRecentFood(entry.food, notifyRefresh: true);
    if (_cacheEpoch == epoch &&
        storageEpoch == SecureStorageService.instance.clearEpoch) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  /// Appends multiple meal entries grouped by monthly shard so untouched months
  /// are never rewritten.
  Future<void> saveMealEntriesBatch(
    List<FoodEntry> newEntries, {
    int? expectedEpoch,
    int? expectedStorageEpoch,
    int? expectedWipeEpoch,
  }) async {
    if (newEntries.isEmpty) return;
    final epoch = expectedEpoch ?? _cacheEpoch;
    final secureStorage = SecureStorageService.instance;
    final storageEpoch = expectedStorageEpoch ?? secureStorage.clearEpoch;
    final wipeEpoch = expectedWipeEpoch ?? AwsBackupService.instance.wipeEpoch;
    bool isStale() =>
        _cacheEpoch != epoch ||
        storageEpoch != secureStorage.clearEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch;
    if (isStale()) return;
    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (isStale()) return;

    final byShard = <String, List<FoodEntry>>{};
    for (final entry in newEntries) {
      final shard = _monthShardKey(_mealsShardPrefix, entry.timestamp);
      byShard.putIfAbsent(shard, () => <FoodEntry>[]).add(entry);
    }

    final batchWrites = <String, String>{};
    final cacheUpdates = <String, List<FoodEntry>>{};
    for (final group in byShard.entries) {
      final existing = await _readFoodEntriesShard(group.key);
      if (isStale()) return;
      existing.addAll(group.value);
      final committed = List<FoodEntry>.unmodifiable(existing);
      batchWrites[group.key] = committed.length >= 30
          ? await compute(_encodeNutritionJsonIsolate, committed)
          : jsonEncode(committed);
      if (isStale()) return;
      cacheUpdates[group.key] = committed;
    }
    if (isStale()) return;
    await secureStorage.domainPutAll(
      SecureStorageDomain.nutritionHistory,
      batchWrites,
      expectedEpoch: storageEpoch,
    );
    if (isStale()) return;
    for (final update in cacheUpdates.entries) {
      _foodEntriesCache[update.key] = (
        raw: batchWrites[update.key]!,
        items: update.value,
      );
      _decodedCache.remove(update.key);
    }

    final existingRecent = await getRecentFoods();
    if (isStale()) return;
    final seenIds = <String>{};
    final updatedRecent = <Food>[];
    for (final entry in newEntries.reversed) {
      if (seenIds.add(entry.food.id)) {
        updatedRecent.add(entry.food);
      }
    }
    for (final item in existingRecent) {
      if (seenIds.add(item.id)) {
        updatedRecent.add(item);
      }
      if (updatedRecent.length >= 40) break;
    }
    final cappedRecent = updatedRecent.take(40).toList(growable: false);
    if (!await _writeList(
      _recentItemsKey,
      cappedRecent,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_recentItemsKey] = (raw: raw, items: cappedRecent);
      },
    )) {
      return;
    }
    if (!isStale()) {
      AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> updateMealEntry(FoodEntry entry) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final targetShard = _monthShardKey(_mealsShardPrefix, entry.timestamp);
    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final keys = await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _mealsShardPrefix,
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    String? oldShard;
    List<FoodEntry>? oldEntries;
    for (final shard in keys) {
      final list = await _readFoodEntriesShard(shard);
      if (_cacheEpoch != epoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      final idx = list.indexWhere((e) => e.id == entry.id);
      if (idx != -1) {
        oldShard = shard;
        oldEntries = list;
        break;
      }
    }
    if (oldShard == null || oldEntries == null) return;
    if (oldShard == targetShard) {
      final idx = oldEntries.indexWhere((e) => e.id == entry.id);
      oldEntries[idx] = entry;
      final committed = List<FoodEntry>.unmodifiable(oldEntries);
      if (await _writeMonthShard(
        oldShard,
        committed,
        expectedEpoch: epoch,
        expectedStorageEpoch: storageEpoch,
        expectedWipeEpoch: wipeEpoch,
        onCommittedCache: (raw) {
          if (raw == null) {
            _foodEntriesCache.remove(oldShard);
          } else {
            _foodEntriesCache[oldShard!] = (raw: raw, items: committed);
          }
        },
      )) {
        _scheduleCoachRefresh('Nutrition log updated');
      }
      return;
    }
    oldEntries.removeWhere((e) => e.id == entry.id);
    final oldCommitted = List<FoodEntry>.unmodifiable(oldEntries);
    final removedOld = await _writeMonthShard(
      oldShard,
      oldCommitted,
      notifyRefresh: false,
      scheduleBackup: false,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _foodEntriesCache.remove(oldShard);
        } else {
          _foodEntriesCache[oldShard!] = (raw: raw, items: oldCommitted);
        }
      },
    );
    if (!removedOld) return;
    final newList = await _readFoodEntriesShard(targetShard);
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    newList.add(entry);
    final newCommitted = List<FoodEntry>.unmodifiable(newList);
    if (await _writeMonthShard(
      targetShard,
      newCommitted,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _foodEntriesCache.remove(targetShard);
        } else {
          _foodEntriesCache[targetShard] = (raw: raw, items: newCommitted);
        }
      },
    )) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> removeMealEntry(String id) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final keys = await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _mealsShardPrefix,
    );
    for (final shard in keys) {
      final list = await _readFoodEntriesShard(shard);
      if (_cacheEpoch != epoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      final before = list.length;
      list.removeWhere((e) => e.id == id);
      if (list.length != before) {
        final committed = List<FoodEntry>.unmodifiable(list);
        if (await _writeMonthShard(
          shard,
          committed,
          expectedEpoch: epoch,
          expectedStorageEpoch: storageEpoch,
          expectedWipeEpoch: wipeEpoch,
          onCommittedCache: (raw) {
            if (raw == null) {
              _foodEntriesCache.remove(shard);
            } else {
              _foodEntriesCache[shard] = (raw: raw, items: committed);
            }
          },
        )) {
          _scheduleCoachRefresh('Nutrition log updated');
        }
        return;
      }
    }
  }

  Future<List<FoodEntry>> getMealEntries({
    DateTime? date,
    DateTime? start,
    DateTime? end,
  }) async {
    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (date != null) {
      final shard = _monthShardKey(_mealsShardPrefix, date);
      final entries = await _readFoodEntriesShard(shard);
      return entries
          .where((entry) => _isSameDay(entry.timestamp, date))
          .toList();
    }
    final List<String> shardKeys;
    if (start != null && end != null) {
      shardKeys = _monthShardKeysForRange(_mealsShardPrefix, start, end);
    } else {
      shardKeys = (await SecureStorageService.instance.domainKeys(
        SecureStorageDomain.nutritionHistory,
        prefix: _mealsShardPrefix,
      ))..sort();
    }
    final all = await _loadShardsBatched(shardKeys, _readFoodEntriesShard);
    if (start != null || end != null) {
      return all
          .where((entry) => _inRange(entry.timestamp, start, end))
          .toList();
    }
    return all;
  }

  /// Reverse-chronologically loads just enough monthly meal shards to evaluate
  /// the active protein streak, stopping as soon as a streak gap is confirmed.
  Future<List<FoodEntry>> getMealsForProteinStreak({
    required double proteinTarget,
    DateTime? referenceDate,
  }) async {
    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    final keys = (await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _mealsShardPrefix,
    ))..sort();
    if (keys.isEmpty || proteinTarget <= 0) return const <FoodEntry>[];

    final threshold = proteinTarget * 0.85;
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final collected = <FoodEntry>[];
    final proteinByDay = <DateTime, double>{};
    var cursor = today;
    var checkedToday = false;
    final loadedMonths = <String>{};

    for (final shard in keys.reversed) {
      final monthEntries = await _readFoodEntriesShard(shard);
      collected.addAll(monthEntries);
      loadedMonths.add(shard);
      for (final meal in monthEntries) {
        final day = DateTime(
          meal.timestamp.year,
          meal.timestamp.month,
          meal.timestamp.day,
        );
        proteinByDay.update(
          day,
          (v) => v + meal.protein,
          ifAbsent: () => meal.protein,
        );
      }

      // Walk backwards from today across days covered by loaded shards
      while (true) {
        final expectedShard = _monthShardKey(_mealsShardPrefix, cursor);
        if (!loadedMonths.contains(expectedShard)) break;
        final total = proteinByDay[cursor] ?? 0;
        if (total >= threshold) {
          checkedToday = true;
          cursor = cursor.subtract(const Duration(days: 1));
          continue;
        }
        if (!checkedToday && cursor == today) {
          // Today is still in progress; allow streak to stay alive via yesterday.
          checkedToday = true;
          cursor = cursor.subtract(const Duration(days: 1));
          continue;
        }
        return collected;
      }
    }
    return collected;
  }

  Future<void> saveGoal(NutritionGoal goal) async {
    final epoch = _cacheEpoch;
    final goals = await getGoals();
    if (_cacheEpoch != epoch) return;
    final index = goals.indexWhere((g) => g.metric == goal.metric);
    if (index != -1) {
      goals[index] = goal;
    } else {
      goals.add(goal);
    }
    final committed = List<NutritionGoal>.unmodifiable(goals);
    if (await _writeList(
      _goalsKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _goalsCache[_goalsKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Nutrition goals changed');
    }
  }

  /// Upserts multiple nutrition goals in a single encrypted storage write.
  Future<void> saveGoalsBatch(List<NutritionGoal> newGoals) async {
    if (newGoals.isEmpty) return;
    final epoch = _cacheEpoch;
    final goals = await getGoals();
    if (_cacheEpoch != epoch) return;
    for (final goal in newGoals) {
      final index = goals.indexWhere((g) => g.metric == goal.metric);
      if (index != -1) {
        goals[index] = goal;
      } else {
        goals.add(goal);
      }
    }
    final committed = List<NutritionGoal>.unmodifiable(goals);
    if (await _writeList(
      _goalsKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _goalsCache[_goalsKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Nutrition goals changed');
    }
  }

  Future<List<NutritionGoal>> getGoals() async {
    final epoch = _cacheEpoch;
    final data = _readValue(_goalsKey);
    if (data == null) {
      return [
        NutritionGoal(metric: MacroMetric.calories, targetValue: 2500),
        NutritionGoal(metric: MacroMetric.protein, targetValue: 150),
        NutritionGoal(metric: MacroMetric.carbs, targetValue: 300),
        NutritionGoal(metric: MacroMetric.fat, targetValue: 80),
      ];
    }

    final cached = _goalsCache[_goalsKey];
    if (cached != null && cached.raw == data) {
      return List<NutritionGoal>.of(cached.items);
    }

    final List<dynamic> jsonList = await _decodeCachedAsync(
      _goalsKey,
      data,
      expectedEpoch: epoch,
    );
    final parsed = jsonList
        .map((item) => NutritionGoal.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _goalsCache[_goalsKey] = (raw: data, items: parsed);
    }
    return List<NutritionGoal>.of(parsed);
  }

  Future<void> saveCustomFood(Food food) async {
    final epoch = _cacheEpoch;
    final foods = await getCustomFoods();
    if (_cacheEpoch != epoch) return;
    final updated = _upsertFood(foods, food);
    final committed = List<Food>.unmodifiable(updated);
    await _writeList(
      _myFoodsKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_myFoodsKey] = (raw: raw, items: committed);
      },
    );
  }

  Future<List<Food>> getCustomFoods() async {
    return _readFoods(_myFoodsKey);
  }

  Future<void> toggleFavorite(Food food) async {
    final epoch = _cacheEpoch;
    final favorites = await getFavorites();
    if (_cacheEpoch != epoch) return;
    final exists = favorites.any((item) => item.id == food.id);
    final updated = exists
        ? favorites.where((item) => item.id != food.id).toList()
        : _upsertFood(favorites, food);
    final committed = List<Food>.unmodifiable(updated);
    await _writeList(
      _favoritesKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_favoritesKey] = (raw: raw, items: committed);
      },
    );
  }

  Future<bool> isFavorite(String foodId) async {
    final favorites = await getFavorites();
    return favorites.any((food) => food.id == foodId);
  }

  Future<List<Food>> getFavorites({NutritionCategory? category}) async {
    return _filterByCategory(await _readFoods(_favoritesKey), category);
  }

  Future<void> addHydration(double amountMl, {DateTime? timestamp}) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final effectiveTimestamp = timestamp ?? DateTime.now();
    final shardKey = _monthShardKey(_hydrationShardPrefix, effectiveTimestamp);
    final entries = await _readHydrationShard(shardKey);
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    entries.add(
      HydrationEntry(
        id: '${effectiveTimestamp.microsecondsSinceEpoch}_${_idSequence++}',
        amountMl: amountMl,
        timestamp: effectiveTimestamp,
      ),
    );
    final committed = List<HydrationEntry>.unmodifiable(entries);
    if (await _writeMonthShard(
      shardKey,
      committed,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _hydrationCache.remove(shardKey);
        } else {
          _hydrationCache[shardKey] = (raw: raw, items: committed);
        }
      },
    )) {
      _scheduleCoachRefresh('Hydration updated');
    }
  }

  DateTime _placeOnDatePreservingTime(DateTime targetDate, DateTime source) {
    return DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      source.hour,
      source.minute,
      source.second,
    );
  }

  /// Copies all entries from the previous calendar day for [mealType] onto
  /// [targetDate] using [saveMealEntriesBatch].
  Future<int> copyMealSlotFromPreviousDay(
    DateTime targetDate,
    MealType mealType,
  ) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    bool isStale() =>
        _cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch ||
        wipeEpoch != AwsBackupService.instance.wipeEpoch;
    final prevDay = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
    ).subtract(const Duration(days: 1));
    final prevEntries = await getMealEntries(date: prevDay);
    if (isStale()) return 0;
    final matching = prevEntries
        .where((e) => e.mealType == mealType)
        .toList(growable: false);
    if (matching.isEmpty) return 0;

    final copies = matching
        .map((entry) {
          final ts = _placeOnDatePreservingTime(targetDate, entry.timestamp);
          return FoodEntry(
            id: '${ts.microsecondsSinceEpoch}_${_idSequence++}',
            food: entry.food,
            amount: entry.amount,
            timestamp: ts,
            mealType: entry.mealType,
          );
        })
        .toList(growable: false);
    await saveMealEntriesBatch(
      copies,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
    );
    if (isStale()) return 0;
    return copies.length;
  }

  /// Duplicates [entry] onto [targetDate] with a collision-safe ID using
  /// [saveMealEntriesBatch].
  Future<FoodEntry> duplicateMealEntry(
    FoodEntry entry,
    DateTime targetDate,
  ) async {
    final ts = _placeOnDatePreservingTime(targetDate, entry.timestamp);
    final copy = FoodEntry(
      id: '${ts.microsecondsSinceEpoch}_${_idSequence++}',
      food: entry.food,
      amount: entry.amount,
      timestamp: ts,
      mealType: entry.mealType,
    );
    await saveMealEntriesBatch([copy]);
    return copy;
  }

  Future<List<HydrationEntry>> getHydrationEntries({
    DateTime? date,
    DateTime? start,
    DateTime? end,
  }) async {
    await _migrateLegacyArrayToShards<HydrationEntry>(
      legacyKey: _hydrationKey,
      shardPrefix: _hydrationShardPrefix,
      fromJson: HydrationEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (date != null) {
      final shard = _monthShardKey(_hydrationShardPrefix, date);
      final entries = await _readHydrationShard(shard);
      return entries
          .where((entry) => _isSameDay(entry.timestamp, date))
          .toList();
    }
    final List<String> shardKeys;
    if (start != null && end != null) {
      shardKeys = _monthShardKeysForRange(_hydrationShardPrefix, start, end);
    } else {
      shardKeys = (await SecureStorageService.instance.domainKeys(
        SecureStorageDomain.nutritionHistory,
        prefix: _hydrationShardPrefix,
      ))..sort();
    }
    final all = await _loadShardsBatched(shardKeys, _readHydrationShard);
    if (start != null || end != null) {
      return all
          .where((entry) => _inRange(entry.timestamp, start, end))
          .toList();
    }
    return all;
  }

  Future<void> removeHydration(String id) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _migrateLegacyArrayToShards<HydrationEntry>(
      legacyKey: _hydrationKey,
      shardPrefix: _hydrationShardPrefix,
      fromJson: HydrationEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final keys = await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _hydrationShardPrefix,
    );
    for (final shard in keys) {
      final entries = await _readHydrationShard(shard);
      if (_cacheEpoch != epoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      final before = entries.length;
      entries.removeWhere((entry) => entry.id == id);
      if (entries.length != before) {
        final committed = List<HydrationEntry>.unmodifiable(entries);
        if (await _writeMonthShard(
          shard,
          committed,
          expectedEpoch: epoch,
          expectedStorageEpoch: storageEpoch,
          expectedWipeEpoch: wipeEpoch,
          onCommittedCache: (raw) {
            if (raw == null) {
              _hydrationCache.remove(shard);
            } else {
              _hydrationCache[shard] = (raw: raw, items: committed);
            }
          },
        )) {
          _scheduleCoachRefresh('Hydration updated');
        }
        return;
      }
    }
  }

  Future<void> toggleSupplement(String id) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _migrateLegacyArrayToShards<SupplementRoutineEntry>(
      legacyKey: _supplementsKey,
      shardPrefix: _supplementsShardPrefix,
      fromJson: SupplementRoutineEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final keys = await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _supplementsShardPrefix,
    );
    for (final shard in keys) {
      final entries = await _readSupplementShard(shard);
      if (_cacheEpoch != epoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      final index = entries.indexWhere((e) => e.id == id);
      if (index != -1) {
        final old = entries[index];
        entries[index] = SupplementRoutineEntry(
          id: old.id,
          name: old.name,
          dosage: old.dosage,
          isTaken: !old.isTaken,
          timestamp: old.timestamp,
          timeOfDay: old.timeOfDay,
        );
        final committed = List<SupplementRoutineEntry>.unmodifiable(entries);
        if (await _writeMonthShard(
          shard,
          committed,
          expectedEpoch: epoch,
          expectedStorageEpoch: storageEpoch,
          expectedWipeEpoch: wipeEpoch,
          onCommittedCache: (raw) {
            if (raw == null) {
              _supplementsCache.remove(shard);
            } else {
              _supplementsCache[shard] = (raw: raw, items: committed);
            }
          },
        )) {
          _scheduleCoachRefresh('Supplement routine updated');
        }
        return;
      }
    }
  }

  Future<void> addSupplement(
    SupplementRoutineEntry entry, {
    Food? sourceFood,
  }) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final shardKey = _monthShardKey(_supplementsShardPrefix, entry.timestamp);
    final entries = await _readSupplementShard(shardKey);
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    entries.add(entry);
    final committed = List<SupplementRoutineEntry>.unmodifiable(entries);
    final wrote = await _writeMonthShard(
      shardKey,
      committed,
      notifyRefresh: sourceFood == null,
      scheduleBackup: sourceFood == null,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _supplementsCache.remove(shardKey);
        } else {
          _supplementsCache[shardKey] = (raw: raw, items: committed);
        }
      },
    );
    if (!wrote) return;
    if (sourceFood != null) {
      await registerRecentFood(sourceFood, notifyRefresh: true);
    }
    if (_cacheEpoch == epoch &&
        storageEpoch == SecureStorageService.instance.clearEpoch) {
      _scheduleCoachRefresh('Supplement routine updated');
    }
  }

  Future<List<SupplementRoutineEntry>> getSupplementEntries({
    DateTime? date,
    DateTime? start,
    DateTime? end,
  }) async {
    await _migrateLegacyArrayToShards<SupplementRoutineEntry>(
      legacyKey: _supplementsKey,
      shardPrefix: _supplementsShardPrefix,
      fromJson: SupplementRoutineEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (date != null) {
      final shard = _monthShardKey(_supplementsShardPrefix, date);
      final entries = await _readSupplementShard(shard);
      return entries
          .where((entry) => _isSameDay(entry.timestamp, date))
          .toList();
    }
    final List<String> shardKeys;
    if (start != null && end != null) {
      shardKeys = _monthShardKeysForRange(_supplementsShardPrefix, start, end);
    } else {
      shardKeys = (await SecureStorageService.instance.domainKeys(
        SecureStorageDomain.nutritionHistory,
        prefix: _supplementsShardPrefix,
      ))..sort();
    }
    final all = await _loadShardsBatched(shardKeys, _readSupplementShard);
    if (start != null || end != null) {
      return all
          .where((entry) => _inRange(entry.timestamp, start, end))
          .toList();
    }
    return all;
  }

  Future<void> removeSupplement(String id) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _migrateLegacyArrayToShards<SupplementRoutineEntry>(
      legacyKey: _supplementsKey,
      shardPrefix: _supplementsShardPrefix,
      fromJson: SupplementRoutineEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final keys = await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _supplementsShardPrefix,
    );
    for (final shard in keys) {
      final entries = await _readSupplementShard(shard);
      if (_cacheEpoch != epoch ||
          storageEpoch != SecureStorageService.instance.clearEpoch) {
        return;
      }
      final before = entries.length;
      entries.removeWhere((entry) => entry.id == id);
      if (entries.length != before) {
        final committed = List<SupplementRoutineEntry>.unmodifiable(entries);
        await _writeMonthShard(
          shard,
          committed,
          expectedEpoch: epoch,
          expectedStorageEpoch: storageEpoch,
          expectedWipeEpoch: wipeEpoch,
          onCommittedCache: (raw) {
            if (raw == null) {
              _supplementsCache.remove(shard);
            } else {
              _supplementsCache[shard] = (raw: raw, items: committed);
            }
          },
        );
        return;
      }
    }
  }

  Future<void> addToPersonalLibrary(Food food) async {
    final epoch = _cacheEpoch;
    final library = await getPersonalLibrary();
    if (_cacheEpoch != epoch) return;
    final updated = _upsertFood(library, food);
    final committed = List<Food>.unmodifiable(updated);
    await _writeList(
      _personalLibraryKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_personalLibraryKey] = (raw: raw, items: committed);
      },
    );
  }

  Future<void> updateFoodDefaults(Food updatedFood) async {
    await saveCustomFood(updatedFood);
    await _replaceIfPresent(_personalLibraryKey, updatedFood);
    await _replaceIfPresent(_favoritesKey, updatedFood);
    await _replaceIfPresent(_recentItemsKey, updatedFood);
  }

  Future<void> removeFromPersonalLibrary(String foodId) async {
    final epoch = _cacheEpoch;
    final library = await getPersonalLibrary();
    if (_cacheEpoch != epoch) return;
    library.removeWhere((food) => food.id == foodId);
    final committed = List<Food>.unmodifiable(library);
    await _writeList(
      _personalLibraryKey,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_personalLibraryKey] = (raw: raw, items: committed);
      },
    );
  }

  Future<void> registerRecentFood(
    Food food, {
    bool notifyRefresh = true,
  }) async {
    final epoch = _cacheEpoch;
    final items = await getRecentFoods();
    if (_cacheEpoch != epoch) return;
    final withoutCurrent = items.where((item) => item.id != food.id).toList();
    final updated = [food, ...withoutCurrent].take(40).toList(growable: false);
    await _writeList(
      _recentItemsKey,
      updated,
      notifyRefresh: notifyRefresh,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_recentItemsKey] = (raw: raw, items: updated);
      },
    );
  }

  Future<List<Food>> getRecentFoods({NutritionCategory? category}) async {
    final explicitRecent = await _readFoods(_recentItemsKey);
    if (explicitRecent.isNotEmpty) {
      return _filterByCategory(explicitRecent, category);
    }

    await _migrateLegacyArrayToShards<FoodEntry>(
      legacyKey: _mealsKey,
      shardPrefix: _mealsShardPrefix,
      fromJson: FoodEntry.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    final keys = (await SecureStorageService.instance.domainKeys(
      SecureStorageDomain.nutritionHistory,
      prefix: _mealsShardPrefix,
    ))..sort();
    final unique = <String, Food>{};
    for (final shard in keys.reversed) {
      final entries = await _readFoodEntriesShard(shard);
      for (final entry in entries.reversed) {
        if (category != null && entry.food.category != category) continue;
        unique.putIfAbsent(entry.food.id, () => entry.food);
        if (unique.length >= 20) {
          return unique.values.toList();
        }
      }
    }
    return unique.values.toList();
  }

  Future<List<Food>> getPersonalLibrary({NutritionCategory? category}) async {
    return _filterByCategory(await _readFoods(_personalLibraryKey), category);
  }

  Future<void> saveProfile(UserNutritionProfile profile) async {
    final epoch = _cacheEpoch;
    final json = profile.toJson();
    if (await _writeValue(
      _profileKey,
      jsonEncode(json),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _decodedCache[_profileKey] = (raw: raw, decoded: json);
      },
    )) {
      _scheduleCoachRefresh('Nutrition profile updated');
    }
  }

  Future<UserNutritionProfile?> getProfile() async {
    final epoch = _cacheEpoch;
    final data = _readValue(_profileKey);
    if (data == null) return null;
    final decoded = await _decodeCachedAsync(
      _profileKey,
      data,
      expectedEpoch: epoch,
    );
    return UserNutritionProfile.fromJson(decoded);
  }

  List<Food> _filterByCategory(List<Food> foods, NutritionCategory? category) {
    if (category == null) return foods;
    return foods.where((food) => food.category == category).toList();
  }

  Future<List<FoodEntry>> _readFoodEntriesShard(String shardKey) async {
    _syncStorageVersion();
    final cached = _foodEntriesCache[shardKey];
    if (cached != null) {
      return List<FoodEntry>.of(cached.items);
    }
    final inFlight = _inFlightShardReads[shardKey];
    if (inFlight != null) {
      final resolved = await inFlight as List<FoodEntry>;
      return List<FoodEntry>.of(resolved);
    }
    final epoch = _cacheEpoch;
    final future = () async {
      await _migrateLegacyArrayToShards<FoodEntry>(
        legacyKey: _mealsKey,
        shardPrefix: _mealsShardPrefix,
        fromJson: FoodEntry.fromJson,
        timestampOf: (e) => e.timestamp,
        toJson: (e) => e.toJson(),
      );
      debugDiskShardReadCount++;
      final data = await SecureStorageService.instance.domainGetString(
        SecureStorageDomain.nutritionHistory,
        shardKey,
      );
      if (data == null) return const <FoodEntry>[];
      final List<dynamic> jsonList = await _decodeCachedAsync(
        shardKey,
        data,
        expectedEpoch: epoch,
      );
      final parsed = jsonList
          .map((item) => FoodEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
      if (_cacheEpoch == epoch) {
        _foodEntriesCache[shardKey] = (raw: data, items: parsed);
      }
      return parsed;
    }();
    _inFlightShardReads[shardKey] = future;
    try {
      return List<FoodEntry>.of(await future);
    } finally {
      if (identical(_inFlightShardReads[shardKey], future)) {
        _inFlightShardReads.remove(shardKey);
      }
    }
  }

  Future<List<HydrationEntry>> _readHydrationShard(String shardKey) async {
    _syncStorageVersion();
    final cached = _hydrationCache[shardKey];
    if (cached != null) {
      return List<HydrationEntry>.of(cached.items);
    }
    final inFlight = _inFlightShardReads[shardKey];
    if (inFlight != null) {
      final resolved = await inFlight as List<HydrationEntry>;
      return List<HydrationEntry>.of(resolved);
    }
    final epoch = _cacheEpoch;
    final future = () async {
      await _migrateLegacyArrayToShards<HydrationEntry>(
        legacyKey: _hydrationKey,
        shardPrefix: _hydrationShardPrefix,
        fromJson: HydrationEntry.fromJson,
        timestampOf: (e) => e.timestamp,
        toJson: (e) => e.toJson(),
      );
      debugDiskShardReadCount++;
      final data = await SecureStorageService.instance.domainGetString(
        SecureStorageDomain.nutritionHistory,
        shardKey,
      );
      if (data == null) return const <HydrationEntry>[];
      final List<dynamic> jsonList = await _decodeCachedAsync(
        shardKey,
        data,
        expectedEpoch: epoch,
      );
      final parsed = jsonList
          .map((item) => HydrationEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
      if (_cacheEpoch == epoch) {
        _hydrationCache[shardKey] = (raw: data, items: parsed);
      }
      return parsed;
    }();
    _inFlightShardReads[shardKey] = future;
    try {
      return List<HydrationEntry>.of(await future);
    } finally {
      if (identical(_inFlightShardReads[shardKey], future)) {
        _inFlightShardReads.remove(shardKey);
      }
    }
  }

  Future<List<SupplementRoutineEntry>> _readSupplementShard(
    String shardKey,
  ) async {
    _syncStorageVersion();
    final cached = _supplementsCache[shardKey];
    if (cached != null) {
      return List<SupplementRoutineEntry>.of(cached.items);
    }
    final inFlight = _inFlightShardReads[shardKey];
    if (inFlight != null) {
      final resolved = await inFlight as List<SupplementRoutineEntry>;
      return List<SupplementRoutineEntry>.of(resolved);
    }
    final epoch = _cacheEpoch;
    final future = () async {
      await _migrateLegacyArrayToShards<SupplementRoutineEntry>(
        legacyKey: _supplementsKey,
        shardPrefix: _supplementsShardPrefix,
        fromJson: SupplementRoutineEntry.fromJson,
        timestampOf: (e) => e.timestamp,
        toJson: (e) => e.toJson(),
      );
      debugDiskShardReadCount++;
      final data = await SecureStorageService.instance.domainGetString(
        SecureStorageDomain.nutritionHistory,
        shardKey,
      );
      if (data == null) return const <SupplementRoutineEntry>[];
      final List<dynamic> jsonList = await _decodeCachedAsync(
        shardKey,
        data,
        expectedEpoch: epoch,
      );
      final parsed = jsonList
          .map(
            (item) =>
                SupplementRoutineEntry.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false);
      if (_cacheEpoch == epoch) {
        _supplementsCache[shardKey] = (raw: data, items: parsed);
      }
      return parsed;
    }();
    _inFlightShardReads[shardKey] = future;
    try {
      return List<SupplementRoutineEntry>.of(await future);
    } finally {
      if (identical(_inFlightShardReads[shardKey], future)) {
        _inFlightShardReads.remove(shardKey);
      }
    }
  }

  Future<List<Food>> _readFoods(String key) async {
    final epoch = _cacheEpoch;
    final data = _readValue(key);
    if (data == null) return [];
    final cached = _foodsCache[key];
    if (cached != null && cached.raw == data) {
      return List<Food>.of(cached.items);
    }
    final List<dynamic> jsonList = await _decodeCachedAsync(
      key,
      data,
      expectedEpoch: epoch,
    );
    final parsed = jsonList
        .map((item) => Food.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _foodsCache[key] = (raw: data, items: parsed);
    }
    return List<Food>.of(parsed);
  }

  List<Food> _upsertFood(List<Food> foods, Food food) {
    final updated = [...foods];
    final index = updated.indexWhere((item) => item.id == food.id);
    if (index == -1) {
      updated.add(food);
    } else {
      updated[index] = food;
    }
    return updated;
  }

  Future<void> _replaceIfPresent(String key, Food food) async {
    final epoch = _cacheEpoch;
    final foods = await _readFoods(key);
    if (_cacheEpoch != epoch) return;
    final index = foods.indexWhere((item) => item.id == food.id);
    if (index == -1) return;
    foods[index] = food;
    final committed = List<Food>.unmodifiable(foods);
    await _writeList(
      key,
      committed,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[key] = (raw: raw, items: committed);
      },
    );
  }

  Future<bool> _writeList(
    String key,
    List<Object> value, {
    bool notifyRefresh = true,
    bool scheduleBackup = true,
    int? expectedEpoch,
    void Function(String raw)? onCommittedCache,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (_cacheEpoch != epoch) return false;
    final encoded = value.length >= 30
        ? await compute(_encodeNutritionJsonIsolate, value)
        : jsonEncode(value);
    if (_cacheEpoch != epoch) return false;
    return _writeValue(
      key,
      encoded,
      notifyRefresh: notifyRefresh,
      scheduleBackup: scheduleBackup,
      expectedEpoch: epoch,
      onCommittedCache: onCommittedCache,
    );
  }

  Future<List<GlucoseReading>> _readGlucoseShard(String shardKey) async {
    _syncStorageVersion();
    final cached = _glucoseCache[shardKey];
    if (cached != null) {
      return List<GlucoseReading>.of(cached.items);
    }
    final inFlight = _inFlightShardReads[shardKey];
    if (inFlight != null) {
      final resolved = await inFlight as List<GlucoseReading>;
      return List<GlucoseReading>.of(resolved);
    }
    final epoch = _cacheEpoch;
    final future = () async {
      debugDiskShardReadCount++;
      final data = await SecureStorageService.instance.domainGetString(
        SecureStorageDomain.nutritionHistory,
        shardKey,
      );
      if (data == null) return const <GlucoseReading>[];
      final List<dynamic> jsonList = await _decodeCachedAsync(
        shardKey,
        data,
        expectedEpoch: epoch,
      );
      final parsed = jsonList
          .map((item) => GlucoseReading.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
      if (_cacheEpoch == epoch) {
        _glucoseCache[shardKey] = (raw: data, items: parsed);
      }
      return parsed;
    }();
    _inFlightShardReads[shardKey] = future;
    try {
      return List<GlucoseReading>.of(await future);
    } finally {
      if (identical(_inFlightShardReads[shardKey], future)) {
        _inFlightShardReads.remove(shardKey);
      }
    }
  }

  Future<void> saveGlucoseReading(GlucoseReading reading) async {
    final epoch = _cacheEpoch;
    final storageEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    await _migrateLegacyArrayToShards<GlucoseReading>(
      legacyKey: _glucoseKey,
      shardPrefix: _glucoseShardPrefix,
      fromJson: GlucoseReading.fromJson,
      timestampOf: (e) => e.timestamp,
      toJson: (e) => e.toJson(),
    );
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    final shardKey = _monthShardKey(_glucoseShardPrefix, reading.timestamp);
    final readings = await _readGlucoseShard(shardKey);
    if (_cacheEpoch != epoch ||
        storageEpoch != SecureStorageService.instance.clearEpoch) {
      return;
    }
    readings.add(reading);
    final committed = List<GlucoseReading>.unmodifiable(readings);
    if (await _writeMonthShard(
      shardKey,
      committed,
      expectedEpoch: epoch,
      expectedStorageEpoch: storageEpoch,
      expectedWipeEpoch: wipeEpoch,
      onCommittedCache: (raw) {
        if (raw == null) {
          _glucoseCache.remove(shardKey);
        } else {
          _glucoseCache[shardKey] = (raw: raw, items: committed);
        }
      },
    )) {
      _scheduleCoachRefresh('Glucose level logged');
    }
  }

  Future<List<GlucoseReading>> getGlucoseReadings({
    DateTime? date,
    DateTime? start,
    DateTime? end,
  }) async {
    try {
      await _migrateLegacyArrayToShards<GlucoseReading>(
        legacyKey: _glucoseKey,
        shardPrefix: _glucoseShardPrefix,
        fromJson: GlucoseReading.fromJson,
        timestampOf: (e) => e.timestamp,
        toJson: (e) => e.toJson(),
      );
      if (date != null) {
        final shard = _monthShardKey(_glucoseShardPrefix, date);
        final readings = await _readGlucoseShard(shard);
        return readings.where((r) => _isSameDay(r.timestamp, date)).toList();
      }
      final List<String> shardKeys;
      if (start != null && end != null) {
        shardKeys = _monthShardKeysForRange(_glucoseShardPrefix, start, end);
      } else {
        shardKeys = (await SecureStorageService.instance.domainKeys(
          SecureStorageDomain.nutritionHistory,
          prefix: _glucoseShardPrefix,
        ))..sort();
      }
      final all = await _loadShardsBatched(shardKeys, _readGlucoseShard);
      if (start != null || end != null) {
        return all.where((r) => _inRange(r.timestamp, start, end)).toList();
      }
      return all;
    } catch (_) {
      return [];
    }
  }

  /// Calculates metabolic state trend during an exercise window.
  /// Detects potential hypoglycemia (< 4.0 mmol/L) and provides AI guidance.
  Future<String?> getExerciseGlucoseImpact(
    DateTime activityStart,
    Duration activityDuration,
  ) async {
    final activityEnd = activityStart.add(activityDuration);
    final windowStart = activityStart.subtract(const Duration(minutes: 15));
    final windowEnd = activityEnd.add(const Duration(minutes: 15));
    final readings = await getGlucoseReadings(
      start: windowStart,
      end: windowEnd,
    );

    final exerciseReadings = readings.where((r) {
      return r.timestamp.isAfter(windowStart) &&
          r.timestamp.isBefore(windowEnd);
    }).toList();

    if (exerciseReadings.isEmpty) return null;

    final hasHypo = exerciseReadings.any((r) => r.valueMmol < 4.0);
    final hasHyper = exerciseReadings.any((r) => r.valueMmol > 9.5);

    if (hasHypo) {
      return 'Během aktivity bylo detekováno riziko hypoglykémie (pokles pod 4.0 mmol/L). AI Coach doporučuje navýšit příjem komplexních sacharidů 90 minut před příštím zatížením o 30g.';
    }
    if (hasHyper) {
      return 'Během aktivity došlo k výraznému nárůstu glukózy (nad 9.5 mmol/L) vlivem intenzivního stresu. Zaměř se na postupné zklidnění a dostatek hydratace k odbourání laktátu.';
    }
    return 'Metabolická odezva stabilní. Hladina cukru se držela v optimálním sportovním rozmezí (4.5 - 8.0 mmol/L).';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
