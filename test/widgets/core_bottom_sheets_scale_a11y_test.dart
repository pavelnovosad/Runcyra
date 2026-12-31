import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 844 core map & recording bottom sheets (d9f76052)', () {
    test(
      'MapyRoutePlannerScreen 8 sheets use isScrollControlled, 85% maxHeight, and SingleChildScrollView',
      () {
        final src = File(
          'lib/screens/map/mapy_route_planner_screen.dart',
        ).readAsStringSync();
        expect(
          'isScrollControlled: true,'.allMatches(src).length,
          greaterThanOrEqualTo(8),
        );
        expect(
          'maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,'
              .allMatches(src)
              .length,
          greaterThanOrEqualTo(8),
        );
        expect(
          'SingleChildScrollView('.allMatches(src).length,
          greaterThanOrEqualTo(8),
        );
      },
    );

    test(
      'ActivityRecordingScreen 4 sheets use isScrollControlled, 85% maxHeight, SingleChildScrollView, and Calibrate barrierLabel',
      () {
        final src = File(
          'lib/screens/training/activity_recording_screen.dart',
        ).readAsStringSync();
        expect(
          'isScrollControlled: true,'.allMatches(src).length,
          greaterThanOrEqualTo(4),
        );
        expect(
          RegExp(
            r'MediaQuery\.sizeOf\(\s*(?:ctx|sheetCtx)\s*,?\s*\)\.height\s*\*\s*0\.85',
          ).allMatches(src).length,
          greaterThanOrEqualTo(4),
        );
        expect(
          'SingleChildScrollView('.allMatches(src).length,
          greaterThanOrEqualTo(4),
        );
        expect(
          src,
          contains(
            "calibratedKm = await showModalBottomSheet<double>(\n"
            "          context: context,\n"
            "          isScrollControlled: true,\n"
            "          barrierLabel: MaterialLocalizations.of(\n"
            "            context,\n"
            "          ).modalBarrierDismissLabel,",
          ),
        );
      },
    );

    testWidgets(
      'Scroll-controlled sheet with 85% maxHeight scrolls above keyboard at 200% text scale on 360x640 and 390x844',
      (tester) async {
        for (final size in const [Size(360, 640), Size(390, 844)]) {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: const TextScaler.linear(2.0),
                  viewInsets: const EdgeInsets.only(bottom: 240),
                ),
                child: Scaffold(
                  body: Builder(
                    builder: (context) => ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          barrierLabel: MaterialLocalizations.of(
                            context,
                          ).modalBarrierDismissLabel,
                          builder: (ctx) => SafeArea(
                            child: Padding(
                              padding: EdgeInsets.only(
                                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight:
                                      MediaQuery.sizeOf(ctx).height * 0.85,
                                ),
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (var i = 0; i < 10; i++)
                                        ListTile(title: Text('Option $i')),
                                      ElevatedButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Save'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('Save'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Save'), findsOneWidget);

          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
