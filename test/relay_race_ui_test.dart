import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/services/game_mode/unity_bridge.dart';
import 'package:athletics_app/screens/social/relay_race_screen.dart';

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

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();

    mockController = MockUnityWidgetController();
    UnityBridge.instance.setController(mockController);
  });

  tearDown(() {
    UnityBridge.instance.setController(null);
  });

  group('RelayRaceScreen Widget Tests', () {
    testWidgets('renders Lobby View initially and starts race', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Check title and descriptions in English (default)
      expect(find.text('4x100m Relay Race'), findsAtLeastNWidgets(1));
      expect(find.text('Rival Teams'), findsOneWidget);
      expect(find.text('Start Relay Race'), findsOneWidget);

      // Verify rival teams count selector slider
      final sliderFinder = find.byType(Slider);
      expect(sliderFinder, findsOneWidget);

      // Tap Start Relay Race button
      final startButtonFinder = find.text('Start Relay Race');
      await tester.tap(startButtonFinder);
      await tester.pump();

      // Verify that StartRelayRace message was posted to WorldBridge
      expect(mockController.calls, isNotEmpty);
      final lastCall = mockController.calls.last;
      expect(lastCall, contains('WorldBridge/StartRelayRace'));

      final payloadStr = lastCall.split('WorldBridge/StartRelayRace:').last;
      final payload = jsonDecode(payloadStr) as Map<String, dynamic>;
      expect(payload['rivalTeams'], 3); // Default value
      expect(payload['seed'], isNotNull);
    });

    testWidgets('enters Minigame View and performs handovers', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Inject state update representing active race
      UnityBridge.instance.receive(
        jsonEncode({
          'type': 'relay_race_update',
          'active': true,
          'exchangesSubmitted': 0,
          'exchangeCount': 3,
          'playerLeg': 2,
          'legRunnerNames': ['Okafor', 'Novak', 'Smith', 'Muller'],
          'resolved': false,
          'disqualified': false,
        }),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify in Minigame View
      expect(find.text('EXCHANGE 1 / 3'), findsOneWidget);
      expect(find.text('Okafor'), findsOneWidget);
      expect(find.text('Novak'), findsOneWidget);

      // Submit a baton pass
      final submitButton = find.text('SUBMIT BATON PASS');
      expect(submitButton, findsOneWidget);
      await tester.ensureVisible(submitButton);
      await tester.pump();
      await tester.tap(submitButton);

      // Pump to trigger rebuild and show feedback text
      await tester.pump();

      // Verify that one of the timing feedback texts is displayed
      final feedbackFinder = find.byWidgetPredicate((widget) {
        if (widget is Text) {
          final data = widget.data ?? '';
          return data == 'Perfect Exchange!' ||
              data == 'Good Exchange' ||
              data == 'Poor Exchange' ||
              data == 'Baton Dropped!';
        }
        return false;
      });
      expect(feedbackFinder, findsOneWidget);

      // Wait for the 1.2s delay to post exchange quality to Unity
      await tester.pump(const Duration(milliseconds: 1300));

      // Verify SubmitRelayExchange message was sent
      final exchangeCall = mockController.calls.firstWhere(
        (c) => c.contains('SubmitRelayExchange'),
      );
      expect(exchangeCall, isNotNull);
      final exchangePayloadStr = exchangeCall
          .split('WorldBridge/SubmitRelayExchange:')
          .last;
      final exchangePayload =
          jsonDecode(exchangePayloadStr) as Map<String, dynamic>;
      expect(exchangePayload['quality'], isNotNull);
    });

    testWidgets('displays Disqualification Outcome and exits', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Inject DQ update
      UnityBridge.instance.receive(
        jsonEncode({
          'type': 'relay_race_update',
          'active': true,
          'exchangesSubmitted': 1,
          'exchangeCount': 3,
          'playerLeg': 2,
          'legRunnerNames': ['Okafor', 'Novak', 'Smith', 'Muller'],
          'resolved': true,
          'disqualified': true,
          'dqReason': 'Baton pass outside the exchange zone',
          'totalTime': 0.0,
          'place': 0,
          'teamCount': 4,
        }),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify DQ UI
      expect(find.text('DISQUALIFIED!'), findsOneWidget);
      expect(find.text('Baton pass outside the exchange zone'), findsOneWidget);

      final dismissButton = find.text('Dismiss');
      expect(dismissButton, findsOneWidget);
      await tester.ensureVisible(dismissButton);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(dismissButton);
      await tester.pump();

      // Verify FinishRelayRace called
      expect(
        mockController.calls.any((c) => c.contains('FinishRelayRace')),
        isTrue,
      );
    });

    testWidgets('displays Success Outcome with rewards and records', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: RelayRaceScreen()));

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Inject success update
      UnityBridge.instance.receive(
        jsonEncode({
          'type': 'relay_race_update',
          'active': true,
          'exchangesSubmitted': 3,
          'exchangeCount': 3,
          'playerLeg': 2,
          'legRunnerNames': ['Okafor', 'Novak', 'Smith', 'Muller'],
          'resolved': true,
          'disqualified': false,
          'totalTime': 38.54,
          'place': 2,
          'teamCount': 4,
          'timeSaved': 0.45,
          'rewardCoins': 150,
          'rewardFans': 80,
          'rewardXp': 500,
          'teamRecord': true,
          'worldRecord': false,
          'exchangeDeltas': [-0.15, 0.05, -0.05],
        }),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Verify success UI
      expect(find.text('FINISHED'), findsOneWidget);
      expect(find.text('2 / 4'), findsOneWidget);
      expect(find.text('38.54s'), findsOneWidget);
      expect(find.textContaining('Time Saved: -0.45s'), findsOneWidget);

      // Verify rewards and records
      expect(find.text('150'), findsOneWidget);
      expect(find.text('500 XP'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('TEAM RECORD'), findsOneWidget);

      // Verify exchange delta times
      expect(find.text('-0.15s'), findsOneWidget);
      expect(find.text('+0.05s'), findsOneWidget);
      expect(find.text('-0.05s'), findsOneWidget);

      final dismissButton = find.text('Dismiss');
      await tester.ensureVisible(dismissButton);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(dismissButton);
      await tester.pump();

      expect(
        mockController.calls.any((c) => c.contains('FinishRelayRace')),
        isTrue,
      );
    });

    testWidgets('supports Czech and German localization', (
      WidgetTester tester,
    ) async {
      // 1. Czech Localisation Test
      await AppLocaleController.instance.setLocaleCode('cs');
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('cs'),
          supportedLocales: [Locale('en'), Locale('cs'), Locale('de')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: RelayRaceScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Štafetový závod 4x100m'), findsAtLeastNWidgets(1));
      expect(find.text('Soupeřící týmy'), findsOneWidget);
      expect(find.text('Spustit štafetový závod'), findsOneWidget);

      // 2. German Localisation Test
      await AppLocaleController.instance.setLocaleCode('de');
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('de'),
          supportedLocales: [Locale('en'), Locale('cs'), Locale('de')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: RelayRaceScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('4x100m-Staffellauf'), findsAtLeastNWidgets(1));
      expect(find.text('Gegnerische Teams'), findsOneWidget);
      expect(find.text('Staffellauf starten'), findsOneWidget);
    });

    testWidgets(
      'exposes SC 2.2.1 timing controls and manual slider under Reduce Motion',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(home: RelayRaceScreen()),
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
            'type': 'relay_race_update',
            'active': true,
            'exchangesSubmitted': 0,
            'exchangeCount': 3,
            'playerLeg': 2,
            'legRunnerNames': ['Okafor', 'Novak', 'Smith', 'Muller'],
            'resolved': false,
            'disqualified': false,
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byTooltip('Increase Pointer Position'), findsOneWidget);
        expect(find.byTooltip('Decrease Pointer Position'), findsOneWidget);

        final submitButton = find.text('SUBMIT BATON PASS');
        await tester.ensureVisible(submitButton);
        await tester.pump();
        await tester.tap(submitButton);
        await tester.pump();
        expect(find.text('Perfect Exchange!'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1300));
      },
    );
  });
}
