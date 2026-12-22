import 'package:athletics_app/services/app_refresh_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_plan_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TrainingPlanService.clearCache();
    try {
      await SecureStorageService.instance.init();
    } catch (error) {
      debugPrint('SecureStorageService init skipped in unit test: $error');
    }
  });

  test(
    'AppRefreshService.resetAccountSession synchronously increments accountEpoch and revision',
    () {
      final beforeEpoch = AppRefreshService.instance.accountEpoch.value;
      final beforeRevision = AppRefreshService.instance.revision.value;

      AppRefreshService.instance.resetAccountSession();

      expect(AppRefreshService.instance.accountEpoch.value, beforeEpoch + 1);
      expect(AppRefreshService.instance.revision.value, beforeRevision + 1);
    },
  );

  test(
    'TrainingPlanService.clearCache invalidates in-flight autoRefreshCurrentCoachWeek',
    () async {
      final service = TrainingPlanService();
      final inFlight = service.autoRefreshCurrentCoachWeek(
        reason: 'pre-signout refresh',
      );
      TrainingPlanService.clearCache();

      final result = await inFlight;
      expect(result, isNull);
    },
  );
}
