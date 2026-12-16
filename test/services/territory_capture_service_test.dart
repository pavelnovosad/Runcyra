import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/map/territory_models.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

ll.LatLng _offsetMeters(ll.LatLng origin, double dx, double dy) {
  const mPerDegLat = 111320.0;
  final mPerDegLng = mPerDegLat * math.cos(origin.latitude * math.pi / 180.0);
  return ll.LatLng(
    origin.latitude + dy / mPerDegLat,
    origin.longitude + dx / mPerDegLng,
  );
}

List<ll.LatLng> _squareLoop(ll.LatLng origin, double sizeMeters) {
  return [
    _offsetMeters(origin, 0, 0),
    _offsetMeters(origin, sizeMeters, 0),
    _offsetMeters(origin, sizeMeters, sizeMeters),
    _offsetMeters(origin, 0, sizeMeters),
    _offsetMeters(origin, 5, 5), // closed within 10m
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const anchor = ll.LatLng(50.0755, 14.4378);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    TerritoryCaptureService.instance.resetCache();
  });

  group('TerritoryCaptureService', () {
    test(
      'computes planar polygon area accurately for a 100m x 100m square',
      () {
        final square = [
          _offsetMeters(anchor, 0, 0),
          _offsetMeters(anchor, 100, 0),
          _offsetMeters(anchor, 100, 100),
          _offsetMeters(anchor, 0, 100),
        ];
        final area = TerritoryCaptureService.computePolygonAreaM2(square);
        expect(area, closeTo(10000.0, 200.0));
      },
    );

    test('extracts closed loop and self-intersecting lollipop loop', () {
      final closed = _squareLoop(anchor, 120);
      final closedLoops = TerritoryCaptureService.extractCapturableLoops(
        closed,
      );
      expect(closedLoops, hasLength(1));
      expect(
        TerritoryCaptureService.computePolygonAreaM2(closedLoops.first),
        closeTo(14400.0, 1000.0),
      );

      // Lollipop: out-and-back tail into a 100m x 100m square that crosses itself
      final lollipop = [
        _offsetMeters(anchor, -150, 20),
        _offsetMeters(anchor, 0, 20),
        _offsetMeters(anchor, 120, 20),
        _offsetMeters(anchor, 120, 120),
        _offsetMeters(anchor, 20, 120),
        _offsetMeters(anchor, 20, -20),
        _offsetMeters(anchor, -150, -40),
      ];
      final lollipopLoops = TerritoryCaptureService.extractCapturableLoops(
        lollipop,
      );
      expect(lollipopLoops, isNotEmpty);
      expect(
        TerritoryCaptureService.computePolygonAreaM2(lollipopLoops.first),
        greaterThan(7000.0),
      );
    });

    test('captures new territory and fortifies on repeat loop', () async {
      final loop = _squareLoop(anchor, 150);
      final first = await TerritoryCaptureService.instance.processRunCapture(
        routeId: 'run_1',
        points: loop,
        paceSecPerKm: 285,
        anchor: anchor,
        resolveRemoteName: false,
      );

      expect(first.capturedTerritory, isNotNull);
      expect(first.capturedTerritory!.defenseLevel, 1);
      expect(first.capturedTerritory!.areaM2, greaterThan(20000));
      expect(
        first.events.any((e) => e.type == TerritoryEventType.captured),
        isTrue,
      );

      final second = await TerritoryCaptureService.instance.processRunCapture(
        routeId: 'run_2',
        points: loop,
        paceSecPerKm: 270,
        anchor: anchor,
        resolveRemoteName: false,
      );

      expect(second.fortifiedTerritory, isNotNull);
      expect(second.fortifiedTerritory!.defenseLevel, 2);
      expect(
        second.events.any((e) => e.type == TerritoryEventType.fortified),
        isTrue,
      );
    });

    test('steals rival territory partially and on full takeover', () async {
      final initial = await TerritoryCaptureService.instance.loadSnapshot(
        anchor: anchor,
      );
      expect(initial.rivalTerritories, isNotEmpty);

      final targetRival = initial.rivalTerritories.first;
      final rivalCentroid = targetRival.centroid;

      // Partial steal (~160m square overlapping part of rival territory)
      final partialLoop = _squareLoop(rivalCentroid, 160);
      final partialRes = await TerritoryCaptureService.instance
          .processRunCapture(
            routeId: 'steal_partial',
            points: partialLoop,
            anchor: anchor,
            resolveRemoteName: false,
          );

      expect(partialRes.stolenAreaM2, greaterThan(400.0));
      expect(partialRes.affectedRivals, contains(targetRival.ownerName));
      expect(
        partialRes.events.any((e) => e.type == TerritoryEventType.stolen),
        isTrue,
      );

      // Full takeover of second rival by enclosing its polygon
      final secondRival = initial.rivalTerritories[1];
      final minLat =
          secondRival.polygon.map((p) => p.latitude).reduce(math.min) - 0.002;
      final maxLat =
          secondRival.polygon.map((p) => p.latitude).reduce(math.max) + 0.002;
      final minLng =
          secondRival.polygon.map((p) => p.longitude).reduce(math.min) - 0.002;
      final maxLng =
          secondRival.polygon.map((p) => p.longitude).reduce(math.max) + 0.002;

      final envelopingLoop = [
        ll.LatLng(minLat, minLng),
        ll.LatLng(minLat, maxLng),
        ll.LatLng(maxLat, maxLng),
        ll.LatLng(maxLat, minLng),
        ll.LatLng(minLat, minLng),
      ];

      final takeoverRes = await TerritoryCaptureService.instance
          .processRunCapture(
            routeId: 'steal_full',
            points: envelopingLoop,
            anchor: anchor,
            resolveRemoteName: false,
          );

      expect(
        takeoverRes.stolenAreaM2,
        greaterThanOrEqualTo(secondRival.areaM2 * 0.9),
      );
      final afterSnap = await TerritoryCaptureService.instance.loadSnapshot(
        anchor: anchor,
      );
      expect(
        afterSnap.rivalTerritories.any((r) => r.id == secondRival.id),
        isFalse,
      );
      expect(afterSnap.totalStolenAreaM2, greaterThan(secondRival.areaM2));
    });

    test(
      'evaluates live loop preview with closure distance and rival overlap',
      () async {
        final snap = await TerritoryCaptureService.instance.loadSnapshot(
          anchor: anchor,
        );
        final rival = snap.rivalTerritories.first;
        final start = rival.centroid;
        final livePoints = [
          start,
          _offsetMeters(start, 180, 0),
          _offsetMeters(start, 180, 180),
          _offsetMeters(start, 20, 180),
          _offsetMeters(start, 10, 40),
        ];

        final preview = TerritoryCaptureService.instance.evaluateLiveLoop(
          livePoints,
          snap.rivalTerritories,
        );

        expect(preview.isClosable, isTrue);
        expect(preview.isClosed, isTrue);
        expect(preview.estimatedAreaM2, greaterThan(15000.0));
        expect(preview.overlappingRivalNames, contains(rival.ownerName));
        expect(preview.estimatedStealM2, greaterThan(300.0));
      },
    );

    test(
      'persists player color preset and ranks leaderboard descending',
      () async {
        await TerritoryCaptureService.instance.processRunCapture(
          routeId: 'color_run',
          points: _squareLoop(anchor, 220),
          anchor: anchor,
          resolveRemoteName: false,
        );

        final updated = await TerritoryCaptureService.instance.setPlayerColor(
          TerritoryColorPreset.trackOrange,
        );

        expect(updated.playerColorPreset, TerritoryColorPreset.trackOrange);
        expect(
          updated.playerTerritories.every(
            (t) => t.colorHex == TerritoryColorPreset.trackOrange.hex,
          ),
          isTrue,
        );
        for (int i = 0; i < updated.leaderboard.length - 1; i++) {
          expect(
            updated.leaderboard[i].totalAreaM2,
            greaterThanOrEqualTo(updated.leaderboard[i + 1].totalAreaM2),
          );
        }
      },
    );

    test(
      '#1 resolves Czech zone name from Mapy.com rgeocode and caches it',
      () async {
        int calls = 0;
        final client = MockClient((request) async {
          calls++;
          expect(request.url.host, 'api.mapy.com');
          expect(request.url.path, '/v1/rgeocode');
          return http.Response(
            jsonEncode({
              'items': [
                {'name': 'Letenské sady', 'location': 'Praha 7'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final name1 = await TerritoryCaptureService.instance.resolveZoneName(
          anchor,
          client: client,
          apiKey: 'test-mapy-key',
        );
        final name2 = await TerritoryCaptureService.instance.resolveZoneName(
          anchor,
          client: client,
          apiKey: 'test-mapy-key',
        );

        expect(name1, 'Letenské sady');
        expect(name2, 'Letenské sady');
        expect(calls, 1);
      },
    );

    test(
      '#3 carves polygon difference and splits rival into 2 islands when bisected',
      () {
        final rivalRect = [
          _offsetMeters(anchor, 0, 0),
          _offsetMeters(anchor, 300, 0),
          _offsetMeters(anchor, 300, 200),
          _offsetMeters(anchor, 0, 200),
        ];
        // Corridor right down the middle (x = 110..190, y = -20..220)
        final bisector = [
          _offsetMeters(anchor, 110, -20),
          _offsetMeters(anchor, 190, -20),
          _offsetMeters(anchor, 190, 220),
          _offsetMeters(anchor, 110, 220),
        ];

        final islands = TerritoryCaptureService.carvePolygonDifference(
          rivalRect,
          bisector,
        );

        expect(islands.length, 2);
        for (final island in islands) {
          expect(
            TerritoryCaptureService.computePolygonAreaM2(island),
            greaterThan(12000.0),
          );
        }
      },
    );

    test(
      '#5 enforces speed anti-cheat and isolates running vs cycling leagues',
      () async {
        final loop = _squareLoop(anchor, 200);

        // 40 km/h (pace 90 s/km) is rejected in running league
        final cheatedRun = await TerritoryCaptureService.instance
            .processRunCapture(
              routeId: 'fast_cheated_run',
              points: loop,
              league: TerritoryLeague.running,
              paceSecPerKm: 90.0,
              anchor: anchor,
              resolveRemoteName: false,
            );
        expect(cheatedRun.rejectedByAntiCheat, isTrue);
        expect(cheatedRun.hasChanges, isFalse);
        expect(cheatedRun.antiCheatReason, isNotNull);

        // 40 km/h is valid in cycling league
        final validRide = await TerritoryCaptureService.instance
            .processRunCapture(
              routeId: 'fast_valid_ride',
              points: loop,
              league: TerritoryLeague.cycling,
              paceSecPerKm: 90.0,
              anchor: anchor,
              resolveRemoteName: false,
            );
        expect(validRide.rejectedByAntiCheat, isFalse);
        expect(validRide.capturedTerritory, isNotNull);
        expect(validRide.capturedTerritory!.league, TerritoryLeague.cycling);

        final runSnap = await TerritoryCaptureService.instance.loadSnapshot(
          anchor: anchor,
          league: TerritoryLeague.running,
        );
        final cycleSnap = await TerritoryCaptureService.instance.loadSnapshot(
          anchor: anchor,
          league: TerritoryLeague.cycling,
        );

        expect(runSnap.playerTerritories, isEmpty);
        expect(cycleSnap.playerTerritories, hasLength(1));
      },
    );

    test(
      '#6 merges adjacent own zones into an Empire with combo bonus',
      () async {
        final zoneA = _squareLoop(anchor, 160);
        final resA = await TerritoryCaptureService.instance.processRunCapture(
          routeId: 'emp_a',
          points: zoneA,
          anchor: anchor,
          resolveRemoteName: false,
        );
        expect(resA.capturedTerritory, isNotNull);

        // Zone B overlaps ~12% on the east edge and extends further east
        final zoneBOrigin = _offsetMeters(anchor, 140, 0);
        final zoneB = _squareLoop(zoneBOrigin, 160);
        final resB = await TerritoryCaptureService.instance.processRunCapture(
          routeId: 'emp_b',
          points: zoneB,
          anchor: anchor,
          resolveRemoteName: false,
        );

        expect(resB.wasMergedIntoEmpire, isTrue);
        expect(resB.fortifiedTerritory, isNotNull);
        expect(resB.fortifiedTerritory!.mergedZoneCount, 2);
        expect(resB.fortifiedTerritory!.empireBonusPercent, 10);

        final snap = await TerritoryCaptureService.instance.loadSnapshot(
          anchor: anchor,
          league: TerritoryLeague.running,
        );
        expect(snap.playerTerritories, hasLength(1));
        expect(snap.empireBonusPercent, 10);
        expect(snap.playerTerritories.first.areaM2, greaterThan(35000.0));
      },
    );
  });
}
