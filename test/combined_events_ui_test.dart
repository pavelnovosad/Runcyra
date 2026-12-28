import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/screens/social/combined_events_screen.dart';

class MockUnityWidgetController extends Fake implements UnityWidgetController {
  final List<String> calls = [];

  @override
  Future<void>? postMessage(
    String gameObject,
    dynamic methodName,
    dynamic message,
  ) {
    calls.add('$gameObject/$methodName:$message');
    return null;
  }

  @override
  Future<void>? pause() {
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('cs', null);
    await initializeDateFormatting('de', null);
  });

  late MockUnityWidgetController mockController;
  late GameModeAthlete testAthlete;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();

    mockController = MockUnityWidgetController();
    UnityBridge.instance.setController(mockController);
    testAthlete = GameModeAthlete.defaultFor('Hero');
  });

  tearDown(() {
    UnityBridge.instance.setController(null);
  });

  group('CombinedEventsScreen Widget Tests', () {
    testWidgets('renders Lobby View initially and starts event', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: CombinedEventsScreen(athlete: testAthlete)),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify header and UI elements
      expect(find.text('Combined Events'.toUpperCase()), findsOneWidget);
      expect(find.text('Rivals'), findsOneWidget);
      expect(find.text('COMPETITION TYPE'), findsOneWidget);
      expect(find.text('Start Combined Event'), findsOneWidget);

      // Verify Decathlon is active by default
      expect(find.text('Decathlon'), findsOneWidget);

      // Tap Heptathlon
      final heptathlonFinder = find.text('Heptathlon');
      await tester.tap(heptathlonFinder);
      await tester.pump();

      // Tap Start Combined Event button
      final startButtonFinder = find.text('Start Combined Event');
      await tester.tap(startButtonFinder);
      await tester.pump();

      // Verify StartCombinedEvent was called
      expect(mockController.calls, isNotEmpty);
      final startCall = mockController.calls.last;
      expect(startCall, contains('WorldBridge/StartCombinedEvent'));

      final payloadStr = startCall
          .split('WorldBridge/StartCombinedEvent:')
          .last;
      final payload = jsonDecode(payloadStr) as Map<String, dynamic>;
      expect(payload['heptathlon'], true);
      expect(payload['rivalCount'], 7); // default slider value
      expect(payload['seed'], isNotNull);
    });

    testWidgets(
      'enters Minigame View and performs track performance submission',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(home: CombinedEventsScreen(athlete: testAthlete)),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Inject state update representing active Decathlon (100 m event)
        UnityBridge.instance.receive(
          jsonEncode({
            'type': 'combined_event_update',
            'active': true,
            'complete': false,
            'heptathlon': false,
            'eventLabel': '100 m',
            'measure': 'TrackSeconds',
            'eventIndex': 0,
            'eventCount': 10,
            'total': 0,
            'projected': 0,
            'rank': 1,
            'lastPoints': 0,
            'lastMark': 0.0,
            'standings': [
              {'name': 'Hero', 'isPlayer': true, 'points': 0, 'rank': 1},
            ],
          }),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Verify active screen elements
        expect(find.text('CURRENT EVENT 1 / 10'), findsOneWidget);
        expect(find.text('100 M'), findsOneWidget);
        expect(find.text('TOTAL SCORE'), findsOneWidget);

        // Click submit
        final submitButton = find.text('SUBMIT PERFORMANCE');
        expect(submitButton, findsOneWidget);
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();

        // Verify feedback
        final feedbackFinder = find.byWidgetPredicate((widget) {
          if (widget is Text) {
            final data = widget.data ?? '';
            return data == 'Perfect Attempt!' ||
                data == 'Good Attempt' ||
                data == 'Poor Attempt' ||
                data == 'Foul!';
          }
          return false;
        });
        expect(feedbackFinder, findsOneWidget);

        // Wait for submission timer
        await tester.pump(const Duration(milliseconds: 1100));

        // Verify SubmitCombinedTrackResult was called with computed seconds
        final trackCall = mockController.calls.firstWhere(
          (c) => c.contains('SubmitCombinedTrackResult'),
        );
        expect(trackCall, isNotNull);
        final trackPayloadStr = trackCall
            .split('WorldBridge/SubmitCombinedTrackResult:')
            .last;
        final trackPayload =
            jsonDecode(trackPayloadStr) as Map<String, dynamic>;
        expect(trackPayload['seconds'], isNotNull);
        expect(trackPayload['seconds'], isA<double>());
      },
    );

    testWidgets(
      'enters Minigame View and performs field event attempt submission',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(home: CombinedEventsScreen(athlete: testAthlete)),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Inject state update representing active Shot Put
        UnityBridge.instance.receive(
          jsonEncode({
            'type': 'combined_event_update',
            'active': true,
            'complete': false,
            'heptathlon': false,
            'eventLabel': 'Shot Put',
            'measure': 'ThrowMetres',
            'eventIndex': 2,
            'eventCount': 10,
            'total': 680,
            'projected': 6800,
            'rank': 2,
            'lastPoints': 680,
            'lastMark': 0.0,
            'standings': [
              {'name': 'Rival A', 'isPlayer': false, 'points': 710, 'rank': 1},
              {'name': 'Hero', 'isPlayer': true, 'points': 680, 'rank': 2},
            ],
          }),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('SHOT PUT'), findsOneWidget);
        expect(
          find.textContaining('Wind:'),
          findsOneWidget,
        ); // randomised on receipt

        final submitButton = find.text('SUBMIT ATTEMPT');
        expect(submitButton, findsOneWidget);
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();

        await tester.pump(const Duration(milliseconds: 1100));

        // Verify SubmitCombinedFieldResult was called
        final fieldCall = mockController.calls.firstWhere(
          (c) => c.contains('SubmitCombinedFieldResult'),
        );
        expect(fieldCall, isNotNull);
        final fieldPayloadStr = fieldCall
            .split('WorldBridge/SubmitCombinedFieldResult:')
            .last;
        final fieldPayload =
            jsonDecode(fieldPayloadStr) as Map<String, dynamic>;
        expect(fieldPayload['fieldEvent'], equals('ShotPut'));
        expect(fieldPayload['inputQuality'], isNotNull);
        expect(fieldPayload['wind'], isNotNull);
        expect(fieldPayload['altitude'], isNotNull);
      },
    );

    testWidgets(
      'enters Minigame View and performs Long Jump (cm track-like) submission',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(home: CombinedEventsScreen(athlete: testAthlete)),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Inject state update representing active Long Jump
        UnityBridge.instance.receive(
          jsonEncode({
            'type': 'combined_event_update',
            'active': true,
            'complete': false,
            'heptathlon': false,
            'eventLabel': 'Long Jump',
            'measure': 'JumpCentimetres',
            'eventIndex': 1,
            'eventCount': 10,
            'total': 900,
            'projected': 9000,
            'rank': 1,
            'lastPoints': 900,
            'lastMark': 0.0,
            'standings': [
              {'name': 'Hero', 'isPlayer': true, 'points': 900, 'rank': 1},
            ],
          }),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('LONG JUMP'), findsOneWidget);

        final submitButton = find.text('SUBMIT ATTEMPT');
        expect(submitButton, findsOneWidget);
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();

        await tester.pump(const Duration(milliseconds: 1100));

        // Verify that SubmitCombinedTrackResult was called for Long Jump
        final trackCall = mockController.calls.firstWhere(
          (c) => c.contains('SubmitCombinedTrackResult'),
        );
        expect(trackCall, isNotNull);
        final trackPayloadStr = trackCall
            .split('WorldBridge/SubmitCombinedTrackResult:')
            .last;
        final trackPayload =
            jsonDecode(trackPayloadStr) as Map<String, dynamic>;
        expect(
          trackPayload['seconds'],
          isNotNull,
        ); // Long Jump uses seconds payload field for cm
      },
    );

    testWidgets('displays Leaderboard Outcome and exits', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: CombinedEventsScreen(athlete: testAthlete)),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Inject completed state
      UnityBridge.instance.receive(
        jsonEncode({
          'type': 'combined_event_update',
          'active': true,
          'complete': true,
          'heptathlon': false,
          'eventLabel': '',
          'measure': 'TrackSeconds',
          'eventIndex': 10,
          'eventCount': 10,
          'total': 8150,
          'projected': 8150,
          'rank': 1,
          'lastPoints': 850,
          'lastMark': 0.0,
          'standings': [
            {'name': 'Hero', 'isPlayer': true, 'points': 8150, 'rank': 1},
            {'name': 'Rival A', 'isPlayer': false, 'points': 7920, 'rank': 2},
          ],
        }),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify completed UI
      expect(find.text('FINISHED'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('8150'), findsOneWidget);
      expect(find.text('STANDINGS'), findsOneWidget);
      expect(find.text('Hero'), findsOneWidget);
      expect(find.text('Rival A'), findsOneWidget);
      expect(find.text('8150 pts'), findsOneWidget);
      expect(find.text('7920 pts'), findsOneWidget);

      final dismissButton = find.text('DISMISS');
      expect(dismissButton, findsOneWidget);
      await tester.tap(dismissButton);
      await tester.pump();

      // Verify FinishCombinedEvent called
      expect(
        mockController.calls.any((c) => c.contains('FinishCombinedEvent')),
        isTrue,
      );
    });

    testWidgets('supports Czech and German localization', (
      WidgetTester tester,
    ) async {
      // 1. Czech Localisation Test
      await AppLocaleController.instance.setLocaleCode('cs');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('cs'),
          supportedLocales: const [Locale('en'), Locale('cs'), Locale('de')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: CombinedEventsScreen(athlete: testAthlete),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Víceboje'.toUpperCase()), findsOneWidget);
      expect(find.text('Soupeři'), findsOneWidget);
      expect(find.text('Spustit víceboj'), findsOneWidget);

      // 2. German Localisation Test
      await AppLocaleController.instance.setLocaleCode('de');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: const [Locale('en'), Locale('cs'), Locale('de')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: CombinedEventsScreen(athlete: testAthlete),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Mehrkämpfe'.toUpperCase()), findsOneWidget);
      expect(find.text('Gegner'), findsOneWidget);
      expect(find.text('Mehrkampf starten'), findsOneWidget);
    });
    group('CombinedEventsScreenLoader tests', () {
      testWidgets('renders loader initially', (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: CombinedEventsScreenLoader()),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });
    });

    testWidgets(
      'defaults to No Timer at 0.5 under Reduce Motion and avoids forced Foul',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: CombinedEventsScreen(athlete: testAthlete),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Lobby exposes SC 2.2.1 timing mode selector.
        expect(find.text('TIMING MODE'), findsOneWidget);
        expect(find.text('Standard'), findsOneWidget);
        expect(find.text('Slow'), findsOneWidget);
        expect(find.text('No Timer'), findsOneWidget);

        UnityBridge.instance.receive(
          jsonEncode({
            'type': 'combined_event_update',
            'active': true,
            'complete': false,
            'heptathlon': false,
            'eventLabel': '100 m',
            'measure': 'TrackSeconds',
            'eventIndex': 0,
            'eventCount': 10,
            'total': 0,
            'projected': 0,
            'rank': 1,
            'standings': [
              {'name': 'Hero', 'isPlayer': true, 'points': 0, 'rank': 1},
            ],
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Manual pointer slider is available in Reduce Motion mode.
        expect(find.byTooltip('Increase Pointer Position'), findsOneWidget);
        expect(find.byTooltip('Decrease Pointer Position'), findsOneWidget);

        // Submitting centered pointer yields Perfect Attempt!, never Foul!.
        final submitButton = find.text('SUBMIT PERFORMANCE');
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();
        expect(find.text('Perfect Attempt!'), findsOneWidget);
        expect(find.text('Foul!'), findsNothing);

        // Drain submission timer cleanly.
        await tester.pump(const Duration(milliseconds: 1100));
      },
    );
  });
}
