import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/map/pace_route_colorizer.dart';

void main() {
  List<LatLng> buildRoute(int count) {
    return List<LatLng>.generate(
      count,
      (i) => LatLng(latitude: 50.0755 + i * 0.0005, longitude: 14.4378),
    );
  }

  group('PaceRouteColorizer', () {
    test(
      'falls back to single coral polyline when colorByPace is false or streams are sparse',
      () {
        final route = buildRoute(5);

        final singleDisabled = PaceRouteColorizer.buildPolylines(
          route: route,
          paceBySecond: const [240, 260, 280, 300, 320],
          colorByPace: false,
        );
        expect(singleDisabled.length, 1);
        expect(singleDisabled.single.color, PaceRouteColorizer.fallbackColor);
        expect(singleDisabled.single.points.length, 5);

        final singleSparse = PaceRouteColorizer.buildPolylines(
          route: route,
          paceBySecond: const [250, 260],
        );
        expect(singleSparse.length, 1);
        expect(singleSparse.single.color, PaceRouteColorizer.fallbackColor);
      },
    );

    test(
      'assigns effort colors relative to median pace and connects polylines seamlessly',
      () {
        final route = buildRoute(5);
        // Valid pace samples: median is 300 s/km.
        // 255 -> fast (<=276), 288 -> tempo (<=294), 300 -> steady (<=324), 350 -> easy (>324)
        final paces = <double>[255, 288, 300, 350];

        final polylines = PaceRouteColorizer.buildPolylines(
          route: route,
          paceBySecond: paces,
        );

        expect(polylines.length, 4);
        expect(polylines[0].color, PaceRouteColorizer.fastColor);
        expect(polylines[1].color, PaceRouteColorizer.tempoColor);
        expect(polylines[2].color, PaceRouteColorizer.steadyColor);
        expect(polylines[3].color, PaceRouteColorizer.easyColor);

        // Verify zero gap at every junction: last point of polyline[i] == first point of polyline[i+1]
        for (var i = 0; i < polylines.length - 1; i++) {
          expect(polylines[i].points.last, polylines[i + 1].points.first);
        }
      },
    );

    test(
      'coalesces adjacent segments in the same bucket into one polyline',
      () {
        final route = buildRoute(6);
        // 4 steady samples, then 4 fast samples
        final paces = <double>[300, 300, 300, 300, 250, 250, 250, 250];
        // Median = 275; 300 is 1.09 * 275 (easy), 250 is 0.909 * 275 (fast)
        final polylines = PaceRouteColorizer.buildPolylines(
          route: route,
          paceBySecond: paces,
        );

        expect(polylines.length, 2);
        expect(polylines[0].points.length + polylines[1].points.length, 7);
      },
    );

    test('supports cycling speedBySecond higher-is-faster semantics', () {
      final route = buildRoute(5);
      final speeds = <double>[24.0, 29.0, 30.8, 36.0];
      final polylines = PaceRouteColorizer.buildPolylines(
        route: route,
        speedBySecond: speeds,
        isCycling: true,
      );

      expect(polylines.length, 4);
      expect(polylines.first.color, PaceRouteColorizer.easyColor);
      expect(polylines.last.color, PaceRouteColorizer.fastColor);
    });
  });
}
