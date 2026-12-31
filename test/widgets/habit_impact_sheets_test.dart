import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/wellness/wellness_service.dart';
import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';
import 'package:athletics_app/widgets/whoop/habit_impact_analytics_sheet.dart';
import 'package:athletics_app/widgets/whoop/habit_impact_journal_sheet.dart';
import 'package:athletics_app/widgets/whoop/today_whoop_dashboard_card.dart';

class _FakeWellnessService extends Fake implements WellnessService {
  _FakeWellnessService(this._snapshot);
  final WellnessSnapshot _snapshot;

  @override
  Future<WellnessSnapshot> getSnapshot({bool forceRefresh = false}) async =>
      _snapshot;
}

WellnessSnapshot _emptySnapshot() => WellnessSnapshot(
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
    SecureStorageService.instance.setMockInitialized();
  });

  group('Habit Impact Analytics & Journal UI Tests', () {
    testWidgets(
      'HabitImpactAnalyticsSheet renders minimalist UI, honest empty state and filter tabs',
      (tester) async {
        final fakeWellness = _FakeWellnessService(_emptySnapshot());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HabitImpactAnalyticsSheet(wellnessService: fakeWellness),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Check header title and subtitle
        expect(find.text('Vliv návyků na regeneraci'), findsOneWidget);
        expect(
          find.text('CYRA PULSE • BIOMETRICKÝ VLIV NÁVYKŮ'),
          findsOneWidget,
        );
        expect(
          find.text('30denní statistická korelace s Recovery Score a HRV'),
          findsOneWidget,
        );

        // Check executive summary cards
        expect(find.text('MAX PŘÍNOS'), findsOneWidget);
        expect(find.text('MAX PROPAD'), findsOneWidget);
        expect(find.text('HORIZONT'), findsOneWidget);

        // Check honest zero-paired-day state (no fabricated mock deltas)
        expect(find.text('Všechny (0)'), findsOneWidget);
        expect(find.text('Pozitivní (0)'), findsOneWidget);
        expect(find.text('Negativní (0)'), findsOneWidget);
        expect(find.text('Not enough paired days yet'), findsOneWidget);

        // Tap through filter tabs without crashing
        await tester.tap(find.text('Pozitivní (0)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Negativní (0)'));
        await tester.pumpAndSettle();

        // Bottom action button exists
        expect(
          find.text('Zaznamenat dnešní check-in návyků →'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'HabitImpactJournalSheet renders rapid habit switches and save button',
      (tester) async {
        final fakeWellness = _FakeWellnessService(_emptySnapshot());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: HabitImpactJournalSheet(wellnessService: fakeWellness),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header checks
        expect(find.text('CYRA PULSE • DENÍK NÁVYKŮ'), findsOneWidget);
        expect(find.text('Ranní Check-in návyků'), findsOneWidget);

        // Check rapid switches exist
        expect(find.text('Kofein po 14:00'), findsWidgets);
        expect(find.text('Alkohol večer'), findsWidgets);
        expect(find.text('Hořčík / Melatonin'), findsWidgets);
        expect(find.text('Studená sprcha / Otužování'), findsWidgets);
        expect(find.text('Modré světlo / Mobil v posteli'), findsWidgets);

        // Check save button
        expect(find.text('Uložit ranní návyky'), findsOneWidget);

        // Check correlation analysis section
        expect(find.text('KORELAČNÍ ANALÝZA VLIVU NÁVYKŮ'), findsOneWidget);
        expect(find.text('30denní graf →'), findsOneWidget);

        // Toggle one switch and verify interaction
        final switches = find.byType(Switch);
        expect(switches, findsNWidgets(5));

        await tester.tap(switches.first);
        await tester.pumpAndSettle();

        // Tap save button
        await tester.tap(find.text('Uložit ranní návyky'));
        await tester.pumpAndSettle();

        expect(
          find.text('Ranní návyky uloženy do biometrického deníku'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'CyraPulseDashboardCard displays habit impact launcher and preview banner',
      (tester) async {
        final snapshot = WhoopBiometricsEngineService.instance
            .calculateSnapshot(
              todayHrv: 68.0,
              pastHrvs: const [65.0, 70.0, 68.0],
              todayRhr: 52.0,
              pastRhrs: const [53.0, 52.0, 54.0],
              actualSleepMinutes: 460,
              todayRespiratoryRate: 14.1,
              pastRespiratoryRates: const [14.0, 14.2],
              explicitDayStrain: 12.4,
              hasSufficientData: true,
            );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CyraPulseDashboardCard(initialSnapshot: snapshot),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Check habit journal launcher button in header
        expect(find.text('Deník návyků'), findsOneWidget);

        // Check 30-day habit impact preview banner
        expect(find.text('Vliv návyků na regeneraci'), findsOneWidget);
        expect(find.text('30denní přehled'), findsOneWidget);
      },
    );
  });
}
