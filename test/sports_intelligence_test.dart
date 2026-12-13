import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/training/training_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
  });

  test('SportsIntelligence calculations and reports', () async {
    final service = TrainingService();

    // An empty log must report "no data" rather than a neutral-looking 1.0,
    // which used to read as "your training is perfectly balanced".
    final emptyAnalysis = await service.analyzeSportsIntelligence();
    expect(emptyAnalysis.nextDayReadiness, isNotNull);
    expect(emptyAnalysis.acwr, 0.0);
    expect(emptyAnalysis.overloadStatusLabel, 'Not enough data');
    expect(emptyAnalysis.isOverloaded, isFalse);
    expect(emptyAnalysis.isStagnating, isFalse);

    // Save a couple of sessions to simulate some workload
    final now = DateTime.now();
    await service.saveTrainingSession(
      TrainingSession(
        id: 'session_1',
        dateTime: now.subtract(const Duration(days: 1)),
        distance: 10.0,
        duration: const Duration(minutes: 60),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 6,
        activityType: ActivityType.running,
      ),
    );

    await service.saveTrainingSession(
      TrainingSession(
        id: 'session_2',
        dateTime: now.subtract(const Duration(days: 3)),
        distance: 5.0,
        duration: const Duration(minutes: 30),
        heartRateZone: 2,
        paceZone: 2,
        perceivedExertion: 4,
        activityType: ActivityType.running,
      ),
    );

    final analysis = await service.analyzeSportsIntelligence();
    expect(analysis.acuteLoad, greaterThan(0));
    expect(analysis.chronicLoad, greaterThan(0));
    expect(analysis.acwr, greaterThan(0));
    expect(analysis.nextDayReadiness, isNotNull);
    expect(analysis.weeklySummaryReport, isNotEmpty);
    expect(analysis.monthlySummaryReport, isNotEmpty);
  });

  test('an unreliable ACWR never becomes an overload verdict', () async {
    // Arrange: a single hard session in an otherwise empty log. The chronic
    // window is a fixed 28 days, so the ratio is mechanically 4.0 — which used
    // to cost 25 readiness points under "kritické přetížení organismu".
    final service = TrainingService();
    final now = DateTime.now();
    await service.saveTrainingSession(
      TrainingSession(
        id: 'first_ever_session',
        dateTime: now.subtract(const Duration(days: 1)),
        distance: 18.0,
        duration: const Duration(minutes: 100),
        heartRateZone: 4,
        paceZone: 4,
        perceivedExertion: 9,
        averageHeartRate: 172,
        activityType: ActivityType.running,
      ),
    );

    // Act
    final analysis = await service.analyzeSportsIntelligence();

    // Assert
    expect(analysis.overloadStatusLabel, 'Not enough data');
    expect(analysis.isOverloaded, isFalse);
    expect(analysis.nextDayReadiness, greaterThan(60));
    expect(
      analysis.readinessDrivers.any((driver) => driver.contains('ACWR:')),
      isFalse,
      reason: 'the ratio must not be quoted while it is untrustworthy',
    );
    expect(analysis.weeklySummaryReport, contains('ACWR'));
    expect(
      analysis.weeklySummaryReport.contains('VAROVÁNÍ PŘETÍŽENÍ'),
      isFalse,
    );
  });
}
