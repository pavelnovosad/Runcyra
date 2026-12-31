import 'dart:io';

import 'package:athletics_app/models/game_mode_athlete.dart';
import 'package:athletics_app/screens/game_mode/physio_rehab_screen.dart';
import 'package:athletics_app/widgets/training/pace_and_split_calculator_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Scaled header reflow (6285306e)', () {
    testWidgets(
      'PaceAndSplitCalculatorModal header wraps without overflow at 320px / 2.0x scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(body: PaceAndSplitCalculatorModal()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final closeFinder = find.byTooltip('Close');
        expect(closeFinder, findsOneWidget);
        expect(tester.getRect(closeFinder).right, lessThanOrEqualTo(320.0));
      },
    );

    testWidgets(
      'PhysioRehabScreen header stacks with CyraResponsiveActionRow at 320px / 2.0x scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: PhysioRehabScreen(
                athlete: GameModeAthlete.defaultFor('Test Runner'),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        final backFinder = find.byTooltip('Back');
        expect(backFinder, findsOneWidget);
        expect(tester.getRect(backFinder).left, greaterThanOrEqualTo(0.0));
        expect(tester.getRect(backFinder).right, lessThanOrEqualTo(320.0));
      },
    );

    test(
      'all 5 clean remediated headers wrap title widgets in Expanded or LayoutBuilder',
      () {
        expect(
          File(
            'lib/widgets/training/pace_and_split_calculator_modal.dart',
          ).readAsStringSync(),
          contains(
            'Expanded(\n                    child: Semantics(\n                      header: true,\n                      headingLevel: 2,\n                      child: Text(\n                        \'Pace & Split Calculator\'',
          ),
        );
        expect(
          File(
            'lib/screens/training/race_predictor_screen.dart',
          ).readAsStringSync(),
          contains(
            'Expanded(\n                            child: Column(\n                              crossAxisAlignment: CrossAxisAlignment.start,\n                              children: [\n                                Text(\n                                  \'RACE TACTICS & GHOST RUNNER\'',
          ),
        );
        expect(
          File(
            'lib/screens/game_mode/decathlon_hub_screen.dart',
          ).readAsStringSync(),
          contains(
            'Expanded(\n                    child: Row(\n                      crossAxisAlignment: CrossAxisAlignment.start,\n                      children: [\n                        const Icon(\n                          Icons.view_in_ar,',
          ),
        );
        expect(
          File(
            'lib/widgets/auth/apple_google_sign_in_card.dart',
          ).readAsStringSync(),
          contains(
            'Expanded(\n                    child: Semantics(\n                      header: true,\n                      headingLevel: 2,\n                      child: Text(\n                        \'Cloud backup diagnostics\'',
          ),
        );
        final physioSrc = File(
          'lib/screens/game_mode/physio_rehab_screen.dart',
        ).readAsStringSync();
        expect(physioSrc, contains('CyraResponsiveActionRow('));
        expect(
          physioSrc,
          contains('constraints.maxWidth < 360 || textScale >= 1.35'),
        );
      },
    );
  });
}
