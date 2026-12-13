import 'package:flutter_test/flutter_test.dart';

import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/training/guided_route_tracker.dart';

void main() {
  group('GuidedRouteTracker', () {
    final route = <LatLng>[
      LatLng(latitude: 50.0755, longitude: 14.4378),
      LatLng(latitude: 50.0800, longitude: 14.4378), // ~500 m north
      LatLng(latitude: 50.0845, longitude: 14.4378), // ~1000 m north total
    ];

    test('computes route progress and remaining distance along corridor', () {
      final tracker = GuidedRouteTracker(
        route: route,
        routeName: 'Vinohrady Loop',
      );
      expect(tracker.totalKm, closeTo(1.0, 0.05));

      final mid = tracker.updatePosition(
        50.0800,
        14.4378,
        now: DateTime(2026, 11, 23, 8, 5),
      );
      expect(mid.distanceToRouteMeters, lessThan(2.0));
      expect(mid.isOffRoute, isFalse);
      expect(mid.shouldAlertOffRoute, isFalse);
      expect(mid.progressFraction, closeTo(0.5, 0.05));
      expect(mid.remainingKm, closeTo(0.5, 0.05));
    });

    test(
      'triggers off-route alert past 45 m, suppresses during 30s cooldown, and re-arms after rejoin',
      () {
        final tracker = GuidedRouteTracker(
          route: route,
          offRouteThresholdMeters: 45.0,
          rejoinThresholdMeters: 30.0,
          alertCooldown: const Duration(seconds: 30),
        );

        final t0 = DateTime(2026, 11, 23, 8, 10, 0);
        // ~100 m east off route (at lat 50.08, 0.0014 deg lon ~ 100 m)
        final off1 = tracker.updatePosition(50.0800, 14.4392, now: t0);
        expect(off1.distanceToRouteMeters, greaterThan(70.0));
        expect(off1.isOffRoute, isTrue);
        expect(off1.shouldAlertOffRoute, isTrue);

        // 10s later still off-route: cooldown blocks repeated alert
        final off2 = tracker.updatePosition(
          50.0802,
          14.4392,
          now: t0.add(const Duration(seconds: 10)),
        );
        expect(off2.isOffRoute, isTrue);
        expect(off2.shouldAlertOffRoute, isFalse);

        // Rejoin within 10 m -> resets cooldown immediately
        final backOn = tracker.updatePosition(
          50.0805,
          14.4378,
          now: t0.add(const Duration(seconds: 15)),
        );
        expect(backOn.isOffRoute, isFalse);
        expect(backOn.shouldAlertOffRoute, isFalse);

        // Step off-route again at +18s (before 30s!) -> fires right away because runner rejoined
        final off3 = tracker.updatePosition(
          50.0806,
          14.4392,
          now: t0.add(const Duration(seconds: 18)),
        );
        expect(off3.isOffRoute, isTrue);
        expect(off3.shouldAlertOffRoute, isTrue);
      },
    );
  });
}
