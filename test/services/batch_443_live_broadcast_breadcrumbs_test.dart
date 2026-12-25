import 'package:athletics_app/models/live/live_runner_state.dart';
import 'package:athletics_app/services/live/live_broadcast_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    LiveBroadcastService.instance.clearCache();
  });

  test(
    'updateTelemetry deduplicates stationary coords, reuses snapshot, and caps breadcrumbs',
    () async {
      final service = LiveBroadcastService.instance;
      await service.setPrivacy(LiveSharingPrivacy.friends);
      final started = await service.startBroadcast(
        userId: 'u-443',
        userName: 'Runner',
        workoutName: 'Tempo',
      );
      expect(started, isTrue);

      service.updateTelemetry(
        latitude: 50.087,
        longitude: 14.421,
        paceSecondsPerKm: 270,
        totalDistanceMeters: 0,
        elapsedSeconds: 1,
        currentStepName: 'Tempo',
      );
      final snap1 = service.latestState!.recentBreadcrumbs;
      expect(snap1.length, 1);

      // Identical coordinate reuses the exact cached list instance.
      service.updateTelemetry(
        latitude: 50.087,
        longitude: 14.421,
        paceSecondsPerKm: 268,
        totalDistanceMeters: 4,
        elapsedSeconds: 2,
        currentStepName: 'Tempo',
      );
      expect(identical(service.latestState!.recentBreadcrumbs, snap1), isTrue);

      // Exceeding cap trims oldest points cleanly.
      for (var i = 0; i < LiveBroadcastService.maxBreadcrumbs + 60; i++) {
        service.updateTelemetry(
          latitude: 50.087 + (i + 1) * 0.0001,
          longitude: 14.421,
          paceSecondsPerKm: 265,
          totalDistanceMeters: (i + 1) * 10.0,
          elapsedSeconds: i + 3,
          currentStepName: 'Tempo',
        );
      }
      expect(
        service.latestState!.recentBreadcrumbs.length,
        LiveBroadcastService.maxBreadcrumbs,
      );

      service.clearCache();
      expect(service.latestState, isNull);
    },
  );
}
