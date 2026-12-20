import 'dart:convert';

import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/services/aws/aws_backup_service.dart';
import 'package:athletics_app/services/map/mapy_route_planner_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
    MapyRoutePlannerService.clearCache();
  });

  group('Batch 179 Mapy planner caching & isolate decoding', () {
    test(
      'reverseGeocode bounds LRU cache to 256 entries and clears on sign-out',
      () async {
        int networkCalls = 0;
        final mockClient = MockClient((req) async {
          networkCalls++;
          final lat = req.url.queryParameters['lat'] ?? '0';
          final lon = req.url.queryParameters['lon'] ?? '0';
          return http.Response(
            jsonEncode({
              'items': [
                {'name': 'Place $lat,$lon', 'location': 'Praha'},
              ],
            }),
            200,
          );
        });

        final service = MapyRoutePlannerService(client: mockClient);

        // Fill 260 distinct public points (evicts oldest 4 entries).
        for (int i = 0; i < 260; i++) {
          final lat = 50.0 + (i * 0.01);
          await service.reverseGeocode(
            LatLng(lat, 14.4),
            apiKey: 'test-mapy-key',
          );
        }
        expect(networkCalls, equals(260));

        // Most recent point should hit cache (no extra network call).
        await service.reverseGeocode(
          const LatLng(50.0 + 259 * 0.01, 14.4),
          apiKey: 'test-mapy-key',
        );
        expect(networkCalls, equals(260));

        // Oldest point (i=0) was evicted, so it refetches.
        await service.reverseGeocode(
          const LatLng(50.0, 14.4),
          apiKey: 'test-mapy-key',
        );
        expect(networkCalls, equals(261));

        // Sign-out clears MapyRoutePlannerService geocode cache.
        await AwsBackupService.instance.clearLocalData();
        await service.reverseGeocode(
          const LatLng(50.0 + 259 * 0.01, 14.4),
          apiKey: 'test-mapy-key',
        );
        expect(networkCalls, equals(262));
      },
    );

    test(
      'calculateRoute decodes large (>4KB) GeoJSON payloads via isolate',
      () async {
        final coords = <List<double>>[];
        for (int i = 0; i < 220; i++) {
          coords.add([14.4 + i * 0.0005, 50.08 + (i % 5) * 0.0002]);
        }
        final largeBody = jsonEncode({
          'length': 12500,
          'duration': 3600,
          'geometry': {
            'geometry': {'coordinates': coords},
          },
          'parts': [
            {'length': 12500, 'duration': 3600},
          ],
        });
        expect(largeBody.length, greaterThan(4096));

        final mockClient = MockClient((req) async {
          return http.Response(largeBody, 200);
        });
        final service = MapyRoutePlannerService(client: mockClient);

        final route = await service.calculateRoute(
          stops: const [
            PlannerStop(
              id: 's1',
              title: 'Start',
              placeName: 'Start',
              point: LatLng(50.08, 14.4),
              isStart: true,
              orderIndex: 0,
            ),
            PlannerStop(
              id: 's2',
              title: 'Finish',
              placeName: 'Finish',
              point: LatLng(50.08, 14.51),
              isStart: false,
              orderIndex: 1,
            ),
          ],
          transportMode: RouteTransportMode.foot,
          bikeSubtype: BikeSubtype.run,
          apiKey: 'test-mapy-key',
        );
        expect(route.isSyntheticFallback, isFalse);
        expect(route.fullPolyline.length, equals(220));
        expect(route.totalDistanceKm, closeTo(12.5, 0.01));
      },
    );
  });
}
