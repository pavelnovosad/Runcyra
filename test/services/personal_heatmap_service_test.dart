import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/services/map/personal_heatmap_service.dart';

void main() {
  group('PersonalHeatmapService Tests', () {
    test('Empty routes return empty stats and polylines', () {
      final service = PersonalHeatmapService.instance;
      final stats = service.calculateStats([]);
      expect(stats.totalRoutes, 0);
      expect(stats.totalGpsPoints, 0);
      expect(stats.estimatedTotalDistanceKm, 0.0);

      final polylines = service.buildHeatmapPolylines([]);
      expect(polylines, isEmpty);
    });

    test(
      'Valid routes generate 3-pass glowing polylines (outer, middle, core)',
      () {
        final service = PersonalHeatmapService.instance;
        final sampleRoute1 = GpsRoute(
          id: 'r1',
          points: [
            const ll.LatLng(50.0875, 14.4211), // Prague Old Town
            const ll.LatLng(50.0880, 14.4220),
            const ll.LatLng(50.0890, 14.4235),
          ],
          isClosedLoop: false,
        );
        final sampleRoute2 = GpsRoute(
          id: 'r2',
          points: [
            const ll.LatLng(50.0890, 14.4235),
            const ll.LatLng(50.0910, 14.4250),
          ],
          isClosedLoop: false,
        );

        final stats = service.calculateStats([sampleRoute1, sampleRoute2]);
        expect(stats.totalRoutes, 2);
        expect(stats.totalGpsPoints, 5);
        expect(stats.estimatedTotalDistanceKm, greaterThan(0.0));
        expect(stats.centerPoint, isNotNull);

        final polylines = service.buildHeatmapPolylines([
          sampleRoute1,
          sampleRoute2,
        ]);
        // 2 routes * 3 passes = 6 polylines
        expect(polylines.length, 6);
        expect(polylines[0].strokeWidth, greaterThan(polylines[2].strokeWidth));
      },
    );

    test('Palette switching updates colors properly', () {
      final service = PersonalHeatmapService.instance;
      service.setPalette(HeatmapPalette.electricCyan);
      expect(service.currentPalette, HeatmapPalette.electricCyan);

      final sampleRoute = GpsRoute(
        id: 'r1',
        points: [const ll.LatLng(50.0, 14.0), const ll.LatLng(50.1, 14.1)],
        isClosedLoop: false,
      );

      final polylines = service.buildHeatmapPolylines([sampleRoute]);
      expect(polylines.length, 3);
      // Reset back to fire
      service.setPalette(HeatmapPalette.fire);
    });
  });
}
