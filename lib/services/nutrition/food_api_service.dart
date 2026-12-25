import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/nutrition_models.dart';
import '../offline/offline_mode_service.dart';
import '../crash_reporting_service.dart';

dynamic _decodeFoodApiJsonIsolate(String body) => jsonDecode(body);
String _encodeFoodApiJsonIsolate(Object value) => jsonEncode(value);

/// Kilocalories per 100 g from an Open Food Facts `nutriments` map.
///
/// Open Food Facts reports `energy_100g` in KILOJOULES — it is the canonical
/// energy field, and `energy-kcal_100g` is the optional kcal variant. Falling
/// straight through from one to the other stored a kJ figure as if it were
/// kcal, so any product declaring only kJ (most of the EU) was logged at
/// 4.184x its real energy: a 250 kcal yoghurt went in as 1046 kcal and took
/// every downstream macro and goal calculation with it.
@visibleForTesting
double caloriesFromNutriments(Map<dynamic, dynamic> nutriments) {
  /// Kilojoules in one kilocalorie.
  const kilojoulesPerKilocalorie = 4.184;

  double? asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  final kcal = asDouble(nutriments['energy-kcal_100g']);
  if (kcal != null && kcal > 0) return kcal;

  final kj =
      asDouble(nutriments['energy-kj_100g']) ??
      asDouble(nutriments['energy_100g']);
  if (kj != null && kj > 0) return kj / kilojoulesPerKilocalorie;

  return 0;
}

class FoodApiService {
  static final RegExp _barcodeRe = RegExp(r'^[0-9]+$');
  static final RegExp _nonAlnumRe = RegExp(r'[^a-z0-9]+');
  static final RegExp _whitespaceRe = RegExp(r'\s+');
  static final http.Client _defaultClient = http.Client();
  static const Duration _requestTimeout = Duration(seconds: 6);

  static bool isValidBarcode(String barcode) {
    return _barcodeRe.hasMatch(barcode);
  }

  static const String _searchCacheKey = 'food_search_cache';
  static const String _barcodeCacheKey = 'food_barcode_cache';

  static const String _baseUrl = 'https://world.openfoodfacts.org';
  static const String _searchUrl = '$_baseUrl/cgi/search.pl';
  static const String _productUrl = '$_baseUrl/api/v0/product';
  static const String _offFields =
      '_id,id,code,product_name,brands,generic_name,ingredients_text,categories_tags,serving_quantity,quantity,serving_size,nutriments';

  @visibleForTesting
  static String get openFoodFactsFields => _offFields;
  static const List<String> _supplementKeywords = [
    'creatine',
    'protein',
    'whey',
    'casein',
    'collagen',
    'bcaa',
    'eaa',
    'preworkout',
    'pre-workout',
    'magnesium',
    'electrolyte',
    'electrolytes',
    'caffeine',
    'vitamin',
    'omega',
    'zinc',
    'iron',
    'beta alanine',
    'beta-alanine',
    'citrulline',
    'hydration tabs',
  ];
  static const List<String> _drinkKeywords = [
    'drink',
    'beverage',
    'water',
    'juice',
    'soda',
    'cola',
    'shake',
    'smoothie',
    'coffee',
    'tea',
    'isotonic',
    'electrolyte drink',
    'sports drink',
    'energy drink',
  ];
  static const Map<String, String> _canonicalTokenMap = {
    'creatin': 'creatine',
    'cfreatin': 'creatine',
    'creatine': 'creatine',
    'monohydrate': 'creatine',
    'wpi': 'protein',
    'wpc': 'protein',
    'preworkout': 'pre-workout',
    'electrolytes': 'electrolyte',
    'vitamins': 'vitamin',
  };

  final SharedPreferences _prefs;
  final http.Client _client;
  static Future<FoodApiService>? _sharedInitFuture;
  static String? _lastRawSearchCache;
  static Map<String, dynamic>? _decodedSearchCache;
  static bool _searchCacheDirty = false;
  static String? _lastRawBarcodeCache;
  static Map<String, dynamic>? _decodedBarcodeCache;
  static bool _barcodeCacheDirty = false;
  static final Map<String, String> _lastRawFoodsByKey = <String, String>{};
  static final Map<String, List<Food>> _decodedFoodsByKey =
      <String, List<Food>>{};
  static Map<String, dynamic>? _cachedSearchFoodsSource;
  static final Map<String, List<Food>> _cachedSearchFoodsByKey =
      <String, List<Food>>{};
  static List<Food> _cachedSearchFoods = const [];
  static int _cacheEpoch = 0;

  @visibleForTesting
  static int debugSearchCacheDecodeCount = 0;

  @visibleForTesting
  static int debugFoodFromJsonRebuildCount = 0;

  FoodApiService(this._prefs, {http.Client? client})
    : _client = client ?? _defaultClient;

  static Future<FoodApiService> init() {
    return _sharedInitFuture ??= SharedPreferences.getInstance().then(
      (prefs) => FoodApiService(prefs),
    );
  }

  static void clearCache() {
    _cacheEpoch++;
    debugSearchCacheDecodeCount = 0;
    debugFoodFromJsonRebuildCount = 0;
    _sharedInitFuture = null;
    _lastRawSearchCache = null;
    _decodedSearchCache = null;
    _searchCacheDirty = false;
    _lastRawBarcodeCache = null;
    _decodedBarcodeCache = null;
    _barcodeCacheDirty = false;
    _lastRawFoodsByKey.clear();
    _decodedFoodsByKey.clear();
    _cachedSearchFoodsSource = null;
    _cachedSearchFoodsByKey.clear();
    _cachedSearchFoods = const [];
  }

