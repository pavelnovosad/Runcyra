import 'dart:io';

import 'package:athletics_app/widgets/app_cinematic_background.dart';
import 'package:athletics_app/widgets/cyra/cyra_landmark_scope.dart';
import 'package:athletics_app/widgets/cyra/cyra_route_title.dart';
import 'package:athletics_app/widgets/cyra/cyra_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cyraPageRoute sets RouteSettings.name, Title, and namesRoute', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () {
              Navigator.of(context).push(
                cyraPageRoute<void>(
                  routeName: '/workout_detail',
                  title: 'Workout Detail',
                  builder: (_) => const Scaffold(body: Text('Details')),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final route = ModalRoute.of(tester.element(find.text('Details')))!;
    expect(route.settings.name, '/workout_detail');
    final titleWidget = tester.widget<Title>(find.byType(Title).last);
    expect(titleWidget.title, 'Workout Detail — RunCyra');
    expect(find.bySemanticsLabel('Workout Detail'), findsOneWidget);

    handle.dispose();
  });

  test('CyraRouteTitleObserver.formatBrandLabel avoids double branding', () {
    expect(CyraRouteTitleObserver.formatBrandLabel('Today'), 'Today — RunCyra');
    expect(
      CyraRouteTitleObserver.formatBrandLabel('Runcyra — Today'),
      'Today — RunCyra',
    );
    expect(
      CyraRouteTitleObserver.formatBrandLabel('Today — RunCyra'),
      'Today — RunCyra',
    );
    expect(
      CyraRouteTitleObserver.formatBrandLabel('Runcyra — Today — RunCyra'),
      'Today — RunCyra',
    );
    expect(CyraRouteTitleObserver.formatBrandLabel('RunCyra'), 'RunCyra');
  });

  testWidgets(
    'cyraCupertinoPageRoute and cyraTransitionPageRoute emit Title metadata',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Column(
              children: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      cyraCupertinoPageRoute<void>(
                        routeName: '/cupertino_detail',
                        title: 'Cupertino Detail',
                        builder: (_) => const Scaffold(body: Text('CupBody')),
                      ),
                    );
                  },
                  child: const Text('PushCup'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      cyraTransitionPageRoute<void>(
                        routeName: '/transition_detail',
                        title: 'Transition Detail',
                        pageBuilder: (_, _, _) =>
                            const Scaffold(body: Text('TransBody')),
                      ),
                    );
                  },
                  child: const Text('PushTrans'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('PushCup'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'Cupertino Detail — RunCyra',
      );
      Navigator.of(tester.element(find.text('CupBody'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('PushTrans'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'Transition Detail — RunCyra',
      );
    },
  );

  testWidgets(
    'CyraScaffold emits Title standalone and skips Title inside MainShell',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CyraScaffold(
            variant: AppBackgroundVariant.training,
            title: 'Standalone Screen',
            body: Text('Content'),
          ),
        ),
      );
      final standaloneTitle = tester.widget<Title>(find.byType(Title).last);
      expect(standaloneTitle.title, 'Standalone Screen — RunCyra');

      await tester.pumpWidget(
        const MaterialApp(
          home: CyraMainLandmark(
            label: 'Main content',
            child: CyraScaffold(
              variant: AppBackgroundVariant.training,
              title: 'Embedded Tab',
              body: Text('Content'),
            ),
          ),
        ),
      );
      expect(find.byType(CyraRouteTitle), findsNothing);
    },
  );

  test(
    'all MaterialPageRoute/CupertinoPageRoute/PageRouteBuilder calls set settings:',
    () {
      final routePattern = RegExp(
        r'\b(MaterialPageRoute|CupertinoPageRoute|PageRouteBuilder)(<[^>]*>)?\(',
      );
      final missing = <String>[];
      var total = 0;

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!routePattern.hasMatch(lines[i])) continue;
          // Skip doc comment lines mentioning the class name.
          if (lines[i].trimLeft().startsWith('///') ||
              lines[i].trimLeft().startsWith('//')) {
            continue;
          }
          total++;
          final end = (i + 20).clamp(0, lines.length);
          final block = lines.sublist(i, end).join('\n');
          if (!block.contains('settings:')) {
            missing.add('$path:${i + 1}');
          }
        }
      }

      expect(total, greaterThan(200));
      expect(
        missing,
        isEmpty,
        reason: 'PageRoute calls missing RouteSettings:\n${missing.join('\n')}',
      );
    },
  );
}
