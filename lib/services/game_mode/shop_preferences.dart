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

  static Future<Set<String>> loadEquippedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_equippedKey) ?? const <String>[]).toSet();
  }

  static Future<void> saveEquippedIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_equippedKey, ids.toList());
  }

  static Future<Set<String>> loadWishlist() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_wishlistKey) ?? const <String>[]).toSet();
  }

  static Future<void> saveWishlist(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_wishlistKey, ids.toList());
  }

  static Future<int> loadSection() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_sectionKey) ?? 0;
  }

  static Future<void> saveSection(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_sectionKey, index);
  }

  static Future<String?> loadSort() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_sortKey);
  }

  static Future<void> saveSort(String sortName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sortKey, sortName);
  }

  static Future<String?> loadFocus() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_focusKey);
  }

  static Future<void> saveFocus(String focusName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_focusKey, focusName);
  }

  /// Uložené výbavy. Poškozený zápis se přeskočí, ať obchod nespadne
  /// kvůli tomu, co si někdo přepsal v preferencích.
  static Future<List<LoadoutPreset>> loadPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_presetsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      // Poškozený záznam se nahradí prázdným slotem, ne vypuštěním — jinak
      // by se všechny další výbavy posunuly o jedno místo doleva.
      return decoded
          .take(presetSlots)
          .map(
            (raw) =>
                LoadoutPreset.fromJson(raw) ??
                const LoadoutPreset(name: 'Výbava', itemIds: <String>{}),
          )
          .toList();
    } on FormatException {
      return const [];
    }
  }

  static Future<void> savePresets(List<LoadoutPreset> presets) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = presets.take(presetSlots).map((p) => p.toJson()).toList();
    await prefs.setString(_presetsKey, jsonEncode(payload));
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
