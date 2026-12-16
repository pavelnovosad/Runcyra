import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/map/saved_routes_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    SecureStorageService.instance.setMockInitialized();
  });

  group('SavedRoutesService', () {
    const service = SavedRoutesService();

    test(
      'saves, loads newest first, deduplicates by id, and deletes cleanly',
      () async {
        final r1 = SavedRoute(
          id: 'route_1',
          name: 'Stromovka 5 km',
          distanceKm: 5.0,
          elevationGainMeters: 35,
          activityType: ActivityType.running,
          savedAt: DateTime(2026, 11, 20, 8, 0),
          source: 'planner',
          points: <LatLng>[
            LatLng(latitude: 50.105, longitude: 14.420),
            LatLng(latitude: 50.108, longitude: 14.425),
          ],
        );
        final r2 = SavedRoute(
          id: 'route_2',
          name: 'Divoká Šárka 10 km',
          distanceKm: 10.2,
          elevationGainMeters: 185,
          activityType: ActivityType.trailRunning,
          savedAt: DateTime(2026, 11, 22, 9, 30),
          source: 'shoewise',
          points: <LatLng>[
            LatLng(latitude: 50.099, longitude: 14.321),
            LatLng(latitude: 50.102, longitude: 14.328),
          ],
        );

        await service.save(r1);
        await service.save(r2);

        var all = await service.loadAll();
        expect(all.map((e) => e.id), equals(<String>['route_2', 'route_1']));

        // Upsert existing ID updates name without duplicating
        await service.save(
          SavedRoute(
            id: 'route_1',
            name: 'Stromovka Upravená',
            distanceKm: 5.4,
            elevationGainMeters: 40,
            activityType: ActivityType.running,
            savedAt: DateTime(2026, 11, 23, 7, 0),
            source: 'planner',
            points: r1.points,
          ),
        );

        all = await service.loadAll();
        expect(all.length, 2);
        expect(all.first.id, 'route_1');
        expect(all.first.name, 'Stromovka Upravená');

        await service.delete('route_1');
        all = await service.loadAll();
        expect(all.map((e) => e.id), equals(<String>['route_2']));
      },
    );

    test('downsamples huge route polylines to at most maxPersistedPoints', () {
      final hugePoints = List<LatLng>.generate(
        3500,
        (i) =>
            LatLng(latitude: 50.0 + i * 0.0001, longitude: 14.4 + i * 0.0001),
      );
      final route = SavedRoute(
        id: 'huge_1',
        name: 'Ultra Trace',
        distanceKm: 42.2,
        elevationGainMeters: 500,
        activityType: ActivityType.running,
        savedAt: DateTime(2026, 11, 24),
        source: 'gpx',
        points: hugePoints,
      );

      final encoded = jsonEncode(route.toJson());
      final parsed = SavedRoute.tryFromJson(
        Map<String, dynamic>.from(jsonDecode(encoded) as Map),
      );
      expect(parsed, isNotNull);
      expect(parsed!.points.length, SavedRoute.maxPersistedPoints);
      expect(parsed.points.first.latitude, closeTo(50.0, 1e-6));
      expect(parsed.points.last.latitude, closeTo(50.0 + 3499 * 0.0001, 1e-6));
    });

    test(
      'parseGpxRoute parses trkpt/rtept, ascent, name and rejects invalid XML',
      () {
        const sampleGpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="RunCyraTest">
  <trk>
    <name>Letenský okruh</name>
    <trkseg>
      <trkpt lat="50.0950" lon="14.4150"><ele>220.0</ele></trkpt>
      <trkpt lat="50.0980" lon="14.4200"><ele>245.5</ele></trkpt>
      <trkpt lat="50.0950" lon="14.4250"><ele>235.0</ele></trkpt>
      <trkpt lat="50.0950" lon="14.4300"><ele>250.5</ele></trkpt>
    </trkseg>
  </trk>
</gpx>
''';

        final parsed = SavedRoutesService.parseGpxRoute(sampleGpx);
        expect(parsed, isNotNull);
        expect(parsed!.name, 'Letenský okruh');
        expect(parsed.points.length, 4);
        expect(parsed.distanceKm, greaterThan(0.9));
        // Ascent: +25.5 (220 -> 245.5) + +15.5 (235 -> 250.5) = 41.0 m
        expect(parsed.elevationGainMeters, closeTo(41.0, 0.1));

        expect(SavedRoutesService.parseGpxRoute('<notgpx/>'), isNull);
        expect(SavedRoutesService.parseGpxRoute('plain text'), isNull);
        expect(
          SavedRoutesService.parseGpxRoute(
            '<gpx><rte><name>Route</name>'
            '<rtept lat="50.1" lon="14.4"/><rtept lat="50.2" lon="14.4"/>'
            '</rte></gpx>',
          ),
          isNotNull,
        );
      },
    );

    test(
      'rename updates saved route name while preserving telemetry and points',
      () async {
        final original = SavedRoute(
          id: 'route_rename_1',
          name: 'Původní název',
          distanceKm: 8.5,
          elevationGainMeters: 120,
          activityType: ActivityType.trailRunning,
          savedAt: DateTime(2026, 11, 20, 7, 15),
          source: 'planner',
          points: <LatLng>[
            LatLng(latitude: 50.080, longitude: 14.410),
            LatLng(latitude: 50.085, longitude: 14.420),
          ],
        );
        await service.save(original);

        expect(await service.rename('route_rename_1', '   '), isNull);
        expect(await service.rename('missing_id', 'Nový'), isNull);

        final renamed = await service.rename(
          'route_rename_1',
          '  Prokopské údolí  ',
        );
        expect(renamed, isNotNull);
        expect(renamed!.name, 'Prokopské údolí');
        expect(renamed.distanceKm, 8.5);
        expect(renamed.elevationGainMeters, 120);
        expect(renamed.points.length, 2);

        final reloaded = await service.loadAll();
        expect(reloaded.single.name, 'Prokopské údolí');
        expect(reloaded.single.activityType, ActivityType.trailRunning);
      },
    );

    test(
      'toGpxXml exports valid GPX 1.1 XML with escaping that round-trips cleanly',
      () {
        final route = SavedRoute(
          id: 'route_gpx_1',
          name: 'Vltava & Šárka <10km>',
          distanceKm: 1.5,
          elevationGainMeters: 25,
          activityType: ActivityType.running,
          savedAt: DateTime.utc(2026, 11, 24, 9, 0),
          source: 'planner',
          points: <LatLng>[
            LatLng(latitude: 50.101234, longitude: 14.391234),
            LatLng(latitude: 50.105678, longitude: 14.398765),
          ],
        );

        final xml = SavedRoutesService.toGpxXml(route, applyPrivacyMask: false);
        expect(xml, contains('xmlns="http://www.topografix.com/GPX/1/1"'));
        expect(xml, contains('Vltava &amp; Šárka &lt;10km'));

        final parsed = SavedRoutesService.parseGpxRoute(xml);
        expect(parsed, isNotNull);
        expect(parsed!.name, 'Vltava & Šárka <10km>');
        expect(parsed.points.length, 2);
        expect(parsed.points.first.latitude, closeTo(50.101234, 1e-6));
        expect(parsed.points.last.longitude, closeTo(14.398765, 1e-6));
      },
    );

    test(
      'toGpxXml masks start and end perimeters by default and parseGpxRoute enforces maxGpxBytes',
      () {
        final longRoute = SavedRoute(
          id: 'route_gpx_privacy',
          name: 'Masked Route',
          distanceKm: 0.78,
          elevationGainMeters: 10,
          activityType: ActivityType.running,
          savedAt: DateTime.utc(2026, 11, 24, 9, 0),
          source: 'planner',
          points: List<LatLng>.generate(
            8,
            (i) => LatLng(
              latitude: 50.080000 + (i * 0.0010),
              longitude: 14.420000,
            ),
          ),
        );

        final maskedXml = SavedRoutesService.toGpxXml(longRoute);
        expect(maskedXml, contains('<trkpt'));
        expect(maskedXml, isNot(contains('lat="50.080000"')));
        expect(maskedXml, isNot(contains('lat="50.087000"')));

        expect(SavedRoutesService.maxGpxBytes, 25 * 1024 * 1024);
        final oversized = 'a' * (SavedRoutesService.maxGpxBytes + 1);
        expect(SavedRoutesService.parseGpxRoute(oversized), isNull);
      },
    );
  });
}
