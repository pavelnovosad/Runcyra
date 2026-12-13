import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/wellness_snapshot.dart';
import 'package:athletics_app/screens/profile/wellness_detail_screen.dart';
import 'package:athletics_app/widgets/wellness/wellness_dashboard_section.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  setUp(() async {
    await HapticService.init();
  });

  group('Recovery Dashboard Minimalist Modern Apple UI Tests', () {
    final now = DateTime.now();

    final testDailySummaries = List.generate(14, (index) {
      final date = now.subtract(Duration(days: 13 - index));
      return WellnessDailySummary(
        date: date,
        readinessScore: 82 + (index % 5),
        sleepMinutes: (460 + (index % 40)).toDouble(),
        steps: 8500 + (index * 200),
        exerciseMinutes: 45.0 + (index % 15),
        hrv: 62.0 + (index % 8),
        restingHr: 52.0 - (index % 3),
        respiratoryRate: 14.2,
        sleepStartMinutes: 1380,
        sleepEndMinutes: 420,
      );
    });

    final testSnapshot = WellnessSnapshot(
      readinessScore: 86,
      readinessTitle: 'Vysoká připravenost na zátěž',
      morningBrief:
          'Autonomní nervový systém vykazuje silný zotavovací trend. Dnes je vhodné tréninkové okno.',
      recoverySummary:
          'Stabilní noční HRV a nízká klidová tepová frekvence signalizují optimální zotavení.',
      refreshedAt: now,
      isLive: true,
      recoveryDebt: 0.0,
      dailySummaries: testDailySummaries,
      actionPlan: const WellnessActionPlan(
        title: 'Kvalitní tempový trénink',
        label: 'Optimální adaptace',
        body:
            'Centrální nervový systém je odpočatý. Můžete zařadit plánované tempo nebo intervaly.',
        trainingContext:
            'Doporučená zátěž: střední až vysoká intenzita (Zóna 3-4).',
      ),
      sleepNeed: const WellnessSleepNeed(
        recommendedMinutes: 480,
        baselineMinutes: 480,
        label: '8h 00m cíl',
        summary: 'Pravidelný spánkový rytmus pokrývá tréninkovou zátěž.',
        strainAdjustmentMinutes: 15,
        debtAdjustmentMinutes: 0,
      ),
      strainTarget: const WellnessStrainTarget(
        target: 14.5,
        minimum: 8.0,
        optimalLow: 12.0,
        optimalHigh: 16.0,
        cap: 18.0,
        label: 'Optimální stimulace',
        summary: 'Cílový strain pro dnešní den bez rizika přetrénování.',
      ),
      confidence: const WellnessConfidence(
        score: 92,
        label: 'Vysoká přesnost',
        summary:
            'Dostatek synchronizovaných dat z Apple Health za posledních 14 dní.',
        missingSignals: [],
      ),
      weeklyReview: const WellnessWeeklyReview(
        averageReadiness: 84,
        bestDayLabel: 'Pátek',
        bestDayScore: 91,
        worstDayLabel: 'Pondělí',
        worstDayScore: 74,
        limitingFactor: 'Spánkový deficit z nedělní noci',
      ),
      scoreDrivers: const [
        WellnessScoreDriver(
          label: 'HRV baseline',
          impact: 5,
          positive: true,
          detail: 'Noční variabilita je 8% nad dlouhodobým průměrem.',
        ),
        WellnessScoreDriver(
          label: 'Klidová TF',
          impact: 3,
          positive: true,
          detail: 'Klidový tep zůstává v nejnižším kvantilu.',
        ),
      ],
      alerts: const [
        WellnessAlert(
          title: 'Stabilní regenerační křivka',
          body: 'Nervový systém bez známek kumulativní únavy.',
          severity: WellnessAlertSeverity.info,
        ),
      ],
      sleepCoach: const WellnessSleepCoach(
        title: 'Pravidelnost spánku',
        body: 'Udržujte večerní rutinu.',
        targetBedtime: '22:30',
        regularityGapMinutes: 15,
      ),
      highlights: const [
        WellnessHighlight(
          label: 'Průměrné HRV',
          value: '66 ms',
          detail: 'Posledních 14 dní',
        ),
        WellnessHighlight(
          label: 'Průměrný spánek',
          value: '7.8 h',
          detail: 'Kvalitní regenerace',
        ),
      ],
      metrics: const [
        WellnessMetric(
          label: 'Noční HRV',
          value: '68',
          unit: 'ms',
          status: 'Výborné',
          progress: 0.85,
          trend: WellnessTrend.rising,
          context: 'Vyšší variabilita značí dominanci parasympatiku.',
        ),
        WellnessMetric(
          label: 'Klidová TF',
          value: '50',
          unit: 'bpm',
          status: 'Nízká',
          progress: 0.90,
          trend: WellnessTrend.falling,
          context: 'Srdce pracuje efektivně bez známek stresu.',
        ),
      ],
      breakdown: const [
        WellnessScoreBreakdown(
          label: 'Autonomní tonus (HRV)',
          score: 88,
          detail: 'Největší váha v celkovém skóre regenerace.',
        ),
        WellnessScoreBreakdown(
          label: 'Délka a kvalita spánku',
          score: 84,
          detail: 'Dostatečný hluboký spánek pro svalovou obnovu.',
        ),
      ],
      insights: const [
        WellnessInsight(
          title: 'Optimální připravenost na výkon',
          body:
              'Dnešní regenerační profil umožňuje absolvovat klíčové tréninky týdne.',
        ),
      ],
    );

    const testSources = <WellnessSourceInfo>[
      WellnessSourceInfo(
        type: WellnessSourceType.appleHealth,
        name: 'Apple Health',
        status: WellnessSourceStatus.available,
        summary: 'Connected',
        detail: 'Sync active',
        isConnected: true,
        isDetected: true,
      ),
    ];

    testWidgets('renders Recovery Dashboard with clean Apple Minimalist UI', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: WellnessDetailScreen(
            snapshot: testSnapshot,
            sources: testSources,
            functionalAgeInsight: null,
            onOpenSources: () {},
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 400));

      // 1. Verify AppBar and header typography
      expect(find.text('Recovery Dashboard'), findsOneWidget);
      expect(find.text('TELEMETRIE REGENERACE'), findsWidgets);

      // 2. Verify score and readiness title
      expect(find.text('86'), findsWidgets);
      expect(find.text('Vysoká připravenost na zátěž'), findsWidgets);

      // 3. Verify clean range selector options
      expect(find.textContaining('7'), findsWidgets);
      expect(find.textContaining('14'), findsWidgets);
      expect(find.textContaining('30'), findsWidgets);

      // 4. Verify modern Apple score drivers and action cards
      expect(find.text('Kvalitní tempový trénink'), findsWidgets);
      expect(find.text('HRV baseline'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);

      // 5. Verify no AI sci-fi cockpit text
      expect(find.text('Daily Recovery Cockpit'), findsNothing);
      expect(find.text('Denní kokpit regenerace'), findsNothing);
    });

    testWidgets('renders WellnessCockpitCard with Apple telemetry standards', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WellnessCockpitCard(
              snapshot: testSnapshot,
              functionalAgeInsight: null,
              onOpenDetails: () {},
              onOpenSources: () {},
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('86'), findsWidgets);
      expect(find.text('/100'), findsOneWidget);
      expect(find.text('Vysoká připravenost na zátěž'), findsOneWidget);
      expect(find.text('TELEMETRIE REGENERACE'), findsOneWidget);
      expect(find.text('READY'), findsOneWidget);
    });
  });
}
