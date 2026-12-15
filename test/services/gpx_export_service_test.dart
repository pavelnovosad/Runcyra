import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/export/gpx_export_service.dart';

void main() {
  group('GpxExportService Tests', () {
    test(
      'generateGpx creates standard GPX 1.1 with trackpoints and heart rate',
      () {
        final route = [
          LatLng(latitude: 50.0875, longitude: 14.4212),
          LatLng(latitude: 50.0880, longitude: 14.4220),
          LatLng(latitude: 50.0885, longitude: 14.4230),
        ];

        final session = TrainingSession(
          id: 's_gpx_test',
          dateTime: DateTime.utc(2026, 6, 15, 8, 30, 0),
          activityType: ActivityType.running,
          distance: 3.0,
          duration: const Duration(minutes: 15),
          heartRateZone: 2,
          paceZone: 2,
          perceivedExertion: 5,
          route: route,
          elevationBySecond: [210.0, 215.0, 218.0],
          heartRateBySecond: [142.0, 145.0, 148.0],
        );

        final gpx = GpxExportService.instance.generateGpx(
          session,
          applyPrivacyMask: false,
        );

        expect(gpx, contains('<?xml version="1.0" encoding="UTF-8"?>'));
        expect(gpx, contains('<gpx version="1.1"'));
        expect(gpx, contains('<trkpt lat="50.087500" lon="14.421200">'));
        expect(gpx, contains('<ele>210.0</ele>'));
        expect(gpx, contains('<gpxtpx:hr>142</gpxtpx:hr>'));
        expect(gpx, contains('<trkpt lat="50.088500" lon="14.423000">'));
        expect(gpx, contains('</gpx>'));
      },
    );

    test('generateGpx handles sessions without route gracefully', () {
      final session = TrainingSession(
        id: 's_no_route',
        dateTime: DateTime.utc(2026, 6, 15, 8, 30, 0),
        activityType: ActivityType.running,
        distance: 5.0,
        duration: const Duration(minutes: 25),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
      );

      final gpx = GpxExportService.instance.generateGpx(session);

      expect(gpx, contains('<?xml version="1.0" encoding="UTF-8"?>'));
      expect(gpx, contains('<trkseg>'));
      expect(gpx, contains('</trkseg>'));
      expect(gpx, isNot(contains('<trkpt')));
    });

    test('generateGpx masks start and end privacy perimeters by default', () {
      // 8 points spaced ~111m apart (~778m total) so 100m start/end buffers trim endpoints
      final longRoute = List<LatLng>.generate(
        8,
        (i) => LatLng(latitude: 50.080000 + (i * 0.0010), longitude: 14.420000),
      );

      final session = TrainingSession(
        id: 's_privacy_gpx',
        dateTime: DateTime.utc(2026, 6, 15, 8, 30, 0),
        activityType: ActivityType.running,
        distance: 0.78,
        duration: const Duration(minutes: 4),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
        route: longRoute,
      );

      final gpx = GpxExportService.instance.generateGpx(session);
      expect(gpx, contains('<trkpt'));
      expect(gpx, isNot(contains('lat="50.080000"')));
      expect(gpx, isNot(contains('lat="50.087000"')));
    });
  });
}
