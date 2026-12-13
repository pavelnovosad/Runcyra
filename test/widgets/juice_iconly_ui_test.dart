import 'package:athletics_app/widgets/cyra/iconly_icons.dart';
import 'package:athletics_app/widgets/cyra/juice_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IconlyIcon & IconlyStatefulIcon', () {
    testWidgets(
      'renders all IconlyStyle variants and key glyphs without error',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final style in IconlyStyle.values)
                    for (final glyph in IconlyGlyph.values)
                      IconlyIcon(
                        glyph: glyph,
                        style: style,
                        size: 24,
                        color: Colors.white,
                      ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(IconlyIcon), findsWidgets);
      },
    );

    testWidgets('IconlyStatefulIcon transitions between inactive and active', (
      tester,
    ) async {
      var active = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: Center(
                  child: GestureDetector(
                    onTap: () => setState(() => active = !active),
                    child: IconlyStatefulIcon(
                      glyph: IconlyGlyph.heart,
                      active: active,
                      color: const Color(0xFFFF2D55),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

      expect(find.byType(IconlyStatefulIcon), findsOneWidget);
      await tester.tap(find.byType(IconlyStatefulIcon));
      await tester.pumpAndSettle();
      expect(find.byType(IconlyIcon), findsOneWidget);
    });
  });

  group('Juice Lab UI Primitives', () {
    testWidgets(
      'DimmedFractionMetric.fromNumber splits integer and dimmed unit',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: DimmedFractionMetric.fromNumber(
                14.6,
                fractionDigits: 1,
                unit: ' km',
              ),
            ),
          ),
        );

        expect(find.textContaining('14.6 km'), findsOneWidget);
        final rich = tester.widget<Text>(find.byType(Text));
        final span = rich.textSpan! as TextSpan;
        expect((span.children![0] as TextSpan).text, '14');
        expect((span.children![1] as TextSpan).text, '.6 km');
      },
    );

    testWidgets(
      'RadialTickArcGauge renders score, unit, and status at 0, 0.5, 1',
      (tester) async {
        for (final progress in const [0.0, 0.5, 1.0]) {
          final pct = (progress * 100).round();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                backgroundColor: Colors.black,
                body: RadialTickArcGauge(
                  progress: progress,
                  activeColor: const Color(0xFF00E59B),
                  valueText: '$pct',
                  unitText: '%',
                  statusLabel: 'OPTIMUM',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('$pct%'), findsOneWidget);
          expect(find.text('OPTIMUM'), findsOneWidget);
        }
      },
    );

    testWidgets('MicroSlatBarChart renders 7 columns and fires onSelectIndex', (
      tester,
    ) async {
      var selected = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: StatefulBuilder(
              builder: (context, setState) {
                return MicroSlatBarChart(
                  values: const [4.0, 0.0, 8.5, 12.0, 6.2, 10.0, 0.0],
                  maxValue: 15.0,
                  labels: const ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne'],
                  selectedIndex: selected,
                  highlightIndex: 3,
                  onSelectIndex: (i) => setState(() => selected = i),
                );
              },
            ),
          ),
        ),
      );

      for (final day in const ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne']) {
        expect(find.text(day), findsOneWidget);
      }

      await tester.tap(find.text('So'));
      await tester.pump();
      expect(selected, 5);
    });

    testWidgets('TopLitSurface renders child cleanly without layout errors', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Padding(
              padding: EdgeInsets.all(16),
              child: TopLitSurface(
                ambientGlowColor: Color(0xFF00E59B),
                child: Text('Readiness', style: TextStyle(color: Colors.white)),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Readiness'), findsOneWidget);
    });

    testWidgets(
      'TactileScaleTap and interactive TopLitSurface fire onTap cleanly',
      (tester) async {
        var scaleTapped = 0;
        var surfaceTapped = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: Column(
                children: [
                  TactileScaleTap(
                    onTap: () => scaleTapped++,
                    child: const Text('Press Me'),
                  ),
                  TopLitSurface(
                    onTap: () => surfaceTapped++,
                    child: const Text('Interactive Card'),
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.tap(find.text('Press Me'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Interactive Card'));
        await tester.pumpAndSettle();

        expect(scaleTapped, 1);
        expect(surfaceTapped, 1);
      },
    );

    testWidgets('TactileScaleTap respects reduced motion settings', (
      tester,
    ) async {
      var tapped = 0;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              backgroundColor: Colors.black,
              body: TactileScaleTap(
                onTap: () => tapped++,
                child: const Text('Reduced Motion Card'),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.press(find.text('Reduced Motion Card'));
      await tester.pump();
      final animatedScale = tester.widget<AnimatedScale>(
        find.byType(AnimatedScale),
      );
      expect(animatedScale.scale, 1.0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tapped, 1);
    });
  });
}
