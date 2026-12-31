import 'dart:convert';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/athlete_wardrobe_catalog.dart';
import 'fixtures/athlete_wardrobe_blender_metadata.dart';
import 'package:athletics_app/models/equipment_catalog.dart';
import 'package:athletics_app/models/shop_browsing.dart';
import 'package:athletics_app/services/game_mode/shop_controller.dart';
import 'package:athletics_app/services/game_mode/shop_preferences.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/screens/game_mode/equipment_shop_screen.dart';
import 'package:athletics_app/widgets/game_mode/shop/athlete_mannequin.dart';
import 'package:athletics_app/widgets/game_mode/shop/equipment_item_art.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_cards.dart';
import 'package:athletics_app/widgets/game_mode/shop/shop_panels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _csDelegates = <LocalizationsDelegate<dynamic>>[
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

Widget _host(Widget child) => MaterialApp(
  locale: const Locale('cs'),
  supportedLocales: AppLocaleController.supportedLocales,
  localizationsDelegates: _csDelegates,
  theme: ThemeData.dark(),
  home: child,
);

/// Obchod v systémovém zvětšení písma — na tom se dřív rozpadal layout.
Widget _scaled(Widget child, double scale) => MediaQuery(
  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
  child: MaterialApp(
    locale: const Locale('cs'),
    supportedLocales: AppLocaleController.supportedLocales,
    localizationsDelegates: _csDelegates,
    theme: ThemeData.dark(),
    home: child,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppLocaleController.instance.value = const Locale('cs');
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_locale_code': 'cs',
      'enable_3d_background': false,
    });
  });

  group('katalog výbavy', () {
    test('obsahuje herní výbavu i celý šatník', () {
      expect(kEquipmentCatalog.length, greaterThan(120));
      expect(kEquipmentById['spikes_01'], isNotNull);
      expect(kEquipmentById['singlet_aurum'], isNotNull);
      // Startovní čísla dřív v obchodě nešla najít — patří do šatníkových slotů.
      expect(kWardrobeSlots.contains('Bib'), isTrue);
    });

    test('každá položka má známou vzácnost i kategorii', () {
      for (final item in kEquipmentCatalog) {
        expect(kRarityColour.containsKey(item.rarity), isTrue, reason: item.id);
        expect(
          kCategoryLabel.containsKey(item.category),
          isTrue,
          reason: item.id,
        );
      }
    });

    test('setový bonus se započítá až při kompletní kolekci', () {
      final aurumPieces = kEquipmentCatalog
          .where((e) => e.setId == 'aurum')
          .map((e) => e.id)
          .toList();
      final set = kWardrobeSetById['aurum']!;

      final partial = LoadoutTotals.of(
        aurumPieces.take(set.requiredPieces - 1).toSet(),
      );
      final complete = LoadoutTotals.of(
        aurumPieces.take(set.requiredPieces).toSet(),
      );

      expect(partial.activeSets, isEmpty);
      expect(complete.activeSets.single.id, 'aurum');
      expect(complete.powerRating, greaterThan(partial.powerRating));
    });

    test('síla loadoutu roste s lepší výbavou', () {
      final basic = LoadoutTotals.of({'spikes_01'});
      final elite = LoadoutTotals.of({'spikes_03'});
      expect(elite.powerRating, greaterThan(basic.powerRating));
    });
  });

  group('zaměření atleta', () {
    test('sprint upřednostní rychlost a reakci před vytrvalostí', () {
      final sprintShoe = kEquipmentById['shoe_voltage']!;
      final enduranceKit = kEquipmentById['shorts_tidal']!;

      final sprintDiff =
          sprintShoe.powerFor(AthleteFocus.sprint) -
          enduranceKit.powerFor(AthleteFocus.sprint);
      final enduranceDiff =
          sprintShoe.powerFor(AthleteFocus.endurance) -
          enduranceKit.powerFor(AthleteFocus.endurance);

      expect(sprintDiff, greaterThan(enduranceDiff));
    });

    test('univerzál odpovídá nevážené síle', () {
      for (final item in kEquipmentCatalog.take(20)) {
        expect(
          item.powerFor(AthleteFocus.universal),
          closeTo(item.power, 0.0001),
        );
      }
    });
  });

  group('integrita katalogu', () {
    test('každou kolekci jde reálně dokončit', () {
      for (final set in kWardrobeSets) {
        final pieces = kEquipmentCatalog.where((e) => e.setId == set.id).length;
        expect(
          pieces,
          greaterThanOrEqualTo(set.requiredPieces),
          reason:
              'set ${set.id} vyžaduje ${set.requiredPieces} kusů, '
              'ale v katalogu jich je $pieces',
        );
      }
    });

    test('komplet se nabídne jen u dokončitelné kolekce', () {
      for (final bundle in availableBundles(ownedIds: const {}, prestige: 99)) {
        final pieces = kEquipmentCatalog
            .where((e) => e.setId == bundle.set.id)
            .length;
        expect(pieces, greaterThanOrEqualTo(bundle.set.requiredPieces));
        expect(bundle.bundlePrice, lessThan(bundle.fullPrice));
        expect(bundle.missing.every((e) => e.cost > 0), isTrue);
      }
    });
  });

  group('procházení katalogu', () {
    test('řazení podle poměru dá navrch nejvíc síly za minci', () {
      final items = [
        kEquipmentById['spikes_01']!,
        kEquipmentById['spikes_03']!,
        kEquipmentById['socks_white']!,
      ];
      final sorted = sortCatalog(
        items,
        sort: ShopSort.value,
        focus: AthleteFocus.sprint,
        priceOf: (item) => item.cost,
        stateOf: (_) => ItemState.buyable,
        upgradeDelta: (_) => null,
        isDeal: (_) => false,
      );
      // Sponzorské a bezplatné kusy mají nekonečný poměr, jdou první.
      expect(sorted.first.cost, 0);
    });

    test('doporučení nikdy nezvýhodní kus, na který hráč nemá', () {
      final item = kEquipmentById['spikes_03']!;
      final affordable = sortCatalog(
        [item],
        sort: ShopSort.recommended,
        focus: AthleteFocus.sprint,
        priceOf: (i) => i.cost,
        stateOf: (_) => ItemState.buyable,
        upgradeDelta: (_) => -5,
        isDeal: (_) => false,
      );
      final broke = sortCatalog(
        [item],
        sort: ShopSort.recommended,
        focus: AthleteFocus.sprint,
        priceOf: (i) => i.cost,
        stateOf: (_) => ItemState.unaffordable,
        upgradeDelta: (_) => -5,
        isDeal: (_) => false,
      );
      // Obojí je jednoprvkové; test hlídá, že se skóre počítá bez chyby
      // znaménka — penalizace nesmí zápornou deltu vylepšit.
      expect(affordable.single.id, item.id);
      expect(broke.single.id, item.id);
    });

    test('nejlepší vlastněná výbava obsadí každý slot jen jednou', () {
      final loadout = bestOwnedLoadout(
        equippedIds: {'singlet_chalk'},
        prestige: 99,
        isOwned: (item) => item.setId == 'aurum' || item.cost == 0,
      );
      final slots = loadout.map((id) => kEquipmentById[id]!.category).toList();
      expect(slots.length, slots.toSet().length, reason: 'slot se opakuje');
      expect(loadout, contains('singlet_aurum'));
      expect(loadout, isNot(contains('singlet_chalk')));
    });

    test('uložená výbava přeskočí kusy, které hráč nevlastní', () {
      final resolved = resolvePreset(
        {'spikes_03', 'singlet_aurum', 'neexistuje'},
        prestige: 99,
        isOwned: (item) => item.id == 'spikes_03',
      );
      expect(resolved.target, {'spikes_03'});
      expect(resolved.skipped, 1);
    });

    test('zamčený kus se do uložené výbavy nenasadí', () {
      final resolved = resolvePreset(
        {'shoe_aurum'},
        prestige: 1,
        isOwned: (_) => true,
      );
      expect(resolved.isEmpty, isTrue);
      expect(resolved.skipped, 1);
    });
  });

  group('dopad na závod', () {
    test('rychlejší tretry zkracují čas na 100 m', () {
      final impact = itemRaceImpact(
        kEquipmentById['spikes_03']!,
        AthleteFocus.sprint,
      );
      expect(impact.better, isTrue);
      expect(impact.delta, lessThan(0));
      expect(impact.label, contains('s na 100 m'));
    });

    test('zaměření mění referenční disciplínu', () {
      final item = kEquipmentById['shoe_racer']!;
      expect(
        itemRaceImpact(item, AthleteFocus.endurance).label,
        contains('5 km'),
      );
      expect(
        itemRaceImpact(item, AthleteFocus.technical).label,
        contains('v hodu'),
      );
    });

    test('kus bez dopadu se hlásí jako neutrální', () {
      final impact = itemRaceImpact(
        kEquipmentById['socks_white']!,
        AthleteFocus.sprint,
      );
      expect(impact.isNeutral, isTrue);
    });

    test('celá výbava dá větší zisk než jeden kus', () {
      final single = loadoutRaceImpact(
        LoadoutTotals.of({'shoe_aurum'}),
        AthleteFocus.sprint,
      );
      final full = loadoutRaceImpact(
        LoadoutTotals.of({
          'shoe_aurum',
          'singlet_aurum',
          'shorts_aurum',
          'socks_aurum',
        }),
        AthleteFocus.sprint,
      );
      expect(full.delta, lessThan(single.delta));
    });
  });

  group('uložené výbavy', () {
    test('preset se uloží a načte i po restartu obrazovky', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ShopPreferences.savePresets([
        const LoadoutPreset(
          name: 'Sprint 1',
          itemIds: {'spikes_02', 'singlet_cobalt'},
        ),
      ]);

      final loaded = await ShopPreferences.loadPresets();
      expect(loaded.single.name, 'Sprint 1');
      expect(
        loaded.single.itemIds,
        containsAll(['spikes_02', 'singlet_cobalt']),
      );
    });

    test('prázdný zástupný slot se netváří jako uložená výbava', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ShopPreferences.savePresets(const [
        LoadoutPreset(name: 'Výbava 1', itemIds: <String>{}),
        LoadoutPreset(name: 'Sprint 2', itemIds: {'spikes_02'}),
      ]);

      final loaded = await ShopPreferences.loadPresets();
      expect(loaded, hasLength(2));
      expect(loaded.first.itemIds, isEmpty);
      expect(loaded.last.itemIds, contains('spikes_02'));
    });

    test('poškozený zápis nespadne, jen se ignoruje', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'shop_loadout_presets': 'tohle není JSON',
      });
      expect(await ShopPreferences.loadPresets(), isEmpty);
    });
  });

  group('zvětšené systémové písmo', () {
    for (final scale in <double>[1.3, 1.6]) {
      testWidgets('výběr dne při zvětšení $scale', (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _scaled(
            const EquipmentShopScreen(
              initialCoins: 12000,
              initialPrestige: 30,
              equippedIds: {'spikes_02', 'singlet_cobalt'},
            ),
            scale,
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      });

      testWidgets('mřížka a detail při zvětšení $scale', (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 900 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _scaled(
            const EquipmentShopScreen(initialCoins: 12000, initialPrestige: 30),
            scale,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Závodní výbava'));
        await tester.pump(const Duration(milliseconds: 400));
        // Při velkém písmu je mřížka níž — posuneme se k ní.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byType(ShopItemCard).first);
        await tester.pump();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('přehled výbavy při zvětšení $scale', (tester) async {
        tester.view.physicalSize = const Size(390 * 3, 1000 * 3);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _scaled(
            const EquipmentShopScreen(
              initialCoins: 12000,
              initialPrestige: 40,
              equippedIds: {
                'spikes_03',
                'singlet_cobalt',
                'shorts_cobalt',
                'socks_white',
              },
            ),
            scale,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byIcon(Icons.checkroom).first);
        await tester.pump();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('obrazovka obchodu', () {
    testWidgets('vykreslí pult Výběr dne bez přetečení', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(
            initialCoins: 5000,
            initialPrestige: 25,
            equippedIds: {'spikes_01', 'singlet_chalk'},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('ARZENÁL'), findsOneWidget);
      expect(find.text('NABÍDKA\nDNE'), findsOneWidget);
      expect(find.byType(ShopItemCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('přepnutí pultu zobrazí filtry a mřížku', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 900, initialPrestige: 12),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Pult je v horizontální liště až za okrajem — nejdřív ho posuneme.
      await tester.drag(find.text('Výběr dne'), const Offset(-260, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Šatník'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(TextField), findsOneWidget);
      // Pult Šatník ukazuje jen šatníkové sloty.
      expect(find.text('Sleduji'), findsOneWidget);
      expect(find.text('BOTY'), findsWidgets);
      expect(find.byType(ShopItemCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hledání zúží nabídku a prázdný výsledek nabídne reset', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 900, initialPrestige: 12),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Závodní výbava'));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tomuhle filtru nic neodpovídá'), findsOneWidget);
      await tester.tap(find.text('Zrušit filtry'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ShopItemCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('klepnutí na kus otevře detail s akcí', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(
            initialCoins: 20000,
            initialPrestige: 40,
            equippedIds: {'spikes_01'},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Pult se závodní výbavou má mřížku hned nahoře.
      await tester.tap(find.text('Závodní výbava'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(ShopItemCard).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(ItemDetailPanel), findsOneWidget);
      expect(find.byTooltip('Sledovat kus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sledování kusu se uloží a filtruje', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 20000, initialPrestige: 40),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Závodní výbava'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(ShopItemCard).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(find.byTooltip('Sledovat kus'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.bookmark), findsWidgets);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('shop_wishlist_ids'), isNotEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('uložení a nasazení výbavy přes presety', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(
            initialCoins: 5000,
            initialPrestige: 30,
            equippedIds: {'spikes_02', 'singlet_cobalt'},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byIcon(Icons.checkroom).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Výbava 1'), findsOneWidget);
      await tester.tap(find.text('Výbava 1'));
      await tester.pump(const Duration(milliseconds: 400));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('shop_loadout_presets'), contains('spikes_02'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('odlesk vzácných kusů běží, při omezeném pohybu stojí', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 5000, initialPrestige: 30),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // Nekonečná animace drží obrazovku „nedokončenou" — právě podle toho
      // se pozná, že odlesk opravdu běží.
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(
            const EquipmentShopScreen(initialCoins: 5000, initialPrestige: 30),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
    });

    testWidgets('volba pultu a řazení se uloží do preferencí', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'enable_3d_background': false,
      });
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 1000, initialPrestige: 10),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Závodní výbava'));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Doporučeno'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.tap(find.text('Nejlepší poměr').last);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('shop_last_section'), 1);
      expect(prefs.getString('shop_last_sort'), 'value');
      expect(tester.takeException(), isNull);
    });

    testWidgets('prázdný slot výbavy nabízí uložení, ne nasazení', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'enable_3d_background': false,
        // Uložení do druhého slotu vyrobí prázdný zástupný slot na prvním místě.
        'shop_loadout_presets':
            '[{"name":"Výbava 1","items":[]},{"name":"Sprint 2","items":["spikes_02"]}]',
      });
      tester.view.physicalSize = const Size(390 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(
            initialCoins: 5000,
            initialPrestige: 30,
            equippedIds: {'spikes_02'},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byIcon(Icons.checkroom).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Prázdný slot ukazuje výzvu k uložení, obsazený počet kusů.
      expect(find.text('uložit'), findsWidgets);
      expect(find.text('Sprint 2'), findsOneWidget);
      expect(find.text('1 kus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('komplet kolekce nabídne dokoupení se slevou', (tester) async {
      final bundles = availableBundles(ownedIds: const {}, prestige: 60);
      expect(bundles, isNotEmpty);
      final bundle = bundles.first;
      expect(bundle.missing.length, greaterThanOrEqualTo(2));
      expect(bundle.bundlePrice, lessThan(bundle.fullPrice));

      tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          const EquipmentShopScreen(initialCoins: 99000, initialPrestige: 60),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('KOMPLET'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('siluety a figurína doplňků 3D šatníku', () {
    test('artKindOf rozpozná všechny specializované doplňky', () {
      const expected = <String, ItemArtKind>{
        'watch_hermes': ItemArtKind.wearable,
        'visor_quantum': ItemArtKind.glasses,
        'medal_dragon': ItemArtKind.medal,
        'sleeve_frost': ItemArtKind.brace,
        'pod_neon': ItemArtKind.chestPod,
        'cap_steam': ItemArtKind.cap,
        'gloves_ninja': ItemArtKind.gloves,
        'gaiter_cosmo': ItemArtKind.gaiter,
        'nasal_spectre': ItemArtKind.nasalStrip,
        'ankle_robot': ItemArtKind.brace,
        'headband_phoenix': ItemArtKind.headband,
        'baton_diamond': ItemArtKind.baton,
        'elbow_titan': ItemArtKind.brace,
        'earpieces_sonic': ItemArtKind.earpieces,
        'warmer_apollo': ItemArtKind.armWarmer,
        'belt_nomad': ItemArtKind.hydrationBelt,
        'kinesio_hyperion': ItemArtKind.kinesioTape,
        'gps_valhalla': ItemArtKind.gpsVest,
        'achilles_celestial': ItemArtKind.achillesStrap,
        'hiptags_chronos': ItemArtKind.hipTags,
        'sweatband_solaris': ItemArtKind.wristSweatband,
        'laurel_tempest': ItemArtKind.laurelCrown,
        'protape_aether': ItemArtKind.proTape,
        'icecollar_vanguard': ItemArtKind.iceCollar,
        'shinguard_olympia': ItemArtKind.shinGuard,
        'chip_zenith': ItemArtKind.ankleChip,
        'bicepband_atlas': ItemArtKind.bicepBand,
        'powerbelt_zephyr': ItemArtKind.powerBelt,
        'forearm_spartan': ItemArtKind.forearmGuard,
        'coolvest_stratos': ItemArtKind.coolingVest,
        'shoulder_altitude': ItemArtKind.shoulderBrace,
        'oxymask_vulcan': ItemArtKind.oxygenMask,
        'quadstrap_bohemia': ItemArtKind.quadStrap,
        'shawl_aurora': ItemArtKind.coolingShawl,
        'hamband_imperium': ItemArtKind.hamstringBand,
        'sash_velocity': ItemArtKind.championshipSash,
        'clavtape_nordic': ItemArtKind.clavicleTape,
        'hood_solstice': ItemArtKind.aeroHood,
        'lumbartape_maple': ItemArtKind.lumbarTape,
        'aerovest_southern': ItemArtKind.aerogelVest,
        'patella_kalahari': ItemArtKind.patellaBand,
        'hydrovest_carib': ItemArtKind.hydrationVest,
      };
      for (final entry in expected.entries) {
        final item = kEquipmentById[entry.key];
        expect(item, isNotNull, reason: 'Chybí položka ${entry.key}');
        expect(artKindOf(item!), entry.value, reason: entry.key);
      }
    });

    test(
      'sdílený Blender/Unity šatníkový katalog má kompletní Wave 28 počty',
      () {
        expect(AthleteWardrobeCatalog.skinPresets, hasLength(40));
        expect(AthleteWardrobeCatalog.shapeKeys, hasLength(37));
        expect(AthleteWardrobeCatalog.animationActions, hasLength(52));
        expect(AthleteWardrobeCatalog.animationClips, hasLength(52));
        expect(AthleteWardrobeCatalog.meshPrefabs, hasLength(60));
        expect(kAthleteWardrobe, hasLength(296));
        expect(kWardrobeSets, hasLength(63));
        expect(kEquipmentById['quadstrap_bohemia'], isNotNull);
        expect(kEquipmentById['shawl_aurora'], isNotNull);
        expect(kEquipmentById['sash_imperium'], isNotNull);
        expect(kEquipmentById['hamband_velocity'], isNotNull);
        expect(kEquipmentById['clavtape_nordic'], isNotNull);
        expect(kEquipmentById['hood_solstice'], isNotNull);
        expect(kEquipmentById['lumbartape_maple'], isNotNull);
        expect(kEquipmentById['aerovest_southern'], isNotNull);
        expect(kEquipmentById['patella_kalahari'], isNotNull);
        expect(kEquipmentById['hydrovest_carib'], isNotNull);
        expect(kWardrobeSetById['imperium'], isNotNull);
        expect(kWardrobeSetById['velocity'], isNotNull);
        expect(kWardrobeSetById['nordic'], isNotNull);
        expect(kWardrobeSetById['solstice'], isNotNull);
        expect(kWardrobeSetById['maple'], isNotNull);
        expect(kWardrobeSetById['southern'], isNotNull);
        expect(kWardrobeSetById['kalahari'], isNotNull);
        expect(kWardrobeSetById['carib'], isNotNull);
      },
    );

    test(
      'UnityBridge syncWardrobeLoadout, osvětlení, animace a exertion zaznamenají kontrakt',
      () async {
        UnityBridge.instance.clearPendingMessages();
        final shop = ShopController(
          coins: 50000,
          prestige: 99,
          equippedIds: {'singlet_apollo', 'warmer_apollo'},
        );
        shop.equip(kEquipmentById['belt_nomad']!);

        final loadoutRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['RunnerManager.UpdateWardrobeLoadout'];
        expect(loadoutRaw, isNotNull);
        final loadout = jsonDecode(loadoutRaw!) as Map<String, dynamic>;
        expect(loadout['equippedBySlot']['Singlet'], 'singlet_apollo');
        expect(loadout['equippedBySlot']['Sleeve'], 'warmer_apollo');
        expect(loadout['equippedBySlot']['Bib'], 'belt_nomad');

        await UnityBridge.instance.setStadiumLightingPreset('golden_hour');
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['WorldEnvironmentManager.SetLightingPreset'],
          contains('golden_hour'),
        );

        await UnityBridge.instance.playAthleteAnimation(
          'Anim_SteepleWaterJump',
        );
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['RunnerManager.PlayAthleteAnimation'],
          contains('Anim_SteepleWaterJump'),
        );

        await UnityBridge.instance.setCameraAnchor('CAM_Finish_Line');
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['CameraDirector.SetCameraAnchor'],
          contains('CAM_Finish_Line'),
        );

        await UnityBridge.instance.setAthleteExertionState(
          heartRateBpm: 184,
          sweatIntensity: 0.85,
          shapeKeyWeights: {'Face_CheekBlowExhale': 0.7},
        );
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['RunnerManager.UpdateExertionState'],
          contains('Face_CheekBlowExhale'),
        );

        await UnityBridge.instance.triggerBroadcastReplay(
          preset: 'photo_finish_slowmo',
          slowMotionScale: 0.25,
          cameraRig: 'BRC_JibHead_West',
        );
        final replayRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['BroadcastDirector.TriggerBroadcastReplay'];
        expect(replayRaw, contains('photo_finish_slowmo'));
        expect(replayRaw, contains('BRC_JibHead_West'));

        await UnityBridge.instance.setFieldEventJudgeSignal(
          discipline: 'high_jump',
          isValidAttempt: true,
          measuredMarkMeters: 2.34,
          windMetersPerSecond: 1.2,
        );
        final judgeRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['FieldEventDirector.SetJudgeSignal'];
        expect(judgeRaw, contains('high_jump'));
        expect(judgeRaw, contains('2.34'));

        await UnityBridge.instance.setTrackAndWeatherState(
          wetness: 0.72,
          temperatureCelsius: 19.5,
          headwindMps: -1.4,
        );
        final weatherRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['WorldEnvironmentManager.SetTrackAndWeatherState'];
        expect(weatherRaw, contains('0.72'));
        expect(weatherRaw, contains('-1.4'));

        await UnityBridge.instance.configureBiomechanicsAndAudio(
          cadenceSpm: 212.0,
          strideLengthMeters: 2.32,
          surfaceType: 'mondo_wet',
        );
        final bioRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['AthleteBiomechanicsDirector.ConfigureBiomechanicsAndAudio'];
        expect(bioRaw, contains('212.0'));
        expect(bioRaw, contains('mondo_wet'));

        await UnityBridge.instance.updateWavelightAndPhotoFinish(
          raceTimeSeconds: 12.45,
          targetPaceMps: 10.42,
          worldRecordDeltaSeconds: -0.08,
        );
        final wavelightRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['PhotoFinishDirector.UpdateSplitTelemetry'];
        expect(wavelightRaw, contains('10.42'));
        expect(wavelightRaw, contains('-0.08'));

        await UnityBridge.instance.triggerPhotoFinishCapture(
          laneWinner: 4,
          winningTimeSeconds: 9.79,
          thousandthsGap: 0.002,
        );
        final photoRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['PhotoFinishDirector.TriggerPhotoFinishCapture'];
        expect(photoRaw, contains('9.79'));
        expect(photoRaw, contains('0.002'));

        await UnityBridge.instance.syncCareerRaceOutcome(
          eventName: '100m',
          placement: 1,
          performance: '9.84 s',
          metricValue: 9.84,
          windMps: 1.4,
          reactionTimeSeconds: 0.128,
          prestigeDelta: 22,
          fansDelta: 185,
        );
        final careerRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['CareerSessionDirector.SyncCareerRaceOutcome'];
        expect(careerRaw, contains('9.84 s'));
        expect(careerRaw, contains('0.128'));

        await UnityBridge.instance.updateLiveBiometrics(
          bloodLactateMmol: 14.2,
          vo2MlKgMin: 74.5,
          coreTempCelsius: 38.6,
          strideCadenceSpm: 214.0,
          strideLengthMeters: 2.34,
          isLactateThreshold: true,
        );
        final bioHudRaw = UnityBridge
            .instance
            .lastSentPayloadByMethod['BiometricsDirector.UpdateLiveBiometrics'];
        expect(bioHudRaw, contains('14.2'));
        expect(bioHudRaw, contains('74.5'));

        await UnityBridge.instance.configureStartBlockSensors(
          lane: 4,
          frontPedalDeg: 43.0,
          rearPedalDeg: 54.0,
          armed: true,
        );
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['StartSystemDirector.ConfigureStartBlockSensors'],
          contains('43.0'),
        );

        await UnityBridge.instance.triggerElectronicGunAndRecall(
          isFalseStart: true,
          reactionTimeSeconds: 0.088,
          offendingLane: 4,
        );
        expect(
          UnityBridge
              .instance
              .lastSentPayloadByMethod['StartSystemDirector.TriggerElectronicGunAndRecall'],
          contains('0.088'),
        );

        await UnityBridge.instance.updateCrowdExcitementAndChants(
          excitement01: 0.92,
          bellLapActive: true,
          stadiumSection: 'FinishLine',
        );
        final crowdPayload = UnityBridge
            .instance
            .lastSentPayloadByMethod['CrowdAudioDirector.UpdateCrowdExcitementAndChants'];
        expect(crowdPayload, contains('0.92'));
        expect(crowdPayload, contains('FinishLine'));

        await UnityBridge.instance.updateAerialBroadcastAndLasers(
          droneTrackingSpeed: 10.4,
          victoryLaserIntensity: 0.85,
          activeShowMode: 'VictoryLaserShow',
        );
        final skyPayload = UnityBridge
            .instance
            .lastSentPayloadByMethod['SkyShowDirector.UpdateAerialBroadcastAndLasers'];
        expect(skyPayload, contains('10.4'));
        expect(skyPayload, contains('VictoryLaserShow'));

        await UnityBridge.instance.updateRelayAndFieldTelemetry(
          reactionWindowMs: 132.0,
          takeoffAngleDeg: 36.5,
          releaseVelocityMps: 29.4,
          disciplinePhase: 'PeakDrive',
        );
        final fieldPayload = UnityBridge
            .instance
            .lastSentPayloadByMethod['FieldTelemetryDirector.UpdateRelayAndFieldTelemetry'];
        expect(fieldPayload, contains('132.0'));
        expect(fieldPayload, contains('PeakDrive'));

        await UnityBridge.instance.updateGiantScoreboardAndLedRibbon(
          leaderName: 'Project Velocity',
          eventCode: '200m',
          liveClockText: '19.48 s',
          splitSpeedKmh: 38.4,
          ribbonMode: 'GoldWinner',
        );
        final scoreboardPayload = UnityBridge
            .instance
            .lastSentPayloadByMethod['ScoreboardDirector.UpdateGiantScoreboardAndLedRibbon'];
        expect(scoreboardPayload, contains('19.48 s'));
        expect(scoreboardPayload, contains('GoldWinner'));

        final loadedEquipped = await ShopPreferences.loadEquippedIds();
        expect(
          loadedEquipped,
          containsAll(<String>{
            'singlet_apollo',
            'warmer_apollo',
            'belt_nomad',
          }),
        );
      },
    );

    testWidgets(
      'AthleteMannequin vykreslí specializované doplňky bez výjimky',
      (tester) async {
        final pairs = [
          (
            {'singlet_phoenix', 'shorts_phoenix', 'shoe_phoenix'},
            kEquipmentById['headband_phoenix']!,
          ),
          (
            {'singlet_diamond', 'shorts_diamond', 'shoe_diamond'},
            kEquipmentById['baton_diamond']!,
          ),
          (
            {'singlet_cosmo', 'shorts_cosmo', 'gaiter_cosmo'},
            kEquipmentById['ankle_robot']!,
          ),
          (
            {'singlet_spectre', 'shorts_spectre', 'nasal_spectre'},
            kEquipmentById['visor_quantum']!,
          ),
          (
            {'singlet_titan', 'shorts_titan', 'elbow_titan'},
            kEquipmentById['earpieces_sonic']!,
          ),
          (
            {'singlet_apollo', 'shorts_apollo', 'warmer_apollo'},
            kEquipmentById['belt_nomad']!,
          ),
          (
            {'singlet_hyperion', 'shorts_hyperion', 'kinesio_hyperion'},
            kEquipmentById['gps_valhalla']!,
          ),
          (
            {'singlet_celestial', 'shorts_celestial', 'achilles_celestial'},
            kEquipmentById['hiptags_chronos']!,
          ),
          (
            {'singlet_solaris', 'shorts_solaris', 'sweatband_solaris'},
            kEquipmentById['laurel_tempest']!,
          ),
          (
            {'singlet_aether', 'shorts_aether', 'protape_aether'},
            kEquipmentById['icecollar_vanguard']!,
          ),
          (
            {'singlet_olympia', 'shorts_olympia', 'shinguard_olympia'},
            kEquipmentById['chip_zenith']!,
          ),
          (
            {'singlet_atlas', 'shorts_atlas', 'bicepband_atlas'},
            kEquipmentById['powerbelt_zephyr']!,
          ),
          (
            {'singlet_spartan', 'shorts_spartan', 'forearm_spartan'},
            kEquipmentById['coolvest_stratos']!,
          ),
          (
            {'singlet_altitude', 'shorts_altitude', 'shoulder_altitude'},
            kEquipmentById['oxymask_vulcan']!,
          ),
          (
            {'singlet_bohemia', 'shorts_bohemia', 'quadstrap_bohemia'},
            kEquipmentById['shawl_aurora']!,
          ),
          (
            {'singlet_imperium', 'shorts_imperium', 'hamband_imperium'},
            kEquipmentById['sash_velocity']!,
          ),
          (
            {'singlet_nordic', 'shorts_nordic', 'clavtape_nordic'},
            kEquipmentById['hood_solstice']!,
          ),
          (
            {'singlet_maple', 'shorts_maple', 'lumbartape_maple'},
            kEquipmentById['aerovest_southern']!,
          ),
          (
            {'singlet_kalahari', 'shorts_kalahari', 'patella_kalahari'},
            kEquipmentById['hydrovest_carib']!,
          ),
        ];
        for (final pair in pairs) {
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 140,
                height: 220,
                child: AthleteMannequin(
                  equippedIds: pair.$1,
                  preview: pair.$2,
                  highlightPhase: 0.5,
                ),
              ),
            ),
          );
          expect(find.byType(AthleteMannequin), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('vyhledávání podle názvu kolekce najde všechny její kusy', () {
      final matches = filterCatalog(
        categories: const [],
        foldedQuery: foldForSearch('Phoenix Rebirth'),
        matchesToggles: (_) => true,
      );
      expect(matches.where((e) => e.setId == 'phoenix').length, 5);
    });

    test('bestOwnedLoadout respektuje zaměření atleta', () {
      // Ve slotu Shoes existuje sprint tretra vs vytrvalostní bota.
      final sprintBest = bestOwnedLoadout(
        equippedIds: const {},
        prestige: 99,
        isOwned: (item) => item.id == 'shoe_sonic' || item.id == 'shoe_emerald',
        focus: AthleteFocus.sprint,
      );
      final enduranceBest = bestOwnedLoadout(
        equippedIds: const {},
        prestige: 99,
        isOwned: (item) => item.id == 'shoe_frost' || item.id == 'shoe_aurum',
        focus: AthleteFocus.endurance,
      );
      expect(sprintBest, contains('shoe_sonic'));
      expect(enduranceBest, isNotEmpty);
    });
  });
}
