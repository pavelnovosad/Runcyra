import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/cyra/cyra_context_menu.dart';
import 'package:athletics_app/widgets/cyra/cyra_modal.dart';
import 'package:athletics_app/widgets/cyra/cyra_segmented_control.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch 599: i18n accessibility keys & parity', () {
    const requiredKeys = <String>[
      'Loading',
      'Skip to main content',
      'Skip to training content',
      'Primary navigation',
      'Section navigation',
      'Main content',
      'Context menu',
      'Assign race talent slot',
      'Halo blur',
      'Glass opacity',
      'Metric font size',
      'Training sections',
      'Open Terms of Service',
      'Overview',
      'Distance',
      'Duration',
      'Power',
      'Heart Rate',
      'Calories',
      'Delete Activity',
      'All',
      'Write a comment...',
      'Training Label',
      'Schedule',
      'Saved',
      'Save 1 serving',
      'Required',
      'Primary metric',
      'Post-Workout Story',
      'Notes',
      'Ingredients',
      'Failed to send message',
      'Equipment',
      'Edit Workout',
      'Critical Power (CP)',
      'Contact support',
    ];

    test('all required keys translate in cs, de, and es', () {
      for (final locale in const <String>['cs', 'de', 'es']) {
        final strings = AppStrings(locale);
        for (final key in requiredKeys) {
          final translated = strings.text(key);
          expect(
            translated,
            isNotEmpty,
            reason: 'Missing $locale translation for "$key"',
          );
          expect(
            translated,
            isNot(equals(key)),
            reason: 'Untranslated $locale fallback for "$key"',
          );
        }
      }
      expect(AppStrings('cs').text('Loading'), 'Načítání');
      expect(AppStrings('de').text('Loading'), 'Wird geladen');
      expect(AppStrings('es').text('Loading'), 'Cargando');
    });
  });

  group('Batch 599: 200% text scale resilience', () {
    testWidgets(
      'CyraSegmentedControl expands cleanly at 200% text scale on narrow width',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String selected = 'overview';
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: StatefulBuilder(
                    builder: (context, setState) =>
                        CyraSegmentedControl<String>(
                          items: const [
                            CyraSegmentItem(
                              value: 'overview',
                              label: 'Overview Metrics',
                            ),
                            CyraSegmentItem(
                              value: 'recovery',
                              label: 'Recovery Trends',
                            ),
                          ],
                          selectedValue: selected,
                          onChanged: (v) => setState(() => selected = v),
                        ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final controlSize = tester.getSize(
          find.byType(CyraSegmentedControl<String>),
        );
        expect(controlSize.height, greaterThan(44.0));
      },
    );

    testWidgets('CyraContextMenu renders actions at 200% text scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: CyraContextMenu(
                actions: [
                  CyraContextMenuAction(
                    label: 'Share workout summary',
                    icon: Icons.share,
                    onTap: () {},
                  ),
                  CyraContextMenuAction(
                    label: 'Delete workout entry',
                    icon: Icons.delete,
                    isDestructive: true,
                    onTap: () {},
                  ),
                ],
                child: const Text('Hold me'),
              ),
            ),
          ),
        ),
      );

      await tester.longPress(find.text('Hold me'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Share workout summary'), findsOneWidget);
      expect(find.text('Delete workout entry'), findsOneWidget);
    });

    testWidgets('CyraModal action sheet cancel button scales at 200%', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    CyraModal.showActionSheet<void>(
                      context: context,
                      title: 'Workout options',
                      cancelLabel: 'Cancel action sheet',
                      actions: const [
                        CyraActionSheetItem(
                          label: 'Edit workout details',
                          value: null,
                        ),
                      ],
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
      expect(find.text('Cancel action sheet'), findsOneWidget);
    });

    test('core controls use minHeight instead of fixed height', () {
      final checks = <String, String>{
        'lib/widgets/cyra/cyra_segmented_control.dart':
            'constraints: BoxConstraints(minHeight: height)',
        'lib/widgets/cyra/cyra_context_menu.dart': 'minHeight: 48.0',
        'lib/widgets/cyra/cyra_modal.dart': 'minHeight: 54',
        'lib/screens/training/training_shell.dart': 'minHeight: 38',
        'lib/screens/training/activity_recording_screen.dart': 'minHeight: 54',
      };
      for (final entry in checks.entries) {
        final content = File(entry.key).readAsStringSync();
        expect(
          content,
          contains(entry.value),
          reason: '${entry.key} must contain ${entry.value}',
        );
      }
    });
  });
}
