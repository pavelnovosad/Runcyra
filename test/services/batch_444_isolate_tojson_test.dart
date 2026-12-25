import 'package:athletics_app/models/map_area.dart';
import 'package:athletics_app/models/social/feed_models.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/map_service.dart';
import 'package:athletics_app/services/social/feed_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingService.clearCache();
    MapService.clearCache();
    FeedService.instance.clearCache();
  });

  test(
    'TrainingService offloads large-route encode/decode with fewer than 40 sessions',
    () async {
      final service = TrainingService();
      final route = List<LatLng>.generate(
        500,
        (i) =>
            LatLng(latitude: 50.0 + i * 0.0001, longitude: 14.4 + i * 0.0001),
      );
      final session = TrainingSession(
        id: 'large-gps-1',
        dateTime: DateTime(2026, 4, 1, 8),
        distance: 10.5,
        duration: const Duration(minutes: 48),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        route: route,
      );

      await service.saveTrainingSession(session);
      TrainingService.clearCache();
      final loaded = await service.getAllTrainingSessions();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'large-gps-1');
      expect(loaded.first.route?.length, 500);
    },
  );

  test('MapService.saveRoutes encodes 12 routes inside compute()', () async {
    final mapService = MapService();
    final routes = List<GpsRoute>.generate(
      12,
      (i) => GpsRoute(
        id: 'r-$i',
        points: <ll.LatLng>[
          ll.LatLng(50.0 + i * 0.001, 14.4),
          ll.LatLng(50.001 + i * 0.001, 14.401),
        ],
        isClosedLoop: false,
        recordedAt: DateTime(2026, 4, 1 + i),
        sessionId: 's-$i',
      ),
    );

    await mapService.saveRoutes(routes);
    MapService.clearCache();
    final loaded = await mapService.getAllRoutes();
    expect(loaded.length, 12);
    expect(loaded.map((r) => r.id), containsAll(<String>['r-0', 'r-11']));
  });

  test('FeedService.cacheFeed encodes 12 entries inside compute()', () async {
    final feedService = FeedService.instance;
    final entries = List<FeedActivityEntry>.generate(
      12,
      (i) => FeedActivityEntry(
        id: 'f-$i',
        userId: 'u-1',
        userName: 'Runner',
        title: 'Run $i',
        activityType: 'running',
        distanceKm: 5.0 + i,
        duration: Duration(minutes: 25 + i),
        kudosCount: i,
        comments: const <String>[],
        likedByUsers: const <String>[],
        timestamp: DateTime(2026, 4, 1, 7 + i),
      ),
    );

    await feedService.cacheFeed(entries);
    feedService.clearCache();
    final loaded = await feedService.getFeed();
    expect(loaded.length, 12);
    expect(loaded.first.id, 'f-11');
    expect(loaded.last.id, 'f-0');
  });
}
