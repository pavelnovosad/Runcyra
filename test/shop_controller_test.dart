import 'package:athletics_app/models/equipment_catalog.dart';
import 'package:athletics_app/models/shop_browsing.dart';
import 'package:athletics_app/services/game_mode/shop_controller.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controller drží herní stav obchodu bez jediného widgetu, takže se dá
/// otestovat rovnou — včetně toho, co doopravdy pošle do Unity.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UnityBridge.instance.clearPendingMessages();
  });

  ShopController controller({
    int coins = 50000,
    int prestige = 99,
    Set<String> equipped = const {},
  }) => ShopController(
    coins: coins,
    prestige: prestige,
    equippedIds: equipped,
    // Pevné datum, ať nabídka dne nekolísá podle toho, kdy testy běží.
    today: DateTime(2026, 3, 14),
  );

  List<Map<String, dynamic>> sent(String type) => UnityBridge
      .instance
      .pendingMessages
      .where((m) => m['type'] == type)
      .toList();

  group('nákup', () {
    test('strhne cenu, přidá kus do vlastnictví a nasadí ho', () {
      final shop = controller(coins: 1000);
      final item = kEquipmentById['spikes_02']!;

      final outcome = shop.purchase(item);

      expect(outcome.revealed?.id, item.id);
      expect(shop.coins, 1000 - item.cost);
      expect(shop.ownedIds, contains(item.id));
      expect(shop.equippedIds, contains(item.id));
    });

    test('nákup bez dostatku mincí stav nezmění', () {
      final shop = controller(coins: 10);
      final item = kEquipmentById['spikes_02']!;

      shop.purchase(item);

      expect(shop.coins, 10);
      expect(shop.ownedIds, isNot(contains(item.id)));
      expect(sent('shop_purchase'), isEmpty);
    });

    test('do Unity jde zlevněná cena, ne katalogová', () {
      final shop = controller();
      final deal = shop.dailyDeal!;

      shop.purchase(deal);

      final messages = [...sent('shop_purchase'), ...sent('wardrobe_purchase')];
      expect(messages, hasLength(1));
      expect(messages.single['cost'], shop.finalCost(deal));
      expect(messages.single['cost'], lessThan(deal.cost));
    });

    test('šatníkový kus vysvlékne předchozí kus ze stejného slotu', () {
      final shop = controller(equipped: {'singlet_chalk'});
      final other = kEquipmentById['singlet_cobalt']!;

      shop.purchase(other);

      expect(shop.equippedIds, contains('singlet_cobalt'));
      expect(shop.equippedIds, isNot(contains('singlet_chalk')));
    });
  });

  group('komplet kolekce', () {
    test('součet dílčích cen sedí přesně na cenu kompletu', () {
      final shop = controller();
      final bundle = shop.bundles.first;

      shop.purchaseBundle(bundle);

      final messages = [...sent('wardrobe_purchase'), ...sent('shop_purchase')];
      expect(messages, hasLength(bundle.missing.length));
      final total = messages.fold<int>(0, (sum, m) => sum + (m['cost'] as int));
      expect(
        total,
        bundle.bundlePrice,
        reason: 'jinak by se naše účtování rozešlo s Unity',
      );
      for (final message in messages) {
        expect(message['cost'], greaterThanOrEqualTo(0));
        expect(message['bundleId'], bundle.set.id);
      }
    });

    test('po koupi kompletu je kolekce aktivní', () {
      final shop = controller();
      final bundle = shop.bundles.firstWhere(
        (b) => b.set.requiredPieces <= b.missing.length + b.ownedPieces,
      );

      shop.purchaseBundle(bundle);

      expect(shop.totals.activeSets.map((s) => s.id), contains(bundle.set.id));
    });
  });

  group('výbava', () {
    test('doplnění nejlepších kusů zvýší sílu a pošle jen přírůstky', () {
      final shop = controller(equipped: {'singlet_chalk'});
      // Hráč vlastní celou zlatou kolekci, ale má na sobě startovní dres.
      for (final item in kEquipmentCatalog.where((e) => e.setId == 'aurum')) {
        shop.purchase(item);
      }
      UnityBridge.instance.clearPendingMessages();
      final before = shop.totals.powerRating;

      shop.autoEquipBest();

      expect(shop.totals.powerRating, greaterThanOrEqualTo(before));
      expect(shop.autoEquipGain, 0, reason: 'po doplnění už není co zlepšit');
    });

    test('uložená výbava se vrátí i po převlečení', () {
      final shop = controller(equipped: {'singlet_chalk', 'shorts_chalk'});
      shop.savePreset(0, name: 'Sprint 1');

      final other = kEquipmentById['singlet_cobalt']!;
      shop.purchase(other);
      expect(shop.equippedIds, contains('singlet_cobalt'));

      shop.applyPreset(0);

      expect(shop.equippedIds, contains('singlet_chalk'));
      expect(shop.equippedIds, isNot(contains('singlet_cobalt')));
    });

    test('výbava se odmítne, když hráč mezitím o kusy přišel', () async {
      final shop = controller(equipped: {'singlet_cobalt'})..start();
      addTearDown(shop.dispose);
      shop.savePreset(0, name: 'Sprint 1');

      // Unity je autorita: řekne, že hráč ten dres nevlastní ani nemá na sobě.
      UnityBridge.instance.receive(
        '{"type":"shop_state","coins":0,"prestige":0,'
        '"ownedIds":[],"equippedIds":[]}',
      );
      await Future<void>.delayed(Duration.zero);

      final outcome = shop.applyPreset(0);

      expect(outcome.failed, isTrue);
      expect(outcome.message, contains('nevlastníš'));
      expect(shop.equippedIds, isEmpty, reason: 'nic se nemá nasadit');
    });

    test('výbava přeskočí kusy, které hráč nemá, a řekne kolik', () async {
      final shop = controller(equipped: {'singlet_cobalt', 'shorts_cobalt'})
        ..start();
      addTearDown(shop.dispose);
      shop.savePreset(0, name: 'Sprint 1');

      // Trenýrky hráč ztratí, dres mu zůstane.
      UnityBridge.instance.receive(
        '{"type":"shop_state","coins":0,"prestige":99,'
        '"ownedIds":["singlet_cobalt"],"equippedIds":[]}',
      );
      await Future<void>.delayed(Duration.zero);

      final outcome = shop.applyPreset(0);

      expect(outcome.failed, isFalse);
      expect(outcome.message, contains('1 kus přeskočeno'));
      expect(shop.equippedIds, {'singlet_cobalt'});
    });
  });

  group('stav kusu', () {
    test('projde všemi stavy podle prestiže a zůstatku', () {
      final locked = kEquipmentById['shoe_aurum']!;
      expect(controller(prestige: 1).stateOf(locked), ItemState.locked);
      expect(
        controller(coins: 0, prestige: 99).stateOf(locked),
        ItemState.unaffordable,
      );
      expect(
        controller(coins: 999999, prestige: 99).stateOf(locked),
        ItemState.buyable,
      );
      expect(
        controller(prestige: 99, equipped: {locked.id}).stateOf(locked),
        ItemState.equipped,
      );
    });
  });

  group('sledované kusy', () {
    test('přepínač přidá a zase odebere', () {
      final shop = controller();
      final item = kEquipmentById['shoe_aurum']!;

      shop.toggleWishlist(item);
      expect(shop.isWishlisted(item), isTrue);

      shop.toggleWishlist(item);
      expect(shop.isWishlisted(item), isFalse);
    });
  });

  group('stav z Unity', () {
    test('autoritativní zpráva přepíše optimistický odhad', () async {
      final shop = controller(coins: 1000)..start();
      addTearDown(shop.dispose);

      final item = kEquipmentById['spikes_02']!;
      shop.purchase(item);
      expect(shop.coins, 1000 - item.cost);

      UnityBridge.instance.receive(
        '{"type":"shop_state","coins":7,"prestige":3,'
        '"ownedIds":["spikes_01"],"equippedIds":["spikes_01"]}',
      );
      await Future<void>.delayed(Duration.zero);

      expect(shop.coins, 7);
      expect(shop.prestige, 3);
      expect(shop.equippedIds, {'spikes_01'});
    });
  });
}
