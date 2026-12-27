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

  testWidgets(
    'CyraScaffold routeTitle emits Title without forcing an AppBar and skips duplicates inside cyraPageRoute',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CyraScaffold(
            variant: AppBackgroundVariant.training,
            routeTitle: 'Athlete Academy',
            body: Text('SliverBody'),
          ),
        ),
      );
      expect(find.byType(AppBar), findsNothing);
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'Athlete Academy — RunCyra',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: CyraRouteTitle(
            title: 'Outer Route',
            child: CyraScaffold(
              variant: AppBackgroundVariant.training,
              routeTitle: 'Inner Scaffold',
              body: Text('NestedBody'),
            ),
          ),
        ),
      );
      // Inner CyraRouteTitle suppresses duplicate Title / namesRoute wrapper.
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'Outer Route — RunCyra',
      );
    },
  );

  testWidgets(
    'AppSectionScaffold extracts composite Column title and supports routeTitle',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AppSectionScaffold(
            variant: AppBackgroundVariant.training,
            title: Column(children: [Text('Race Predictor'), Text('Subtitle')]),
            body: Text('PredictorBody'),
          ),
        ),
      );
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'Race Predictor — RunCyra',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: AppSectionScaffold(
            variant: AppBackgroundVariant.training,
            routeTitle: 'System Health',
            body: Text('HealthBody'),
          ),
        ),
      );
      expect(
        tester.widget<Title>(find.byType(Title).last).title,
        'System Health — RunCyra',
      );
    },
  );

  test('CyraRouteTitleObserver.activeTitle tracks active tab updates', () {
    CyraRouteTitleObserver.instance.setActiveTabTitle('Training — Calendar');
    expect(
      CyraRouteTitleObserver.instance.activeTitle.value,
      'Training — Calendar',
    );
    expect(
      CyraRouteTitleObserver.formatBrandLabel(
        CyraRouteTitleObserver.instance.activeTitle.value,
      ),
      'Training — Calendar — RunCyra',
    );
    CyraRouteTitleObserver.instance.setActiveTabTitle('RunCyra');
  });

  test(
    'zero bare MaterialPageRoute/CupertinoPageRoute/PageRouteBuilder calls remain outside route helpers',
    () {
      final routePattern = RegExp(
        r'\b(MaterialPageRoute|CupertinoPageRoute|PageRouteBuilder)(<[^>]*>)?\(',
      );
      const allowed = <String>{
        'lib/app_routes.dart',
        'lib/widgets/cyra/cyra_route_title.dart',
      };
      final offenders = <String>[];

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (allowed.contains(path)) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trimLeft();
          if (trimmed.startsWith('///') || trimmed.startsWith('//')) continue;
          if (routePattern.hasMatch(lines[i])) {
            offenders.add('$path:${i + 1}: $trimmed');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'Use cyraPageRoute / cyraCupertinoPageRoute / cyraTransitionPageRoute:\n${offenders.join('\n')}',
      );
    },
  );
}
