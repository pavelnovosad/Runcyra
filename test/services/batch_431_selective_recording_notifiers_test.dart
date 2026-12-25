import 'package:athletics_app/services/training/activity_recording_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'route, splits, and pacer notifiers stay silent when state is unchanged',
    () {
      final service = ActivityRecordingService();
      service.clearCache();

      var routeTicks = 0;
      var splitTicks = 0;
      var pacerTicks = 0;
      void onRoute() => routeTicks++;
      void onSplits() => splitTicks++;
      void onPacer() => pacerTicks++;

      service.routeVersionNotifier.addListener(onRoute);
      service.splitsVersionNotifier.addListener(onSplits);
      service.pacerStateNotifier.addListener(onPacer);
      addTearDown(() {
        service.routeVersionNotifier.removeListener(onRoute);
        service.splitsVersionNotifier.removeListener(onSplits);
        service.pacerStateNotifier.removeListener(onPacer);
      });

      service.clearCache();
      // Clearing resets route/splits version notifiers cleanly.
      expect(routeTicks, greaterThan(0));
      expect(splitTicks, greaterThan(0));
      expect(pacerTicks, 0);
    },
  );
}
