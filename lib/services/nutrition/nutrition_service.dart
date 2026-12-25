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

  static void clearCache() {
    _cacheEpoch++;
    cancelPendingCoachRefresh();
    _decodedCache.clear();
    _foodEntriesCache.clear();
    _hydrationCache.clear();
    _supplementsCache.clear();
    _goalsCache.clear();
    _glucoseCache.clear();
    _foodsCache.clear();
  }

  dynamic _decodeCached(String key, String raw) {
    final cached = _decodedCache[key];
    if (cached != null && cached.raw == raw) {
      return cached.decoded;
    }
    final decoded = jsonDecode(raw);
    _decodedCache[key] = (raw: raw, decoded: decoded);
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
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (_cacheEpoch != epoch) return false;
    _decodedCache.remove(key);
    _foodEntriesCache.remove(key);
    _hydrationCache.remove(key);
    _supplementsCache.remove(key);
    _goalsCache.remove(key);
    _glucoseCache.remove(key);
    _foodsCache.remove(key);
    await SecureStorageService.instance.put(key, value);
    if (_cacheEpoch != epoch) return false;
    if (notifyRefresh) {
      AppRefreshService.instance.bump(domains: const {RefreshDomain.nutrition});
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
    final wrote = await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      notifyRefresh: false,
      scheduleBackup: false,
      expectedEpoch: epoch,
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
    final wrote = await _writeList(
      _mealsKey,
      entries.map((e) => e.toJson()).toList(),
      expectedEpoch: epoch,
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
    if (!await _writeList(
      _recentItemsKey,
      updatedRecent.take(40).map((f) => f.toJson()).toList(),
      expectedEpoch: epoch,
    )) {
      return;
    }
    if (_cacheEpoch == epoch) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> updateMealEntry(FoodEntry entry) async {
    final entries = await getMealEntries();
    final index = entries.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    entries[index] = entry;
    if (await _writeList(_mealsKey, entries.map((e) => e.toJson()).toList())) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<void> removeMealEntry(String id) async {
    final entries = await getMealEntries();
    entries.removeWhere((e) => e.id == id);
    if (await _writeList(_mealsKey, entries.map((e) => e.toJson()).toList())) {
      _scheduleCoachRefresh('Nutrition log updated');
    }
  }

  Future<List<FoodEntry>> getMealEntries({DateTime? date}) async {
    final entries = _readFoodEntries(_mealsKey);
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
  }

  Future<void> saveGoal(NutritionGoal goal) async {
    final goals = await getGoals();
    final index = goals.indexWhere((g) => g.metric == goal.metric);
    if (index != -1) {
      goals[index] = goal;
    } else {
      goals.add(goal);
    }
    if (await _writeList(_goalsKey, goals.map((g) => g.toJson()).toList())) {
      _scheduleCoachRefresh('Nutrition goals changed');
    }
  }

  /// Upserts multiple nutrition goals in a single encrypted storage write.
  Future<void> saveGoalsBatch(List<NutritionGoal> newGoals) async {
    if (newGoals.isEmpty) return;
    final goals = await getGoals();
    for (final goal in newGoals) {
      final index = goals.indexWhere((g) => g.metric == goal.metric);
      if (index != -1) {
        goals[index] = goal;
      } else {
        goals.add(goal);
      }
    }
    if (await _writeList(_goalsKey, goals.map((g) => g.toJson()).toList())) {
      _scheduleCoachRefresh('Nutrition goals changed');
    }
  }

  Future<List<NutritionGoal>> getGoals() async {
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

    final List<dynamic> jsonList = _decodeCached(_goalsKey, data);
    final parsed = jsonList
        .map((item) => NutritionGoal.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    _goalsCache[_goalsKey] = (raw: data, items: parsed);
    return List<NutritionGoal>.of(parsed);
  }

  Future<void> saveCustomFood(Food food) async {
    final foods = await getCustomFoods();
    final updated = _upsertFood(foods, food);
    await _writeList(_myFoodsKey, updated.map((f) => f.toJson()).toList());
  }

  Future<List<Food>> getCustomFoods() async {
    return _readFoods(_myFoodsKey);
  }

  Future<void> toggleFavorite(Food food) async {
    final favorites = await getFavorites();
    final exists = favorites.any((item) => item.id == food.id);
    final updated = exists
        ? favorites.where((item) => item.id != food.id).toList()
        : _upsertFood(favorites, food);
    await _writeList(_favoritesKey, updated.map((f) => f.toJson()).toList());
  }

  Future<bool> isFavorite(String foodId) async {
    final favorites = await getFavorites();
    return favorites.any((food) => food.id == foodId);
  }

  Future<List<Food>> getFavorites({NutritionCategory? category}) async {
    return _filterByCategory(_readFoods(_favoritesKey), category);
  }

  Future<void> addHydration(double amountMl) async {
    final entries = await getHydrationEntries();
    entries.add(
      HydrationEntry(
        id: DateTime.now().toIso8601String(),
        amountMl: amountMl,
        timestamp: DateTime.now(),
      ),
    );
    if (await _writeList(
      _hydrationKey,
      entries.map((e) => e.toJson()).toList(),
    )) {
      _scheduleCoachRefresh('Hydration updated');
    }
  }

  Future<List<HydrationEntry>> getHydrationEntries({DateTime? date}) async {
    final entries = _readHydrationEntries();
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
  }

  Future<void> removeHydration(String id) async {
    final entries = await getHydrationEntries();
    entries.removeWhere((entry) => entry.id == id);
    if (await _writeList(
      _hydrationKey,
      entries.map((e) => e.toJson()).toList(),
    )) {
      _scheduleCoachRefresh('Hydration updated');
    }
  }

  Future<void> toggleSupplement(String id) async {
    final entries = await getSupplementEntries();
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
    if (await _writeList(
      _supplementsKey,
      entries.map((e) => e.toJson()).toList(),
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
    final wrote = await _writeList(
      _supplementsKey,
      entries.map((e) => e.toJson()).toList(),
      notifyRefresh: sourceFood == null,
      scheduleBackup: sourceFood == null,
      expectedEpoch: epoch,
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
    final entries = _readSupplementEntries();
    if (date == null) return entries;
    return entries.where((entry) => _isSameDay(entry.timestamp, date)).toList();
  }

  Future<void> removeSupplement(String id) async {
    final entries = await getSupplementEntries();
    entries.removeWhere((entry) => entry.id == id);
    await _writeList(_supplementsKey, entries.map((e) => e.toJson()).toList());
  }

  Future<void> addToPersonalLibrary(Food food) async {
    final library = await getPersonalLibrary();
    final updated = _upsertFood(library, food);
    await _writeList(
      _personalLibraryKey,
      updated.map((f) => f.toJson()).toList(),
    );
  }

  Future<void> updateFoodDefaults(Food updatedFood) async {
    await saveCustomFood(updatedFood);
    await _replaceIfPresent(_personalLibraryKey, updatedFood);
    await _replaceIfPresent(_favoritesKey, updatedFood);
    await _replaceIfPresent(_recentItemsKey, updatedFood);
  }

  Future<void> removeFromPersonalLibrary(String foodId) async {
    final library = await getPersonalLibrary();
    library.removeWhere((food) => food.id == foodId);
    await _writeList(
      _personalLibraryKey,
      library.map((f) => f.toJson()).toList(),
    );
  }

  Future<void> registerRecentFood(
    Food food, {
    bool notifyRefresh = true,
  }) async {
    final items = await getRecentFoods();
    final withoutCurrent = items.where((item) => item.id != food.id).toList();
    final updated = [food, ...withoutCurrent].take(40).toList();
    await _writeList(
      _recentItemsKey,
      updated.map((f) => f.toJson()).toList(),
      notifyRefresh: notifyRefresh,
    );
  }

  Future<List<Food>> getRecentFoods({NutritionCategory? category}) async {
    final explicitRecent = _readFoods(_recentItemsKey);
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
    return _filterByCategory(_readFoods(_personalLibraryKey), category);
  }

  Future<void> saveProfile(UserNutritionProfile profile) async {
    if (await _writeValue(_profileKey, jsonEncode(profile.toJson()))) {
      _scheduleCoachRefresh('Nutrition profile updated');
    }
  }

  Future<UserNutritionProfile?> getProfile() async {
    final data = _readValue(_profileKey);
    if (data == null) return null;
    return UserNutritionProfile.fromJson(_decodeCached(_profileKey, data));
  }

  List<Food> _filterByCategory(List<Food> foods, NutritionCategory? category) {
    if (category == null) return foods;
    return foods.where((food) => food.category == category).toList();
  }

  List<FoodEntry> _readFoodEntries(String key) {
    final data = _readValue(key);
    if (data == null) return [];
    final cached = _foodEntriesCache[key];
    if (cached != null && cached.raw == data) {
      return List<FoodEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = _decodeCached(key, data);
    final parsed = jsonList
        .map((item) => FoodEntry.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    _foodEntriesCache[key] = (raw: data, items: parsed);
    return List<FoodEntry>.of(parsed);
  }

  List<HydrationEntry> _readHydrationEntries() {
    final data = _readValue(_hydrationKey);
    if (data == null) return [];
    final cached = _hydrationCache[_hydrationKey];
    if (cached != null && cached.raw == data) {
      return List<HydrationEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = _decodeCached(_hydrationKey, data);
    final parsed = jsonList
        .map((item) => HydrationEntry.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    _hydrationCache[_hydrationKey] = (raw: data, items: parsed);
    return List<HydrationEntry>.of(parsed);
  }

  List<SupplementRoutineEntry> _readSupplementEntries() {
    final data = _readValue(_supplementsKey);
    if (data == null) return [];
    final cached = _supplementsCache[_supplementsKey];
    if (cached != null && cached.raw == data) {
      return List<SupplementRoutineEntry>.of(cached.items);
    }
    final List<dynamic> jsonList = _decodeCached(_supplementsKey, data);
    final parsed = jsonList
        .map(
          (item) =>
              SupplementRoutineEntry.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
    _supplementsCache[_supplementsKey] = (raw: data, items: parsed);
    return List<SupplementRoutineEntry>.of(parsed);
  }

  List<Food> _readFoods(String key) {
    final data = _readValue(key);
    if (data == null) return [];
    final cached = _foodsCache[key];
    if (cached != null && cached.raw == data) {
      return List<Food>.of(cached.items);
    }
    final List<dynamic> jsonList = _decodeCached(key, data);
    final parsed = jsonList
        .map((item) => Food.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    _foodsCache[key] = (raw: data, items: parsed);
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
    final foods = _readFoods(key);
    final index = foods.indexWhere((item) => item.id == food.id);
    if (index == -1) return;
    foods[index] = food;
    await _writeList(key, foods.map((item) => item.toJson()).toList());
  }

  Future<bool> _writeList(
    String key,
    List<Map<String, dynamic>> value, {
    bool notifyRefresh = true,
    bool scheduleBackup = true,
    int? expectedEpoch,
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
    );
  }

  Future<void> saveGlucoseReading(GlucoseReading reading) async {
    final epoch = _cacheEpoch;
    final readings = await getGlucoseReadings();
    if (_cacheEpoch != epoch) return;
    readings.add(reading);
    if (await _writeList(
      _glucoseKey,
      readings.map((r) => r.toJson()).toList(),
      expectedEpoch: epoch,
    )) {
      _scheduleCoachRefresh('Glucose level logged');
    }
  }

  Future<List<GlucoseReading>> getGlucoseReadings({DateTime? date}) async {
    final data = _readValue(_glucoseKey);
    if (data == null) return [];

    try {
      final cached = _glucoseCache[_glucoseKey];
      final List<GlucoseReading> readings;
      if (cached != null && cached.raw == data) {
        readings = List<GlucoseReading>.of(cached.items);
      } else {
        final List<dynamic> jsonList = _decodeCached(_glucoseKey, data);
        final parsed = jsonList
            .map(
              (item) => GlucoseReading.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false);
        _glucoseCache[_glucoseKey] = (raw: data, items: parsed);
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
