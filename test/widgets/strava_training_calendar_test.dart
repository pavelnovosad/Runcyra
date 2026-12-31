import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:athletics_app/models/training_session.dart';
import 'package:athletics_app/widgets/calendar/activity_calendar.dart';
import 'package:athletics_app/screens/training/training_calendar_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await HapticService.init();
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
  });

  group('Strava Training Log & Calendar UI Tests', () {
    test('StravaSportPalette assigns iconic Strava sport colors & icons', () {
      // Strava signature orange for running
      expect(
        StravaSportPalette.colorFor(ActivityType.running),
        equals(StravaSportPalette.runOrange),
      );
      expect(
        StravaSportPalette.colorFor(ActivityType.trailRunning),
        equals(StravaSportPalette.runOrange),
      );

      // Strava cyan/blue for cycling
      expect(
        StravaSportPalette.colorFor(ActivityType.cycling),
        equals(StravaSportPalette.rideCyan),
      );
      expect(
        StravaSportPalette.colorFor(ActivityType.mountainBiking),
        equals(StravaSportPalette.rideCyan),
      );

      // Strava gold/amber for workouts & gym
      expect(
        StravaSportPalette.colorFor(ActivityType.strengthTraining),
        equals(StravaSportPalette.strengthAmber),
      );
      expect(
        StravaSportPalette.colorFor(ActivityType.workout),
        equals(StravaSportPalette.strengthAmber),
      );

      // Strava forest green for walking & hiking
      expect(
        StravaSportPalette.colorFor(ActivityType.walking),
        equals(StravaSportPalette.walkGreen),
      );

      // Strava teal for swimming
      expect(
        StravaSportPalette.colorFor(ActivityType.swimming),
        equals(StravaSportPalette.swimTeal),
      );

      // Icons
      expect(
        StravaSportPalette.iconFor(ActivityType.running),
        equals(Icons.directions_run_rounded),
      );
      expect(
        StravaSportPalette.iconFor(ActivityType.cycling),
        equals(Icons.directions_bike_rounded),
      );
    });

    test('StravaCalendarMetric extracts & formats values correctly', () {
      final session = TrainingSession(
        id: 'test_session_1',
        dateTime: DateTime(2026, 10, 27, 7, 30),
        distance: 12.0,
        duration: const Duration(minutes: 54, seconds: 20),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 7,
        elevationGain: 145.0,
      );

      // Distance
      expect(StravaCalendarMetric.distance.valueOf(session), equals(12.0));
      expect(
        StravaCalendarMetric.distance.formatValue(session, compact: true),
        equals('12'),
      );
      expect(
        StravaCalendarMetric.distance.formatValue(session, compact: false),
        equals('12.0 km'),
      );

      // Duration
      expect(StravaCalendarMetric.duration.valueOf(session), equals(54.0));
      expect(
        StravaCalendarMetric.duration.formatValue(session, compact: true),
        equals('54m'),
      );

      // Elevation
      expect(StravaCalendarMetric.elevation.valueOf(session), equals(145.0));
      expect(
        StravaCalendarMetric.elevation.formatValue(session, compact: true),
        equals('145'),
      );
      expect(
        StravaCalendarMetric.elevation.formatValue(session, compact: false),
        equals('+145 m'),
      );
    });

    testWidgets(
      'StravaActivityBubble renders with proportional scaling & color',
      (tester) async {
        final session = TrainingSession(
          id: 'bubble_session',
          dateTime: DateTime(2026, 10, 27, 8, 0),
          distance: 10.0,
          duration: const Duration(minutes: 45),
          heartRateZone: 3,
          paceZone: 3,
          perceivedExertion: 6,
          activityType: ActivityType.running,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: StravaActivityBubble(
                  session: session,
                  metric: StravaCalendarMetric.distance,
                  maxMetricValue: 20.0,
                  minDiameter: 26.0,
                  maxDiameter: 44.0,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(StravaActivityBubble), findsOneWidget);
        expect(find.text('10'), findsOneWidget);
      },
    );

    testWidgets('StravaWeeklyLogView renders weekly rows with totals', (
      tester,
    ) async {
      final date = DateTime(2026, 10, 27);
      final sessionsByDate = <DateTime, List<TrainingSession>>{
        date: [
          TrainingSession(
            id: 's1',
            dateTime: date,
            distance: 15.0,
            duration: const Duration(hours: 1, minutes: 12),
            heartRateZone: 3,
            paceZone: 3,
            perceivedExertion: 7,
            elevationGain: 120.0,
            activityType: ActivityType.running,
          ),
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StravaWeeklyLogView(
                focusedMonth: DateTime(2026, 10, 1),
                selectedDate: date,
                onDayTap: (_) {},
                trainingSessionsByDate: sessionsByDate,
                mealEntriesByDate: const {},
                hydrationEntriesByDate: const {},
                supplementEntriesByDate: const {},
                metric: StravaCalendarMetric.distance,
              ),
            ),
          ),
        ),
      );

      // Verify days of week headers
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Tue'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);

      // Verify week total
      expect(find.text('15.0 km'), findsOneWidget);

      // Verify legend
      expect(find.text('Run'), findsOneWidget);
      expect(find.text('Ride'), findsOneWidget);
    });

    testWidgets('DayActivitySheet renders Strava 4-metric workout card', (
      tester,
    ) async {
      final date = DateTime(2026, 10, 27);
      final session = TrainingSession(
        id: 's_detail',
        dateTime: DateTime(2026, 10, 27, 7, 0),
        distance: 10.42,
        duration: const Duration(minutes: 47, seconds: 15),
        heartRateZone: 3,
        paceZone: 3,
        perceivedExertion: 8,
        elevationGain: 125.0,
        averageHeartRate: 156.0,
        activityType: ActivityType.running,
        notes: 'Ranní intervalový běh',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DayActivitySheet(
              date: date,
              trainingSessions: [session],
              mealEntries: const [],
              hydrationEntries: const [],
              supplementEntries: const [],
            ),
          ),
        ),
      );

      // Verify workout title
      expect(find.text('Ranní intervalový běh'), findsOneWidget);

      // Verify Strava sport badge
      expect(find.text('RUN'), findsOneWidget);

      // Verify Strava 4 metrics
      expect(find.text('10.42 km'), findsOneWidget);
      expect(find.text('4:32 /km'), findsOneWidget);
      expect(find.text('47m'), findsWidgets);
      expect(find.text('+125 m'), findsWidgets);

      // Verify HR & Exertion
      expect(find.text('156 bpm'), findsOneWidget);
      expect(find.text('Z3'), findsOneWidget);
      expect(find.text('Effort: 8/10'), findsOneWidget);
    });

    testWidgets('TrainingCalendarScreen renders with Strava controls deck', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: TrainingCalendarScreen()),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // View mode switcher exists
      expect(find.text('Log'), findsOneWidget);
      expect(find.text('Month'), findsOneWidget);
      expect(find.text('Calendar'), findsWidgets);

      // Metric switcher exists
      expect(find.text('km'), findsWidgets);
      expect(find.text('time'), findsOneWidget);
      expect(find.text('m'), findsWidgets);

      // Sport filters exist
      expect(find.text('All sports'), findsOneWidget);
      expect(find.text('Running'), findsWidgets);
      expect(find.text('Cycling'), findsWidgets);
    });
  });
}
