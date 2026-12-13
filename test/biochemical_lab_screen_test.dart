import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/models/gene_locus.dart';
import 'package:athletics_app/screens/wellness/biochemical_lab_screen.dart';
import 'package:athletics_app/widgets/lab/gene_card.dart';
import 'package:athletics_app/widgets/lab/genome_ring.dart';
import 'package:athletics_app/widgets/lab/splice_console.dart';
import 'package:athletics_app/widgets/talent/talent_projection_card.dart';

Future<void> _pumpLab(
  WidgetTester tester, {
  Size size = const Size(430, 932),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const MaterialApp(home: BiochemicalLabScreen()));
  // The screen loads the athlete asynchronously; secure storage never answers
  // under test, so this waits out the loader's fallback timeout.
  await tester.pump();
  await tester.pump(const Duration(seconds: 5));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('GeneLocus', () {
    test('scales its effect linearly and caps at the max level', () {
      const GeneLocus locus = GeneLocusData.mct1;

      expect(locus.effectAt(1), locus.effectPerLevel);
      expect(locus.effectAt(5), locus.effectPerLevel * 5);
      expect(locus.isMaxed(4), isFalse);
      expect(locus.isMaxed(5), isTrue);
      expect(locus.completion(5), 1.0);
    });

    test('the genome contributes real stat points that scale with level', () {
      // The lab prices mutations in race seconds, which only works if every
      // locus actually moves an athlete attribute.
      for (final GeneLocus locus in GeneLocusData.all) {
        expect(locus.statContribution, isNotEmpty);
        expect(locus.statContribution.values.every((int v) => v > 0), isTrue);
      }

      final Map<String, int> atOne = <String, int>{
        for (final GeneLocus l in GeneLocusData.all) l.id: 1,
      };
      final Map<String, int> atFive = <String, int>{
        for (final GeneLocus l in GeneLocusData.all) l.id: 5,
      };

      final Map<String, int> low = GeneLocusData.statBonusFor(atOne);
      final Map<String, int> high = GeneLocusData.statBonusFor(atFive);

      expect(low, isNotEmpty);
      for (final MapEntry<String, int> e in low.entries) {
        expect(high[e.key], e.value * 5, reason: '${e.key} scales linearly');
      }
      expect(GeneLocusData.statBonusFor(<String, int>{}), isEmpty);
    });

    test('every locus is distinct and priced', () {
      final Set<String> ids = GeneLocusData.all
          .map((GeneLocus l) => l.id)
          .toSet();
      expect(ids.length, GeneLocusData.all.length);

      for (final GeneLocus locus in GeneLocusData.all) {
        expect(locus.rnaCost, greaterThan(0));
        expect(locus.glycogenCost, greaterThan(0));
        expect(locus.effectPerLevel, greaterThan(0));
        expect(locus.symbol, isNotEmpty);
      }
    });
  });

  group('Accessibility', () {
    testWidgets('gene cards and the genome map are spoken, not just painted', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pumpLab(tester);

      final GeneCard card = tester.widget(find.byType(GeneCard).first);
      final SemanticsNode cardNode = tester.getSemantics(
        find.byType(GeneCard).first,
      );
      expect(cardNode.label, contains(card.locus.symbol));
      expect(cardNode.label, contains('Úroveň'));

      final SemanticsNode ringNode = tester.getSemantics(
        find.byType(GenomeRing),
      );
      expect(ringNode.label, contains('Mapa genomu'));
      for (final GeneLocus locus in GeneLocusData.all) {
        expect(ringNode.label, contains(locus.symbol));
      }

      handle.dispose();
    });
  });

  group('BiochemicalLabScreen', () {
    testWidgets(
      'renders the genome map, console and one card per locus on a phone',
      (WidgetTester tester) async {
        await _pumpLab(tester);

        expect(find.byType(GenomeRing), findsOneWidget);
        expect(find.byType(SpliceConsole), findsOneWidget);
        expect(find.byType(GeneCard), findsNWidgets(GeneLocusData.all.length));
        expect(find.text('TALENTOVÝ NEXUS AKADEMIE'), findsOneWidget);
        // The lab speaks the same units as the talent nexus.
        expect(find.byType(TalentProjectionCard), findsOneWidget);
        expect(
          find.textContaining('RNA fragmenty', findRichText: true),
          findsOneWidget,
        );
      },
    );

    testWidgets('lays out side by side on a wide screen', (
      WidgetTester tester,
    ) async {
      await _pumpLab(tester, size: const Size(1280, 900));

      expect(find.byType(GenomeRing), findsOneWidget);
      expect(find.byType(GeneCard), findsNWidgets(GeneLocusData.all.length));
    });

    testWidgets('selecting a card focuses it in the genome deck', (
      WidgetTester tester,
    ) async {
      await _pumpLab(tester);

      final GeneLocus second = GeneLocusData.all[1];
      final Finder card = find.byType(GeneCard).at(1);
      await tester.ensureVisible(card);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 300));

      final GenomeRing ring = tester.widget(find.byType(GenomeRing));
      expect(ring.selectedId, second.id);
    });

    testWidgets(
      'holding a card starts the sequencer and locks the other loci',
      (WidgetTester tester) async {
        await _pumpLab(tester);

        final GeneCard before = tester.widget(find.byType(GeneCard).first);
        final GeneLocus locus = before.locus;
        expect(
          before.rnaShards,
          greaterThanOrEqualTo(locus.rnaCost),
          reason: 'a fresh athlete can afford the first splice',
        );
        expect(before.busy, isFalse);

        final Finder action = find.textContaining('PODRŽ PRO MUTACI').first;
        await tester.ensureVisible(action);
        await tester.pump(const Duration(milliseconds: 200));

        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(action),
        );
        // First pump starts the charge ticker, the second one advances it.
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(
          GeneCard.holdDuration + const Duration(milliseconds: 100),
        );
        await gesture.up();
        await tester.pump();
        // Let the console cross-fade finish before asserting on it.
        await tester.pump(const Duration(milliseconds: 350));

        // The console swaps to the live sequencer and every card refuses input
        // until the mutation lands.
        expect(find.byType(SpliceProgressPanel), findsOneWidget);
        expect(find.byType(SpliceConsole), findsNothing);
        for (final Element e in find.byType(GeneCard).evaluate()) {
          expect((e.widget as GeneCard).busy, isTrue);
        }
      },
    );
  });
}
