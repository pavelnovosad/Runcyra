import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../localization/czech_plurals.dart';
import '../../models/equipment_catalog.dart';
import '../../models/shop_browsing.dart';
import 'shop_preferences.dart';
import 'unity_bridge.dart';

/// Výsledek akce, kterou obchod provedl. Obrazovka si z něj vezme, co má
/// hráči ukázat — controller sám nic nevykresluje ani netoastuje.
@immutable
class ShopOutcome {
  const ShopOutcome.ok({this.message, this.revealed, this.revealTitle})
    : failed = false;

  const ShopOutcome.failed(String this.message)
    : failed = true,
      revealed = null,
      revealTitle = null;

  const ShopOutcome.silent()
    : failed = false,
      message = null,
      revealed = null,
      revealTitle = null;

  final bool failed;
  final String? message;

  /// Kus, který se má oslavit odhalením (null = bez oslavy).
  final EquipItem? revealed;
  final String? revealTitle;
}

/// Stav obchodu: peněženka, vlastnictví, nasazená výbava, sledované kusy
/// a uložené výbavy.
///
/// Autoritou zůstává Unity — controller posílá záměr přes [UnityBridge] a
/// stav si drží optimisticky, dokud nepřijde `shop_result` / `shop_state`.
/// Díky tomu, že tu nejsou žádné widgety, jde celá logika testovat bez
/// vykreslování.
class ShopController extends ChangeNotifier {
  ShopController({
    required int coins,
    required int prestige,
    required Set<String> equippedIds,
    this.dailyDealDiscount = 0.25,
    DateTime? today,
  }) : _coins = coins,
       _prestige = prestige,
       _equipped = Set.of(equippedIds),
       _owned = Set.of(equippedIds) {
    _dailyDeal = _pickDailyDeal(today ?? DateTime.now());
  }

  final double dailyDealDiscount;

  int _coins;
  int _prestige;
  Set<String> _equipped;
  Set<String> _owned;
  Set<String> _wishlist = <String>{};
  List<LoadoutPreset> _presets = const [];
  AthleteFocus _focus = AthleteFocus.universal;
  EquipItem? _dailyDeal;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  /// Hráč už stihl něco označit dřív, než doběhlo čtení preferencí — jeho
  /// volba má přednost před uloženým stavem.
  bool _userTouched = false;

  int get coins => _coins;
  int get prestige => _prestige;
  Set<String> get equippedIds => UnmodifiableSetView(_equipped);
  Set<String> get ownedIds => UnmodifiableSetView(_owned);
  Set<String> get wishlist => UnmodifiableSetView(_wishlist);
  List<LoadoutPreset> get presets => List.unmodifiable(_presets);
  AthleteFocus get focus => _focus;
  EquipItem? get dailyDeal => _dailyDeal;

  // ── Napojení na hru ────────────────────────────────────────────────────────
  void start() {
    _bridgeSub = UnityBridge.instance.stream.listen(_onBridgeMessage);
    UnityBridge.instance.send('request_shop_state', {});
    unawaited(_restorePreferences());
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    bridgeError.dispose();
    super.dispose();
  }

  /// Chyba z Unity, kterou má obrazovka ukázat.
  final ValueNotifier<String?> bridgeError = ValueNotifier<String?>(null);

  void _onBridgeMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String? ?? '';
    if (type != 'shop_result' && type != 'shop_state') return;

    final newCoins = (msg['coins'] as num?)?.toInt();
    final newPrestige = (msg['prestige'] as num?)?.toInt();
    final rawOwned = msg['ownedIds'] as List<dynamic>?;
    final rawEquipped = msg['equippedIds'] as List<dynamic>?;

    if (newCoins != null) _coins = newCoins;
    if (newPrestige != null) _prestige = newPrestige;
    if (rawOwned != null) {
      _owned = rawOwned.map((e) => e.toString()).toSet();
    }
    if (rawEquipped != null) {
      _equipped = rawEquipped.map((e) => e.toString()).toSet();
      unawaited(ShopPreferences.saveEquippedIds(_equipped));
    }
    notifyListeners();

