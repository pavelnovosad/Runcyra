import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';
import 'package:athletics_app/services/wellness/whoop_biometrics_engine_service.dart';
import 'package:athletics_app/widgets/whoop/habit_impact_analytics_sheet.dart';
import 'package:athletics_app/widgets/whoop/habit_impact_journal_sheet.dart';
import 'package:athletics_app/widgets/whoop/today_whoop_dashboard_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
  });

  group('Habit Impact Analytics & Journal UI Tests', () {
    testWidgets(
      'HabitImpactAnalyticsSheet renders minimalist UI, summary and filter tabs',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: HabitImpactAnalyticsSheet())),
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
        expect(find.text('+11 %'), findsWidgets);
        expect(find.text('-22 %'), findsWidgets);

        // Check segmented tabs
        expect(find.text('Všechny (6)'), findsOneWidget);
        expect(find.text('Pozitivní (2)'), findsOneWidget);
        expect(find.text('Negativní (4)'), findsOneWidget);

        // Check chart section
        expect(find.text('POSUN RECOVERY SCORE'), findsOneWidget);
        expect(find.text('+ Zlepšení'), findsOneWidget);
        expect(find.text('- Propad'), findsOneWidget);

        // Tap on Pozitivní (2)
        await tester.tap(find.text('Pozitivní (2)'));
        await tester.pumpAndSettle();

        // Positive habits should be present in details
        expect(
          find.text('+11 % hluboký spánek a klidnější dechová frekvence'),
          findsOneWidget,
        );
        expect(
          find.text('+7 % ranní autonomní stabilita (HRV +8 ms)'),
          findsOneWidget,
        );
        // Negative habit headline should be filtered out
        expect(
          find.text('-22 % průměrný propad regenerace (zvýšené noční RHR)'),
          findsNothing,
        );

        // Tap on Negativní (4)
        await tester.tap(find.text('Negativní (4)'));
        await tester.pumpAndSettle();

        // Negative habits should be present
        expect(
          find.text('-22 % průměrný propad regenerace (zvýšené noční RHR)'),
          findsOneWidget,
        );
        expect(find.text('-9 % snížení nočního HRV rMSSD'), findsOneWidget);
        // Positive habit headline should be filtered out
        expect(
          find.text('+11 % hluboký spánek a klidnější dechová frekvence'),
          findsNothing,
        );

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
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: HabitImpactJournalSheet())),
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
