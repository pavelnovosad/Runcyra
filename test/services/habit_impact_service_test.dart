import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/habits/habit_impact_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HabitImpactService Tests', () {
    final service = HabitImpactService.instance;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      SecureStorageService.instance.setMockInitialized();
    });

    test('Saves and retrieves daily habit check-in correctly', () async {
      final today = DateTime.now();
      final entry = HabitCheckInEntry(
        date: today,
        caffeineAfter14: true,
        alcoholEvening: false,
        magnesiumSupplements: true,
        coldShower: true,
        lateScreens: false,
      );

      await service.saveCheckIn(entry);
      final retrieved = await service.getCheckInForDate(today);

      expect(retrieved.caffeineAfter14, isTrue);
      expect(retrieved.alcoholEvening, isFalse);
      expect(retrieved.magnesiumSupplements, isTrue);
      expect(retrieved.coldShower, isTrue);
      expect(retrieved.lateScreens, isFalse);
    });

    test(
      'Computes impact reports with clear positive and negative correlations',
      () async {
        await service.seedForTesting();
        final checkIns = await service.getCheckIns();
        final biometrics = service.generateTestBiometrics(checkIns);
        final reports = await service.computeImpactReports(
          externalDailyBiometrics: biometrics,
        );

        expect(reports.length, equals(5));

        final magnesium = reports.firstWhere((r) => r.habitKey == 'magnesium');
        expect(magnesium.isPositive, isTrue);
        expect(magnesium.recoveryDeltaPercent, greaterThan(0));
        expect(magnesium.hrvDeltaMs, greaterThan(0));
        expect(magnesium.headline, contains('🟢'));

        final alcohol = reports.firstWhere((r) => r.habitKey == 'alcohol');
        expect(alcohol.isPositive, isFalse);
        expect(alcohol.recoveryDeltaPercent, lessThan(0));
        expect(alcohol.headline, contains('🔴'));
      },
    );
  });
}
