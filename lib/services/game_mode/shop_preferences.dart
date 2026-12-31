import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../json_local_store.dart';

/// Drobná nastavení obchodu, která přežijí zavření obrazovky: sledované kusy
/// a poslední způsob, jakým si hráč nabídku srovnal.
///
/// Herní stav (mince, vlastnictví) sem nepatří — ten drží Unity.
class ShopPreferences {
  static Future<SharedPreferences> _getPrefs() =>
      SharedPreferences.getInstance();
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
  static List<String>? _cachedEquippedRaw;
  static Set<String>? _cachedEquipped;
  static List<String>? _cachedWishlistRaw;
  static Set<String>? _cachedWishlist;
  static final JsonLocalStore<List<LoadoutPreset>> _presetsStore =
      JsonLocalStore<List<LoadoutPreset>>(
        key: _presetsKey,
        fromJson: (decoded) {
          if (decoded is! List) return const <LoadoutPreset>[];
          // Poškozený záznam se nahradí prázdným slotem, ne vypuštěním — jinak
          // by se všechny další výbavy posunuly o jedno místo doleva.
          return decoded
              .take(presetSlots)
              .map(
                (entry) =>
                    LoadoutPreset.fromJson(entry) ??
                    const LoadoutPreset(name: 'Výbava', itemIds: <String>{}),
              )
              .toList(growable: false);
        },
        toJson: (presets) =>
            presets.take(presetSlots).map((p) => p.toJson()).toList(),
        empty: () => const <LoadoutPreset>[],
      );

  static void clearCache() {
    _cacheEpoch++;
    _cachedEquippedRaw = null;
    _cachedEquipped = null;
    _cachedWishlistRaw = null;
    _cachedWishlist = null;
    _presetsStore.clearCache();
  }

  static Future<Set<String>> loadEquippedIds() async {
    final epoch = _cacheEpoch;
    final prefs = await _getPrefs();
    final raw = prefs.getStringList(_equippedKey) ?? const <String>[];
    if (_cachedEquipped != null && listEquals(_cachedEquippedRaw, raw)) {
      return Set<String>.from(_cachedEquipped!);
    }
    final ids = raw.toSet();
    if (epoch == _cacheEpoch) {
      _cachedEquippedRaw = List<String>.unmodifiable(raw);
      _cachedEquipped = Set<String>.unmodifiable(ids);
    }
    return ids;
  }

  static Future<void> saveEquippedIds(Set<String> ids) async {
    final epoch = _cacheEpoch;
    final prefs = await _getPrefs();
    final list = ids.toList();
    await prefs.setStringList(_equippedKey, list);
    if (epoch == _cacheEpoch) {
      _cachedEquippedRaw = List<String>.unmodifiable(list);
      _cachedEquipped = Set<String>.unmodifiable(ids);
    }
  }

  static Future<Set<String>> loadWishlist() async {
    final epoch = _cacheEpoch;
    final prefs = await _getPrefs();
    final raw = prefs.getStringList(_wishlistKey) ?? const <String>[];
    if (_cachedWishlist != null && listEquals(_cachedWishlistRaw, raw)) {
      return Set<String>.from(_cachedWishlist!);
    }
    final ids = raw.toSet();
    if (epoch == _cacheEpoch) {
      _cachedWishlistRaw = List<String>.unmodifiable(raw);
      _cachedWishlist = Set<String>.unmodifiable(ids);
    }
    return ids;
  }

  static Future<void> saveWishlist(Set<String> ids) async {
    final epoch = _cacheEpoch;
    final prefs = await _getPrefs();
    final list = ids.toList();
    await prefs.setStringList(_wishlistKey, list);
    if (epoch == _cacheEpoch) {
      _cachedWishlistRaw = List<String>.unmodifiable(list);
      _cachedWishlist = Set<String>.unmodifiable(ids);
    }
  }

  static Future<int> loadSection() async {
    final prefs = await _getPrefs();
    return prefs.getInt(_sectionKey) ?? 0;
  }

  static Future<void> saveSection(int index) async {
    final prefs = await _getPrefs();
    await prefs.setInt(_sectionKey, index);
  }

  static Future<String?> loadSort() async {
    final prefs = await _getPrefs();
    return prefs.getString(_sortKey);
  }

  static Future<void> saveSort(String sortName) async {
    final prefs = await _getPrefs();
    await prefs.setString(_sortKey, sortName);
  }

  static Future<String?> loadFocus() async {
    final prefs = await _getPrefs();
    return prefs.getString(_focusKey);
  }

  static Future<void> saveFocus(String focusName) async {
    final prefs = await _getPrefs();
    await prefs.setString(_focusKey, focusName);
  }

  /// Uložené výbavy. Poškozený zápis se přeskočí, ať obchod nespadne
  /// kvůli tomu, co si někdo přepsal v preferencích.
  static Future<List<LoadoutPreset>> loadPresets() async {
    final loaded = await _presetsStore.load();
    return loaded.isEmpty ? const [] : List<LoadoutPreset>.from(loaded);
  }

  static Future<void> savePresets(List<LoadoutPreset> presets) async {
    final bounded = presets.take(presetSlots).toList();
    await _presetsStore.save(bounded);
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
