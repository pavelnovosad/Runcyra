import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:athletics_app/localization/app_locale_controller.dart';
import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/cyra/accessible_draggable_sheet.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_locale_code': 'en'});
    await AppLocaleController.instance.load();
    await AppLocaleController.instance.setLocaleCode('en');
  });

  testWidgets(
    'AccessibleDraggableSheet supports single-pointer expand, collapse, and close',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => AccessibleDraggableSheet(
                      key: const Key('test_sheet'),
                      initialChildSize: 0.5,
                      minChildSize: 0.3,
                      maxChildSize: 0.9,
                      expand: false,
                      builder: (_, scrollController) => Container(
                        color: Colors.white,
                        child: ListView(
                          controller: scrollController,
                          children: const [
                            SizedBox(height: 800, child: Text('Sheet content')),
                          ],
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
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final initialHeight = tester.getSize(find.text('Sheet content')).height;
      expect(find.byTooltip('Expand sheet'), findsOneWidget);
      expect(find.byTooltip('Close sheet'), findsOneWidget);
      expect(initialHeight, greaterThan(0));

      final sheetBoxInitial = tester.getSize(
        find.byType(DraggableScrollableSheet),
      );
      await tester.tap(find.byTooltip('Expand sheet'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Collapse sheet'), findsOneWidget);
      final sheetBoxExpanded = tester.getSize(
        find.byType(DraggableScrollableSheet),
      );
      expect(sheetBoxExpanded.height, greaterThan(sheetBoxInitial.height));

      await tester.tap(find.byTooltip('Collapse sheet'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Expand sheet'), findsOneWidget);

      await tester.tap(find.byTooltip('Close sheet'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessibleDraggableSheet), findsNothing);
    },
  );

  testWidgets(
    'AccessibleDraggableSheet responds to PageUp, PageDown, and Escape keys',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => AccessibleDraggableSheet(
                      initialChildSize: 0.5,
                      minChildSize: 0.3,
                      maxChildSize: 0.9,
                      expand: false,
                      builder: (_, scrollController) => Container(
                        color: Colors.white,
                        child: ListView(
                          controller: scrollController,
                          children: const [
                            TextField(
                              decoration: InputDecoration(labelText: 'Focus'),
                            ),
                          ],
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
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Collapse sheet'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Expand sheet'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AccessibleDraggableSheet), findsNothing);
    },
  );

  test(
    'zero direct DraggableScrollableSheet usages remain outside AccessibleDraggableSheet',
    () {
      final violations = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path == 'lib/widgets/cyra/accessible_draggable_sheet.dart') {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('DraggableScrollableSheet(')) {
            violations.add('$path:${i + 1}');
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Use AccessibleDraggableSheet instead of DraggableScrollableSheet:\n${violations.join('\n')}',
      );

      for (final lang in const <String>['cs', 'de', 'es']) {
        final keys = AppStrings.debugTranslatedSources(lang).toSet();
        expect(keys.contains('Expand sheet'), isTrue, reason: lang);
        expect(keys.contains('Collapse sheet'), isTrue, reason: lang);
        expect(keys.contains('Close sheet'), isTrue, reason: lang);
      }
    },
  );
}
