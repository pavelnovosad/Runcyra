@Tags(<String>['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/models/user_profile.dart';
import 'package:athletics_app/screens/game_mode/equipment_shop_screen.dart';
import 'package:athletics_app/screens/game_mode/talent_tree_screen.dart';
import 'package:athletics_app/screens/profile/settings_screen.dart';
import 'package:athletics_app/screens/wellness/biochemical_lab_screen.dart';
import 'package:athletics_app/screens/widget_studio_screen.dart';

import 'package:athletics_app/widgets/game_mode/shop/shop_cards.dart';

import 'support/screenshot_harness.dart';

/// Regenerate with:
///   flutter test --dart-define=SCREENSHOTS=true test/screenshots_test.dart
/// Output lands in build/screenshots/.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('talent nexus', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'unlocked_talent_node_ids': <String>[
        'sp_block:3',
        'sp_freq:2',
        'sp_core_reflex:1',
      ],
    });
    await ScreenshotHarness.capture(
      tester,
      name: 'talent_nexus_phone',
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: TalentTreeScreen(
          athlete: GameModeAthlete.defaultFor(
            'Tester',
          ).copyWith(talentPoints: 9),
        ),
      ),
      settle: (WidgetTester t) async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 1400));
      },
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('talent nexus wide', (WidgetTester tester) async {
    await ScreenshotHarness.capture(
      tester,
      name: 'talent_nexus_wide',
      size: const Size(1280, 860),
      pixelRatio: 1.5,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: TalentTreeScreen(
          athlete: GameModeAthlete.defaultFor(
            'Tester',
          ).copyWith(talentPoints: 9),
        ),
      ),
      settle: (WidgetTester t) async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 1400));
      },
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('biochemical lab', (WidgetTester tester) async {
    await ScreenshotHarness.capture(
      tester,
      name: 'biochemical_lab_phone',
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: BiochemicalLabScreen(),
      ),
      settle: (WidgetTester t) async {
        await t.pump();
        // The lab waits out its athlete-load fallback before it renders.
        await t.pump(const Duration(seconds: 5));
        await t.pump(const Duration(milliseconds: 700));
      },
    );
  }, skip: !ScreenshotHarness.enabled);

  Future<void> pumpShop(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('arzenál — výběr dne', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'enable_3d_background': false,
      'shop_focus': 'sprint',
      'shop_wishlist_ids': <String>['shoe_aurum', 'singlet_nebula'],
    });
    await ScreenshotHarness.capture(
      tester,
      name: 'shop_featured_phone',
      size: const Size(430, 1500),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: EquipmentShopScreen(
          initialCoins: 6400,
          initialPrestige: 26,
          equippedIds: <String>{'spikes_02', 'singlet_cobalt', 'shorts_cobalt'},
        ),
      ),
      settle: pumpShop,
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('arzenál — mřížka', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'enable_3d_background': false,
      'shop_last_section': 1,
    });
    await ScreenshotHarness.capture(
      tester,
      name: 'shop_grid_phone',
      size: const Size(430, 932),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: EquipmentShopScreen(
          initialCoins: 6400,
          initialPrestige: 26,
          equippedIds: <String>{'spikes_02'},
        ),
      ),
      settle: pumpShop,
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('arzenál — detail kusu', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'enable_3d_background': false,
      'shop_last_section': 2,
      'shop_focus': 'sprint',
    });
    await ScreenshotHarness.capture(
      tester,
      name: 'shop_detail_phone',
      size: const Size(430, 932),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: EquipmentShopScreen(
          initialCoins: 9000,
          initialPrestige: 30,
          equippedIds: <String>{
            'singlet_cobalt',
            'shorts_cobalt',
            'shoe_racer',
          },
        ),
      ),
      settle: (WidgetTester t) async {
        await pumpShop(t);
        await t.tap(find.byType(ShopItemCard).first);
        await t.pump();
        for (int i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      },
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('arzenál — nasazená výbava', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'enable_3d_background': false,
      'shop_focus': 'sprint',
      'shop_loadout_presets':
          '[{"name":"Sprint 1","items":["spikes_03","singlet_cobalt"]}]',
    });
    await ScreenshotHarness.capture(
      tester,
      name: 'shop_loadout_phone',
      size: const Size(430, 1000),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: EquipmentShopScreen(
          initialCoins: 9000,
          initialPrestige: 40,
          equippedIds: <String>{
            'spikes_03',
            'singlet_cobalt',
            'shorts_cobalt',
            'socks_white',
            'shoe_racer',
          },
        ),
      ),
      settle: (WidgetTester t) async {
        await pumpShop(t);
        await t.tap(find.byIcon(Icons.checkroom).first);
        await t.pump();
        for (int i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      },
    );
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('settings screen', (WidgetTester tester) async {
    _installSettingsAndWidgetMocks();
    await ScreenshotHarness.capture(
      tester,
      name: 'settings_screen_phone',
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: SettingsScreen(),
      ),
      settle: (WidgetTester t) async {
        await t.pump();
        for (int i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 500));
        }
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  }, skip: !ScreenshotHarness.enabled);

  testWidgets('widget studio', (WidgetTester tester) async {
    _installSettingsAndWidgetMocks();
    await ScreenshotHarness.capture(
      tester,
      name: 'widget_studio_phone',
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: WidgetStudioScreen(
          profile: UserProfile(name: 'Runner', createdAt: DateTime(2026, 1, 1)),
        ),
      ),
      settle: (WidgetTester t) async {
        await t.pump();
        for (int i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 500));
        }
      },
    );
    await tester.pumpWidget(const SizedBox.shrink());
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 4));
    }
  }, skip: !ScreenshotHarness.enabled);
}

void _installSettingsAndWidgetMocks() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final channels = <MethodChannel>[
    const MethodChannel('com.llfbandit.app_links/events'),
    const MethodChannel('com.llfbandit.app_links/messages'),
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    const MethodChannel('runcyra/native_surfaces'),
    const MethodChannel('flutter_health'),
    const MethodChannel('purchases_flutter'),
  ];

  messenger.setMockMethodCallHandler(channels[0], (call) async => null);
  messenger.setMockMethodCallHandler(channels[1], (call) async => null);
  messenger.setMockMethodCallHandler(channels[2], (call) async {
    switch (call.method) {
      case 'readAll':
        return <String, String>{};
      case 'containsKey':
        return false;
      default:
        return null;
    }
  });
  messenger.setMockMethodCallHandler(channels[3], (call) async {
    if (call.method == 'readSurfaceStatus') {
      return <Object?, Object?>{
        'isAvailable': true,
        'storageMode': 'shared_memory',
        'lastExportedAt': null,
        'exportedSurfaceCount': 0,
        'summary': 'Ready',
      };
    }
    if (call.method == 'exportSurfacePayload') {
      return true;
    }
    return null;
  });
  messenger.setMockMethodCallHandler(channels[4], (call) async {
    if (call.method == 'configure') return true;
    if (call.method == 'isHealthConnectAvailable') return false;
    if (call.method == 'hasPermissions') return false;
    return null;
  });
  messenger.setMockMethodCallHandler(channels[5], (call) async => null);

  addTearDown(() {
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });
}
