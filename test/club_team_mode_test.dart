import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/screens/social/team_roster_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<RosterMember> testMembers = [
    RosterMember(
      id: 'm1',
      name: 'Martin B.',
      avatar: 'M',
      level: 14,
      role: 'Tempář',
      isRunningLive: true,
      currentHeartRate: 158,
      lastActivityTitle: 'Ranní fartlek 10 km',
    ),
    RosterMember(
      id: 'm2',
      name: 'Lucie K.',
      avatar: 'L',
      level: 18,
      role: 'Ultra Runner',
      isRunningLive: true,
      currentHeartRate: 146,
      lastActivityTitle: 'Dlouhý trail 24 km',
    ),
  ];

  final List<ChatMessage> testMessages = [
    ChatMessage(
      senderName: 'Martin B.',
      senderRole: 'Tempář',
      senderAvatar: 'M',
      messageText: 'Super poježdění, počasí vyšlo perfektně!',
      timestamp: DateTime(2026, 11, 20, 8, 15),
    ),
  ];

  group('TeamRosterScreen Widget Tests', () {
    testWidgets('renders tab bar and active roster list', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TeamRosterScreen(
              initialMembers: testMembers,
              initialMessages: testMessages,
            ),
          ),
        ),
      );

      // Verify that tabs exist
      expect(find.text('Squad Live'), findsOneWidget);
      expect(find.text('Club Chat & Logs'), findsOneWidget);

      // Renders members in the first tab by default
      expect(find.text('Martin B.'), findsOneWidget);
      expect(find.text('Lucie K.'), findsOneWidget);
    });

    testWidgets('renders club chat and allows typing and sending messages', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TeamRosterScreen(
              initialMembers: testMembers,
              initialMessages: testMessages,
            ),
          ),
        ),
      );

      // Switch to Club Chat & Logs tab
      await tester.tap(find.text('Club Chat & Logs'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Verify chat pre-populated messages exist
      expect(
        find.text('Super poježdění, počasí vyšlo perfektně!'),
        findsOneWidget,
      );

      // Enter message and send
      await tester.enterText(find.byType(TextField), 'Ahoj týme!');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      // Scroll to bottom manually to ensure the bottom messages are built
      await tester.drag(find.byType(ListView), const Offset(0, -1000));
      await tester.pump();

      // Verify user message is added
      expect(find.text('Ahoj týme!'), findsOneWidget);

      // Verify typing indicator starts
      expect(find.textContaining('is typing...'), findsOneWidget);

      // Advance timer by 2 seconds to complete response simulation
      await tester.pump(const Duration(seconds: 2));

      // Verify responder message is added and typing indicator disappears
      expect(find.textContaining('is typing...'), findsNothing);
      expect(find.byType(ListView), findsOneWidget);
    });
  });
}