    final error = msg['error'] as String?;
    if (error != null && error.isNotEmpty) bridgeError.value = error;
  }

  void _send(String type, Map<String, dynamic> payload) =>
      UnityBridge.instance.send(type, payload);

  bool _isWardrobe(EquipItem item) => kWardrobeSlots.contains(item.category);

  String _bridgeType(EquipItem item, String action) =>
      _isWardrobe(item) ? 'wardrobe_$action' : 'shop_$action';

  Map<String, String> _equippedBySlotMap() {
    final map = <String, String>{};
    for (final id in _equipped) {
      final item = kEquipmentById[id];
      if (item != null && _isWardrobe(item)) {
        map[item.category] = id;
      }
    }
    return map;
  }

  void _syncWardrobeToUnity() {
    unawaited(ShopPreferences.saveEquippedIds(_equipped));
    unawaited(
      UnityBridge.instance.syncWardrobeLoadout(
        equippedBySlot: _equippedBySlotMap(),
      ),
    );
  }

  // ── Preference ─────────────────────────────────────────────────────────────
  Future<void> _restorePreferences() async {
    final wishlistFuture = ShopPreferences.loadWishlist();
    final focusFuture = ShopPreferences.loadFocus();
    final presetsFuture = ShopPreferences.loadPresets();
    final equippedFuture = ShopPreferences.loadEquippedIds();

    final wishlist = await wishlistFuture;
    final focusName = await focusFuture;
    final presets = await presetsFuture;
    final savedEquipped = await equippedFuture;
    if (_userTouched) return;

    _wishlist = wishlist;
    _presets = presets;
    if (_equipped.isEmpty && savedEquipped.isNotEmpty) {
      _equipped = Set.of(savedEquipped);
      _owned.addAll(savedEquipped);
    }
    _focus = AthleteFocus.values.firstWhere(
      (f) => f.name == focusName,
      orElse: () => _focus,
    );
    notifyListeners();
  }

  void setFocus(AthleteFocus focus) {
    _userTouched = true;
    _focus = focus;
    notifyListeners();
    unawaited(ShopPreferences.saveFocus(focus.name));
  }

  void toggleWishlist(EquipItem item) {
    _userTouched = true;
    if (!_wishlist.remove(item.id)) _wishlist.add(item.id);
    notifyListeners();
    unawaited(ShopPreferences.saveWishlist(_wishlist));
  }

  bool isWishlisted(EquipItem item) => _wishlist.contains(item.id);

  // ── Odvozené hodnoty ───────────────────────────────────────────────────────
  bool isDeal(EquipItem item) => _dailyDeal?.id == item.id;

  int finalCost(EquipItem item) =>
      isDeal(item) ? (item.cost * (1 - dailyDealDiscount)).round() : item.cost;

  bool isOwned(EquipItem item) =>
      item.isSponsored ||
      _owned.contains(item.id) ||
      _equipped.contains(item.id);

  ItemState stateOf(EquipItem item) {
    if (_prestige < item.unlockPrestige) return ItemState.locked;
    if (_equipped.contains(item.id)) return ItemState.equipped;
    if (isOwned(item)) return ItemState.owned;
    if (_coins >= finalCost(item)) return ItemState.buyable;
    return ItemState.unaffordable;
  }

  /// Nejsilnější nasazený kus ve stejné kategorii — proti němu se měří.
  EquipItem? rivalFor(EquipItem item) {
    EquipItem? best;
    for (final id in _equipped) {
      final other = kEquipmentById[id];
      if (other == null ||
          other.category != item.category ||
          other.id == item.id) {
        continue;
      }
      if (best == null || other.powerFor(_focus) > best.powerFor(_focus)) {
        best = other;
      }
    }
    return best;
  }

  double? upgradeDelta(EquipItem item) {
    final rival = rivalFor(item);
    if (rival == null) return null;
    return item.powerFor(_focus) - rival.powerFor(_focus);
  }

  LoadoutTotals get totals => LoadoutTotals.of(_equipped);

  List<SetBundle> get bundles => availableBundles(
    ownedIds: {..._owned, ..._equipped},
    prestige: _prestige,
  );

  /// Kolik kusů katalogu má hráč reálně k dispozici — zamčený sponzorský kus
  /// se do sbírky nepočítá, i když je „zdarma".
  int get ownedCount {
    var count = 0;
    for (final item in kEquipmentCatalog) {
      if (isOwned(item) && _prestige >= item.unlockPrestige) count++;
    }
    return count;
  }

  Set<String> get _bestOwned => bestOwnedLoadout(
    equippedIds: _equipped,
    prestige: _prestige,
    isOwned: isOwned,
    focus: _focus,
  );

  int get autoEquipGain {
    final gain =
        LoadoutTotals.of(_bestOwned).powerRatingFor(_focus) -
        totals.powerRatingFor(_focus);
    return gain > 0 ? gain : 0;
  }

  EquipItem? _pickDailyDeal(DateTime today) {
    final seed = today.year * 10000 + today.month * 100 + today.day;
    final purchasable = kEquipmentCatalog.where((e) => e.cost > 0).toList();
    if (purchasable.isEmpty) return null;
    return purchasable[seed % purchasable.length];
  }

  // ── Akce ───────────────────────────────────────────────────────────────────
  void _equipLocally(EquipItem item) {
    if (_isWardrobe(item)) {
      // Ve slotu šatníku může být jen jeden kus — ostatní se svléknou.
      _equipped.removeWhere((id) {
        final other = kEquipmentById[id];
        return other != null &&
            other.id != item.id &&
            other.category == item.category;
      });
    }
    _equipped.add(item.id);
  }

  ShopOutcome equip(EquipItem item) {
    if (_prestige < item.unlockPrestige) return const ShopOutcome.silent();
    _equipLocally(item);
    notifyListeners();
    _send(_bridgeType(item, 'equip'), {
      'itemId': item.id,
      'category': item.category,
    });
    _syncWardrobeToUnity();
    return const ShopOutcome.silent();
  }

  ShopOutcome unequip(EquipItem item) {
    _equipped.remove(item.id);
    notifyListeners();
    _send(_bridgeType(item, 'unequip'), {
      'itemId': item.id,
      'category': item.category,
    });
    _syncWardrobeToUnity();
    return const ShopOutcome.silent();
  }

  ShopOutcome purchase(EquipItem item) {
    final cost = finalCost(item);
    if (_coins < cost) return const ShopOutcome.silent();

    _coins -= cost;
    _owned.add(item.id);
    _equipLocally(item);
    notifyListeners();

    _send(_bridgeType(item, 'purchase'), {'itemId': item.id, 'cost': cost});
    _syncWardrobeToUnity();
    return ShopOutcome.ok(revealed: item);
  }

  ShopOutcome purchaseBundle(SetBundle bundle) {
    if (_coins < bundle.bundlePrice) return const ShopOutcome.silent();

    // Zlevněné ceny jednotlivých kusů musí dát dohromady přesně cenu kompletu,
    // jinak by se rozešlo naše účtování s tím v Unity.
    final prices = <String, int>{};
    var remaining = bundle.bundlePrice;
    for (var i = 0; i < bundle.missing.length; i++) {
      final piece = bundle.missing[i];
      final isLast = i == bundle.missing.length - 1;
      // Poslední kus dorovnává zaokrouhlení; nikdy nesmí spadnout pod nulu.
      final price = isLast
          ? (remaining < 0 ? 0 : remaining)
          : (piece.cost * (1 - kBundleDiscount)).round();
      prices[piece.id] = price;
      remaining -= price;
    }

    _coins -= bundle.bundlePrice;
    for (final piece in bundle.missing) {
      _owned.add(piece.id);
      _equipLocally(piece);
    }
    notifyListeners();

    for (final piece in bundle.missing) {
      _send(_bridgeType(piece, 'purchase'), {
        'itemId': piece.id,
        'cost': prices[piece.id],
        'bundleId': bundle.set.id,
      });
    }
    _syncWardrobeToUnity();
    return ShopOutcome.ok(
      revealed: bundle.showcase,
      revealTitle: 'KOMPLET ${bundle.set.name.toUpperCase()}',
    );
  }

  ShopOutcome autoEquipBest() {
    final target = _bestOwned;
    final added = target.difference(_equipped);
    if (added.isEmpty) return const ShopOutcome.silent();

    _equipped = target;
    notifyListeners();
    for (final id in added) {
      final item = kEquipmentById[id];
      if (item == null) continue;
      _send(_bridgeType(item, 'equip'), {
        'itemId': item.id,
        'category': item.category,
      });
    }
    _syncWardrobeToUnity();
    return const ShopOutcome.ok(
      message: 'Výbava doplněna o nejlepší vlastněné kusy',
    );
  }

  // ── Uložené výbavy ─────────────────────────────────────────────────────────
  ShopOutcome savePreset(int index, {required String name}) {
    _userTouched = true;
    final preset = LoadoutPreset(
      name: name,
      itemIds: Set<String>.of(_equipped),
    );
    final updated = List<LoadoutPreset>.of(_presets);
    if (index < updated.length) {
      updated[index] = preset;
    } else {
      // Mezera mezi sloty se vyplní prázdnými, ať index odpovídá pozici.
      while (updated.length < index) {
        updated.add(
          LoadoutPreset(
            name: 'Výbava ${updated.length + 1}',
            itemIds: const {},
          ),
        );
      }
      updated.add(preset);
    }
    _presets = updated;
    notifyListeners();
    unawaited(ShopPreferences.savePresets(updated));
    return ShopOutcome.ok(message: 'Výbava uložena jako „${preset.name}“');
  }

  ShopOutcome applyPreset(int index) {
    if (index >= _presets.length) return const ShopOutcome.silent();
    final preset = _presets[index];
    if (preset.itemIds.isEmpty) return const ShopOutcome.silent();

    final resolved = resolvePreset(
      preset.itemIds,
      prestige: _prestige,
      isOwned: isOwned,
    );
    if (resolved.isEmpty) {
      return ShopOutcome.failed(
        'Z výbavy „${preset.name}“ zatím nic nevlastníš',
      );
    }

    final removed = _equipped.difference(resolved.target);
    final added = resolved.target.difference(_equipped);
    _equipped = resolved.target;
    notifyListeners();

    for (final id in removed) {
      final item = kEquipmentById[id];
      if (item == null) continue;
      _send(_bridgeType(item, 'unequip'), {
        'itemId': item.id,
        'category': item.category,
      });
    }
    for (final id in added) {
      final item = kEquipmentById[id];
      if (item == null) continue;
      _send(_bridgeType(item, 'equip'), {
        'itemId': item.id,
        'category': item.category,
      });
    }
    _syncWardrobeToUnity();
    return ShopOutcome.ok(
      message: resolved.skipped == 0
          ? 'Nasazena výbava „${preset.name}“'
          : 'Nasazena výbava „${preset.name}“ — '
                '${piecesWord(resolved.skipped)} přeskočeno',
    );
  }
}
