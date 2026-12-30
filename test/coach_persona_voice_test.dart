import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletics_app/screens/training/ai_coach_chat_screen.dart';
import 'package:athletics_app/services/privacy/privacy_consent_service.dart';
import 'package:athletics_app/services/security/secure_storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setMockInitialized();
    PrivacyConsentService.instance.testConsentOverrides = {
      DataCategory.aiPersonalisation: true,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          if (methodCall.method == 'initialize') {
            return false;
          }
          return null;
        });
  });

  tearDown(() {
    PrivacyConsentService.instance.clearTestConsentOverrides();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('AiCoachChatScreen Widget Tests', () {
    testWidgets('renders header, persona chips, and suggestion deck', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AiCoachChatScreen())),
      );

      // Verify that header exists
      expect(find.text('AI Coach Chat'), findsOneWidget);

      // Verify that Coach Persona title exists
      expect(find.text('Coach Persona'), findsOneWidget);

      // Verify persona chips are displayed
      expect(find.byKey(const Key('persona_chip_DataNerd')), findsOneWidget);
      expect(find.byKey(const Key('persona_chip_Sergeant')), findsOneWidget);
      expect(find.byKey(const Key('persona_chip_Zen')), findsOneWidget);
      expect(find.byKey(const Key('persona_chip_Cheerleader')), findsOneWidget);

      // Verify message input field and mic icon exist
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byKey(const Key('mic_recording_toggle')), findsOneWidget);
    });

    testWidgets('switching personas updates suggestions and avatars', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AiCoachChatScreen())),
      );

      // Wait for sessions and persona to load
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Tap New Chat button to clear initial messages and show suggestions
      await tester.tap(find.byIcon(Icons.add_comment_rounded));
      await tester.pump();

      // Tap on Sergeant chip
      await tester.tap(find.byKey(const Key('persona_chip_Sergeant')));
      await tester.pump(const Duration(milliseconds: 200));

      // Verify Sergeant suggestions are shown
      expect(find.text('Give me a tough challenge!'), findsOneWidget);
      expect(find.text('How do I push through fatigue?'), findsOneWidget);

      // Tap on Zen chip
      await tester.tap(find.byKey(const Key('persona_chip_Zen')));
      await tester.pump(const Duration(milliseconds: 200));

      // Verify Zen suggestions are shown (scroll horizontal list for 3rd chip)
      expect(find.text('How should I breathe today?'), findsOneWidget);
      await tester.drag(
        find
            .ancestor(
              of: find.text('How should I breathe today?'),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
        const Offset(-300, 0),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('What to do for calf tightness?'), findsOneWidget);

      // Tap on Cheerleader chip
      await tester.tap(find.byKey(const Key('persona_chip_Cheerleader')));
      await tester.pump(const Duration(milliseconds: 200));

      // Verify Cheerleader suggestions are shown
      expect(find.text('I need encouragement!'), findsOneWidget);
    });

    testWidgets(
      'simulates voice recording and requires explicit Send after review',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: AiCoachChatScreen())),
        );

        await tester.pump();
        await tester.pump(const Duration(seconds: 1));

        // Tap New Chat button to clear initial messages
        await tester.tap(find.byIcon(Icons.add_comment_rounded));
        await tester.pump();

        // Tap on Sergeant chip
        await tester.tap(find.byKey(const Key('persona_chip_Sergeant')));
        await tester.pump(const Duration(milliseconds: 200));

        // Tap mic icon
        await tester.tap(find.byKey(const Key('mic_recording_toggle')));
        await tester.pump();
        await tester.pump(
          const Duration(milliseconds: 200),
        ); // allow async STT initialization and sheet animation to start

        // Verify the recording modal is displayed
        expect(
          find.text('Listening...').evaluate().isNotEmpty ||
              find.text('Naslouchám...').evaluate().isNotEmpty ||
              find.text('Zuhören...').evaluate().isNotEmpty,
          true,
        );

        // Advance timers across simulated speech words (300ms per word)
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }

        // Batch 807 (SC 2.2.1): modal stays open in Review state with explicit Send (no auto-submit)
        expect(find.text('Listening...'), findsNothing);
        expect(find.text('Naslouchám...'), findsNothing);
        expect(find.text('Zuhören...'), findsNothing);
        expect(find.text('Review transcript'), findsOneWidget);
        expect(find.text('Send'), findsOneWidget);
        expect(
          find.textContaining('Server connection is offline. Stay disciplined'),
          findsNothing,
        );

        // Tap explicit Send button to submit reviewed transcript
        await tester.tap(find.text('Send'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Verify transcript is sent in user bubble
        expect(
          find.text('Give me a tough challenge for today!'),
          findsOneWidget,
        );

        // Advance for simulated reply
        await tester.pump(const Duration(seconds: 2));

        // Verify Sergeant response
        expect(
          find.textContaining('Server connection is offline. Stay disciplined'),
          findsOneWidget,
        );
      },
    );

    testWidgets('simulates voice playback and visual soundwave cues', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AiCoachChatScreen())),
      );

      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Tap New Chat button to clear initial messages
      await tester.tap(find.byIcon(Icons.add_comment_rounded));
      await tester.pump();

      // Set Cheerleader persona
      await tester.tap(find.byKey(const Key('persona_chip_Cheerleader')));
      await tester.pump(const Duration(milliseconds: 200));

      // Send a message to get a coach response bubble
      await tester.enterText(find.byType(TextField), 'Ahoj kouči!');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();

      // Wait for simulated reply
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 500));

      // Find speaker button on coach message
      final volumeBtnFinder = find.byKey(
        const Key('voice_playback_btn_fallback-session-id'),
      );
      expect(
        volumeBtnFinder,
        findsNothing,
      ); // session list might override message ID in fallback mode

      // Wait, let's look for volume mute icon since msg.id is generated dynamically in offline mode
      final playIconFinder = find.byIcon(Icons.volume_mute_rounded);
      expect(playIconFinder, findsOneWidget);

      // Tap play button
      await tester.tap(playIconFinder);
      await tester.pump();

      // Verify sound icon changes to volume up
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

      // Verify SnackBar with play message
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text('Playing Coach Voice...').evaluate().isNotEmpty ||
            find.text('Přehrávám hlas kouče...').evaluate().isNotEmpty ||
            find.text('Coach-Stimme abspielen...').evaluate().isNotEmpty,
        true,
      );

      // Verify soundwave pulsing bars exist (Stateful _PulsingBar builds animation)
      expect(find.byType(AnimatedBuilder), findsWidgets);

      // Advance timers to clean up the playback timer
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
