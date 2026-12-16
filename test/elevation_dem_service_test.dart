import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/elevation_dem_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ElevationDemService Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized();
      PrivacyGeofenceService.instance.resetInMemoryState();
    });
    test('returns null when route is empty', () async {
      const service = ElevationDemService();
      final result = await service.fetchCorrectedElevation([]);
      expect(result, isNull);
    });

    test(
      'calculates elevation metrics correctly when api succeeds (<= 100 points)',
      () async {
        const service = ElevationDemService();

        // Setup a small route of 3 points
        final List<LatLng> route = [
          LatLng(latitude: 50.0, longitude: 14.0),
          LatLng(latitude: 50.1, longitude: 14.1),
          LatLng(latitude: 50.2, longitude: 14.2),
        ];

        final mockClient = MockClient((request) async {
          // Assert API query parameters
          expect(request.url.host, 'api.open-meteo.com');
          expect(request.url.path, '/v1/elevation');
          expect(
            request.url.queryParameters['latitude'],
            '50.000,50.100,50.200',
          );
          expect(
            request.url.queryParameters['longitude'],
            '14.000,14.100,14.200',
          );

          final responseBody = {
            'elevation': [200.0, 250.0, 230.0],
          };
          return http.Response(json.encode(responseBody), 200);
        });

        final result = await service.fetchCorrectedElevation(
          route,
          client: mockClient,
        );

        expect(result, isNotNull);
        expect(
          result!.elevationGain,
          50.0,
        ); // 200 -> 250 (+50) -> 230 (-20, not gain)
        expect(result.totalElevationLoss, 20.0); // 250 -> 230 (descent of 20)
        expect(result.minElevation, 200.0);
        expect(result.maxElevation, 250.0);
        expect(result.elevationBySecond, [200.0, 250.0, 230.0]);
      },
    );

    test(
      'downsamples and interpolates correctly when route > 100 points',
      () async {
        const service = ElevationDemService();

        // Setup a route of 150 points
        final List<LatLng> route = List.generate(
          150,
          (i) =>
              LatLng(latitude: 50.0 + i * 0.001, longitude: 14.0 + i * 0.001),
        );

        final mockClient = MockClient((request) async {
          // Latitudes/longitudes should be exactly 100 points
          final lats = request.url.queryParameters['latitude']!.split(',');
          final lons = request.url.queryParameters['longitude']!.split(',');
          expect(lats.length, 100);
          expect(lons.length, 100);

          // First point should match route first point, last point matches route last point
          expect(double.parse(lats.first), closeTo(50.0, 0.0001));
          expect(double.parse(lats.last), closeTo(50.149, 0.0001));

          // Generate 100 elevation values (increasing from 100 to 200)
          final elevations = List.generate(100, (i) => 100.0 + i * 1.0);
          final responseBody = {'elevation': elevations};
          return http.Response(json.encode(responseBody), 200);
        });

        final result = await service.fetchCorrectedElevation(
          route,
          client: mockClient,
        );

        expect(result, isNotNull);
        expect(result!.elevationBySecond.length, 150);
        expect(result.minElevation, 100.0);
        expect(result.maxElevation, 199.0);
        // Let's check linear interpolation at first and last points
        expect(result.elevationBySecond.first, closeTo(100.0, 0.0001));
        expect(result.elevationBySecond.last, closeTo(199.0, 0.0001));
        expect(result.elevationGain, closeTo(99.0, 0.0001));
        expect(result.totalElevationLoss, 0.0);
      },
    );

    test('returns null on non-200 HTTP response', () async {
      const service = ElevationDemService();
      final List<LatLng> route = [LatLng(latitude: 50.0, longitude: 14.0)];

      final mockClient = MockClient((request) async {
        return http.Response('Error', 500);
      });

      final result = await service.fetchCorrectedElevation(
        route,
        client: mockClient,
      );
      expect(result, isNull);
    });

    test('returns null on HTTP exceptions', () async {
      const service = ElevationDemService();
      final List<LatLng> route = [LatLng(latitude: 50.0, longitude: 14.0)];

      final mockClient = MockClient((request) async {
        throw Exception('Connection failed');
      });

      final result = await service.fetchCorrectedElevation(
        route,
        client: mockClient,
      );
      expect(result, isNull);
    });
  });
}
