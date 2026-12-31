import 'package:athletics_app/models/habit_models.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/habits/habit_impact_service.dart';
import 'package:athletics_app/services/habits/habit_service.dart';
import 'package:athletics_app/services/wellness/sleep_command_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWellnessService extends Fake implements WellnessService {
  _FakeWellnessService(this._snapshot);
  final WellnessSnapshot _snapshot;

  @override
  Future<WellnessSnapshot> getSnapshot({bool forceRefresh = false}) async =>
      _snapshot;
}

WellnessSnapshot _disconnectedSnapshot() => WellnessSnapshot(
  readinessTitle: 'Pending',
  readinessScore: 0,
  recoverySummary: 'No data',
  morningBrief: 'Connect a device',
  refreshedAt: DateTime(2026, 4, 1),
  metrics: const [],
  insights: const [],
  highlights: const [],
  breakdown: const [],
  dailySummaries: const [],
  actionPlan: const WellnessActionPlan(
    label: 'Pending',
    title: 'Pending',
    body: 'Connect',
    trainingContext: '',
  ),
  confidence: const WellnessConfidence(
    score: 0,
    label: 'Low',
    summary: 'None',
    missingSignals: ['Sleep'],
  ),
  alerts: const [],
  scoreDrivers: const [],
  weeklyReview: const WellnessWeeklyReview(
    averageReadiness: 0,
    bestDayLabel: '-',
    bestDayScore: 0,
    worstDayLabel: '-',
    worstDayScore: 0,
    limitingFactor: 'No data',
  ),
  sleepCoach: const WellnessSleepCoach(
    title: 'Sleep',
    body: '',
    targetBedtime: '23:00',
    regularityGapMinutes: 0,
  ),
  sleepNeed: const WellnessSleepNeed(
    recommendedMinutes: 480,
    baselineMinutes: 480,
    strainAdjustmentMinutes: 0,
    debtAdjustmentMinutes: 0,
    label: 'Baseline',
    summary: '',
  ),
  strainTarget: const WellnessStrainTarget(
    target: 10,
    minimum: 8,
    optimalLow: 9,
    optimalHigh: 12,
    cap: 15,
    label: 'Moderate',
    summary: '',
  ),
  isLive: false,
  recoveryDebt: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HabitService.clearCache();
    SleepCommandService.clearCache();
  });

  test(
    'RecoveryCheckIn JSON preserves optional sleepMinutes and restingHr',
    () {
      final original = RecoveryCheckIn(
        date: DateTime(2026, 4, 1),
        energy: 4,
        mood: 4,
        soreness: 2,
        stress: 2,
        sleepQuality: 5,
        note: 'Good rest',
        sleepMinutes: 465,
        restingHr: 49,
      );
      final decoded = RecoveryCheckIn.fromJson(original.toJson());
      expect(decoded.sleepMinutes, 465);
      expect(decoded.restingHr, 49);
      expect(decoded.readinessSignal, original.readinessSignal);

      final legacy = RecoveryCheckIn.fromJson({
        'date': '2026-04-01T00:00:00.000',
        'energy': 3,
        'mood': 3,
        'soreness': 3,
        'stress': 3,
        'sleepQuality': 3,
        'note': '',
      });
      expect(legacy.sleepMinutes, isNull);
      expect(legacy.restingHr, isNull);
    },
  );

  test(
    'SleepCommandService returns uncalibrated empty state when disconnected without check-in',
    () async {
      final service = SleepCommandService(
        wellnessService: _FakeWellnessService(_disconnectedSnapshot()),
        habitService: HabitService(),
      );
      final snap = await service.build(forceRefresh: true);
      expect(snap.isUncalibrated, isTrue);
      expect(snap.sleepScore, 0);
      expect(snap.nextDayProtectionScore, 0);
      expect(snap.sleepLabel, 'No sleep data yet');
      final precision = snap.metrics.firstWhere(
        (m) => m.label == 'Bedtime precision',
      );
      expect(precision.value, '—');
      expect(precision.status, 'Unavailable');
    },
  );

  test(
    'SleepCommandService uses subjective check-in fallback without faking bedtime precision',
    () async {
      final habits = HabitService();
      await habits.saveRecoveryCheckIn(
        RecoveryCheckIn(
          date: DateTime.now(),
          energy: 4,
          mood: 4,
          soreness: 2,
          stress: 2,
          sleepQuality: 5,
          note: '',
          sleepMinutes: 480,
          restingHr: 52,
        ),
      );
      final service = SleepCommandService(
        wellnessService: _FakeWellnessService(_disconnectedSnapshot()),
        habitService: habits,
      );
      final snap = await service.build(forceRefresh: true);
      expect(snap.isUncalibrated, isFalse);
      expect(snap.isSubjectiveOnly, isTrue);
      expect(snap.sleepScore, greaterThan(0));
      expect(snap.nextDayProtectionScore, greaterThan(0));
      final precision = snap.metrics.firstWhere(
        (m) => m.label == 'Bedtime precision',
      );
      expect(precision.value, '—');
      expect(precision.status, 'Unavailable');
    },
  );

  test(
    'HabitImpactService builds subjective biometrics fallback and omits 0 ms HRV claims',
    () async {
      final now = DateTime(2026, 4, 10);
      final d1 = now.subtract(const Duration(days: 2));
      final d2 = now.subtract(const Duration(days: 1));
      final d3 = now;

      final service = HabitImpactService.instance;
      final checkIns = [
        RecoveryCheckIn(
          date: d1,
          energy: 5,
          mood: 5,
          soreness: 1,
          stress: 1,
          sleepQuality: 5,
          note: '',
        ),
        RecoveryCheckIn(
          date: d2,
          energy: 2,
          mood: 2,
          soreness: 4,
          stress: 4,
          sleepQuality: 2,
          note: '',
        ),
        RecoveryCheckIn(
          date: d3,
          energy: 5,
          mood: 4,
          soreness: 2,
          stress: 2,
          sleepQuality: 4,
          note: '',
        ),
      ];

      final map = service.buildExternalDailyBiometrics(
        summaries: const [],
        checkIns: checkIns,
      );
      expect(map.length, 3);
      expect(map.values.every((v) => v.hrv == 0), isTrue);

      await service.saveCheckIn(
        HabitCheckInEntry(date: d1, magnesiumSupplements: true),
      );
      await service.saveCheckIn(
        HabitCheckInEntry(date: d2, magnesiumSupplements: false),
      );
      await service.saveCheckIn(
        HabitCheckInEntry(date: d3, magnesiumSupplements: true),
      );

      final reports = await service.computeImpactReports(
        externalDailyBiometrics: map,
      );
      expect(reports, isNotEmpty);
      final mag = reports.firstWhere((r) => r.habitKey == 'magnesium');
      expect(mag.recoveryDeltaPercent, greaterThan(0));
      expect(mag.headline, isNot(contains('0 ms HRV')));
    },
  );
}
