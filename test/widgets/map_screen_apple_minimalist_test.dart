import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/map/territory_models.dart';
import 'package:athletics_app/screens/map/map_screen.dart';
import 'package:athletics_app/services/haptic_service.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/widgets/map/territory_share_card_modal.dart';
import 'package:athletics_app/widgets/map/territory_sheets.dart';
import 'package:latlong2/latlong.dart' as ll;

final Uint8List _kTransparentPngBytes = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0xDA,
  0x63,
  0x64,
  0xF8,
  0xCF,
  0x50,
  0x0F,
  0x00,
  0x03,
  0x86,
  0x01,
  0x80,
  0x5A,
  0x34,
  0x7D,
  0x6B,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    MapService.clearCache();
    TerritoryCaptureService.instance.resetCache();
    await HapticService.init();
  });

  group('MapScreen Swiss Athletic UI Tests', () {
    testWidgets(
      'Renders clean running map without game clutter or layout overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1206, 2622);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final mockClient = MockClient((request) async {
          return http.Response.bytes(
            _kTransparentPngBytes,
            200,
            headers: {'content-type': 'image/png'},
          );
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(const MaterialApp(home: MapScreen()));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          expect(tester.takeException(), isNull);
          expect(find.byType(TextField), findsOneWidget);
          expect(find.text('Route Planner'), findsOneWidget);
          expect(find.text('Start Run'), findsOneWidget);
          expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
          expect(find.byIcon(Icons.my_location_rounded), findsOneWidget);

          // Conquest game UI must be completely absent
          expect(find.text('Hub'), findsNothing);
          expect(find.text('Hexes'), findsNothing);
          expect(find.text('Zones'), findsNothing);

          // Toggle Night Runner dark map mode cleanly
          expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
          await tester.tap(find.byIcon(Icons.dark_mode_rounded));
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
          expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);

          await tester.pump(const Duration(seconds: 5));
        }, () => mockClient);
      },
    );

    testWidgets('Layers sheet opens cleanly and toggles map layers', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          _kTransparentPngBytes,
          200,
          headers: {'content-type': 'image/png'},
        );
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: MapScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(find.byIcon(Icons.layers_outlined));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(tester.takeException(), isNull);
        expect(find.text('Map layers'), findsOneWidget);
        expect(find.text('Satellite'), findsOneWidget);
        expect(find.text('Heatmap'), findsOneWidget);
        expect(find.text('Claimed territories'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
      }, () => mockClient);
    });

    testWidgets(
      'Territory pill opens TerritoryCommandSheet and switches tabs cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1206, 2622);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final mockClient = MockClient((request) async {
          return http.Response.bytes(
            _kTransparentPngBytes,
            200,
            headers: {'content-type': 'image/png'},
          );
        });

        await http.runWithClient(() async {
          await tester.pumpWidget(const MaterialApp(home: MapScreen()));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));

          final territoryPill = find.textContaining('Territory');
          expect(territoryPill, findsWidgets);
          await tester.tap(territoryPill.first);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          expect(tester.takeException(), isNull);
          expect(find.text('TERRITORY MAP'), findsOneWidget);
          expect(find.text('MY TOTAL AREA'), findsOneWidget);
          expect(find.text('League: Run'), findsOneWidget);
          expect(find.text('League: Bike'), findsOneWidget);
          expect(
            find.text('NEIGHBORHOOD LEADERBOARD (DISTRICT KING)'),
            findsOneWidget,
          );

          await tester.tap(find.text('League: Bike'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('My territories'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);

          await tester.tap(find.text('Battles'));
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);

          await tester.pump(const Duration(seconds: 5));
        }, () => mockClient);
      },
    );

    testWidgets(
      'TerritoryShareCardModal renders Empire badge and steal banner without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1206, 2622);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final now = DateTime.now();
        final territory = CapturedTerritory(
          id: 'share_test_1',
          name: 'Letenské sady',
          ownerId: 'player',
          ownerName: 'Ty',
          ownerType: TerritoryOwnerType.player,
          league: TerritoryLeague.running,
          polygon: const [
            ll.LatLng(50.095, 14.415),
            ll.LatLng(50.095, 14.420),
            ll.LatLng(50.098, 14.420),
            ll.LatLng(50.098, 14.415),
          ],
          areaM2: 142500,
          capturedAt: now,
          lastFortifiedAt: now,
          defenseLevel: 3,
          mergedZoneCount: 2,
          colorHex: TerritoryColorPreset.electricBlue.hex,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TerritoryShareCardModal(
                territory: territory,
                stolenAreaM2: 24500,
                affectedRivals: const ['Matěj K.'],
                celebrationTitle: 'ÚZEMÍ UKRADENO SOUPEŘI!',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 850));

        expect(tester.takeException(), isNull);
        expect(find.text('ÚZEMÍ UKRADENO SOUPEŘI!'), findsOneWidget);
        expect(find.text('Letenské sady'), findsOneWidget);
        expect(find.text('Impérium 2× (+10 % bonus)'), findsOneWidget);
        expect(find.text('Sdílet kartu'), findsOneWidget);
      },
    );

    testWidgets(
      'TerritoryDetailSheet renders silhouette, defense segments, and freshness without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1206, 2622);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final now = DateTime.now();
        final territory = CapturedTerritory(
          id: 'detail_test_1',
          name: 'Stromovka',
          ownerId: 'player',
          ownerName: 'Ty',
          ownerType: TerritoryOwnerType.player,
          league: TerritoryLeague.running,
          polygon: const [
            ll.LatLng(50.105, 14.415),
            ll.LatLng(50.105, 14.422),
            ll.LatLng(50.109, 14.422),
            ll.LatLng(50.109, 14.415),
          ],
          areaM2: 98400,
          capturedAt: now,
          lastFortifiedAt: now,
          defenseLevel: 4,
          mergedZoneCount: 2,
          colorHex: TerritoryColorPreset.emerald.hex,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TerritoryDetailSheet(
                territory: territory,
                onPrimaryAction: () {},
                onShare: () {},
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Stromovka'), findsOneWidget);
        expect(find.text('Defense Lv. 4/5'), findsOneWidget);
        expect(find.text('Freshness • Strong'), findsOneWidget);
      },
    );
  });
}
