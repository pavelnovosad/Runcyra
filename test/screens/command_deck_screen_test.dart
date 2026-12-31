import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athletics_app/screens/command_deck/unified_command_center_hub.dart';
import 'package:athletics_app/screens/command_deck/priority_launches_hub.dart';
import 'package:athletics_app/services/screen_registry.dart';
import 'package:athletics_app/models/command_deck_models.dart';

void main() {
  final sampleCards = [
    AppScreenItem(
      title: 'Záznam tréninku',
      subtitle: 'GPS záznam & senzory',
      icon: Icons.play_arrow_rounded,
      onTapName: '_openActivityRecorder',
      accent: const Color(0xFFFF9F0A),
      builder: (_, _) => const SizedBox(),
    ),
    AppScreenItem(
      title: 'Manuální zápis',
      subtitle: 'Záznam po tréninku',
      icon: Icons.edit_note_rounded,
      onTapName: '_openManualSessionEntry',
      accent: const Color(0xFFFF9F0A),
      builder: (_, _) => const SizedBox(),
    ),
    AppScreenItem(
      title: 'Kalendář tréninků',
      subtitle: 'Plán a periodizace',
      icon: Icons.calendar_today_rounded,
      onTapName: '_openTrainingCalendar',
      accent: const Color(0xFFFF9F0A),
      builder: (_, _) => const SizedBox(),
    ),
  ];

  testWidgets(
    'UnifiedCommandCenterHub renders accordions and handles expansion',
    (WidgetTester tester) async {
      String? tappedCard;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: UnifiedCommandCenterHub(
                allCards: sampleCards,
                pinnedCardIds: const ['_openActivityRecorder'],
                onCardTap: (id) => tappedCard = id,
                onCardLongPress: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify initial header and category chip
      expect(find.text('Unified module hub'), findsOneWidget);
      expect(find.text('Training & Performance'), findsOneWidget);

      // Verify the first accordion (Training) is open by default and shows items
      expect(find.text('Záznam tréninku'), findsOneWidget);

      // Tap on a card and verify callback
      await tester.tap(find.text('Záznam tréninku'));
      await tester.pump();
      expect(tappedCard, equals('_openActivityRecorder'));

      // Tap on the accordion header to collapse it
      final accordionHeader = find.text('Training & Sports Performance');
      expect(accordionHeader, findsOneWidget);
      await tester.tap(accordionHeader);
      await tester.pump(const Duration(milliseconds: 200));

      // After collapsing, lazy builder ensures children are not built
      expect(find.text('Záznam tréninku'), findsNothing);

      // Tap again to re-expand
      await tester.tap(accordionHeader);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Záznam tréninku'), findsOneWidget);
    },
  );

  testWidgets('PriorityLaunchesHub caps recommended modules to maximum 6', (
    WidgetTester tester,
  ) async {
    // Generate snapshot with 15 priority cards
    final cards = List.generate(
      15,
      (i) => CommandDeckActionCard(
        id: 'card_$i',
        title: 'MODUL $i',
        headline: 'Headline $i',
        summary: 'Summary $i',
        priorityLabel: 'TOP PRIORITY',
        progressLabel: 'Active',
        progress: 0.8,
        icon: Icons.star,
        accent: Colors.blue,
      ),
    );

    final snapshot = CommandDeckSnapshot(
      deckScore: 85,
      deckLabel: 'OPTIMÁLNÍ',
      deckSummary: 'Všechny systémy stabilní',
      metrics: const [],
      priorityCards: cards,
    );

    String? openedCard;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PriorityLaunchesHub(
            snapshot: snapshot,
            onOpenCard: (id) => openedCard = id,
          ),
        ),
      ),
    );

    await tester.pump();

    // Verify only the first 6 are displayed
    for (int i = 0; i < 6; i++) {
      expect(find.text('MODUL $i'), findsOneWidget);
    }
    // Modul 6 to 14 should NOT be rendered
    for (int i = 6; i < 15; i++) {
      expect(find.text('MODUL $i'), findsNothing);
    }

    // Tap on card_0
    await tester.tap(find.text('MODUL 0'));
    await tester.pump();
    expect(openedCard, equals('card_0'));
  });
}
