import 'dart:async';
import 'dart:io';

import 'package:athletics_app/localization/app_strings.dart';
import 'package:athletics_app/widgets/app_cinematic_background.dart';
import 'package:athletics_app/widgets/cyra/cyra.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CyraRefreshButton triggers refresh, prevents double-submit, and meets guidelines',
    (tester) async {
      final handle = tester.ensureSemantics();
      final completer = Completer<void>();
      var calls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CyraRefreshButton(
                onRefresh: () {
                  calls++;
                  return completer.future;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      final refreshFinder = find.byTooltip('Refresh');
      expect(refreshFinder, findsOneWidget);

      await tester.tap(refreshFinder);
      await tester.pump();
      expect(calls, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Re-tapping while in flight should not trigger a second concurrent load.
      await tester.tap(refreshFinder);
      await tester.pump();
      expect(calls, 1);

      completer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

      handle.dispose();
    },
  );

  testWidgets('CyraRefreshButton localizes Refresh in EN/CS/DE/ES', (
    tester,
  ) async {
    const cases = <String, String>{
      'en': 'Refresh',
      'cs': 'Obnovit',
      'de': 'Aktualisieren',
      'es': 'Actualizar',
    };
    for (final entry in cases.entries) {
      expect(
        AppStrings(entry.key).text('Refresh'),
        entry.value,
        reason: 'Missing Refresh translation for ${entry.key}',
      );
    }
    expect(AppStrings('cs').text('Refreshed'), 'Obnoveno');
    expect(AppStrings('de').text('Refreshed'), 'Aktualisiert');
    expect(AppStrings('es').text('Refreshed'), 'Actualizado');
  });

  testWidgets(
    'CyraRefreshScope binds Cmd+R, Ctrl+R, and F5 with in-flight guard',
    (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      var calls = 0;
      Completer<void>? pending;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CyraRefreshScope(
              onRefresh: () {
                calls++;
                final c = Completer<void>();
                pending = c;
                return c.future;
              },
              child: Focus(
                focusNode: focusNode,
                autofocus: true,
                child: const SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // F5
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();
      expect(calls, 1);

      // Ignored while in flight
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pump();
      expect(calls, 1);

      pending!.complete();
      await tester.pump();

      // Ctrl+R
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(calls, 2);
      pending!.complete();
      await tester.pump();

      // Cmd+R (Meta+R)
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(calls, 3);
      pending!.complete();
      await tester.pump();
    },
  );

  testWidgets(
    'CyraScaffold and AppSectionScaffold wire app bar button and keyboard refresh',
    (tester) async {
      var cyraCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CyraScaffold(
            variant: AppBackgroundVariant.training,
            title: 'Demo',
            onRefresh: () async {
              cyraCalls++;
            },
            body: const Center(
              child: Focus(autofocus: true, child: Text('Body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(cyraCalls, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pumpAndSettle();
      expect(cyraCalls, 2);

      // Without app bar chrome, CyraScaffold must NOT inject a duplicate AppBar.
      await tester.pumpWidget(
        MaterialApp(
          home: CyraScaffold(
            variant: AppBackgroundVariant.training,
            onRefresh: () async {
              cyraCalls++;
            },
            body: const Center(
              child: Focus(autofocus: true, child: Text('Sliver body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppBar), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pumpAndSettle();
      expect(cyraCalls, 3);

      var sectionCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: AppSectionScaffold(
            variant: AppBackgroundVariant.profile,
            title: const Text('Section'),
            onRefresh: () async {
              sectionCalls++;
            },
            body: const Center(
              child: Focus(autofocus: true, child: Text('Section body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(sectionCalls, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.f5);
      await tester.pumpAndSettle();
      expect(sectionCalls, 2);
    },
  );

  testWidgets(
    'CyraSliverNavigationBar with refresh and 3 actions fits 375x812 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CyraScaffold(
            variant: AppBackgroundVariant.profile,
            onRefresh: () async {
              calls++;
            },
            body: CustomScrollView(
              slivers: [
                CyraSliverNavigationBar(
                  largeTitle: 'Profile',
                  onRefresh: () async {
                    calls++;
                  },
                  actions: [
                    IconButton(
                      tooltip: 'QR',
                      icon: const Icon(Icons.qr_code_rounded),
                      onPressed: () {},
                    ),
                    IconButton(
                      tooltip: 'Sensors',
                      icon: const Icon(Icons.sensors_rounded),
                      onPressed: () {},
                    ),
                    IconButton(
                      tooltip: 'Settings',
                      icon: const Icon(Icons.settings_rounded),
                      onPressed: () {},
                    ),
                  ],
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 1200)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(calls, 1);

      // Collapsed state check
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'primary pull-to-refresh tabs and main_shell expose non-drag refresh alternatives',
    () {
      final mainShell = File('lib/screens/main_shell.dart').readAsStringSync();
      expect(mainShell, contains('LogicalKeyboardKey.keyR, meta: true'));
      expect(mainShell, contains('LogicalKeyboardKey.keyR, control: true'));
      expect(mainShell, contains('LogicalKeyboardKey.f5'));
      expect(mainShell, contains('AppRefreshService.instance.bump()'));

      final screens = <String>[
        'lib/screens/today/apple_today_screen.dart',
        'lib/screens/profile_screen.dart',
        'lib/screens/nutrition/nutrition_screen.dart',
        'lib/screens/training/training_calendar_screen.dart',
        'lib/screens/training/training_log_screen.dart',
        'lib/screens/training/training_plan_screen.dart',
        'lib/screens/athlete_academy_screen.dart',
        'lib/screens/widget_studio_screen.dart',
      ];
      for (final path in screens) {
        final content = File(path).readAsStringSync();
        expect(
          content.contains('CyraRefreshButton') ||
              RegExp(
                r'CyraSliverNavigationBar\([\s\S]*?onRefresh\s*:',
              ).hasMatch(content),
          isTrue,
          reason: '$path is missing an explicit tap refresh button',
        );
        expect(
          content.contains('CyraRefreshScope') ||
              RegExp(r'CyraScaffold\([\s\S]*?onRefresh\s*:').hasMatch(content),
          isTrue,
          reason: '$path is missing a keyboard refresh scope',
        );
      }
    },
  );

  test(
    'every pull-to-refresh screen in lib/ provides both tap and keyboard refresh alternatives',
    () {
      final refreshPattern = RegExp(
        r'\b(RefreshIndicator|CupertinoSliverRefreshControl)\s*\(',
      );
      final missingTap = <String>[];
      final missingKeyboard = <String>[];
      var examined = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        if (!refreshPattern.hasMatch(content)) continue;
        examined++;

        final hasTap =
            content.contains('CyraRefreshButton') ||
            content.contains('Icons.refresh') ||
            RegExp(
              r'CyraSliverNavigationBar\([\s\S]*?onRefresh\s*:',
            ).hasMatch(content);
        final hasKeyboard =
            content.contains('CyraRefreshScope') ||
            RegExp(
              r'(CyraScaffold|AppSectionScaffold)\([\s\S]*?onRefresh\s*:',
            ).hasMatch(content);

        if (!hasTap) missingTap.add(entity.path);
        if (!hasKeyboard) missingKeyboard.add(entity.path);
      }

      expect(
        examined,
        greaterThanOrEqualTo(35),
        reason:
            'Expected to inspect all pull-to-refresh screens, saw $examined',
      );
      expect(
        missingTap,
        isEmpty,
        reason: 'Screens missing a tap refresh button: $missingTap',
      );
      expect(
        missingKeyboard,
        isEmpty,
        reason: 'Screens missing a keyboard refresh scope: $missingKeyboard',
      );
    },
  );
}