  static final RegExp _validBarcodeRe = RegExp(r'^[A-Za-z0-9_-]{4,32}$');

  Future<List<Food>> searchFoods(
    String query, {
    NutritionCategory? category,
  }) async {
    final epoch = _cacheEpoch;
    final normalizedQuery = _normalizeSearchText(query);
    final localMatches = await _searchLocalDatabaseAsync(
      normalizedQuery,
      category: category,
    );
    if (_cacheEpoch != epoch) return const <Food>[];
    final cached = await _getSearchFromCacheAsync(
      normalizedQuery,
      category: category,
    );
    if (_cacheEpoch != epoch) return const <Food>[];
    if (cached != null && cached.isNotEmpty) {
      return _rankFoods(_mergeFoods(localMatches, cached), normalizedQuery);
    }

    if (OfflineModeService.instance.isOfflineMode) {
      return _rankFoods(localMatches, normalizedQuery);
    }

    try {
      final onlineResults = <Food>[];
      final variants = _buildSearchVariants(
        normalizedQuery,
        category: category,
      );
      const chunkSize = 3;
      for (var i = 0; i < variants.length; i += chunkSize) {
        if (_cacheEpoch != epoch) return const <Food>[];
        final end = (i + chunkSize < variants.length)
            ? i + chunkSize
            : variants.length;
        final chunk = variants.sublist(i, end);
        final responses = await Future.wait(
          chunk.map(
            (searchTerm) => _client
                .get(
                  Uri.parse(
                    '$_searchUrl?search_terms=${Uri.encodeQueryComponent(searchTerm)}&search_simple=1&action=process&json=1&page_size=24&fields=$_offFields',
                  ),
                )
                .timeout(_requestTimeout),
          ),
        );
        if (_cacheEpoch != epoch) return const <Food>[];
        final decodedBodies = await Future.wait(
          responses
              .where((r) => r.statusCode == 200)
              .map((r) => compute(_decodeFoodApiJsonIsolate, r.body)),
        );
        if (_cacheEpoch != epoch) return const <Food>[];
        for (final data in decodedBodies) {
          final List<dynamic> products =
              (data is Map ? data['products'] : null) ?? [];
          onlineResults.addAll(
            products
                .map((item) => _mapApiToFood(item as Map<String, dynamic>))
                .whereType<Food>(),
          );
        }
        if (onlineResults.length >= 24) {
          break;
        }
      }

      if (_cacheEpoch != epoch) return const <Food>[];
      final filtered = _rankFoods(
        _filterByCategory(_dedupeFoods(onlineResults), category),
        normalizedQuery,
      );
      final mergedResults = _rankFoods(
        _appendFallbackIfNeeded(
          _mergeFoods(localMatches, filtered),
          normalizedQuery,
          category: category,
        ),
        normalizedQuery,
      );
      _saveSearchToCache(
        normalizedQuery,
        mergedResults,
        category: category,
        expectedEpoch: epoch,
      );
      return mergedResults;
    } catch (e, st) {
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'FoodApiService searchFoods failed',
      );
      // Offline-first fallback.
    }

