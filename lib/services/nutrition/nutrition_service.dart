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

class NutritionService {
  static const String _mealsKey = 'nutrition_meals';
  static const String _goalsKey = 'nutrition_goals';
  static const String _myFoodsKey = 'nutrition_my_foods';
  static const String _favoritesKey = 'nutrition_favorites';
  static const String _profileKey = 'nutrition_profile';
  static const String _personalLibraryKey = 'nutrition_personal_library';
  static const String _recentItemsKey = 'nutrition_recent_items';
  static const String _hydrationKey = 'hydration_entries';
  static const String _supplementsKey = 'supplement_entries';
  static const String _glucoseKey = 'glucose_readings_v1';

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
  static int _cacheEpoch = 0;
  static bool _preserveCacheOnSelfRefresh = false;

  @visibleForTesting
  static int debugDecodeCount = 0;

  static void clearCache() {
    if (_preserveCacheOnSelfRefresh) return;
    _cacheEpoch++;
    debugDecodeCount = 0;
    cancelPendingCoachRefresh();
    _decodedCache.clear();
    _foodEntriesCache.clear();
    _hydrationCache.clear();
    _supplementsCache.clear();
    _goalsCache.clear();
    _glucoseCache.clear();
    _foodsCache.clear();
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

  Future<void> saveMealEntry(FoodEntry entry) async {
    final epoch = _cacheEpoch;
    final entries = await getMealEntries();
    if (_cacheEpoch != epoch) return;
    entries.add(entry);
    final committed = List<FoodEntry>.unmodifiable(entries);
    final wrote = await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      notifyRefresh: false,
      scheduleBackup: false,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodEntriesCache[_mealsKey] = (raw: raw, items: committed);
      },
    );
    if (!wrote) return;
    await registerRecentFood(entry.food, notifyRefresh: true);
    if (_cacheEpoch == epoch) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  /// Appends multiple meal entries in a single encrypted storage write and
  /// updates recent foods once, avoiding O(N^2) serialization on restore.
  Future<void> saveMealEntriesBatch(List<FoodEntry> newEntries) async {
    if (newEntries.isEmpty) return;
    final epoch = _cacheEpoch;
    final entries = await getMealEntries();
    if (_cacheEpoch != epoch) return;
    entries.addAll(newEntries);
    final committed = List<FoodEntry>.unmodifiable(entries);
    final wrote = await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodEntriesCache[_mealsKey] = (raw: raw, items: committed);
      },
    );
    if (!wrote) return;

    final existingRecent = await getRecentFoods();
    if (_cacheEpoch != epoch) return;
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
      cappedRecent.map((f) => f.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[_recentItemsKey] = (raw: raw, items: cappedRecent);
      },
    )) {
      return;
    }
    if (_cacheEpoch == epoch) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> updateMealEntry(FoodEntry entry) async {
    final epoch = _cacheEpoch;
    final entries = await getMealEntries();
    if (_cacheEpoch != epoch) return;
    final index = entries.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    entries[index] = entry;
    final committed = List<FoodEntry>.unmodifiable(entries);
    if (await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodEntriesCache[_mealsKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> removeMealEntry(String id) async {
    final epoch = _cacheEpoch;
    final entries = await getMealEntries();
    if (_cacheEpoch != epoch) return;
    entries.removeWhere((e) => e.id == id);
    final committed = List<FoodEntry>.unmodifiable(entries);
    if (await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodEntriesCache[_mealsKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<List<FoodEntry>> getMealEntries({DateTime? date}) async {
    final entries = await _readFoodEntries(_mealsKey);
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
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
      goals.map((g) => g.toJson()).toList(),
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
      goals.map((g) => g.toJson()).toList(),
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
      updated.map((f) => f.toJson()).toList(),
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
      updated.map((f) => f.toJson()).toList(),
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

  Future<void> addHydration(double amountMl) async {
    final epoch = _cacheEpoch;
    final entries = await getHydrationEntries();
    if (_cacheEpoch != epoch) return;
    entries.add(
      HydrationEntry(
        id: DateTime.now().toIso8601String(),
        amountMl: amountMl,
        timestamp: DateTime.now(),
      ),
    );
    final committed = List<HydrationEntry>.unmodifiable(entries);
    if (await _writeList(
      _hydrationKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _hydrationCache[_hydrationKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Hydration updated');
    }
  }

  Future<List<HydrationEntry>> getHydrationEntries({DateTime? date}) async {
    final entries = await _readHydrationEntries();
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
  }

  Future<void> removeHydration(String id) async {
    final epoch = _cacheEpoch;
    final entries = await getHydrationEntries();
    if (_cacheEpoch != epoch) return;
    entries.removeWhere((entry) => entry.id == id);
    final committed = List<HydrationEntry>.unmodifiable(entries);
    if (await _writeList(
      _hydrationKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _hydrationCache[_hydrationKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Hydration updated');
    }
  }

  Future<void> toggleSupplement(String id) async {
    final epoch = _cacheEpoch;
    final entries = await getSupplementEntries();
    if (_cacheEpoch != epoch) return;
    final index = entries.indexWhere((e) => e.id == id);
    if (index == -1) return;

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
    if (await _writeList(
      _supplementsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _supplementsCache[_supplementsKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Supplement routine updated');
    }
  }

  Future<void> addSupplement(
    SupplementRoutineEntry entry, {
    Food? sourceFood,
  }) async {
    final epoch = _cacheEpoch;
    final entries = await getSupplementEntries();
    if (_cacheEpoch != epoch) return;
    entries.add(entry);
    final committed = List<SupplementRoutineEntry>.unmodifiable(entries);
    final wrote = await _writeList(
      _supplementsKey,
      entries.map((e) => e.toJson()).toList(),
      notifyRefresh: sourceFood == null,
      scheduleBackup: sourceFood == null,
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _supplementsCache[_supplementsKey] = (raw: raw, items: committed);
      },
    );
    if (!wrote) return;
    if (sourceFood != null) {
      await registerRecentFood(sourceFood, notifyRefresh: true);
    }
    if (_cacheEpoch == epoch) {
      _scheduleCoachRefresh('Supplement routine updated');
    }
  }

  Future<List<SupplementRoutineEntry>> getSupplementEntries({
    DateTime? date,
  }) async {
    final entries = await _readSupplementEntries();
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
  }

  Future<void> removeSupplement(String id) async {
    final epoch = _cacheEpoch;
    final entries = await getSupplementEntries();
    if (_cacheEpoch != epoch) return;
    entries.removeWhere((entry) => entry.id == id);
    final committed = List<SupplementRoutineEntry>.unmodifiable(entries);
    await _writeList(
      _supplementsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _supplementsCache[_supplementsKey] = (raw: raw, items: committed);
      },
    );
  }

  Future<void> addToPersonalLibrary(Food food) async {
    final epoch = _cacheEpoch;
    final library = await getPersonalLibrary();
    if (_cacheEpoch != epoch) return;
    final updated = _upsertFood(library, food);
    final committed = List<Food>.unmodifiable(updated);
    await _writeList(
      _personalLibraryKey,
      updated.map((f) => f.toJson()).toList(),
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
      library.map((f) => f.toJson()).toList(),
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
      updated.map((f) => f.toJson()).toList(),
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

    final mealEntries = await getMealEntries();
    final unique = <String, Food>{};
    for (final entry in mealEntries.reversed) {
      unique.putIfAbsent(entry.food.id, () => entry.food);
    }
    return _filterByCategory(
      unique.values.toList(),
      category,
    ).take(20).toList();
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

  Future<List<FoodEntry>> _readFoodEntries(String key) async {
    final epoch = _cacheEpoch;
    final data = _readValue(key);
    if (data == null) return [];
    final cached = _foodEntriesCache[key];
    if (cached != null && cached.raw == data) {
      return List<FoodEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = await _decodeCachedAsync(
      key,
      data,
      expectedEpoch: epoch,
    );
    final parsed = jsonList
        .map((item) => FoodEntry.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _foodEntriesCache[key] = (raw: data, items: parsed);
    }
    return List<FoodEntry>.of(parsed);
  }

  Future<List<HydrationEntry>> _readHydrationEntries() async {
    final epoch = _cacheEpoch;
    final data = _readValue(_hydrationKey);
    if (data == null) return [];
    final cached = _hydrationCache[_hydrationKey];
    if (cached != null && cached.raw == data) {
      return List<HydrationEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = await _decodeCachedAsync(
      _hydrationKey,
      data,
      expectedEpoch: epoch,
    );
    final parsed = jsonList
        .map((item) => HydrationEntry.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _hydrationCache[_hydrationKey] = (raw: data, items: parsed);
    }
    return List<HydrationEntry>.of(parsed);
  }

  Future<List<SupplementRoutineEntry>> _readSupplementEntries() async {
    final epoch = _cacheEpoch;
    final data = _readValue(_supplementsKey);
    if (data == null) return [];
    final cached = _supplementsCache[_supplementsKey];
    if (cached != null && cached.raw == data) {
      return List<SupplementRoutineEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = await _decodeCachedAsync(
      _supplementsKey,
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
      _supplementsCache[_supplementsKey] = (raw: data, items: parsed);
    }
    return List<SupplementRoutineEntry>.of(parsed);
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
      foods.map((item) => item.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _foodsCache[key] = (raw: raw, items: committed);
      },
    );
  }

  Future<bool> _writeList(
    String key,
    List<Map<String, dynamic>> value, {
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

  Future<void> saveGlucoseReading(GlucoseReading reading) async {
    final epoch = _cacheEpoch;
    final readings = await getGlucoseReadings();
    if (_cacheEpoch != epoch) return;
    readings.add(reading);
    final committed = List<GlucoseReading>.unmodifiable(readings);
    if (await _writeList(
      _glucoseKey,
      readings.map((r) => r.toJson()).toList(),
      expectedEpoch: epoch,
      onCommittedCache: (raw) {
        _glucoseCache[_glucoseKey] = (raw: raw, items: committed);
      },
    )) {
      _scheduleCoachRefresh('Glucose level logged');
    }
  }

  Future<List<GlucoseReading>> getGlucoseReadings({DateTime? date}) async {
    final epoch = _cacheEpoch;
    final data = _readValue(_glucoseKey);
    if (data == null) return [];

    try {
      final cached = _glucoseCache[_glucoseKey];
      final List<GlucoseReading> readings;
      if (cached != null && cached.raw == data) {
        readings = List<GlucoseReading>.of(cached.items);
      } else {
        final List<dynamic> jsonList = await _decodeCachedAsync(
          _glucoseKey,
          data,
          expectedEpoch: epoch,
        );
        final parsed = jsonList
            .map(
              (item) => GlucoseReading.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false);
        if (_cacheEpoch == epoch) {
          _glucoseCache[_glucoseKey] = (raw: data, items: parsed);
        }
        readings = List<GlucoseReading>.of(parsed);
      }
      if (date == null) return readings;
      return readings.where((r) => _isSameDay(r.timestamp, date)).toList();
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
    final readings = await getGlucoseReadings();
    final activityEnd = activityStart.add(activityDuration);

    final exerciseReadings = readings.where((r) {
      return r.timestamp.isAfter(
            activityStart.subtract(const Duration(minutes: 15)),
          ) &&
          r.timestamp.isBefore(activityEnd.add(const Duration(minutes: 15)));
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
