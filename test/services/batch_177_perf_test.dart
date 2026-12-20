import 'dart:math' as math;

import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/map/personal_heatmap_service.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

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
    _offsetMeters(origin, 4, 4),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const prague = ll.LatLng(50.0755, 14.4378);
  const brno = ll.LatLng(49.1951, 16.6068);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    TerritoryCaptureService.instance.resetCache();
    PersonalHeatmapService.instance.clearCache();
  });

  group('Batch 177 territory & map performance', () {
    test(
      'loadSnapshot skips persistence when all routes are already processed',
      () async {
        final route = GpsRoute(
          id: 'route_already_processed',
          activityType: 'running',
          points: _squareLoop(prague, 140),
          isClosedLoop: true,
          recordedAt: DateTime(2026, 12, 1),
        );

        final first = await TerritoryCaptureService.instance.loadSnapshot(
          routes: [route],
          anchor: prague,
        );
        expect(first.playerTerritories, hasLength(1));

        // Mutate storage marker out-of-band without changing processed route IDs:
        // if loadSnapshot re-persists on a no-op call, it will overwrite the marker.
        const sentinel = 'SENTINEL_UNTOUCHED';
        await SecureStorageService.instance.putAndPurgeLegacy(
          'territory_capture_v1_events',
          sentinel,
        );

        final second = await TerritoryCaptureService.instance.loadSnapshot(
          routes: [route],
          anchor: prague,
        );
        expect(second.playerTerritories, hasLength(1));
        final afterEvents = await SecureStorageService.instance
            .getStringMigrated('territory_capture_v1_events');
        expect(afterEvents, equals(sentinel));
      },
    );

    test(
      'processRunCapture and evaluateLiveLoopIsolate match pure outputs',
      () async {
        final snap = await TerritoryCaptureService.instance.loadSnapshot(
          anchor: prague,
        );
        final rival = snap.rivalTerritories.first;
        final livePoints = [
          rival.centroid,
          _offsetMeters(rival.centroid, 160, 0),
          _offsetMeters(rival.centroid, 160, 160),
          _offsetMeters(rival.centroid, 20, 160),
          _offsetMeters(rival.centroid, 10, 20),
        ];

        final syncPreview = TerritoryCaptureService.instance.evaluateLiveLoop(
          livePoints,
          snap.rivalTerritories,
        );
        final isolatePreview = await compute(
          TerritoryCaptureService.evaluateLiveLoopIsolate,
          (currentRoute: livePoints, rivals: snap.rivalTerritories),
        );

        expect(isolatePreview.isClosable, equals(syncPreview.isClosable));
        expect(isolatePreview.isClosed, equals(syncPreview.isClosed));
        expect(
          isolatePreview.estimatedAreaM2,
          closeTo(syncPreview.estimatedAreaM2, 0.01),
        );
        expect(
          isolatePreview.estimatedStealM2,
          closeTo(syncPreview.estimatedStealM2, 0.01),
        );
        expect(
          isolatePreview.overlappingRivalNames,
          equals(syncPreview.overlappingRivalNames),
        );

        // Large route (>60 points) exercises isolate loop extraction path.
        final denseLoop = <ll.LatLng>[];
        const count = 80;
        for (int i = 0; i < count; i++) {
          final angle = (2 * math.pi * i) / count;
          denseLoop.add(
            _offsetMeters(prague, math.cos(angle) * 140, math.sin(angle) * 140),
          );
        }
        denseLoop.add(denseLoop.first);

        final res = await TerritoryCaptureService.instance.processRunCapture(
          routeId: 'dense_loop_177',
          points: denseLoop,
          paceSecPerKm: 280,
          anchor: prague,
          resolveRemoteName: false,
        );
        expect(res.capturedTerritory, isNotNull);
        expect(res.capturedTerritory!.areaM2, greaterThan(40000));
      },
    );

    test(
      'heatmap culls out-of-viewport routes, simplifies dense routes, and clears on sign-out',
      () async {
        final densePraguePoints = <ll.LatLng>[];
        for (int i = 0; i < 400; i++) {
          densePraguePoints.add(
            _offsetMeters(prague, i * 4.0, math.sin(i / 8.0) * 12.0),
          );
        }
        final pragueRoute = GpsRoute(
          id: 'hm_prague',
          activityType: 'running',
          points: densePraguePoints,
          isClosedLoop: false,
          recordedAt: DateTime(2026, 12, 1),
        );
        final brnoRoute = GpsRoute(
          id: 'hm_brno',
          activityType: 'running',
          points: _squareLoop(brno, 200),
          isClosedLoop: true,
          recordedAt: DateTime(2026, 12, 1),
        );

        final pragueViewport = LatLngBounds(
          const ll.LatLng(50.06, 14.42),
          const ll.LatLng(50.09, 14.47),
        );

        final lowZoom = PersonalHeatmapService.instance.buildHeatmapPolylines(
          [pragueRoute, brnoRoute],
          currentZoom: 10.5,
          viewportBounds: pragueViewport,
        );
        // 3 passes * 1 visible route (Brno culled)
        expect(lowZoom, hasLength(3));
        expect(lowZoom.first.points.length, lessThan(densePraguePoints.length));

        final highZoom = PersonalHeatmapService.instance.buildHeatmapPolylines(
          [pragueRoute, brnoRoute],
          currentZoom: 16.0,
          viewportBounds: pragueViewport,
        );
        expect(highZoom, hasLength(3));
        expect(
          highZoom.first.points.length,
          greaterThan(lowZoom.first.points.length),
        );

        // Verify clearLocalData clears PersonalHeatmapService cache cleanly without throwing.
        await AwsBackupService.instance.clearLocalData();
        final afterClear = PersonalHeatmapService.instance
            .buildHeatmapPolylines(
              [pragueRoute],
              currentZoom: 13.0,
              viewportBounds: pragueViewport,
            );
        expect(afterClear, hasLength(3));
      },
    );
  });
}
