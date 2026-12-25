import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/app_refresh_service.dart';
import 'package:athletics_app/services/training/training_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingService.clearCache();
  });

  TrainingSession buildSession(String id) => TrainingSession(
    id: id,
    dateTime: DateTime(2026, 4, 2, 7, 30),
    distance: 8.2,
    duration: const Duration(minutes: 40),
    heartRateZone: 2,
    paceZone: 2,
    perceivedExertion: 4,
  );

  test(
    'saveTrainingSession persists immediately and defers post-save effects cleanly',
    () async {
      final service = TrainingService();
      final refreshBefore = AppRefreshService.instance.revision.value;

      await service.saveTrainingSession(buildSession('fast-save-1'));

      // Durably cached and refresh bumped immediately on return.
      expect(
        AppRefreshService.instance.revision.value,
        greaterThan(refreshBefore),
      );
      final cached = await service.getAllTrainingSessions();
      expect(cached.any((s) => s.id == 'fast-save-1'), isTrue);

      // Background post-save future exists and completes cleanly.
      final pending = TrainingService.pendingPostSaveFuture;
      expect(pending, isNotNull);
      await pending;

      TrainingService.clearCache();
      final reloaded = await service.getAllTrainingSessions();
      expect(reloaded.any((s) => s.id == 'fast-save-1'), isTrue);
    },
  );

  test(
    'post-save effects abort cleanly when clearCache advances epoch',
    () async {
      final service = TrainingService();
      await service.saveTrainingSession(buildSession('fast-save-2'));
      final pending = TrainingService.pendingPostSaveFuture;
      TrainingService.clearCache();
      await pending;
      expect(TrainingService.cacheEpoch, greaterThan(0));
    },
  );
}
