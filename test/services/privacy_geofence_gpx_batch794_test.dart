import 'dart:convert';

import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/models/privacy_zone.dart';
import 'package:athletics_app/services/map/mapy_route_planner_service.dart';
import 'package:athletics_app/services/map/territory_capture_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xml/xml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PrivacyGeofenceService.instance.resetInMemoryState();
    MapyRoutePlannerService.clearCache();
    TerritoryCaptureService.instance.clearZoneNameCache();
  });

  tearDown(() {
    PrivacyGeofenceService.instance.resetInMemoryState();
    MapyRoutePlannerService.clearCache();
    TerritoryCaptureService.instance.clearZoneNameCache();
  });

  PlannedRoute buildTestRoute({
    required List<PlannerStop> stops,
    List<LatLng>? polyline,
  }) {
    final pts = polyline ?? stops.map((s) => s.point).toList(growable: false);
    return PlannedRoute(
      stops: stops,
      legs: const <RouteLeg>[],
      fullPolyline: pts,
      totalDistanceKm: 10.0,
      totalDurationMinutes: 55.0,
      elevationExtremes: const ElevationExtremes(
        minAltitudeM: 200,
        maxAltitudeM: 320,
        totalAscentM: 120,
        totalDescentM: 120,
        summitDistanceKm: 5.0,
      ),
      elevationProfile: const <RouteElevationPoint>[],
      slopeStats: const <SlopeStatItem>[],
      surfaceStats: const <SurfaceStatItem>[],
      roadTypeStats: const <RoadTypeStatItem>[],
      weatherWaypoints: const <RouteWeatherWaypoint>[],
      athletePacing: const AthletePacingEstimate(
        vdot: 50,
        flatPaceMinPerKm: 5.0,
        minettiPaceMinPerKm: 5.2,
        estimatedRunnerMinutes: 52,
        touristMinutes: 120,
        elevationFatigueFactor: 1.04,
        rationale: 'Test',
      ),
      shoeRecommendation: const ShoeSurfaceRecommendation(
        shoeName: 'Trainer',
        brand: 'Test',
        matchScorePercent: 90,
        asphaltPercentage: 100,
        trailPercentage: 0,
        foamSavedPercent: 10,
        hasCarbonPlate: false,
        advice: 'OK',
      ),
    );
  }

  group('Batch 794 (e72a5a93): GPX privacy redaction & XML escaping', () {
    test(
      'redacts masked start/end place names in exportRoutePathSubtitle and GPX metadata',
      () async {
        const homePoint = LatLng(50.0800, 14.4200);
        const midPoint = LatLng(50.0950, 14.4350);
        const workPoint = LatLng(50.1100, 14.4500);

        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone(
            id: 'home',
            name: 'Home',
            latitude: 50.0800,
            longitude: 14.4200,
            radiusMeters: 200,
            isEnabled: true,
            createdAt: DateTime.utc(2026, 12, 30),
          ),
        );

        final route = buildTestRoute(
          stops: const [
            PlannerStop(
              id: 's1',
              title: 'Start',
              placeName: 'Secret Home St 12',
              point: homePoint,
              isStart: true,
              orderIndex: 0,
            ),
            PlannerStop(
              id: 's2',
              title: 'Via',
              placeName: 'Park & Cafe <West>',
              point: midPoint,
              orderIndex: 1,
            ),
            PlannerStop(
              id: 's3',
              title: 'Finish',
              placeName: 'City Center',
              point: workPoint,
              isDestination: true,
              orderIndex: 2,
            ),
          ],
          polyline: const [
            LatLng(50.0800, 14.4200),
            LatLng(50.0875, 14.4275),
            LatLng(50.0950, 14.4350),
            LatLng(50.1100, 14.4500),
          ],
        );

        // On-device routePathSubtitle stays intact
        expect(route.routePathSubtitle, 'Secret Home St 12 → City Center');

        // Export subtitle masks start while keeping unmasked end
        expect(route.exportRoutePathSubtitle(), 'Start → City Center');
        expect(
          route.exportRoutePathSubtitle(maskPrivacyZones: false),
          'Secret Home St 12 → City Center',
        );

        final maskedGpx = route.toGpx();
        expect(maskedGpx, isNot(contains('Secret Home St 12')));
        final maskedDoc = XmlDocument.parse(maskedGpx);
        final descText = maskedDoc.findAllElements('desc').single.innerText;
        expect(descText, 'Start → City Center');

        // Waypoint with XML special chars parses cleanly and is escaped
        final wptNames = maskedDoc
            .findAllElements('wpt')
            .map((w) => w.getElement('name')?.innerText)
            .toList();
        expect(wptNames, contains('Via: Park & Cafe <West>'));
        expect(wptNames, contains('Finish: City Center'));
        expect(
          wptNames.where((n) => n?.contains('Secret Home') == true),
          isEmpty,
        );

        // Unmasked export preserves place name and remains valid XML
        final unmaskedGpx = route.toGpx(maskPrivacyZones: false);
        final unmaskedDoc = XmlDocument.parse(unmaskedGpx);
        expect(
          unmaskedDoc.findAllElements('desc').single.innerText,
          'Secret Home St 12 → City Center',
        );
      },
    );

    test('empty stops produce safe fallback subtitle and valid GPX XML', () {
      final emptyRoute = buildTestRoute(stops: const [], polyline: const []);
      expect(emptyRoute.exportRoutePathSubtitle(), 'Start → Cíl');
      final doc = XmlDocument.parse(emptyRoute.toGpx());
      expect(doc.findAllElements('desc').single.innerText, 'Start → Cíl');
    });
  });

  group('Batch 794 (4614df28): geofence check before geocode caches', () {
    test(
      'reverseGeocode and resolveZoneName mask previously cached coordinates after zone add/toggle/delete',
      () async {
        const pt = LatLng(50.0880, 14.4210);
        int apiCalls = 0;

        final mockClient = MockClient((req) async {
          apiCalls++;
          return http.Response(
            jsonEncode({
              'items': [
                {'name': 'Secret Street 42', 'location': 'Praha'},
              ],
            }),
            200,
            headers: const {'content-type': 'application/json'},
          );
        });

        final planner = MapyRoutePlannerService(client: mockClient);

        // Prime both caches before any privacy zone exists
        final firstPlannerName = await planner.reverseGeocode(
          pt,
          apiKey: 'test-key',
        );
        expect(firstPlannerName, 'Secret Street 42, Praha');

        final firstZoneName = await TerritoryCaptureService.instance
            .resolveZoneName(pt, client: mockClient, apiKey: 'test-key');
        expect(firstZoneName, 'Secret Street 42');
        final callsBeforeZone = apiCalls;
        expect(callsBeforeZone, greaterThanOrEqualTo(1));

        // Add enabled privacy zone covering pt -> caches invalidated and masked immediately
        await PrivacyGeofenceService.instance.saveZone(
          PrivacyZone(
            id: 'z1',
            name: 'Home',
            latitude: 50.0880,
            longitude: 14.4210,
            radiusMeters: 250,
            isEnabled: true,
            createdAt: DateTime.utc(2026, 12, 30),
          ),
        );

        expect(
          await planner.reverseGeocode(pt, apiKey: 'test-key'),
          'Zóna soukromí',
        );
        expect(
          await TerritoryCaptureService.instance.resolveZoneName(
            pt,
            client: mockClient,
            apiKey: 'test-key',
          ),
          isNull,
        );
        expect(apiCalls, callsBeforeZone);

        // Disable zone -> lookups resume normally (cache was invalidated)
        await PrivacyGeofenceService.instance.toggleZone('z1', false);
        expect(
          await planner.reverseGeocode(pt, apiKey: 'test-key'),
          'Secret Street 42, Praha',
        );
        expect(
          await TerritoryCaptureService.instance.resolveZoneName(
            pt,
            client: mockClient,
            apiKey: 'test-key',
          ),
          'Secret Street 42',
        );

        // Re-enable then delete -> re-enable masks, delete restores
        await PrivacyGeofenceService.instance.toggleZone('z1', true);
        expect(
          await planner.reverseGeocode(pt, apiKey: 'test-key'),
          'Zóna soukromí',
        );
        expect(
          await TerritoryCaptureService.instance.resolveZoneName(
            pt,
            client: mockClient,
            apiKey: 'test-key',
          ),
          isNull,
        );

        await PrivacyGeofenceService.instance.deleteZone('z1');
        expect(
          await planner.reverseGeocode(pt, apiKey: 'test-key'),
          'Secret Street 42, Praha',
        );
      },
    );
  });
}
