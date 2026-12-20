import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Drobná nastavení obchodu, která přežijí zavření obrazovky: sledované kusy
/// a poslední způsob, jakým si hráč nabídku srovnal.
///
/// Herní stav (mince, vlastnictví) sem nepatří — ten drží Unity.
class ShopPreferences {
  ShopPreferences._();

  static const _wishlistKey = 'shop_wishlist_ids';
  static const _sectionKey = 'shop_last_section';
  static const _sortKey = 'shop_last_sort';
  static const _focusKey = 'shop_focus';
  static const _presetsKey = 'shop_loadout_presets';
  static const _equippedKey = 'shop_equipped_ids';

  /// Kolik pojmenovaných výbav si hráč může uložit.
  static const int presetSlots = 3;

  static int _cacheEpoch = 0;
  static Set<String>? _cachedEquipped;
  static Set<String>? _cachedWishlist;
  static int? _cachedSection;
  static bool _hasCachedSort = false;
  static String? _cachedSort;
  static bool _hasCachedFocus = false;
  static String? _cachedFocus;
  static List<LoadoutPreset>? _cachedPresets;

  static void clearCache() {
    _cacheEpoch++;
    _cachedEquipped = null;
    _cachedWishlist = null;
    _cachedSection = null;
    _hasCachedSort = false;
    _cachedSort = null;
    _hasCachedFocus = false;
    _cachedFocus = null;
    _cachedPresets = null;
  }

  static Future<Set<String>> loadEquippedIds() async {
    final cached = _cachedEquipped;
    if (cached != null) return Set<String>.from(cached);
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_equippedKey) ?? const <String>[]).toSet();
    if (epoch == _cacheEpoch) _cachedEquipped = Set<String>.unmodifiable(ids);
    return ids;
  }

  static Future<void> saveEquippedIds(Set<String> ids) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_equippedKey, ids.toList());
    if (epoch == _cacheEpoch) _cachedEquipped = Set<String>.unmodifiable(ids);
  }

  static Future<Set<String>> loadWishlist() async {
    final cached = _cachedWishlist;
    if (cached != null) return Set<String>.from(cached);
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_wishlistKey) ?? const <String>[]).toSet();
    if (epoch == _cacheEpoch) _cachedWishlist = Set<String>.unmodifiable(ids);
    return ids;
  }

  static Future<void> saveWishlist(Set<String> ids) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_wishlistKey, ids.toList());
    if (epoch == _cacheEpoch) _cachedWishlist = Set<String>.unmodifiable(ids);
  }

  static Future<int> loadSection() async {
    final cached = _cachedSection;
    if (cached != null) return cached;
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_sectionKey) ?? 0;
    if (epoch == _cacheEpoch) _cachedSection = value;
    return value;
  }

  static Future<void> saveSection(int index) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_sectionKey, index);
    if (epoch == _cacheEpoch) _cachedSection = index;
  }

  static Future<String?> loadSort() async {
    if (_hasCachedSort) return _cachedSort;
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_sortKey);
    if (epoch == _cacheEpoch) {
      _hasCachedSort = true;
      _cachedSort = value;
    }
    return value;
  }

  static Future<void> saveSort(String sortName) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sortKey, sortName);
    if (epoch == _cacheEpoch) {
      _hasCachedSort = true;
      _cachedSort = sortName;
    }
  }

  static Future<String?> loadFocus() async {
    if (_hasCachedFocus) return _cachedFocus;
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_focusKey);
    if (epoch == _cacheEpoch) {
      _hasCachedFocus = true;
      _cachedFocus = value;
    }
    return value;
  }

  static Future<void> saveFocus(String focusName) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_focusKey, focusName);
    if (epoch == _cacheEpoch) {
      _hasCachedFocus = true;
      _cachedFocus = focusName;
    }
  }

  /// Uložené výbavy. Poškozený zápis se přeskočí, ať obchod nespadne
  /// kvůli tomu, co si někdo přepsal v preferencích.
  static Future<List<LoadoutPreset>> loadPresets() async {
    final cached = _cachedPresets;
    if (cached != null) return List<LoadoutPreset>.from(cached);
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_presetsKey);
    if (raw == null || raw.isEmpty) {
      if (epoch == _cacheEpoch) _cachedPresets = const [];
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      // Poškozený záznam se nahradí prázdným slotem, ne vypuštěním — jinak
      // by se všechny další výbavy posunuly o jedno místo doleva.
      final parsed = decoded
          .take(presetSlots)
          .map(
            (raw) =>
                LoadoutPreset.fromJson(raw) ??
                const LoadoutPreset(name: 'Výbava', itemIds: <String>{}),
          )
          .toList();
      if (epoch == _cacheEpoch) {
        _cachedPresets = List<LoadoutPreset>.unmodifiable(parsed);
      }
      return parsed;
    } on FormatException {
      return const [];
    }
  }

  static Future<void> savePresets(List<LoadoutPreset> presets) async {
    final epoch = _cacheEpoch;
    final prefs = await SharedPreferences.getInstance();
    final bounded = presets.take(presetSlots).toList();
    final payload = bounded.map((p) => p.toJson()).toList();
    await prefs.setString(_presetsKey, jsonEncode(payload));
    if (epoch == _cacheEpoch) {
      _cachedPresets = List<LoadoutPreset>.unmodifiable(bounded);
    }
  }
}

/// Uložená výbava — pojmenovaná sada kusů, mezi kterými se dá přepínat.
class LoadoutPreset {
  const LoadoutPreset({required this.name, required this.itemIds});

  final String name;
  final Set<String> itemIds;

  Map<String, dynamic> toJson() => {'name': name, 'items': itemIds.toList()};

  static LoadoutPreset? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final items = raw['items'];
    if (name is! String || items is! List) return null;
    return LoadoutPreset(
      name: name,
      itemIds: items.map((e) => e.toString()).toSet(),
    );
  }
}
