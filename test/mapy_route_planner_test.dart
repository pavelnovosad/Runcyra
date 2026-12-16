import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/map/route_planning_models.dart';
import 'package:athletics_app/services/map/mapy_route_planner_service.dart';
import 'package:athletics_app/services/privacy/privacy_geofence_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Mapy.cz Route Planner Service & Models Tests', () {
    late MapyRoutePlannerService service;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized();
      PrivacyGeofenceService.instance.resetInMemoryState();
      service = MapyRoutePlannerService();
    });

    test(
      'buildDefault35kRoute matches reference screenshot metrics exactly',
      () {
        final route = service.buildDefault35kRoute();

        // Basic stats from Screenshot 5: 35 km and 2:27 h
        expect(route.totalDistanceKm, 35.0);
        expect(route.formattedDistance, '35 km');
        expect(route.totalDurationMinutes, 147.0);
        expect(route.formattedDuration, '2:27 h');

        // Stops & legs
        expect(route.stops.length, 6);
        expect(route.stops.first.isStart, isTrue);
        expect(route.stops.last.isDestination, isTrue);
        expect(route.legs.length, 5);

        // Verify leg summaries
        expect(route.legs[0].summaryText, '+ 3,2 km za 14 min');
        expect(route.legs[1].summaryText, '+ 8,4 km za 36 min');
        expect(route.legs[2].summaryText, '+ 10,6 km za 43 min');
        expect(route.legs[3].summaryText, '+ 7,8 km za 32 min');
        expect(route.legs[4].summaryText, '+ 5,0 km za 22 min');

        // Elevation extremes from Screenshot 3:
        // ▲ 380 m n. m., ▼ 10 m n. m., 📈 425 m, 📉 421 m
        final ext = route.elevationExtremes;
        expect(ext.maxAltitudeM, 380.0);
        expect(ext.minAltitudeM, 10.0);
        expect(ext.totalAscentM, 425.0);
        expect(ext.totalDescentM, 421.0);

        // Slope statistics from Screenshot 4:
        // Mírné: 4.1 km, Střední: 1.1 km, Prudké: 165 m (0.165 km)
        final mild = route.slopeStats.firstWhere(
          (s) => s.category == SlopeCategory.mildClimb,
        );
        expect(mild.distanceClimbKm, 4.1);

        final moderate = route.slopeStats.firstWhere(
          (s) => s.category == SlopeCategory.moderateClimb,
        );
        expect(moderate.distanceClimbKm, 1.1);

        final steep = route.slopeStats.firstWhere(
          (s) => s.category == SlopeCategory.steepClimb,
        );
        expect(steep.distanceClimbKm, 0.165);

        // Surface breakdown from Screenshot 4:
        // Asfalt: 35.0 km (100 %)
        final asphalt = route.surfaceStats.firstWhere(
          (s) => s.surfaceType == SurfaceType.asphalt,
        );
        expect(asphalt.distanceKm, 35.0);
        expect(asphalt.percentage, 100.0);

        // Road types from Screenshot 4:
        // Silnice 3. třídy: 17.2 km
        // Cyklostezka: 11.7 km (růžová tečkovaná)
        // Ostatní silnice a ulice: 5.2 km
        // Silnice 1. třídy: 714 m
        // Silnice 2. třídy: 123 m
        final c3 = route.roadTypeStats.firstWhere(
          (r) => r.roadType == RoadType.roadClass3,
        );
        expect(c3.distanceKm, 17.2);

        final cycleway = route.roadTypeStats.firstWhere(
          (r) => r.roadType == RoadType.cycleway,
        );
        expect(cycleway.distanceKm, 11.7);
        expect(cycleway.roadType.isDotted, isTrue);

        final others = route.roadTypeStats.firstWhere(
          (r) => r.roadType == RoadType.otherStreets,
        );
        expect(others.distanceKm, 5.2);

        final c1 = route.roadTypeStats.firstWhere(
          (r) => r.roadType == RoadType.roadClass1,
        );
        expect(c1.distanceKm, 0.714);

        final c2 = route.roadTypeStats.firstWhere(
          (r) => r.roadType == RoadType.roadClass2,
        );
        expect(c2.distanceKm, 0.123);
      },
    );

    test(
      'Minetti & VDOT Athlete Pacing Engine calculates slope metabolic adjustment',
      () {
        final pacing = service.computeAthletePacing(
          distanceKm: 35.0,
          ascentMeters: 425.0,
          touristDurationMinutes: 147.0,
        );

        expect(pacing.vdot, greaterThan(30.0));
        expect(pacing.flatPaceMinPerKm, greaterThan(3.0));
        expect(
          pacing.minettiPaceMinPerKm,
          greaterThan(pacing.flatPaceMinPerKm),
        );
        expect(pacing.estimatedRunnerMinutes, greaterThan(0.0));
        expect(pacing.rationale, contains('VDOT'));
      },
    );

    test(
      'Shoe Surface Matcher advises proper footwear and foam preservation',
      () {
        final roadRec = service.computeShoeRecommendation(
          asphaltPercent: 100.0,
          trailPercent: 0.0,
          distanceKm: 35.0,
        );
        expect(roadRec.asphaltPercentage, 100.0);
        expect(roadRec.matchScorePercent, greaterThanOrEqualTo(90.0));
        expect(roadRec.advice, contains('asfalt'));

        final trailRec = service.computeShoeRecommendation(
          asphaltPercent: 20.0,
          trailPercent: 80.0,
          distanceKm: 35.0,
        );
        expect(trailRec.trailPercentage, 80.0);
        expect(trailRec.foamSavedPercent, greaterThan(20.0));
      },
    );

    test('GPX export generates standard XML track and waypoints', () {
      final route = service.buildDefault35kRoute();
      final gpx = route.toGpx();

      expect(gpx, contains('<?xml version="1.0" encoding="UTF-8"?>'));
      expect(gpx, contains('<gpx version="1.1"'));
      expect(gpx, contains('<wpt lat='));
      expect(gpx, contains('<trk>'));
      expect(gpx, contains('<trkpt lat='));
      expect(gpx, contains('</gpx>'));
    });

    test('FIT Course export produces binary course payload', () {
      final route = service.buildDefault35kRoute();
      final fitBytes = route.toFitCourseBytes();

      expect(fitBytes, isNotEmpty);
      final headerStr = String.fromCharCodes(fitBytes.take(20));
      expect(headerStr, contains('FIT_COURSE'));
    });

    test(
      'Loop Generator creates closed circuit with matching start and end',
      () {
        const center = LatLng(50.087, 14.420);
        final loop = service.generateLoop(
          center: center,
          targetDistanceKm: 10.0,
          preferTrail: true,
        );

        expect(loop.stops.length, greaterThanOrEqualTo(4));
        expect(loop.stops.first.isStart, isTrue);
        expect(loop.stops.last.isDestination, isTrue);
        expect(
          loop.stops.first.point.latitude,
          equals(loop.stops.last.point.latitude),
        );
        expect(
          loop.stops.first.point.longitude,
          equals(loop.stops.last.point.longitude),
        );
        expect(loop.totalDistanceKm, greaterThan(5.0));
      },
    );
    test(
      'enrichRouteWithMapyElevations enriches elevations asynchronously without error',
      () async {
        final route = service.buildDefault35kRoute();
        final enriched = await service.enrichRouteWithMapyElevations(route);

        expect(enriched.elevationProfile, isNotEmpty);
        expect(enriched.elevationExtremes.maxAltitudeM, greaterThan(0.0));
        expect(enriched.totalDistanceKm, equals(route.totalDistanceKm));
      },
    );
  });
}
