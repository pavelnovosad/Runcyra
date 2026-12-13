import 'equipment_catalog.dart';

/// Jak si hráč nabídku srovnal. Patří k logice procházení katalogu, ne
/// k widgetům — díky tomu jde řazení testovat bez vykreslování.
enum ShopSort { recommended, value, priceAsc, priceDesc, rarity, power }

const Map<ShopSort, String> kSortLabel = {
  ShopSort.recommended: 'Doporučeno',
  ShopSort.value: 'Nejlepší poměr',
  ShopSort.priceAsc: 'Nejlevnější',
  ShopSort.priceDesc: 'Nejdražší',
  ShopSort.rarity: 'Vzácnost',
  ShopSort.power: 'Největší dopad',
};

/// Stav kusu vůči hráči. Karta se podle něj chová i vykresluje.
enum ItemState { locked, buyable, unaffordable, owned, equipped }

/// Filtr nabídky. Prázdné [categories] znamená „napříč katalogem".
List<EquipItem> filterCatalog({
  required List<String> categories,
  required String foldedQuery,
  required bool Function(EquipItem) matchesToggles,
}) {
  return kEquipmentCatalog.where((item) {
    if (categories.isNotEmpty && !categories.contains(item.category)) {
      return false;
    }
    if (!matchesToggles(item)) return false;
    if (foldedQuery.isEmpty) return true;
    return kSearchIndex[item.id]?.contains(foldedQuery) ?? false;
  }).toList();
}

/// Seřadí nabídku. Skóre se u složitějších řazení spočítá jednou dopředu,
/// ne uvnitř porovnávače — jinak by se pro každý pár počítalo znovu.
List<EquipItem> sortCatalog(
  List<EquipItem> items, {
  required ShopSort sort,
  required AthleteFocus focus,
  required int Function(EquipItem) priceOf,
  required ItemState Function(EquipItem) stateOf,
  required double? Function(EquipItem) upgradeDelta,
  required bool Function(EquipItem) isDeal,
}) {
  final sorted = List<EquipItem>.of(items);
  switch (sort) {
    case ShopSort.priceAsc:
      sorted.sort((a, b) => priceOf(a).compareTo(priceOf(b)));
    case ShopSort.priceDesc:
      sorted.sort((a, b) => priceOf(b).compareTo(priceOf(a)));
    case ShopSort.rarity:
      sorted.sort((a, b) {
        final tier = (kRarityTier[b.rarity] ?? 0).compareTo(
          kRarityTier[a.rarity] ?? 0,
        );
        return tier != 0 ? tier : b.power.compareTo(a.power);
      });
    case ShopSort.value:
      // Kolik síly dostane hráč za minci; sponzorské kusy jdou navrch.
      double perCoin(EquipItem item) {
        final cost = priceOf(item);
        if (cost <= 0) return double.maxFinite;
        return item.powerFor(focus) / cost * 1000;
      }

      final ratios = {for (final item in sorted) item.id: perCoin(item)};
      sorted.sort((a, b) => ratios[b.id]!.compareTo(ratios[a.id]!));
    case ShopSort.power:
      sorted.sort((a, b) => b.powerFor(focus).compareTo(a.powerFor(focus)));
    case ShopSort.recommended:
      // Nahoru to, co je odemčené, na co hráč má a co mu zvýší sílu výbavy.
      double score(EquipItem item) {
        final state = stateOf(item);
        if (state == ItemState.locked) {
          return -1000 + item.unlockPrestige.toDouble();
        }
        if (state == ItemState.equipped) return -100;
        final delta = upgradeDelta(item) ?? item.powerFor(focus);
        // Penalizace musí skóre vždy snížit — u záporné delty by násobení
        // zlomkem naopak pomohlo horším kusům nahoru.
        final penalty = state == ItemState.unaffordable ? 12.0 : 0.0;
        return delta - penalty + (isDeal(item) ? 25 : 0);
      }

      final scores = {for (final item in sorted) item.id: score(item)};
      sorted.sort((a, b) => scores[b.id]!.compareTo(scores[a.id]!));
  }
  return sorted;
}

/// Nejlepší vlastněný kus pro každý výhradní slot šatníku — základ pro
/// „nasadit nejlepší" i pro výpočet, kolik tím hráč získá.
Set<String> bestOwnedLoadout({
  required Set<String> equippedIds,
  required int prestige,
  required bool Function(EquipItem) isOwned,
  AthleteFocus focus = AthleteFocus.universal,
}) {
  final best = <String, EquipItem>{};
  for (final item in kEquipmentCatalog) {
    if (!kWardrobeSlots.contains(item.category)) continue;
    if (prestige < item.unlockPrestige || !isOwned(item)) continue;
    final current = best[item.category];
    if (current == null || item.powerFor(focus) > current.powerFor(focus)) {
      best[item.category] = item;
    }
  }

  final result = Set<String>.of(equippedIds);
  for (final item in best.values) {
    result.removeWhere((id) {
      final other = kEquipmentById[id];
      return other != null && other.category == item.category;
    });
    result.add(item.id);
  }
  return result;
}

// ── Uložené výbavy ───────────────────────────────────────────────────────────
/// Co z uložené výbavy jde reálně nasadit.
class PresetApplication {
  const PresetApplication({required this.target, required this.skipped});

  /// Sada kusů, která má být po nasazení na atletovi.
  final Set<String> target;

  /// Kolik kusů se přeskočilo, protože je hráč nevlastní nebo nemá odemčené.
  final int skipped;

  bool get isEmpty => target.isEmpty;
}

/// Vyhodnotí uloženou výbavu proti tomu, co hráč opravdu má.
PresetApplication resolvePreset(
  Set<String> presetItemIds, {
  required int prestige,
  required bool Function(EquipItem) isOwned,
}) {
  final usable = <String>{};
  var skipped = 0;
  for (final id in presetItemIds) {
    final item = kEquipmentById[id];
    if (item == null) continue;
    if (!isOwned(item) || prestige < item.unlockPrestige) {
      skipped++;
      continue;
    }
    usable.add(item.id);
  }
  return PresetApplication(target: usable, skipped: skipped);
}