    return _rankFoods(
      _appendFallbackIfNeeded(
        localMatches,
        normalizedQuery,
        category: category,
      ),
      normalizedQuery,
    );
  }

  Food? buildQuickEntryFromQuery(String query, {NutritionCategory? category}) {
    final normalizedQuery = _normalizeSearchText(query);
    if (normalizedQuery.isEmpty) return null;
    return _buildFallbackFood(
      normalizedQuery,
      rawQuery: query,
      category: category,
    );
  }

  Food? buildQuickEntryFromBarcode(
    String barcode, {
    NutritionCategory? category,
  }) {
    if (barcode.trim().isEmpty) return null;

    switch (category) {
      case NutritionCategory.supplement:
        return Food(
          id: 'barcode_fallback_supplement_$barcode',
          name: 'Scanned Supplement',
          brand: 'Barcode $barcode',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'g',
          servingSize: 1,
          barcode: barcode,
          isSupplement: true,
          isCustom: true,
        );
      case NutritionCategory.drink:
        return Food(
          id: 'barcode_fallback_drink_$barcode',
          name: 'Scanned Drink',
          brand: 'Barcode $barcode',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'ml',
          servingSize: 500,
          barcode: barcode,
          isCustom: true,
        );
      case NutritionCategory.meal:
      case null:
        return Food(
          id: 'barcode_fallback_food_$barcode',
          name: 'Scanned Food',
          brand: 'Barcode $barcode',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'g',
          servingSize: 100,
          barcode: barcode,
          isCustom: true,
        );
    }
  }

  Future<Food?> getFoodByBarcode(
    String barcode, {
    NutritionCategory? category,
  }) async {
    final cleanBarcode = barcode.trim();
    if (!_validBarcodeRe.hasMatch(cleanBarcode)) {
      return null;
    }
    final epoch = _cacheEpoch;
    final local = _localDatabase.firstWhere(
      (food) => food.barcode == cleanBarcode,
      orElse: () =>
          Food(id: '', name: '', calories: 0, protein: 0, carbs: 0, fat: 0),
    );
    if (local.id.isNotEmpty &&
        (category == null || local.category == category)) {
      return local;
    }

    final cached = await _getBarcodeFromCacheAsync(cleanBarcode);
    if (_cacheEpoch != epoch) return null;
    if (cached != null && (category == null || cached.category == category)) {
      return cached;
    }

    if (OfflineModeService.instance.isOfflineMode) {
      return null;
    }

    try {
      final encodedBarcode = Uri.encodeComponent(cleanBarcode);
      final response = await _client
          .get(
            Uri.parse('$_productUrl/$encodedBarcode.json?fields=$_offFields'),
          )
          .timeout(_requestTimeout);
      if (_cacheEpoch != epoch) return null;
      if (response.statusCode == 200) {
        final data = await compute(_decodeFoodApiJsonIsolate, response.body);
        if (_cacheEpoch != epoch) return null;
        if (data is Map && data['status'] == 1 && data['product'] is Map) {
          final food = _mapApiToFood(
            Map<String, dynamic>.from(data['product'] as Map),
          );
          if (food != null) {
            _saveBarcodeToCache(cleanBarcode, food, expectedEpoch: epoch);
            if (category == null || food.category == category) {
              return food;
            }
          }
        }
      }
    } catch (e, st) {
      CrashReportingService.instance.recordError(
        e,
        st,
        reason: 'FoodApiService barcode lookup failed for $cleanBarcode',
      );
    }

    return null;
  }

  Future<List<Food>> _searchLocalDatabaseAsync(
    String query, {
    NutritionCategory? category,
  }) async {
    final results = await Future.wait<List<Food>>([
      _readFoodsAsync('nutrition_my_foods'),
      _readFoodsAsync('nutrition_personal_library'),
      _readFoodsAsync('nutrition_favorites'),
      _searchCacheFoodsAsync(),
    ]);
    final merged = _mergeFoods(
      _localDatabase,
      results[0],
      results[1],
      results[2],
      results[3],
    );

    final filtered = _filterByCategory(merged, category);
    if (query.isEmpty) return filtered;

    final normalizedQuery = _normalizeSearchText(query);
    if (normalizedQuery.isEmpty) return filtered;

    final scored = <({Food food, int score})>[];
    for (final food in filtered) {
      final score = _scoreFoodMatch(
        food,
        normalizedQuery,
        alreadyNormalized: true,
      );
      if (score > 0) {
        scored.add((food: food, score: score));
      }
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((entry) => entry.food).toList(growable: false);
  }

  Food? _mapApiToFood(Map<String, dynamic> product) {
    try {
      final nutriments = product['nutriments'] ?? {};
      final categories = (product['categories_tags'] as List<dynamic>? ?? [])
          .map((item) => item.toString().toLowerCase())
          .toList();
      final productName = (product['product_name'] ?? 'Unknown Product')
          .toString();
      final productNameLower = productName.toLowerCase();
      final unit = _detectServingUnit(product, categories, productNameLower);
      final brand = product['brands']?.toString();
      final combinedText = _normalizeSearchText(
        [
          productName,
          brand ?? '',
          categories.join(' '),
          product['generic_name']?.toString() ?? '',
          product['ingredients_text']?.toString() ?? '',
        ].join(' '),
      );
      final isSupplement =
          categories.any((item) => item.contains('supplement')) ||
          _supplementKeywords.any(combinedText.contains);

      return Food(
        id:
            (product['_id'] ??
                    product['id'] ??
                    DateTime.now().millisecondsSinceEpoch)
                .toString(),
        name: productName,
        brand: brand,
        calories: caloriesFromNutriments(nutriments),
        protein: (nutriments['proteins_100g'] ?? 0).toDouble(),
        carbs: (nutriments['carbohydrates_100g'] ?? 0).toDouble(),
        fat: (nutriments['fat_100g'] ?? 0).toDouble(),
        fiber: (nutriments['fiber_100g'] as num?)?.toDouble(),
        servingUnit: unit,
        servingSize:
            (product['serving_quantity'] as num?)?.toDouble() ??
            (unit == 'ml' ? 250 : 100),
        barcode: product['code']?.toString(),
        isSupplement: isSupplement,
      );
    } catch (_) {
      return null;
    }
  }

  String _detectServingUnit(
    Map<String, dynamic> product,
    List<String> categories,
    String productNameLower,
  ) {
    final quantity = (product['quantity'] ?? '').toString().toLowerCase();
    final serving = (product['serving_size'] ?? '').toString().toLowerCase();
    final tags = categories.join(' ');
    final combinedText = '$quantity $serving $tags $productNameLower';
    final looksLikeDrink =
        quantity.contains('ml') ||
        serving.contains('ml') ||
        tags.contains('beverage') ||
        _drinkKeywords.any(combinedText.contains);
    return looksLikeDrink ? 'ml' : 'g';
  }

  List<Food> _filterByCategory(List<Food> foods, NutritionCategory? category) {
    if (category == null) return foods;
    return foods.where((food) => food.category == category).toList();
  }

  Future<Map<String, dynamic>> _readDecodedSearchCacheAsync() async {
    if (_searchCacheDirty && _decodedSearchCache != null) {
      return _decodedSearchCache!;
    }
    final cacheData = _prefs.getString(_searchCacheKey);
    if (cacheData == null) {
      _lastRawSearchCache = null;
      _decodedSearchCache = null;
      _cachedSearchFoodsByKey.clear();
      _cachedSearchFoodsSource = null;
      _cachedSearchFoods = const [];
      return <String, dynamic>{};
    }
    if (cacheData == _lastRawSearchCache && _decodedSearchCache != null) {
      return _decodedSearchCache!;
    }
    final epoch = _cacheEpoch;
    debugSearchCacheDecodeCount++;
    final rawDecoded = cacheData.length >= 4096
        ? await compute(_decodeFoodApiJsonIsolate, cacheData)
        : jsonDecode(cacheData);
    final decoded = Map<String, dynamic>.from(rawDecoded as Map);
    if (_cacheEpoch != epoch) {
      return <String, dynamic>{};
    }
    _lastRawSearchCache = cacheData;
    _decodedSearchCache = decoded;
    _cachedSearchFoodsByKey.clear();
    _cachedSearchFoodsSource = null;
    return decoded;
  }

  Map<String, dynamic> _readDecodedSearchCacheSync() {
    if (_searchCacheDirty && _decodedSearchCache != null) {
      return _decodedSearchCache!;
    }
    final cacheData = _prefs.getString(_searchCacheKey);
    if (cacheData == null) {
      _lastRawSearchCache = null;
      _decodedSearchCache = null;
      return <String, dynamic>{};
    }
    if (cacheData == _lastRawSearchCache && _decodedSearchCache != null) {
      return _decodedSearchCache!;
    }
    debugSearchCacheDecodeCount++;
    final decoded = jsonDecode(cacheData) as Map<String, dynamic>;
    _lastRawSearchCache = cacheData;
    _decodedSearchCache = decoded;
    _cachedSearchFoodsByKey.clear();
    _cachedSearchFoodsSource = null;
    return decoded;
  }

  Future<Map<String, dynamic>> _readDecodedBarcodeCacheAsync() async {
    if (_barcodeCacheDirty && _decodedBarcodeCache != null) {
      return _decodedBarcodeCache!;
    }
    final cacheData = _prefs.getString(_barcodeCacheKey);
    if (cacheData == null) {
      _lastRawBarcodeCache = null;
      _decodedBarcodeCache = null;
      return <String, dynamic>{};
    }
    if (cacheData == _lastRawBarcodeCache && _decodedBarcodeCache != null) {
      return _decodedBarcodeCache!;
    }
    final epoch = _cacheEpoch;
    final rawDecoded = cacheData.length >= 4096
        ? await compute(_decodeFoodApiJsonIsolate, cacheData)
        : jsonDecode(cacheData);
    final decoded = Map<String, dynamic>.from(rawDecoded as Map);
    if (_cacheEpoch != epoch) {
      return <String, dynamic>{};
    }
    _lastRawBarcodeCache = cacheData;
    _decodedBarcodeCache = decoded;
    return decoded;
  }

  Map<String, dynamic> _readDecodedBarcodeCacheSync() {
    if (_barcodeCacheDirty && _decodedBarcodeCache != null) {
      return _decodedBarcodeCache!;
    }
    final cacheData = _prefs.getString(_barcodeCacheKey);
    if (cacheData == null) {
      _lastRawBarcodeCache = null;
      _decodedBarcodeCache = null;
      return <String, dynamic>{};
    }
    if (cacheData == _lastRawBarcodeCache && _decodedBarcodeCache != null) {
      return _decodedBarcodeCache!;
    }
    final decoded = jsonDecode(cacheData) as Map<String, dynamic>;
    _lastRawBarcodeCache = cacheData;
    _decodedBarcodeCache = decoded;
    return decoded;
  }

  void _saveSearchToCache(
    String query,
    List<Food> results, {
    NutritionCategory? category,
    int? expectedEpoch,
  }) {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    final cache = Map<String, dynamic>.from(_readDecodedSearchCacheSync());
    final key = _cacheKey(query, category);
    cache[key] = results.map((food) => food.toJson()).toList();
    _cachedSearchFoodsByKey[key] = List<Food>.unmodifiable(results);

    if (cache.length > 50) {
      final oldestKey = cache.keys.first;
      cache.remove(oldestKey);
      _cachedSearchFoodsByKey.remove(oldestKey);
    }

    _decodedSearchCache = cache;
    _searchCacheDirty = true;
    _cachedSearchFoodsSource = cache;
    _cachedSearchFoods = _cachedSearchFoodsByKey.values
        .expand((items) => items)
        .toList(growable: false);
    unawaited(
      _persistCacheAsync(_searchCacheKey, cache, isSearch: true, epoch: epoch),
    );
  }

  @visibleForTesting
  void saveSearchToCacheForTesting(
    String query,
    List<Food> results, {
    NutritionCategory? category,
    int? expectedEpoch,
  }) {
    _saveSearchToCache(
      query,
      results,
      category: category,
      expectedEpoch: expectedEpoch,
    );
  }

  @visibleForTesting
  static int get cacheEpoch => _cacheEpoch;

  Future<List<Food>?> _getSearchFromCacheAsync(
    String query, {
    NutritionCategory? category,
  }) async {
    final epoch = _cacheEpoch;
    final cache = await _readDecodedSearchCacheAsync();
    if (_cacheEpoch != epoch) return null;
    final key = _cacheKey(query, category);
    if (!cache.containsKey(key)) return null;

    final parsed = _cachedSearchFoodsByKey[key];
    if (parsed != null) return List<Food>.of(parsed);
    final List<dynamic> list = cache[key];
    final items = list
        .map((item) => Food.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _cachedSearchFoodsByKey[key] = items;
    }
    return List<Food>.of(items);
  }

  void _saveBarcodeToCache(String barcode, Food food, {int? expectedEpoch}) {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    final cache = Map<String, dynamic>.from(_readDecodedBarcodeCacheSync());
    cache[barcode] = food.toJson();

    if (cache.length > 100) {
      cache.remove(cache.keys.first);
    }

    _decodedBarcodeCache = cache;
    _barcodeCacheDirty = true;
    unawaited(
      _persistCacheAsync(
        _barcodeCacheKey,
        cache,
        isSearch: false,
        epoch: epoch,
      ),
    );
  }

  Future<void> _persistCacheAsync(
    String storageKey,
    Map<String, dynamic> cacheSnapshot, {
    required bool isSearch,
    required int epoch,
  }) async {
    try {
      if (epoch != _cacheEpoch) return;
      final encoded = await compute(_encodeFoodApiJsonIsolate, cacheSnapshot);
      if (epoch != _cacheEpoch) return;
      await _prefs.setString(storageKey, encoded);
      if (epoch != _cacheEpoch) return;
      if (isSearch) {
        if (identical(_decodedSearchCache, cacheSnapshot)) {
          _lastRawSearchCache = encoded;
          _searchCacheDirty = false;
        }
      } else {
        if (identical(_decodedBarcodeCache, cacheSnapshot)) {
          _lastRawBarcodeCache = encoded;
          _barcodeCacheDirty = false;
        }
      }
    } catch (e) {
      debugPrint('[FoodApiService] Failed to persist cache $storageKey: $e');
    }
  }

  Future<Food?> _getBarcodeFromCacheAsync(String barcode) async {
    final cache = await _readDecodedBarcodeCacheAsync();
    if (!cache.containsKey(barcode)) return null;
    return Food.fromJson(cache[barcode] as Map<String, dynamic>);
  }

  Future<List<Food>> _searchCacheFoodsAsync() async {
    final epoch = _cacheEpoch;
    final cache = await _readDecodedSearchCacheAsync();
    if (_cacheEpoch != epoch) return const [];
    if (cache.isEmpty) {
      _cachedSearchFoodsSource = cache;
      _cachedSearchFoods = const [];
      return const [];
    }
    if (identical(_cachedSearchFoodsSource, cache)) {
      return _cachedSearchFoods;
    }
    debugFoodFromJsonRebuildCount++;
    final foods = <Food>[];
    for (final entry in cache.entries) {
      final existing = _cachedSearchFoodsByKey[entry.key];
      if (existing != null) {
        foods.addAll(existing);
        continue;
      }
      final list = entry.value as List<dynamic>;
      final parsed = list
          .map((item) => Food.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
      if (_cacheEpoch == epoch) {
        _cachedSearchFoodsByKey[entry.key] = parsed;
      }
      foods.addAll(parsed);
    }
    if (_cacheEpoch != epoch) return const [];
    _cachedSearchFoodsSource = cache;
    _cachedSearchFoods = foods;
    return foods;
  }

  Future<List<Food>> _readFoodsAsync(String key) async {
    final data = _prefs.getString(key);
    if (data == null) {
      _lastRawFoodsByKey.remove(key);
      _decodedFoodsByKey.remove(key);
      return const [];
    }
    if (_lastRawFoodsByKey[key] == data) {
      return _decodedFoodsByKey[key] ?? const [];
    }
    final epoch = _cacheEpoch;
    final rawDecoded = data.length >= 4096
        ? await compute(_decodeFoodApiJsonIsolate, data)
        : jsonDecode(data);
    final List<dynamic> jsonList = rawDecoded as List<dynamic>;
    final decoded = jsonList
        .map((item) => Food.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (_cacheEpoch == epoch) {
      _lastRawFoodsByKey[key] = data;
      _decodedFoodsByKey[key] = decoded;
    }
    return decoded;
  }

  List<Food> _mergeFoods(
    List<Food> first, [
    List<Food> second = const [],
    List<Food> third = const [],
    List<Food> fourth = const [],
    List<Food> fifth = const [],
  ]) {
    final merged = <String, Food>{};
    for (final list in [first, second, third, fourth, fifth]) {
      for (final food in list) {
        final key = _foodDedupKey(food);
        final existing = merged[key];
        if (existing == null ||
            _foodCompletenessScore(food) >= _foodCompletenessScore(existing)) {
          merged[key] = food;
        }
      }
    }
    return merged.values.toList();
  }

  List<Food> _dedupeFoods(List<Food> foods) => _mergeFoods(foods);

  List<Food> _rankFoods(List<Food> foods, String query) {
    if (foods.length <= 1) return List<Food>.from(foods);
    final normalizedQuery = _normalizeSearchText(query);
    final scored = foods
        .map(
          (food) => (
            food: food,
            score: _scoreFoodMatch(
              food,
              normalizedQuery,
              alreadyNormalized: true,
            ),
          ),
        )
        .toList(growable: false);
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((entry) => entry.food).toList(growable: false);
  }

  int _scoreFoodMatch(
    Food food,
    String query, {
    bool alreadyNormalized = false,
  }) {
    final normalizedQuery = alreadyNormalized
        ? query
        : _normalizeSearchText(query);
    if (normalizedQuery.isEmpty) return 0;

    final haystack = _normalizeSearchText(
      [
        food.name,
        food.brand ?? '',
        if (food.isRecipe) 'recipe',
        if (food.category == NutritionCategory.drink) 'drink beverage',
        if (food.category == NutritionCategory.supplement) 'supplement',
      ].join(' '),
    );

    final queryTokens = _tokenize(normalizedQuery);
    final haystackTokens = _tokenize(haystack);
    final haystackCompact = ' $haystack ';
    var score = 0;

    if (haystack == normalizedQuery) score += 200;
    if (haystack.contains(normalizedQuery)) score += 120;
    if (_normalizeSearchText(food.name) == normalizedQuery) score += 220;
    if (_normalizeSearchText(
      '${food.brand ?? ''} ${food.name}',
    ).contains(normalizedQuery)) {
      score += 160;
    }

    for (final token in queryTokens) {
      if (token.isEmpty) continue;
      if (haystackCompact.contains(' $token ')) {
        score += 45;
        continue;
      }

      final hasPrefixMatch = haystackTokens.any(
        (candidate) =>
            candidate.startsWith(token) || token.startsWith(candidate),
      );
      if (hasPrefixMatch) {
        score += 28;
        continue;
      }

      final hasFuzzyMatch = haystackTokens.any((candidate) {
        final distance = _levenshtein(token, candidate);
        return distance <= 1 || (token.length >= 6 && distance <= 2);
      });
      if (hasFuzzyMatch) {
        score += 18;
      }
    }

    if (queryTokens.isNotEmpty &&
        queryTokens.every(
          (token) => haystackTokens.any(
            (candidate) =>
                candidate == token ||
                candidate.startsWith(token) ||
                _levenshtein(token, candidate) <= 1,
          ),
        )) {
      score += 80;
    }

    return score;
  }

  List<String> _buildSearchVariants(
    String query, {
    NutritionCategory? category,
  }) {
    final normalized = _normalizeSearchText(query);
    if (normalized.isEmpty) return const [];

    final variants = <String>[normalized, ..._expandQueryVariants(normalized)];

    final tokens = _tokenize(normalized);
    if (tokens.length > 1) {
      variants.addAll(tokens);
      variants.add(tokens.where((token) => token.length >= 4).join(' '));
      final nonBrandTokens = tokens.where(
        (token) => !_looksLikeBrandToken(token),
      );
      final nonBrandQuery = nonBrandTokens.join(' ');
      if (nonBrandQuery.isNotEmpty && nonBrandQuery != normalized) {
        variants.add(nonBrandQuery);
      }
    }

    if (category == NutritionCategory.supplement) {
      variants.addAll([
        '$normalized supplement',
        '$normalized sports nutrition',
        '$normalized creatine',
        '$normalized protein',
      ]);
    } else if (category == NutritionCategory.drink) {
      variants.addAll([
        '$normalized drink',
        '$normalized beverage',
        '$normalized hydration',
      ]);
    }

    final deduped = <String>[];
    final seen = <String>{};
    for (final variant in variants) {
      final compact = _normalizeSearchText(variant);
      if (compact.isEmpty || !seen.add(compact)) continue;
      deduped.add(compact);
    }
    return deduped.take(6).toList();
  }

  List<String> _expandQueryVariants(String query) {
    final tokens = _tokenize(query);
    if (tokens.isEmpty) return const [];

    final canonicalTokens = tokens.map(_canonicalizeToken).toList();
    final variants = <String>[canonicalTokens.join(' ')];

    if (canonicalTokens.length > 1) {
      variants.add(canonicalTokens.reversed.join(' '));
      variants.add(canonicalTokens.take(canonicalTokens.length - 1).join(' '));
      variants.add(canonicalTokens.skip(1).join(' '));
    }

    for (final keyword in _supplementKeywords) {
      if (canonicalTokens.any(
        (token) => _levenshtein(token, keyword.replaceAll(' ', '')) <= 2,
      )) {
        variants.add(
          canonicalTokens
              .map(
                (token) => _looksLikeSupplementToken(token) ? keyword : token,
              )
              .join(' '),
        );
      }
    }

    return variants;
  }

  String _normalizeSearchText(String input) {
    final lower = input.toLowerCase();
    final normalized = lower
        .replaceAll('&', ' and ')
        .replaceAll(_nonAlnumRe, ' ')
        .replaceAll(_whitespaceRe, ' ')
        .trim();
    if (normalized.isEmpty) return '';
    return _tokenize(normalized).map(_canonicalizeToken).join(' ');
  }

  List<String> _tokenize(String input) {
    return input
        .split(' ')
        .map((token) => token.trim())
        .where((token) => token.isNotEmpty)
        .toList();
  }

  String _canonicalizeToken(String token) {
    final direct = _canonicalTokenMap[token];
    if (direct != null) return direct;

    for (final entry in _canonicalTokenMap.entries) {
      if (_levenshtein(token, entry.key) <= 1 ||
          _levenshtein(token, entry.value) <= 1) {
        return entry.value;
      }
    }

    if (_looksLikeSupplementToken(token)) {
      for (final keyword in _supplementKeywords) {
        final compactKeyword = keyword.replaceAll(_nonAlnumRe, '');
        if (_levenshtein(token, compactKeyword) <= 2) {
          return keyword;
        }
      }
    }

    return token;
  }

  bool _looksLikeSupplementToken(String token) {
    return token.contains('protein') ||
        token.contains('vit') ||
        token.contains('magne') ||
        token.contains('creat') ||
        token.contains('creatin') ||
        token.contains('bcaa') ||
        token.contains('eaa') ||
        token.contains('electro');
  }

  bool _looksLikeBrandToken(String token) {
    return !_looksLikeSupplementToken(token) &&
        !_drinkKeywords.any((keyword) => keyword.contains(token)) &&
        token.length >= 4;
  }

  @visibleForTesting
  static int levenshteinDistance(String a, String b) {
    if (a == b) return 0;
    final aLen = a.length;
    final bLen = b.length;
    if (aLen == 0) return bLen;
    if (bLen == 0) return aLen;

    var previous = Int32List(bLen + 1);
    var current = Int32List(bLen + 1);
    for (var j = 0; j <= bLen; j++) {
      previous[j] = j;
    }

    for (var i = 0; i < aLen; i++) {
      current[0] = i + 1;
      final aUnit = a.codeUnitAt(i);
      for (var j = 0; j < bLen; j++) {
        final cost = aUnit == b.codeUnitAt(j) ? 0 : 1;
        final del = previous[j + 1] + 1;
        final ins = current[j] + 1;
        final sub = previous[j] + cost;
        var best = del < ins ? del : ins;
        if (sub < best) best = sub;
        current[j + 1] = best;
      }
      final tmp = previous;
      previous = current;
      current = tmp;
    }
    return previous[bLen];
  }

  int _levenshtein(String a, String b) => levenshteinDistance(a, b);

  String _foodDedupKey(Food food) {
    final normalizedName = _normalizeSearchText(food.name);
    final normalizedBrand = _normalizeSearchText(food.brand ?? '');
    if (food.barcode?.isNotEmpty == true) {
      return 'barcode:${food.barcode}';
    }
    if (normalizedBrand.isNotEmpty) {
      return 'brand:$normalizedBrand|name:$normalizedName';
    }
    if (food.id.isNotEmpty) {
      return 'id:${food.id}';
    }
    return 'name:$normalizedName';
  }

  int _foodCompletenessScore(Food food) {
    var score = 0;
    if ((food.brand ?? '').isNotEmpty) score += 2;
    if ((food.barcode ?? '').isNotEmpty) score += 2;
    if ((food.servingUnit ?? '').isNotEmpty) score += 1;
    if ((food.servingSize ?? 0) > 0) score += 1;
    if (food.isSupplement) score += 1;
    return score;
  }

  List<Food> _appendFallbackIfNeeded(
    List<Food> foods,
    String query, {
    NutritionCategory? category,
  }) {
    final fallback = _buildFallbackFood(
      query,
      rawQuery: query,
      category: category,
    );
    if (fallback == null) return foods;

    final hasStrongMatch = foods.any(
      (food) => _scoreFoodMatch(food, query) >= 140,
    );
    if (hasStrongMatch) return foods;

    return _mergeFoods(foods, [fallback]);
  }

  Food? _buildFallbackFood(
    String query, {
    String? rawQuery,
    NutritionCategory? category,
  }) {
    final normalized = _normalizeSearchText(query);
    if (normalized.isEmpty) return null;

    final tokens = _tokenize(normalized);
    final text = ' ${tokens.join(' ')} ';
    final fallbackLabel = rawQuery ?? query;
    final inferredBrand = _inferFallbackBrand(fallbackLabel);
    final supplementSearch =
        category == NutritionCategory.supplement ||
        tokens.any(_looksLikeSupplementToken);
    final drinkSearch =
        category == NutritionCategory.drink ||
        _drinkKeywords.any((keyword) => text.contains(' $keyword '));

    if (supplementSearch) {
      if (tokens.any((token) => token.contains('creatine'))) {
        return Food(
          id: 'fallback_creatine_${normalized.hashCode}',
          name: _fallbackDisplayName(
            fallbackLabel,
            fallbackName: 'Creatine Monohydrate',
          ),
          brand: inferredBrand ?? 'Estimated supplement',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'g',
          servingSize: 5,
          isSupplement: true,
          isCustom: true,
        );
      }

      if (tokens.any(
        (token) => token.contains('protein') || token.contains('whey'),
      )) {
        return Food(
          id: 'fallback_protein_${normalized.hashCode}',
          name: _fallbackDisplayName(
            fallbackLabel,
            fallbackName: 'Protein Powder',
          ),
          brand: inferredBrand ?? 'Estimated supplement',
          calories: 400,
          protein: 80,
          carbs: 8,
          fat: 7,
          servingUnit: 'g',
          servingSize: 30,
          isSupplement: true,
          isCustom: true,
        );
      }

      if (tokens.any((token) => token.contains('electro'))) {
        return Food(
          id: 'fallback_electrolyte_${normalized.hashCode}',
          name: _fallbackDisplayName(
            fallbackLabel,
            fallbackName: 'Electrolyte Mix',
          ),
          brand: inferredBrand ?? 'Estimated supplement',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'g',
          servingSize: 10,
          isSupplement: true,
          isCustom: true,
        );
      }

      if (tokens.any(
        (token) => token.contains('magnesium') || token == 'vitamin',
      )) {
        return Food(
          id: 'fallback_micronutrient_${normalized.hashCode}',
          name: _fallbackDisplayName(fallbackLabel, fallbackName: 'Supplement'),
          brand: inferredBrand ?? 'Estimated supplement',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'g',
          servingSize: 1,
          isSupplement: true,
          isCustom: true,
        );
      }

      return Food(
        id: 'fallback_supplement_${normalized.hashCode}',
        name: _fallbackDisplayName(
          fallbackLabel,
          fallbackName: 'Sports Supplement',
        ),
        brand: inferredBrand ?? 'Estimated supplement',
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
        servingUnit: 'g',
        servingSize: 10,
        isSupplement: true,
        isCustom: true,
      );
    }

    if (drinkSearch) {
      if (tokens.any((token) => token == 'water')) {
        return Food(
          id: 'fallback_water_${normalized.hashCode}',
          name: _fallbackDisplayName(fallbackLabel, fallbackName: 'Water'),
          brand: inferredBrand ?? 'Estimated drink',
          calories: 0,
          protein: 0,
          carbs: 0,
          fat: 0,
          servingUnit: 'ml',
          servingSize: 500,
          isCustom: true,
        );
      }

      if (tokens.any(
        (token) => token.contains('protein') || token == 'shake',
      )) {
        return Food(
          id: 'fallback_shake_${normalized.hashCode}',
          name: _fallbackDisplayName(
            fallbackLabel,
            fallbackName: 'Protein Shake',
          ),
          brand: inferredBrand ?? 'Estimated drink',
          calories: 80,
          protein: 15,
          carbs: 5,
          fat: 1,
          servingUnit: 'ml',
          servingSize: 330,
          isCustom: true,
        );
      }

      return Food(
        id: 'fallback_drink_${normalized.hashCode}',
        name: _fallbackDisplayName(fallbackLabel, fallbackName: 'Drink'),
        brand: inferredBrand ?? 'Estimated drink',
        calories: 18,
        protein: 0,
        carbs: 4,
        fat: 0,
        servingUnit: 'ml',
        servingSize: 500,
        isCustom: true,
      );
    }

    return null;
  }

  String _fallbackDisplayName(String rawQuery, {required String fallbackName}) {
    final cleaned = rawQuery.trim();
    if (cleaned.isEmpty) return fallbackName;
    if (cleaned.length <= 2) return fallbackName;
    return cleaned
        .split(RegExp(r'\s+'))
        .map(
          (part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
  }

  String? _inferFallbackBrand(String rawQuery) {
    final parts = rawQuery
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length < 2) return null;

    final first = parts.first;
    final normalizedFirst = _normalizeSearchText(first);
    if (normalizedFirst.isEmpty || _looksLikeSupplementToken(normalizedFirst)) {
      return null;
    }

    return first.isEmpty
        ? null
        : '${first[0].toUpperCase()}${first.substring(1)}';
  }

  String _cacheKey(String query, NutritionCategory? category) {
    return '${category?.name ?? 'all'}::$query';
  }

  static final List<Food> _localDatabase = [
    Food(
      id: 'base_chicken_breast',
      name: 'Chicken Breast',
      brand: 'Core DB',
      calories: 165,
      protein: 31,
      carbs: 0,
      fat: 3.6,
      servingUnit: 'g',
      servingSize: 150,
    ),
    Food(
      id: 'base_rice_cooked',
      name: 'Cooked Rice',
      brand: 'Core DB',
      calories: 130,
      protein: 2.7,
      carbs: 28,
      fat: 0.3,
      servingUnit: 'g',
      servingSize: 180,
    ),
    Food(
      id: 'base_pasta_cooked',
      name: 'Cooked Pasta',
      brand: 'Core DB',
      calories: 157,
      protein: 5.8,
      carbs: 30.9,
      fat: 0.9,
      servingUnit: 'g',
      servingSize: 180,
    ),
    Food(
      id: 'base_egg',
      name: 'Egg',
      brand: 'Core DB',
      calories: 143,
      protein: 12.6,
      carbs: 0.7,
      fat: 9.5,
      servingUnit: 'g',
      servingSize: 60,
    ),
    Food(
      id: 'base_parmesan',
      name: 'Parmesan',
      brand: 'Core DB',
      calories: 431,
      protein: 38,
      carbs: 4.1,
      fat: 29,
      servingUnit: 'g',
      servingSize: 20,
    ),
    Food(
      id: 'base_bacon',
      name: 'Bacon',
      brand: 'Core DB',
      calories: 541,
      protein: 37,
      carbs: 1.4,
      fat: 42,
      servingUnit: 'g',
      servingSize: 30,
    ),
    Food(
      id: 'base_banana',
      name: 'Banana',
      brand: 'Core DB',
      calories: 89,
      protein: 1.1,
      carbs: 23,
      fat: 0.3,
      servingUnit: 'g',
      servingSize: 120,
    ),
    Food(
      id: 'base_greek_yogurt',
      name: 'Greek Yogurt',
      brand: 'Core DB',
      calories: 97,
      protein: 9,
      carbs: 3.9,
      fat: 5,
      servingUnit: 'g',
      servingSize: 170,
    ),
    Food(
      id: 'base_water',
      name: 'Water',
      brand: 'Core DB',
      calories: 0,
      protein: 0,
      carbs: 0,
      fat: 0,
      servingUnit: 'ml',
      servingSize: 500,
      barcode: 'base-water',
    ),
    Food(
      id: 'base_electrolyte_drink',
      name: 'Electrolyte Drink',
      brand: 'Core DB',
      calories: 24,
      protein: 0,
      carbs: 6,
      fat: 0,
      servingUnit: 'ml',
      servingSize: 500,
    ),
    Food(
      id: 'base_orange_juice',
      name: 'Orange Juice',
      brand: 'Core DB',
      calories: 45,
      protein: 0.7,
      carbs: 10.4,
      fat: 0.2,
      servingUnit: 'ml',
      servingSize: 250,
    ),
    Food(
      id: 'base_protein_shake',
      name: 'Protein Shake',
      brand: 'Core DB',
      calories: 80,
      protein: 15,
      carbs: 4,
      fat: 1.2,
      servingUnit: 'ml',
      servingSize: 330,
      isSupplement: true,
    ),
    Food(
      id: 'base_creatine',
      name: 'Creatine Monohydrate',
      brand: 'Core DB',
      calories: 0,
      protein: 0,
      carbs: 0,
      fat: 0,
      servingUnit: 'g',
      servingSize: 5,
      isSupplement: true,
    ),
    Food(
      id: 'base_magnesium',
      name: 'Magnesium',
      brand: 'Core DB',
      calories: 0,
      protein: 0,
      carbs: 0,
      fat: 0,
      servingUnit: 'g',
      servingSize: 1,
      isSupplement: true,
    ),
    Food(
      id: 'base_whey',
      name: 'Whey Protein',
      brand: 'Core DB',
      calories: 400,
      protein: 80,
      carbs: 8,
      fat: 7,
      servingUnit: 'g',
      servingSize: 30,
      isSupplement: true,
    ),
  ];
}
